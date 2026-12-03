#!/usr/bin/env python3
"""Read-only platform inspection. Does not unpack, patch, sign or launch an IPA."""
import argparse
import collections
import hashlib
import json
import plistlib
import re
import stat
import struct
import zipfile
from xml.parsers.expat import ExpatError

THIN = {b'\xcf\xfa\xed\xfe': '<', b'\xfe\xed\xfa\xcf': '>'}
FAT = {b'\xca\xfe\xba\xbe': ('>', False), b'\xbe\xba\xfe\xca': ('<', False),
       b'\xca\xfe\xba\xbf': ('>', True), b'\xbf\xba\xfe\xca': ('<', True)}
ARM64, X86_64 = 0x100000c, 0x1000007
LC_VERSION_MIN_IPHONEOS = 0x25
LEGACY_PLATFORM_COMMANDS = {0x24, LC_VERSION_MIN_IPHONEOS, 0x2f, 0x30}
LC_LOAD_DYLIB, LC_ID_DYLIB, LC_RPATH = 0xc, 0xd, 0x8000001c
DYLIB_LOAD_COMMANDS = {LC_LOAD_DYLIB, 0x80000018, 0x8000001f, 0x20, 0x80000023}
ARES_DYLIB = 'Frameworks/AresVK.dylib'
ARES_INSTALL_NAME = b'@rpath/AresVK.dylib'
FRAMEWORK_RPATHS = {b'@executable_path/Frameworks', b'@loader_path/Frameworks'}
BUNDLE_SUFFIXES = ('.app', '.appex', '.framework', '.xpc')
MAX_PLIST_BYTES = 4*1024*1024
# Recorded native contracts. No change to platform flags or UUIDs is allowed.
HOST_IDENTITY = ('com.hvosty.app', '1.0.4', '29')
HOST_UUID = '1fb9605646003aad97c14d93bdb85ebe'
HOST_FRAMEWORK_UUIDS = {
    'Frameworks/KUCedar.framework/KUCedar': 'f98257a747f335d584bf1b90c447cb59',
    'Frameworks/CMGarnet.framework/CMGarnet': 'bdc065a8e69b3190b7ca2df141339475',
}

def read_at(f, off, count, limit):
    if off < 0 or count < 0 or off + count > limit:
        raise ValueError('truncated Mach-O')
    f.seek(off)
    data = f.read(count)
    if len(data) != count:
        raise ValueError('truncated Mach-O')
    return data

def command_path(data, pos, length, order, minimum):
    if length < minimum:
        raise ValueError('truncated load-command path')
    offset = struct.unpack_from(order+'I',data,pos+8)[0]
    if not minimum <= offset < length:
        raise ValueError('invalid load-command path offset')
    end = data.find(b'\0',pos+offset,pos+length)
    if end <= pos+offset:
        raise ValueError('empty or unterminated load-command path')
    return data[pos+offset:end]

