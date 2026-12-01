#!/usr/bin/env python3
"""Read-only platform inspection. Does not unpack, patch, sign or launch an IPA."""
import argparse
import collections
import json
import plistlib
import struct
import zipfile

THIN = {b'\xcf\xfa\xed\xfe': '<', b'\xfe\xed\xfa\xcf': '>'}
FAT = {b'\xca\xfe\xba\xbe': ('>', False), b'\xbe\xba\xfe\xca': ('<', False),
       b'\xca\xfe\xba\xbf': ('>', True), b'\xbf\xba\xfe\xca': ('<', True)}
ARM64, X86_64 = 0x100000c, 0x1000007

def read_at(f, off, count, limit):
    if off < 0 or count < 0 or off + count > limit:
        raise ValueError('truncated Mach-O')
    f.seek(off)
    data = f.read(count)
    if len(data) != count:
        raise ValueError('truncated Mach-O')
    return data

def thin(f, off, size):
    end = off + size
    h = read_at(f, off, 32, end)
    if h[:4] not in THIN:
        raise ValueError('unsupported Mach-O slice')
    order = THIN[h[:4]]
    _, cpu, _, _, ncmd, nbytes, _, _ = struct.unpack(order+'8I', h)
    if nbytes > 16*1024*1024 or ncmd > nbytes//8:
        raise ValueError('invalid load commands')
    data = read_at(f, off+32, nbytes, end)
    pos, platforms = 0, []
    for _ in range(ncmd):
        if pos+8 > len(data):
            raise ValueError('invalid load command')
        cmd, length = struct.unpack_from(order+'II', data, pos)
        if length < 8 or pos+length > len(data):
            raise ValueError('invalid load command length')
        if cmd == 0x32:
            if length < 24:
                raise ValueError('invalid build version')
            platforms.append(struct.unpack_from(order+'I', data, pos+8)[0])
        pos += length
    if pos != len(data) or len(platforms) > 1:
        raise ValueError('ambiguous build platform')
    return {'cpu':cpu, 'platform':platforms[0] if platforms else None}

def slices(f, size):
    magic = f.read(4)
    if magic in THIN:
        return [thin(f, 0, size)]
    if magic not in FAT:
        return []
    order, wide = FAT[magic]
    count = struct.unpack(order+'I', read_at(f,4,4,size))[0]
    if not 1 <= count <= 32:
        raise ValueError('invalid fat slice count')
    stride = 32 if wide else 20
    table = read_at(f,8,stride*count,size)
    result = []
    for i in range(count):
        fields = struct.unpack_from(order+('IIQQII' if wide else 'IIIII'),table,i*stride)
        cpu, _, off, length = fields[:4]
        if off < 8+stride*count or length < 32 or off+length > size:
            raise ValueError('invalid slice bounds')
        s = thin(f,off,length)
        if s['cpu'] != cpu:
            raise ValueError('inconsistent slice architecture')
        result.append(s)
    return result

def inspect_ipa(path, cpu=ARM64):
    with zipfile.ZipFile(path) as z:
        entries=z.infolist()
        names=[e.filename for e in entries]
        if len(set(names)) != len(names):
            raise ValueError('duplicate archive entries')
        info=[n for n in names if n.startswith('Payload/') and n.endswith('.app/Info.plist') and n.count('/')==2]
        if len(info)!=1:
            raise ValueError('expected one top-level application')
        prefix=info[0].rsplit('/',1)[0]+'/'
        manifest=plistlib.loads(z.read(info[0]))
        executable=manifest['CFBundleExecutable']
        if not isinstance(executable,str) or not executable or '/' in executable or executable in ('.','..'):
            raise ValueError('invalid executable name')
        main=prefix+executable
        images={}
        for entry in entries:
            if entry.is_dir() or not entry.filename.startswith(prefix) or entry.file_size<4:
                continue
            with z.open(entry) as f:
                # Java classes also use CAFEBABE; only inspect executable candidates
                # for fat images, and fail closed on ambiguous Mach-O headers.
                magic=f.read(4); f.seek(0)
                if magic not in THIN and magic not in FAT:
                    continue
                if magic in FAT and entry.filename.endswith('.class'):
                    continue
                images[entry.filename[len(prefix):]]=slices(f,entry.file_size)
        if executable not in images:
            raise ValueError('main executable Mach-O missing')
        blockers=[n for n,v in images.items() if not any(s['cpu']==cpu and s['platform']==7 for s in v)]
        counts=collections.Counter(str(s['platform']) for v in images.values() for s in v)
        ares=[n for n in images if n.rsplit('/',1)[-1]=='AresVK.dylib']
        return {'bundle':manifest.get('CFBundleIdentifier'),'version':manifest.get('CFBundleShortVersionString'),
                'build':manifest.get('CFBundleVersion'),'declared_platforms':manifest.get('CFBundleSupportedPlatforms',[]),
                'main':images[executable],'image_count':len(images),'slice_platform_counts':dict(counts),
                'requested_cpu':cpu,'incompatible_images':blockers,'ares_images':ares,
                'platform_preflight':'PASS' if not blockers and ares else 'BLOCKED',
                'scope':'Mach-O platform only; not launch, signature, linkage, or functional validation'}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('ipa');p.add_argument('--arch',choices=['arm64','x86_64'],default='arm64')
    a=p.parse_args()
    r=inspect_ipa(a.ipa,ARM64 if a.arch=='arm64' else X86_64)
    print(json.dumps(r,ensure_ascii=False,indent=2))
    return 0 if r['platform_preflight']=='PASS' else 2

if __name__=='__main__':
    raise SystemExit(main())
