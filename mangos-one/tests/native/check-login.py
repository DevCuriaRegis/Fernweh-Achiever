"""Authenticate exactly one named loopback test account. Use a disposable realm."""
import os, re
import hashlib,socket,struct,secrets
from pathlib import Path
testname=globals()['check_account']
assert re.fullmatch('[A-Z][A-Z0-9]{2,14}',testname)
user,pw=Path('login-'+testname).read_bytes().split()
assert user==testname.encode()
def H(*args):return hashlib.sha1(b''.join(args)).digest()
def num(x):return int.from_bytes(x,'little')
s=socket.create_connection(('127.0.0.1',int(os.environ['TEST_AUTH_PORT'])),5)
def get(n):
 b=s.recv(n,socket.MSG_WAITALL)
 while len(b)<n:
  v=s.recv(n-len(b))
  assert v,'connection closed'
  b+=v
 return b
body=b'WoW\0'+struct.pack('<BBBH',2,4,3,8606)+b'68x\0niW\0BGne'+struct.pack('<I4sB',0,socket.inet_aton('127.0.0.1'),len(user))+user
s.sendall(struct.pack('<BBH',0,8,len(body))+body)
assert get(3)==bytes(3)
B=get(32)
g=get(num(get(1)))
N=get(num(get(1)))
salt=get(32)
get(17)
a=secrets.randbits(256)
A=pow(num(g),a,num(N)).to_bytes(32,'little')
x=num(H(salt,H(user,b':',pw)))
S=pow(num(B)-3*pow(num(g),x,num(N)),a+num(H(A,B))*x,num(N)).to_bytes(32,'little')
K=bytes(q for pair in zip(H(S[::2]),H(S[1::2])) for q in pair)
M=H(bytes(i^j for i,j in zip(H(N),H(g))),H(user),salt,A,B,K)
s.sendall(b'\1'+A+M+bytes(22))
assert get(2)==b'\1\0'
assert get(20)==H(A,M,K)
get(10)
s.sendall(b'\x10'+bytes(4))
assert get(1)==b'\x10'
reply=get(num(get(2)))
assert os.environ['TEST_REALM'].encode()+b'\0' in reply
assert ('127.0.0.1:'+os.environ['TEST_WORLD_PORT']).encode()+b'\0' in reply
print('8606 mutual login and realm listing passed. Realm flags',reply[8])
