#!/usr/bin/env python3
"""Back up a stopped ONE installation, migrate missing tables and stage new configs."""
import argparse
import gzip
import hashlib
import os
from pathlib import Path
import re
import shutil
import shlex
import subprocess as sp

root = Path(__file__).resolve().parents[1]


def check(ok, msg):
    if not ok:
        raise SystemExit(msg)


def setting(text, name):
    matches = re.findall(r'^\s*'+re.escape(name)+r'\s*=\s*([^\r\n]+)',text,re.M)
    check(len(matches)==1, 'Expected one '+name+' setting')
    return matches[0].strip().strip('"')


def sql(schema, query):
    return sp.check_output(['mariadb',option,'--default-character-set=utf8mb4',
                            '-N','-B',schema,'-e',query], text=True).rstrip('\n')


def backup():
    dest = work/'before-achiever'
    dest.mkdir(mode=0o700)
    shutil.copytree(prefix/'etc',dest/'etc')
    for exe in ('mangosd','realmd'):
        shutil.copy2(prefix/'bin'/exe, dest/exe)
    with gzip.open(dest/'schemas.sql.gz','xb',compresslevel=5) as out:
        with sp.Popen(['mariadb-dump',option,'--lock-all-tables','--routines','--events',
                       '--triggers','--hex-blob','--databases',auth,world,chars],stdout=sp.PIPE) as proc:
            shutil.copyfileobj(proc.stdout,out)
            check(proc.wait()==0,'Database backup failed. No migration attempted.')
    sp.run(['gzip','-t',dest/'schemas.sql.gz'],check=True)
    files=sorted(str(p.relative_to(dest)) for p in dest.rglob('*') if p.is_file())
    with (dest/'SHA256SUMS').open('xb') as out:
        sp.run(['sha256sum','--',*files],cwd=dest,stdout=out,check=True)
    sp.run(['sha256sum','--quiet','-c','SHA256SUMS'],cwd=dest,check=True)
    print('Verified private backup',dest,flush=True)


def schema_check():
    # Signature includes required column names, order, types, keys and engines.
    for line in (root/'sql/installed.sha256').read_text().splitlines():
        digest, table = line.split()
        is_world = table.startswith('achievement_')
        schema = world if is_world else chars
        columns = sql(schema, "SELECT column_name,column_type,column_key,is_nullable FROM "
                      f"information_schema.columns WHERE table_schema=database() AND table_name='{table}'"
                      " ORDER BY ordinal_position")
        engine = sql(schema, "SELECT engine FROM information_schema.tables WHERE table_schema=database()"
                     f" AND table_name='{table}'")
        rows = sorted(sql(schema, f'SELECT * FROM `{table}`').splitlines()) if is_world else []
        actual = hashlib.sha256('\n'.join([engine,columns,*rows]).encode()).hexdigest()
        check(actual==digest,'Unrecognized schema or dataset in '+table+'. No automatic conversion.')


def stage_config():
    src = prefix/'etc'
    dst = work/'stage/etc'
    for f in (src/'mangosd.conf',src/'realmd.conf'):
        cfg=f.read_text()
        if f.name=='mangosd.conf':
            cfg=re.sub(r'^\s*Achievements\.[^\n]*\n?', '', cfg, flags=re.M)
            cfg=re.sub(r'^[ \t]*MapUpdateThreads\s*=.*$', 'MapUpdateThreads = 0',cfg,flags=re.M)
            if not re.search(r'^MapUpdateThreads\s*=',cfg,re.M):
                cfg+='\nMapUpdateThreads = 0\n'
            cfg+='\n'+(root/'mangosd.conf.inc').read_text()
        # Paths relative to the old bin directory would point at the new prefix.
        for key in (('DataDir','LogsDir') if f.name=='mangosd.conf' else ('LogsDir',)):
            val=setting(cfg,key)
            if val and not Path(val).is_absolute():
                fixed=(prefix/'bin'/val).resolve()
                cfg=re.sub(r'^'+key+r'\s*=.*$',lambda _:f'{key} = "{fixed}"',cfg,flags=re.M)
        with (dst/f.name).open('x') as out:
            out.write(cfg)


