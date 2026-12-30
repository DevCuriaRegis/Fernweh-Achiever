import os
from probe import session
if os.environ.get('TEST_DISPOSABLE') != 'yes' or not __debug__:
    raise SystemExit('Disposable realm only')
for index,(name,expected) in enumerate([
        ('Ivwin',['CH_AC#1157;', 'CH_CR#12698;10;']),
        ('Ivtrial',['CH_AC#6;', 'CH_CR#12698;30;', 'CH_CR#35;12;']),
        ('Ivother',['CH_CR#35;1;'])]):
    with session(os.environ['TEST_PLAYER']) as player:
        player.enter(name)
        rows=player.sync(97001+index)
        for prefix in expected:
            assert sum(row.startswith('ACHI#'+prefix) for row in rows)==1
        if name=='Ivother':
            assert not any(row.startswith('ACHI#CH_AC#') for row in rows)
        player.logout()
        assert not any(row.startswith('ACHI#AE#') for row in player.rows)
        print('PASS normal logout after restart',name)
