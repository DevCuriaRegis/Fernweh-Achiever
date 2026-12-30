"""Optional Horde verification with a new ordinary account on the test realm."""
from pathlib import Path
import os
from probe import session

if os.environ.get('TEST_DISPOSABLE') != 'yes' or not __debug__:
    raise SystemExit('Disposable realm only')
with session(os.environ['TEST_HORDE']) as c:
    c.create('Ivorc', 2)
    c.enter('Ivorc')
    rows = c.sync(81003, True)
    assert rows[0] == 'ACHI#BEGIN#81003;16;1;68;967;5053'
    Path('horde.rows').write_text('\n'.join(rows)+'\n',encoding='utf8')
    c.logout()
print('PASS Horde definitions and normal logout')
