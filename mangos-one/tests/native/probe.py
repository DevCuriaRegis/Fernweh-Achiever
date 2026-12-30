"""Loopback only. Use a disposable synthetic account on an isolated ONE server."""
import hmac, runpy, socket, struct, secrets, time, os
from pathlib import Path
from contextlib import contextmanager

@contextmanager
def session(account):
    login=runpy.run_path(str(Path(__file__).with_name('check-login.py')),init_globals={'check_account':account})
    login['s'].close()
    listing=login['reply']
    assert listing[4:6]==b'\x01\0' and listing[7]==0 and not listing[8]&3, 'Realm locked, invalid or offline'
    name=login['user']
    key=login['K'].rstrip(b'\0')
    def receive(n):
        b=stream.read(n)
        assert len(b)==n, 'World closed connection'
        return b
    with socket.create_connection(('127.0.0.1',int(os.environ['TEST_WORLD_PORT'])),10) as w, w.makefile('rb') as stream:
        assert receive(4)==b'\x00\x06\xec\x01'
        challenge=receive(4)
        seed=secrets.token_bytes(4)
        digest=login['H'](name,bytes(4),seed,challenge,key)
        body=struct.pack('<II',8606,0)+name+b'\0'+seed+digest+bytes(4)
        w.sendall(struct.pack('>H',len(body)+4)+struct.pack('<I',0x1ed)+body)
        # Match the TBC AuthCrypt framing on this authenticated session.
        mask=hmac.digest(bytes.fromhex('38a78315f8922530719867b18c04e2aa'),key,'sha1')
        i=prev=0
        accepted=False
        def send(op,payload=b''):
            header=struct.pack('>H',len(payload)+4)+struct.pack('<I',op)
            buf=bytearray()
            for b in header:
                send.last=((b^mask[send.i%20])+send.last)&255
                send.i+=1
                buf.append(send.last)
            w.sendall(buf+payload)
        send.last=send.i=0
        def read():
            nonlocal i,prev
            head=bytearray()
            for v in receive(4):
                head.append(((v-prev)&255)^mask[i%20])
                prev=v
                i+=1
            length=int.from_bytes(head[:2],'big')-2
            assert length>=0
            data=receive(length)
            opcode=int.from_bytes(head[2:],'little')
            if opcode==0x96 and b'ACHI#' in data:
                if b'ACHI#PROBE#' in data:
                    print('control', data[0],int.from_bytes(data[1:5],'little'), 'sender',int.from_bytes(data[5:13],'little'))
                    assert int.from_bytes(data[5:13],'little') != 0
                    return opcode,data
                assert data[:25]==b'\x07'+b'\xff'*4+bytes(20),data[:29].hex()
                assert len(data)==30+int.from_bytes(data[25:29],'little') and data[-2:]==bytes(2)
                wire=data[29:-2].decode('utf8')
                client.rows.append(wire)
                if wire.split('#')[1] not in ('CA','CR','AC','CH_CR'):
                    print(wire,flush=True)
            elif opcode==0x96:
                pass
            return opcode,data

        class Client:
            rows=[]
            def send(self,op,data=b''):
                send(op,data)

            def wait(self,op=None,match=None,timeout=35):
                end=time.monotonic()+timeout
                while time.monotonic()<end:
                    w.settimeout(max(0.1,end-time.monotonic()))
                    code,data=read()
                    if code==op or (match and code==0x96 and match.encode() in data): return data
                raise TimeoutError((op,match))
            def command(self,text):
                send(0x95,struct.pack('<II',1,self.language)+text.encode()+b'\0')
            def create(self,name,race=1):
                send(0x36,name.encode()+b'\0'+bytes([race,1])+bytes(7))
                response=self.wait(0x3a)
                assert response==b'\x2f',response.hex()
                print('created',name)
            def select(self,name):
                send(0x37)
                listing=self.wait(0x3b)
                i=listing.index(name.encode()+b'\0')
                self.language=7 if listing[i+len(name)+1]==1 else 1
                return listing[i-8:i]
            def enter(self,name):
                send(0x3d,self.select(name))
                print('world',name,struct.unpack('<Iffff',self.wait(0x236)))
                assert int.from_bytes(self.wait(0x12a)[1:3],'little')>0
            def logout(self):
                send(0x4b)
                self.wait(0x4d)
                print('logout complete')
            def sync(self,token,full=False):
                start=len(self.rows)
                rev=0 if full else 16
                self.command(f'.achievements syncAchiever {token} {rev}')
                self.wait(match=f'ACHI#END#{token};',timeout=150)
                rows=self.rows[start:]
                assert rows[0].startswith(f'ACHI#BEGIN#{token};16;{int(full)};68;')
                counts=[int(x) for x in rows[0].split('#')[2].split(';')[3:]]
                assert counts[2]==5053
                for kind,num in zip(('CA','AC','CR'),counts):
                    section=[x for x in rows if x.startswith('ACHI#'+kind+'#')]
                    assert len(section)==(num if full else 0)
                    for i,row in enumerate(section,1):
                        assert row.endswith(f';{i};{num}')
                for kind,num in zip(('CH_CR','CH_AC'),rows[-1].split(';')[-2:]):
                    assert sum(x.startswith('ACHI#'+kind+'#') for x in rows)==int(num)
                if full:
                    assert sum(x.startswith('ACHI#CR#') and x.split(';')[1]=='347' for x in rows)==422
                return rows

        client=Client()
        assert client.wait(0x1ee)[0]==12
        yield client
