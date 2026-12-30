"""Compare a complete newline-delimited enGB ACHI stream to pinned IF6-R2 static rows."""
import sys
from pathlib import Path
ns={'__file__':str(Path(__file__).with_name('replay.py'))}
exec(Path(ns['__file__']).read_text().split('rows = []')[0],ns)
for source in sys.argv[1:]:
    rows=Path(source).read_text().splitlines()
    assert rows[0].startswith("ACHI#BEGIN#") and rows[-1].startswith("ACHI#END#")
    token,rev,full,nca,nac,ncr=map(int,rows[0].split('#')[2].split(';'))
    assert (rev,full,nca,ncr)==(16,1,68,5053) and nac in (967,974)
    faction=int(nac==974)
    ac=[r for r in ns['owners'].values() if int(r.get('Faction',0)) in (-1,faction)]
    static=[]
    for kind,records in [('CA',ns['ca']),('AC',ac),('CR',ns['cr'])]:
        static.extend(ns['section'](kind,records))
    actual=[x for x in rows if x.split('#')[1] in ('CA','AC','CR','CAV','ACV','CRV')]
    assert len(static)==len(actual)
    mismatches=[(i,a,b) for i,(a,b) in enumerate(zip(static,actual)) if a!=b]
    assert not mismatches,(len(mismatches),mismatches[:2])
    assert rows[-1].startswith(f'ACHI#END#{token};16;')
    print('PASS',len(actual),'static messages including markers, faction',faction)