def main():
    global work, prefix, option, auth, world, chars
    os.umask(0o077)
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('workspace',type=Path)
    ap.add_argument('prefix',type=Path, help='Existing ONE prefix with bin and etc directories')
    ap.add_argument('options',type=Path, help='Private MariaDB administrator option file')
    ap.add_argument('--stopped',action='store_true',required=True,help='Confirm all writers have stopped')
    args=ap.parse_args()
    work,prefix=args.workspace.resolve(),args.prefix.resolve()
    option='--defaults-file='+str(args.options.resolve(strict=True))
    check((work/'stage').resolve()!=prefix,'Keep the installation prefixes separate')
    sp.run(['sha256sum','--quiet','-c','binaries.sha256'],cwd=work,check=True)
    check(all(not (work/'stage/etc'/(d+'.conf')).exists() for d in ('mangosd','realmd')),
          'Use a newly prepared workspace')
    cfg=(prefix/'etc/mangosd.conf').read_text()
    entries=[setting(cfg,key+'DatabaseInfo').split(';') for key in ['Login','World','Character']]
    check(all(len(row)==5 for row in entries) and len({tuple(row[:2]) for row in entries})==1,
          'Automatic backup requires one database instance')
    auth,world,chars=[row[-1] for row in entries]
    check(len({auth,world,chars})==3 and all(re.fullmatch('[a-zA-Z0-9_]+',n) for n in (auth,world,chars)),
          'Use three separate ordinary schema names')
    host,port=entries[0][:2]
    if host=='.':
        check(Path(sql(auth,'SELECT @@socket')).resolve()==Path(port).resolve(),'Database socket mismatch')
    else:
        defaults=shlex.split(sp.check_output(['mariadb',option,'--print-defaults'],text=True))
        hosts=[v.split('=',1)[1] for v in defaults if v.startswith('--host=')]
        check(hosts and hosts[-1]==host and sql(auth,'SELECT @@port')==port,
              'Set explicit matching host and port in the option file')
    check(all(row[-1]==auth and row[:2]==entries[0][:2] for row in
          [setting((prefix/'etc/realmd.conf').read_text(),'LoginDatabaseInfo').split(';')]),
          'The login and world server configuration must agree')
    for schema,revision in [(auth,'22.5.1'),(world,'22.9.4'),(chars,'22.8.1')]:
        check(sql(schema,'SELECT CONCAT_WS(".",version,structure,content) FROM db_version ORDER BY '
                         'version DESC,structure DESC,content DESC LIMIT 1')==revision,
              'Unsupported database revision in '+schema)
    rid=int(setting(cfg,'RealmID'))
    realm=(work/'realm.name').read_text(encoding='utf8').rstrip('\n')
    check(sql(auth,f'SELECT HEX(name) FROM realmlist WHERE id={rid}')==realm.encode().hex().upper(),
          'Generated addon realm name differs from realmlist')
    check(sql(chars,'SELECT COUNT(*) FROM characters WHERE online<>0')=='0','Characters still online')
    data=Path(setting(cfg,'DataDir'))
    check((prefix/'bin'/data/'dbc/WorldMapOverlay.dbc').is_file(),'Missing native WorldMapOverlay.dbc')
    installed=sum(int(sql(db,"SELECT COUNT(*) FROM information_schema.tables WHERE "
                  f"table_schema=database() AND table_name LIKE '{mask}%'"))
                  for db,mask in [(world,'achievement'),(chars,'character_achievement')])
    check(installed in (0,8),'Partial installation. Reconcile it before continuing.')
    if installed:
        schema_check()
    backup()
    if not installed:
        sp.run(['bash',root/'sql/apply.sh',args.options.resolve(),world,chars,
                work/'definitions/sql/install'],check=True)
        schema_check()
    else:
        print('Verified existing achievement schema and dataset. Retained character history.')
    stage_config()
    print('New configuration in',work/'stage/etc')
    print('Review service paths and grants before starting the new prefix. Old prefix unchanged.')


if __name__=='__main__':
    main()
