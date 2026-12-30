"""Render in an empty output directory using only the pinned module SQL."""
from pathlib import Path
import sys,hashlib,re
base,output=map(Path,sys.argv[1:])
output.mkdir()
for line in Path(__file__).with_name('inputs.sha256').read_text().splitlines():
 digest,path=line.split()
 raw=(base/path).read_bytes()
 if hashlib.sha256(raw).hexdigest()!=digest: raise ValueError(path)
 text=raw.decode('utf-8-sig')
 text=re.sub('^DROP TABLE IF EXISTS .*?;','',text,flags=re.M)
 text=text.replace('CREATE TABLE IF NOT EXISTS','CREATE TABLE')
 schema=path.split('/')[0]
 with (output/(schema+'.sql')).open('a') as out:
  out.write('SET NAMES utf8mb4;\n'+text+'\n')
