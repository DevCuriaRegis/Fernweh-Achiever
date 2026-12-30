#!/usr/bin/env python3
"""Rebuild Achiever locally from the pinned celguar/Achiever tree. Python 3.10+."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import re
from tempfile import TemporaryDirectory
from urllib.request import urlopen
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

HERE = Path(__file__).resolve().parent
REV = 'e59ed06c2542786279ef65fa5dea9f05f0a5fe82'
URL = f'https://codeload.github.com/celguar/Achiever/zip/{REV}'


def manifest(name):
    return {key: digest for digest, key in
            (line.split('  ', 1) for line in (HERE/name).read_text('utf8').splitlines())}


def target(operator, realm):
    for value, limit in [(operator, 128), (realm, 32)]:
        if (not value or value != value.strip() or len(value) > limit or
                not value.isprintable() or any(ord(c) > 65535 for c in value)):
            raise ValueError('Use printable text without leading/trailing spaces. '
                             'Maximum 128 characters for operator and 32 for realm.')
    # Quote one time. Lua 5.1 accepts escaped backslashes and double quotes.
    names = {'@OPERATOR@': operator, '@REALM@': realm}
    template = (HERE/'Target.lua.in').read_text('utf8')
    return re.sub('@OPERATOR@|@REALM@',
                  lambda m: json.dumps(names[m[0]], ensure_ascii=False), template).encode()


def retrieve(dest):
    print('Retrieving celguar/Achiever', REV, flush=True)
    with urlopen(URL, timeout=90) as src, dest.open('xb') as out:
        while data := src.read(1024 * 1024):
            if out.tell() + len(data) > 64 * 1024**2:
                raise ValueError('Unexpected download size')
            out.write(data)


def read_files(source, required):
    if source.is_dir():
        if not (source/'Achiever.toc').is_file():
            source = source/'Achiever'
        return {k: (source/k).read_bytes() for k in required}
    # Never extract archive-provided paths or include local files outside the pin.
    with ZipFile(source) as src:
        names = src.namelist()
        roots = [n[:-len('Achiever.toc')] for n in names
                 if n == 'Achiever.toc' or n.endswith('/Achiever.toc')]
        if len(roots) != 1 or len(names) != len(set(names)):
            raise ValueError('Expected one unambiguous Achiever tree')
        if sum(z.file_size for z in src.infolist()) > 128 * 1024**2:
            raise ValueError('Unexpected addon size')
        return {k: src.read(roots[0]+k) for k in required}


def verify(files, hashes):
    if set(files) != set(hashes):
        raise ValueError('Unexpected file list')
    for name, digest in hashes.items():
        if sha256(files[name]).hexdigest() != digest:
            raise ValueError('Wrong revision or modified file: ' + name)


def reconstruct(source, config):
    hashes = manifest('upstream.sha256')
    files = read_files(source, hashes)
    verify(files, hashes)
    delta = json.loads((HERE/'changes.json').read_text('utf8'))
    for name, patch in delta.items():
        lines = files[name].replace(b'\r\n', b'\n').splitlines(True)
        for start, count, addition in reversed(patch['edits']):
            lines[start:start+count] = [line.encode() for line in addition]
        data = b''.join(lines)
        files[name] = data.replace(b'\n', b'\r\n') if patch['eol'] == 'CRLF' else data
    for name in ('Origin.lua', 'Protocol.lua', 'Sync.lua'):
        files[name] = (HERE/'new'/name).read_bytes()
    hashes.update(manifest('result.sha256'))
    verify(files, hashes)
    files['Target.lua'] = config
    return files


def package(files, output):
    output.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=output.parent) as temp:
        path = Path(temp)/'build.zip'
        with ZipFile(path, 'x') as z:
            for key, data in sorted(files.items()):
                info = ZipInfo('Achiever/'+key, (2000, 1, 1, 0, 0, 0))
                info.create_system = 3
                info.external_attr = 0o100644 << 16
                z.writestr(info, data, compress_type=ZIP_DEFLATED, compresslevel=9)
        with ZipFile(path) as z:
            if len(z.namelist()) != len(files) or any(z.read('Achiever/'+n) != b for n,b in files.items()):
                raise ValueError('ZIP verification failed')
        with output.open('xb') as dst:
            dst.write(path.read_bytes())
    print('Verified', len(files), 'files and the final archive')
    print(sha256(output.read_bytes()).hexdigest(), output)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--operator', required=True, help='Stable nonsecret deployment ID')
    parser.add_argument('--realm', required=True, help='Exact ONE realm name')
    parser.add_argument('--input', type=Path, help='Optional original ZIP or raw checkout, without line-ending conversion')
    parser.add_argument('--output', type=Path, default=Path('Achiever.zip'))
    parser.add_argument('--target-only', action='store_true', help='Write only Target.lua to --output')
    args = parser.parse_args()
    config = target(args.operator, args.realm)
    if args.output.exists():
        parser.error('Destination already exists. Choose a new output path.')
    if args.target_only:
        if args.output.suffix.lower() != '.lua':
            parser.error('Use --output Target.lua with --target-only')
        with args.output.open('xb') as stream:
            stream.write(config)
        return
    with TemporaryDirectory() as temp:
        source = args.input or Path(temp)/'upstream.zip'
        if args.input is None:
            retrieve(source)
        package(reconstruct(source, config), args.output)


if __name__ == '__main__':
    main()
