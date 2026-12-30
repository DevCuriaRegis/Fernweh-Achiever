"""Two ordinary players on a clean, private loopback realm. Creates two characters."""
import os
from pathlib import Path
import struct
import time
from probe import session

if not __debug__ or os.environ.get('TEST_DISPOSABLE') != 'yes':
    raise SystemExit('Use a disposable test realm with Python assertions enabled')
user, other = os.environ['TEST_PLAYER'], os.environ['TEST_PEER']
assert user != other
winner, opponent = 'Ivwin', 'Ivpeer'

def packed(guid):
    mask = sum(1 << i for i, value in enumerate(guid) if value)
    return bytes([mask]) + bytes(v for v in guid if v)

with session(user) as player, session(other) as peer:
    player.create(winner)
    peer.create(opponent)
    target = peer.select(opponent)
    peer.enter(opponent)
    player.enter(winner)
    for participant, kind in ((player, 'self'), (peer, 'peer')):
        for language in (7, 0xffffffff):
            msg = 'ACHI#PROBE#' + kind + str(language)
            participant.send(0x95, struct.pack('<II', 7, language) +
                             winner.encode() + b'\0' + msg.encode() + b'\0')
            reply = player.wait(match=msg, timeout=5)
            assert reply[0] == 7
            assert int.from_bytes(reply[1:5], 'little') == (0 if language == 7 else language)
            assert int.from_bytes(reply[5:13], 'little') != 0

    initial = player.sync(81001, True)
    Path("duel-cold.rows").write_text("\n".join(initial)+"\n",encoding="utf8")
    assert not any(row.startswith('ACHI#CH_AC#1157;') for row in initial)
    player.send(0x12e, struct.pack('<IBI', 7266, 1, 2) + packed(target))
    request = peer.wait(0x167, timeout=5)
    peer.send(0x16c, request[:8])
    player.wait(0x2b7, timeout=5)
    time.sleep(4)
    peer.send(0x16d, request[:8])
    player.wait(match='ACHI#AE#1157;', timeout=5)
    assert any(row.startswith('ACHI#ACU#3680;1157;1;') for row in player.rows)
    player.wait(match='ACHI#ACU#12698;4496;10;', timeout=5)
    player.logout()
    Path('duel.rows').write_text('\n'.join(player.rows)+'\n',encoding='utf8')
    assert sum(row.startswith('ACHI#AE#1157;') for row in player.rows) == 1
    peer.logout()

with session(user) as player:
    player.enter(winner)
    rows = player.sync(81002)
    Path('relogin.rows').write_text('\n'.join(rows)+'\n',encoding='utf8')
    assert sum(row.startswith('ACHI#CH_AC#1157;') for row in rows) == 1
    assert any(row.startswith('ACHI#CH_CR#12698;10;') for row in rows)
    assert not any(row.startswith('ACHI#AE#') for row in player.rows)
    player.logout()
print('PASS self and peer controls, ordinary duel, 10 points, logout and warm reload')
