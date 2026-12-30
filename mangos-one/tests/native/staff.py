import os
from probe import session
if os.environ.get('TEST_DISPOSABLE') != 'yes' or not __debug__:
    raise SystemExit('Disposable realm only')
with session(os.environ['TEST_STAFF']) as gm:
    gm.create(os.environ['TEST_GM_CHARACTER'])
