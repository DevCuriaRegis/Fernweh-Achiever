"""Create disposable fixtures. Run from a directory containing private login files."""
from probe import session
from pathlib import Path
import os
import struct

if not __debug__ or os.environ.get('TEST_DISPOSABLE') != 'yes':
    raise SystemExit('Use a disposable test realm with Python assertions enabled')
user,staff=os.environ['TEST_PLAYER'],os.environ['TEST_STAFF']
assert user!=staff
main,alt='Ivtrial','Ivother'
def has(rows,prefix):
    return any(x.startswith(prefix) for x in rows)
with session(user) as c,session(staff) as gm:
    gm.enter(os.environ['TEST_GM_CHARACTER'])
    c.create(main)
    c.create(alt)
    c.enter(main)
    c.command('.achievements add 6')
    cold=c.sync(80001,True)
    assert not has(cold,'ACHI#CH_AC#6;')
    Path('cold.rows').write_text('\n'.join(cold)+'\n')
    for delta,expected in [(4,'ACU#34;6;5;'),(5,'AE#6;'),(2,'ACU#35;7;12;')]:
        gm.command(f'.levelup {main} {delta}')
        c.wait(match='ACHI#'+expected,timeout=5)
    c.command('.achievements syncAchiever 80001 16')
    c.logout()
    assert sum(x.startswith('ACHI#BEGIN#') for x in c.rows)==1
    assert sum(x.startswith('ACHI#AE#6;') for x in c.rows)==1
    c.enter(alt)
    rows=c.sync(80002)
    assert not has(rows,'ACHI#CH_AC#6;') and has(rows,'ACHI#CH_CR#35;1;')
    c.logout()
    gm.logout()
with session(user) as c:
    c.enter(alt)
    c.command('.achievements syncAchiever 80003 0')
    c.wait(match='ACHI#CA#')
    c.logout()
    assert not has(c.rows,'ACHI#END#')
    c.enter(main)
    rows=c.sync(80004)
    assert has(rows,'ACHI#CH_AC#6;') and has(rows,'ACHI#CH_CR#35;12;')
    assert has(rows,'ACHI#CH_CR#12698;30;') and not has(rows,'ACHI#AE#')
    c.logout()
with session(user) as c:
    c.enter(main)
    rows=c.sync(80005,True)
    Path('earned.rows').write_text('\n'.join(rows)+'\n')
    c.logout()
print('PASS ordinary player permissions, level events, replay, isolation, cancellation and reload')
