#!/usr/bin/env python3
"""Exercise a new disposable loopback installation from install.sh. Creates test users."""
import os
from pathlib import Path
import re
import subprocess as sp
import sys
from zipfile import ZipFile

if len(sys.argv)!=3 or sys.argv[1]!='--disposable' or not __debug__:
    raise SystemExit('Usage: python3 tests/acceptance.py --disposable NEW_TEST_WORKSPACE')
os.umask(0o077)
p=Path(__file__).resolve().parents[1]
work=Path(sys.argv[2]).resolve()
local=work/'local'
config=work/'stage/etc/mangosd.conf'
normal=config.read_bytes()
realm=(work/'realm.name').read_text('utf8').rstrip('\n')
login,world=(local/'ports').read_text().split()
env=dict(os.environ,TEST_AUTH_PORT=login,TEST_WORLD_PORT=world,
         TEST_PLAYER='TESTUSER',TEST_PEER='TESTPEER',TEST_STAFF='TESTGM',
         TEST_GM_CHARACTER='Tester',TEST_DISPOSABLE='yes',TEST_REALM=realm,
         PYTHONDONTWRITEBYTECODE='1',ACHIEVER_SQL=str(work/'definitions/sql/install'))
env.pop('ACHIEVER_IF5',None)


def run(*cmd, cwd=local):
    sp.run(cmd,cwd=cwd,env=env,check=True)


def sql(query):
    return sp.check_output(['mariadb','--no-defaults','--protocol=SOCKET',
                            '--socket='+str(local/'db.sock'),'-Ns'],text=True,input=query).strip()


def manage(*args):
    run(sys.executable,p/'server/manage.py',work,*args)


def native(name):
    run(sys.executable,p/'tests/native'/name)


assert sql('SELECT @@datadir')==str(local/'db')+'/'
assert sql('SELECT count(*) FROM char_db.characters')=='0', 'Requires a new disposable installation'
assert sql('SELECT COUNT(*) FROM realm_db.account WHERE gmlevel>0')=='0'
assert sql('SELECT COUNT(*) FROM char_db.character_achievement')=='0'
client=work/'test-client'
client.mkdir()
with ZipFile(work/'Achiever.zip') as archive:
    archive.extractall(client)
run(sys.executable,p/'tests/check.py',cwd=client)
for name in ('TESTUSER','TESTPEER','TESTGM'):
    manage('account',name)

try:
    manage('world-stop')
    temporary,n=re.subn(rb'^InstantLogout\s*=.*$',b'InstantLogout = 0',normal,flags=re.M)
    assert n==1
    config.write_bytes(temporary)
    manage('start')
    native('duel.py')
    run(sys.executable,p/'tests/compare.py','duel-cold.rows')
    run('lua5.1',p/'tests/notification.lua',local/'duel.rows',local/'relogin.rows',realm,cwd=client)
    sql("UPDATE realm_db.account SET gmlevel=3 WHERE username='TESTGM'")
    native('staff.py')
    native('run.py')
    run(sys.executable,p/'tests/compare.py','cold.rows','earned.rows')
    run('lua5.1',p/'tests/stream.lua',local/'earned.rows',cwd=client)
finally:
    try:
        sql("UPDATE realm_db.account SET gmlevel=0 WHERE username='TESTGM'")
    finally:
        try:
            manage('world-stop')
        finally:
            config.write_bytes(normal)
    manage('start')
native('restart.py')
assert sql('SELECT COUNT(*) FROM realm_db.account WHERE gmlevel>0')=='0'
assert config.read_bytes()==normal
print('PASS normal settings restored, no administrators, independent realm acceptance')