def thin(f, off, size):
    end = off + size
    h = read_at(f, off, 32, end)
    if h[:4] not in THIN:
        raise ValueError('unsupported Mach-O slice')
    order = THIN[h[:4]]
    _, cpu, _, filetype, ncmd, nbytes, _, _ = struct.unpack(order+'8I', h)
    if nbytes > 16*1024*1024 or ncmd > nbytes//8:
        raise ValueError('invalid load commands')
    data = read_at(f, off+32, nbytes, end)
    pos, platforms, legacy, uuids = 0, [], [], []
    ares_loads, install_names, framework_rpath = [], [], False
    for _ in range(ncmd):
        if pos+8 > len(data):
            raise ValueError('invalid load command')
        cmd, length = struct.unpack_from(order+'II', data, pos)
        if length < 8 or pos+length > len(data):
            raise ValueError('invalid load command length')
        if cmd == 0x32:
            if length < 24:
                raise ValueError('invalid build version')
            platform, _, _, tools = struct.unpack_from(order+'4I', data, pos+8)
            if length != 24 + tools*8:
                raise ValueError('invalid build version tools')
            platforms.append(platform)
        if cmd in LEGACY_PLATFORM_COMMANDS:
            if length != 16:
                raise ValueError('invalid legacy version command')
            legacy.append(cmd)
        if cmd == 0x1b:
            if length != 24:
                raise ValueError('invalid LC_UUID')
            uuids.append(data[pos+8:pos+24].hex())
        if cmd in DYLIB_LOAD_COMMANDS:
            path = command_path(data,pos,length,order,24)
            if path.rsplit(b'/',1)[-1].lower() == b'aresvk.dylib':
                ares_loads.append(cmd==LC_LOAD_DYLIB and path==ARES_INSTALL_NAME)
        if cmd == LC_ID_DYLIB:
            install_names.append(command_path(data,pos,length,order,24)==ARES_INSTALL_NAME)
        if cmd == LC_RPATH:
            if command_path(data,pos,length,order,12) in FRAMEWORK_RPATHS:
                framework_rpath = True
        pos += length
    if pos != len(data) or len(platforms) + len(legacy) > 1 or len(uuids) > 1:
        raise ValueError('ambiguous build platform or UUID')
    platform = platforms[0] if platforms else None
    platform_source = 'LC_BUILD_VERSION' if platforms else None
    # Apple dyld's forEachPlatformLoadCommand maps ARM64 LC_VERSION_MIN_IPHONEOS
    # to iOS device. Simulator acceptance still requires LC_BUILD_VERSION.
    if cpu == ARM64 and legacy == [LC_VERSION_MIN_IPHONEOS]:
        platform, platform_source = 2, 'LC_VERSION_MIN_IPHONEOS'
    return {'cpu':cpu, 'platform':platform, 'platform_source':platform_source,
            'filetype':filetype, 'uuid':uuids[0] if uuids else None,
            'ares_loads':ares_loads, 'ares_install_name':install_names==[True], 'framework_rpath':framework_rpath}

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
    result, ranges = [], []
    for i in range(count):
        fields = struct.unpack_from(order+('IIQQII' if wide else 'IIIII'),table,i*stride)
        cpu, _, off, length = fields[:4]
        if off < 8+stride*count or length < 32 or off+length > size:
            raise ValueError('invalid slice bounds')
        if any(off < end and start < off+length for start,end in ranges):
            raise ValueError('overlapping fat slices')
        ranges.append((off,off+length))
        s = thin(f,off,length)
        if s['cpu'] != cpu:
            raise ValueError('inconsistent slice architecture')
        result.append(s)
    return result

def bundle_manifest(z, name):
    info=z.getinfo(name)
    if info.is_dir() or info.file_size>MAX_PLIST_BYTES:
        raise ValueError('invalid bundle manifest size')
    manifest=plistlib.loads(z.read(info))
    if not isinstance(manifest,dict):
        raise ValueError('invalid bundle manifest')
    executable=manifest.get('CFBundleExecutable')
    if not isinstance(executable,str) or not executable or '/' in executable or chr(92) in executable or chr(0) in executable or executable in ('.','..'):
        raise ValueError('invalid executable name')
    return manifest,executable

def nested_bundle_issues(z, prefix, names, images):
    # Discover bundle directories even when ZIP directory entries are omitted.
    # Resource-only .bundle directories are deliberately outside this check.
    roots=set()
    for name in names:
        if not name.startswith(prefix):
            continue
        parts=name[len(prefix):].split('/')
        for i,part in enumerate(parts[:-1]):
            if part.endswith(BUNDLE_SUFFIXES):
                roots.add('/'.join(parts[:i+1]))
    issues=[]
    for root in sorted(roots):
        try:
            _,executable=bundle_manifest(z,prefix+root+'/Info.plist')
        except KeyError:
            issues.append({'bundle':root,'reason':'missing Info.plist'})
            continue
        except (ValueError,TypeError,plistlib.InvalidFileException,OverflowError,ExpatError):
            issues.append({'bundle':root,'reason':'invalid Info.plist or CFBundleExecutable'})
            continue
        relative=root+'/'+executable
        if relative not in images:
            issues.append({'bundle':root,'reason':'missing executable Mach-O','executable':relative})
    return issues

