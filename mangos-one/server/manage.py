#!/usr/bin/env python3
"""Create or manage a dedicated local Linux ONE realm under a prepared workspace."""
import argparse
from hashlib import sha1
import os
from pathlib import Path
import re
import secrets
import signal
import socket
import string
import subprocess as sp
import time

ROOT = Path(__file__).resolve().parents[1]


def require(ok, message):
    if not ok:
        raise SystemExit(message)


def sql(query):
    return sp.check_output(['mariadb', '--defaults-file='+str(local/'admin.cnf'), '-Ns'],
                           text=True, input=query).strip()


def spawn(name, args, cwd):
    with (local/(name+'.log')).open('ab') as stream:
        proc = sp.Popen(args, cwd=cwd, stdin=sp.DEVNULL, stdout=stream,
                        stderr=sp.STDOUT, start_new_session=True)
    (local/(name+'.pid')).write_text(str(proc.pid))
    return proc


def stop(name):
    pidfile = local/(name+'.pid')
    if not pidfile.exists():
        return
    pid = int(pidfile.read_text())
    proc = Path('/proc')/str(pid)
    if proc.exists():
        args = (proc/'cmdline').read_bytes().split(b'\0')
        if any(args):
            expected = (f'--datadir={local}/db' if name == 'mariadbd' else
                        str(stage/'etc'/(name+'.conf')))
            require(expected.encode() in args and Path(os.fsdecode(args[0])).name == name,
                    'PID mismatch. Check the private process log.')
            os.kill(pid, signal.SIGTERM)
            for _ in range(1800):
                if not proc.exists() or not (proc/'cmdline').read_bytes():
                    break
                time.sleep(.1)
            else:
                raise SystemExit('Still stopping '+name)
    pidfile.unlink(missing_ok=True)


def db_up():
    require((local/'admin.cnf').is_file(), 'Initialize a fresh realm first.')
    if not sock.exists():
        proc = spawn('mariadbd', ['mariadbd','--no-defaults',f'--datadir={local}/db',
                     f'--socket={sock}', f'--pid-file={local}/mysql.pid','--skip-networking',
                     '--innodb-buffer-pool-size=128M','--skip-log-bin','--local-infile=0'], local)
        for _ in range(300):
            require(proc.poll() is None, 'See local/mariadbd.log')
            if sock.exists():
                time.sleep(.3)
                break
            time.sleep(.1)
    require(sql('SELECT @@datadir') == str(local/'db')+'/', 'Unexpected database instance')


def available(port):
    with socket.socket() as s:
        return s.connect_ex(('127.0.0.1',port)) != 0


def ports():
    return [int(t) for t in (local/'ports').read_text().split()]


def start():
    db_up()
    login, world = ports()
    require(available(login) and available(world), 'One of the requested ports is in use')
    procs = []
    current = local/"mangosd.log"
    offset = current.stat().st_size if current.exists() else 0
    try:
        for name in ('realmd','mangosd'):
            procs.append(spawn(name, [str(stage/'bin'/name), '-c', str(stage/'etc'/(name+'.conf'))],
                               stage/'bin'))
        for _ in range(300):
            require(all(p.poll() is None for p in procs), 'Daemon stopped. See private logs under local/.')
            if (not available(login) and not available(world)
                    and sql('SELECT realmflags & 2 FROM realm_db.realmlist WHERE id=1') == '0'):
                # ONE buffers file output. Wait for this launch's console marker.
                with current.open('rb') as output:
                    output.seek(offset)
                    if b'Achiever ONE ready' not in output.read():
                        time.sleep(.5)
                        continue
                print('ONE online on loopback. Auth',login,'world',world)
                return
            time.sleep(.5)
        raise SystemExit('Startup timed out')
    except BaseException:
        for p in reversed(procs):
            if p.poll() is None:
                p.terminate()
        raise


