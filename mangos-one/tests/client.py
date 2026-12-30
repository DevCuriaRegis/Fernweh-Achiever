#!/usr/bin/env python3
"""Test automatic and supplied inputs, output equivalence and integrity failures."""
import hashlib
import os
from pathlib import Path
import subprocess as sp
import sys
from tempfile import TemporaryDirectory
from zipfile import ZipFile

if not __debug__:
    raise SystemExit('Enable assertions')
repo = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(repo/'client'))
sys.dont_write_bytecode = True
import build

with TemporaryDirectory() as folder:
    folder=Path(folder)
    original=folder/'upstream.zip'
    build.retrieve(original)
    first=folder/'test.zip'
    second=folder/'second.zip'
    name='Café "ONE"'
    label='example\\realm-α'
    command=[sys.executable,repo/'client/build.py','--operator',label,'--realm',name,
             '--input',original,'--output',first]
    sp.run(command,check=True)
    sp.run([*command[:-1],second],check=True)
    assert first.read_bytes()==second.read_bytes()
    with ZipFile(first) as out:
        assert len(out.namelist())==6392
        cfg=out.read('Achiever/Target.lua')
        assert cfg==build.target(label,name)
        sp.run(['lua5.1','-'],input=b'Achiever={}\n'+cfg+
               b'assert(Achiever.target.operator==os.getenv("EXPECTED_OP") and Achiever.target.realm==os.getenv("EXPECTED_REALM"))\n',
               env=dict(os.environ,EXPECTED_OP=label,EXPECTED_REALM=name),check=True)
        assert sum(n.lower().endswith('.blp') for n in out.namelist())==6364
        assert sum(n.lower().endswith(('.mp3','.wav')) for n in out.namelist())==3
    for invalid in ('\n', '', 'x'*33, 'hidden\0data', ' trailing '):
        try:
            build.target(label,invalid)
        except ValueError:
            continue
        raise AssertionError('Accepted invalid realm')
    assert sp.run(command,stderr=sp.DEVNULL).returncode
    files=build.read_files(original,build.manifest('upstream.sha256'))
    files['Achiever.lua']+=b'\n'
    try:
        build.verify(files,build.manifest('upstream.sha256'))
    except ValueError:
        print('PASS tampering, overwrite, Lua escaping, target validation, exact ZIP reproducibility')
    else:
        raise AssertionError('Modified input accepted')
