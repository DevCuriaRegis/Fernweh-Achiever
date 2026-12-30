#!/usr/bin/env python3
"""Package only the signed-off file list, with fixed ordering and metadata."""
import gzip
import hashlib
import io
from pathlib import Path
import stat
import sys
import tarfile
import zipfile

here=Path(__file__).resolve().parent
name='Achiever-ONE-v0.1.0-ONE-rc.1'


def digest(data):
    return hashlib.sha256(data).hexdigest()


def sources():
    files={}
    manifest=(here/'SHA256SUMS').read_bytes()
    for row in manifest.decode().splitlines():
        sha,key=row.split('  ',1)
        key=key.removeprefix('./')
        src=here/key
        if not src.resolve().is_relative_to(here) or src.is_symlink() or key in files:
            raise ValueError('Unexpected path '+key)
        data=src.read_bytes()
        if digest(data)!=sha:
            raise ValueError('Hash mismatch '+key)
        files[key]=data
    files['SHA256SUMS']=manifest
    return files


def mode(key):
    return 0o755 if key.endswith('.sh') else 0o644


def pack(out):
    out.mkdir()
    files=sources()
    gz=out/(name+'.tar.gz')
    windows=out/(name+'.zip')
    with gz.open('xb') as dest, gzip.GzipFile(filename='',mode='wb',fileobj=dest,mtime=0) as compressed, \
            tarfile.open(mode='w|',fileobj=compressed,format=tarfile.GNU_FORMAT) as tar, \
            zipfile.ZipFile(windows,'x') as archive:
        for key,data in sorted(files.items()):
            path=name+'/'+key
            entry=tarfile.TarInfo(path)
            entry.mode=mode(key)
            entry.size=len(data)
            entry.mtime=946684800
            tar.addfile(entry,io.BytesIO(data))
            item=zipfile.ZipInfo(path,(2000,1,1,0,0,0))
            item.create_system=3
            item.external_attr=(stat.S_IFREG | mode(key)) << 16
            archive.writestr(item,data,compress_type=zipfile.ZIP_DEFLATED,compresslevel=9)
    with (out/'SHA256SUMS').open('x',encoding='ascii',newline='\n') as manifest:
        for item in (gz,windows):
            line=digest(item.read_bytes())+'  '+item.name
            print(line)
            print(line,file=manifest)


if __name__=='__main__':
    if len(sys.argv)!=2:
        raise SystemExit('Usage: python3 release.py NEW_DIRECTORY')
    pack(Path(sys.argv[1]))