def fresh(data, login, world):
    require(1024 <= login <= 65535 and 1024 <= world <= 65535 and login != world,
            'Select two distinct unprivileged ports')
    require(available(login) and available(world), 'Port already in use')
    require(len(os.fsencode(sock)) <= 100, 'Use a shorter workspace path for the database socket')
    require(not any(c in str(work)+str(data) for c in '";\\\r\n#'), 'Use simple local paths')
    require(all((data/f).exists() for f in ['data.manifest','dbc/WorldMapOverlay.dbc',
                                         'tiles','gomodels','mmaps']), 'Provide a native 8606 data bake')
    require((stage/'bin/mangosd').is_file() and not (stage/'etc/mangosd.conf').exists(),
            'Use a newly prepared workspace')
    realm = (work/'realm.name').read_text(encoding='utf8').rstrip('\n')
    require(0 < len(realm) <= 32 and realm.isprintable(), 'Invalid realm')
    local.mkdir(mode=0o700)
    (local/'ports').write_text(f'{login} {world}\n')
    (local/'admin.cnf').write_text(f'[client]\nsocket="{sock}"\nprotocol=SOCKET\n')
    sp.run(['mariadb-install-db','--no-defaults',f'--datadir={local}/db','--skip-test-db',
            '--auth-root-authentication-method=socket'], check=True, stdout=sp.DEVNULL)
    db_up()
    sp.run(['bash', ROOT/'sql/base.sh', work], check=True)
    sp.run(['bash', ROOT/'sql/apply.sh',local/'admin.cnf','world_db','char_db',
            work/'definitions/sql/install'],check=True)
    sql('INSERT INTO realm_db.realmlist(id,name,address,localAddress,port,realmflags,realmbuilds,timezone)'
        f" VALUES (1,CONVERT(0x{realm.encode().hex()} USING utf8),'127.0.0.1','127.0.0.1',{world},2,'8606',1)")
    settings = {'RealmID':1,'BindIP':'"127.0.0.1"','LogsDir':f'"{local}"',
                'RealmServerPort':login,'WorldServerPort':world,'Patch.Enable':0,
                'Console.Enable':0,'Eluna.Enabled':'false','DataDir':f'"{data}"',
                'PlayerCommands':0,'MapUpdateThreads':0,'SOAP.Enabled':0,'Ra.Enable':0}
    for key, db in [('Login','realm_db'),('World','world_db'),('Character','char_db')]:
        pw = secrets.token_hex(20)
        sql(f"CREATE USER '{db}'@'localhost' IDENTIFIED BY '{pw}';"
            f" GRANT SELECT,INSERT,UPDATE,DELETE ON {db}.* TO '{db}'@'localhost';")
        settings[key+'DatabaseInfo'] = f'".;{sock};{db};{pw};{db}"'
    sql("GRANT DROP ON char_db.game_event_status TO 'char_db'@'localhost'")
    for name in ('realmd','mangosd'):
        path = stage/'etc'/(name+'.conf')
        text = Path(str(path)+'.dist').read_text()
        for key,value in settings.items():
            text = re.sub('^'+re.escape(key)+r'\s*=.*$',lambda _: f'{key} = {value}',text,flags=re.M)
        if name == 'mangosd':
            text += '\n'+(ROOT/'mangosd.conf.inc').read_text()
        require('BindIP = "127.0.0.1"' in text and 'LoginDatabaseInfo = ".;' in text,'Template mismatch')
        with path.open('x') as f:
            f.write(text)
    print('Created a new local realm. Run start when ready.')


def create_account(account):
    require(re.fullmatch('[A-Z][A-Z0-9]{2,14}', account), 'Use 3 to 15 letters and digits')
    db_up()
    require(not sql(f"SELECT id FROM realm_db.account WHERE username='{account}'"),'Account exists')
    pw=''.join(secrets.choice(string.ascii_uppercase+string.digits) for _ in range(15))
    digest=sha1(f'{account}:{pw}'.encode()).hexdigest().upper()
    file=local/('login-'+account)
    with file.open('x') as output:
        output.write(account+' '+pw+'\n')
    sql("START TRANSACTION; INSERT INTO realm_db.account(username,sha_pass_hash,joindate,expansion)"
        f" VALUES('{account}','{digest}',NOW(),1); INSERT INTO realm_db.realmcharacters"
        " (realmid,acctid,numchars) VALUES(1,LAST_INSERT_ID(),0); COMMIT;")
    print('Private login file',file)


if __name__ == '__main__':
    os.umask(0o077)
    require(os.geteuid()!=0, 'Run under a dedicated non-root Linux account')
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('workspace',type=Path)
    sub=parser.add_subparsers(dest='command',required=True)
    init=sub.add_parser('init')
    init.add_argument('data',type=Path)
    init.add_argument('--auth-port',type=int,default=3724)
    init.add_argument('--world-port',type=int,default=8085)
    for op in ('start','stop','db-start','world-stop'):
        sub.add_parser(op)
    sub.add_parser('account').add_argument('name')
    args=parser.parse_args()
    work=args.workspace.resolve()
    local,stage=work/'local',work/'stage'
    sock=local/'db.sock'
    if args.command=='init':
        fresh(args.data.resolve(),args.auth_port,args.world_port)
    elif args.command=='start':
        start()
    elif args.command=='db-start':
        db_up()
    elif args.command=='account':
        create_account(args.name.upper())
    else:
        stop('mangosd')
        stop('realmd')
        if args.command=='stop':
            stop('mariadbd')