def inspect_ipa(path, cpu=ARM64, mode='simulator', expected_dylib_sha256=None):
    if mode not in ('simulator', 'device-input', 'device-assembled'):
        raise ValueError('unknown preflight mode')
    if mode != 'simulator' and cpu != ARM64:
        raise ValueError('device preflight requires arm64')
    if expected_dylib_sha256 is not None and (mode != 'device-assembled' or
       not re.fullmatch(r'[0-9a-fA-F]{64}',expected_dylib_sha256)):
        raise ValueError('expected dylib SHA256 requires device-assembled mode and 64 hex digits')
    with zipfile.ZipFile(path) as z:
        entries=z.infolist()
        names=[e.filename for e in entries]
        if len(set(names)) != len(names):
            raise ValueError('duplicate archive entries')
        info=[n for n in names if n.startswith('Payload/') and n.endswith('.app/Info.plist') and n.count('/')==2]
        if len(info)!=1:
            raise ValueError('expected one top-level application')
        prefix=info[0].rsplit('/',1)[0]+'/'
        manifest,executable=bundle_manifest(z,info[0])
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
        platform = 7 if mode == 'simulator' else 2
        blockers=[n for n,v in images.items() if not any(s['cpu']==cpu and s['platform']==platform for s in v)]
        bundle_issues=nested_bundle_issues(z,prefix,names,images)
        counts=collections.Counter(str(s['platform']) for v in images.values() for s in v)
        ares=[n for n in images if n.rsplit('/',1)[-1]=='AresVK.dylib']
        ares_entries=[e for e in entries if not e.is_dir() and e.filename.startswith(prefix)
                      and e.filename.rsplit('/',1)[-1].casefold()=='aresvk.dylib']
        identity_issues,linkage_issues=[],[]
        ares_sha256=None
        if mode != 'simulator':
            if tuple(manifest.get(k) for k in ('CFBundleIdentifier','CFBundleShortVersionString','CFBundleVersion')) != HOST_IDENTITY:
                identity_issues.append('bundle ID/version/build mismatch')
            for name, uuid in {executable:HOST_UUID, **HOST_FRAMEWORK_UUIDS}.items():
                expected_type=2 if name==executable else 6
                if not any(s['cpu']==ARM64 and s['platform']==2 and s['uuid']==uuid and s['filetype']==expected_type
                           for s in images.get(name, [])):
                    identity_issues.append('missing or incompatible verified image: '+name)
            main_slices=[s for s in images[executable] if s['cpu']==ARM64 and s['platform']==2]
            if mode == 'device-input' and (ares_entries or any(s['ares_loads'] for s in main_slices)):
                identity_issues.append('input already contains or references AresVK.dylib')
            if mode == 'device-assembled':
                if ares != [ARES_DYLIB] or len(ares_entries) != 1 or stat.S_ISLNK(ares_entries[0].external_attr >> 16):
                    identity_issues.append('expected one regular embedded '+ARES_DYLIB)
                else:
                    device_libraries=[s for s in images[ARES_DYLIB] if s['cpu']==ARM64 and s['platform']==2]
                    if not device_libraries or not all(s['filetype']==6 and s['ares_install_name'] for s in device_libraries):
                        linkage_issues.append('unexpected AresVK device dylib type or install name')
                    digest=hashlib.sha256()
                    with z.open(ares_entries[0]) as dylib:
                        for chunk in iter(lambda: dylib.read(1024*1024),b''):
                            digest.update(chunk)
                    ares_sha256=digest.hexdigest()
                    if expected_dylib_sha256 and ares_sha256!=expected_dylib_sha256.lower():
                        linkage_issues.append('AresVK dylib SHA256 differs from the expected build')
                if not main_slices or any(s['ares_loads']!=[True] or not s['framework_rpath'] for s in main_slices):
                    linkage_issues.append('main executable requires exactly one direct AresVK load and a Frameworks runpath')
        requires_ares = mode in ('simulator','device-assembled')
        passed = not blockers and not bundle_issues and not identity_issues and not linkage_issues and (bool(ares) or not requires_ares)
        legacy_ios_images = [name for name, records in images.items()
                             if any(s['platform_source']=='LC_VERSION_MIN_IPHONEOS' for s in records)]
        return {'mode':mode,'bundle':manifest.get('CFBundleIdentifier'),'version':manifest.get('CFBundleShortVersionString'),
                'build':manifest.get('CFBundleVersion'),'declared_platforms':manifest.get('CFBundleSupportedPlatforms',[]),
                'main':images[executable],'image_count':len(images),'slice_platform_counts':dict(counts),
                'legacy_ios_images':legacy_ios_images,
                'requested_cpu':cpu,'incompatible_images':blockers,'ares_images':ares,
                'nested_bundle_issues':bundle_issues,
                'host_identity_issues':identity_issues,
                'ares_linkage_issues':linkage_issues,'ares_dylib_sha256':ares_sha256,
                'platform_preflight':'PASS' if passed else 'BLOCKED',
                'scope':'Read-only platform, identity, declared bundle executables and AresVK linkage in device-assembled mode'}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('ipa');p.add_argument('--arch',choices=['arm64','x86_64'],default='arm64')
    p.add_argument('--mode',choices=['simulator','device-input','device-assembled'],default='simulator')
    p.add_argument('--expected-dylib-sha256')
    a=p.parse_args()
    r=inspect_ipa(a.ipa,ARM64 if a.arch=='arm64' else X86_64,a.mode,a.expected_dylib_sha256)
    print(json.dumps(r,ensure_ascii=False,indent=2))
    return 0 if r['platform_preflight']=='PASS' else 2

if __name__=='__main__':
    raise SystemExit(main())
