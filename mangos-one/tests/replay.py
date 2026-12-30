"""Offline fixture for the pinned TBC locale 0 definitions. No SQL execution."""
import csv
import re
import subprocess
from collections import Counter
from pathlib import Path

here = Path(__file__).resolve().parent
root = here.parent
import os
world = Path(os.environ['ACHIEVER_SQL']) / 'world' 
tables = {'achievement_category_dbc': {}, 'achievement_dbc': {}, 'achievement_criteria_dbc': {}}

def load(path):
    # Only the three static tables from the pinned dump and update.
    table = None
    for line in path.read_text().splitlines():
        line = line.strip()
        if line.startswith('INSERT INTO'):
            name, cols, line = re.fullmatch(r'INSERT INTO `(\w+)` \(([^)]+)\) VALUES\s*(.*)', line).groups()
            table = tables.get(name)
            keys = re.findall(r'`(\w+)`', cols)
            if not line:
                continue
        if line.startswith('(') and table is not None:
            assert line.endswith(('),', ');'))
            values = next(csv.reader([line[1:-2].replace(r'\n', '\n')], quotechar="'",
                                     escapechar='\\', skipinitialspace=True, strict=True))
            row = dict(zip(keys, values, strict=True))
            key = int(row['ID'])
            assert key not in table
            table[key] = row
            if line.endswith(';'):
                table = None
        elif line.startswith('DELETE FROM '):
            name, key = re.fullmatch(r'DELETE FROM `(\w+)` WHERE\s+`ID`=(\d+);',line).groups()
            del tables[name][int(key)]
        elif line.startswith('UPDATE '):
            name, col, val, ids = re.fullmatch(r"UPDATE `(\w+)` SET `(\w+)`='(.*?)' WHERE\s+`ID`(?:=| IN )([0-9,()]+);", line).groups()
            for key in re.findall(r'\d+', ids):
                tables[name][int(key)][col] = val

load(world / '01_world_data.sql')
load(world / '02_world_update.sql')
assert 'enUS' not in (world / '03_world_locales.sql').read_text()
def ordered(name):
    return [r for _, r in sorted(tables[name].items()) if int(r.get('patch', 0)) <= 1]

ca = ordered('achievement_category_dbc')
owners = {r['ID']: r for r in ordered('achievement_dbc')}
ac = [r for r in owners.values() if int(r.get('Faction',0)) in (-1,0)]
cr = [r for r in ordered('achievement_criteria_dbc') if r['Achievement_Id'] in owners]
assert (len(ca), len(ac), len(cr)) == (68,967,5053)
columns = {
    'CA': 'ID Parent Name_Lang_enUS Ui_Order',
    'AC': ('ID Faction Supercedes Title_Lang_enUS Description_Lang_enUS Category Points '
           'Ui_Order Flags IconID Reward_Lang_enUS Minimum_Criteria Shares_Criteria'),
    'CR': ('ID Achievement_Id Type Asset_Id Quantity Start_Event Start_Asset Fail_Event '
           'Fail_Asset Description_Lang_enUS Flags Timer_Start_Event Timer_Asset_Id Timer_Time Ui_Order')
}

def field(r, key):
    if key.endswith('_enUS'):
        value = r.get(key) or '_'
        return re.sub(r'[\x00-\x1f\x7f-\x9f\u2028\u2029]', ' ', value).replace('#','＃').replace(';','；')
    n = int(r.get(key,0))
    return str(n if key in ('Parent','Faction') else n % (1<<32))

def section(kind, records):
    keys = columns[kind].split()
    for i,r in enumerate(records,1):
        fields = [field(r,k) for k in keys] + [str(i),str(len(records))]
        assert all(v and '#' not in v and ';' not in v for v in fields)
        yield 'ACHI#'+kind+'#'+';'.join(fields)
    yield 'ACHI#'+kind+'V#16'

rows = []
for kind,records in [('CA',ca),('AC',ac),('CR',cr)]:
    lines = list(section(kind,records))
    rows.extend(lines)
    longest = max(lines,key=lambda s:len(s.encode()))
    print(kind, len(records), 'longest', len(longest.encode()), 'bytes',longest.split(';')[0])
    if kind=='CR':
        counts = Counter()
        for n,(r,line) in enumerate(zip(cr,lines),1):
            a = r['Achievement_Id']
            counts[a]+=1
            if 4209<=n<=4213:
                print('owner index',counts[a],len(line.encode()),'bytes',line)
        print('Top owners',counts.most_common(3))
        print('empty, separator/control, negative numeric',
              sum(not r.get('Description_Lang_enUS') for r in cr),
              sum(field(r,'Description_Lang_enUS')!=(r.get('Description_Lang_enUS') or '_') for r in cr),
              sum(int(r.get(k,0))<0 for k in columns['CR'].split() if k!='Description_Lang_enUS' for r in cr))
print('Static + 3 markers with 35 bytes overhead each',sum(len(s.encode())+35 for s in rows))

lua = 'lua5.1'
fixtures = [('candidate',Path.cwd())]
if 'ACHIEVER_IF5' in os.environ:
    fixtures.insert(0,('baseline',Path(os.environ['ACHIEVER_IF5'])))
for mode, folder in fixtures:
    subprocess.run([lua, here/'criteria.lua', folder/'Achiever', mode],
                   input=('\n'.join(rows)+'\n').encode(), check=True)
