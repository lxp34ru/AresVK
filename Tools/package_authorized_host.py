#!/usr/bin/env python3
"""Assemble the supplied, exact Hvosty build with AresVK; legitimate re-signing is required.

No decryption, signing, signature-validation changes, authentication or runtime
protection changes are performed. Existing load commands and file data retain
their offsets. The output is an unverified device assembly, never launch proof.
"""
import argparse
import copy
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import struct
import zipfile

from ipa_preflight import (ARM64, ARES_DYLIB, DYLIB_LOAD_COMMANDS, FRAMEWORK_RPATHS,
                           HOST_IDENTITY, LC_LOAD_DYLIB, LC_RPATH, inspect_ipa, slices)

HOST_SHA256 = 'ac7be5ccca37347695620d69c035333455bb28b3566a76968162ceaed7027e36'
LIBRARY_PATH = '@rpath/AresVK.dylib'
FRAMEWORK_PATH = '@executable_path/Frameworks'


def _path_command(command, path):
    raw = path.encode('utf-8') + b'\0'
    offset = 12 if command == LC_RPATH else 24
    length = (offset + len(raw) + 7) & ~7
    return struct.pack('<3I', command, length, offset) + bytes(offset - 12) + raw + bytes(length - offset - len(raw))


def _command_path(command, minimum):
    if len(command) < minimum:
        raise ValueError('truncated path command')
    offset = struct.unpack_from('<I', command, 8)[0]
    if offset < minimum or offset >= len(command) or b'\0' not in command[offset:]:
        raise ValueError('invalid path command')
    return command[offset:].split(b'\0', 1)[0].decode('utf-8')


def _embed_load_command(binary):
    if len(binary) < 32:
        raise ValueError('truncated main image')
    magic, cpu, _, kind, count, size, _, _ = struct.unpack_from('<8I', binary)
    if (magic, cpu, kind) != (0xfeedfacf, ARM64, 2):
        raise ValueError('expected a thin ARM64 executable')
    end = 32 + size
    if count > 4096 or count > size // 8 or end > len(binary):
        raise ValueError('invalid load-command bounds')
    position, starts, rpath = 32, [], False
    for _ in range(count):
        if position + 8 > end:
            raise ValueError('truncated load command')
        cmd, length = struct.unpack_from('<2I', binary, position)
        if length < 8 or length % 8 or position + length > end:
            raise ValueError('invalid load command')
        command = binary[position:position + length]
        if cmd == 0x19:  # LC_SEGMENT_64, inspect only existing file-backed bounds.
            if length < 72:
                raise ValueError('truncated segment')
            fileoff, filesize = struct.unpack_from('<2Q', command, 40)
            sections = struct.unpack_from('<I', command, 64)[0]
            if length != 72 + 80 * sections or fileoff + filesize > len(binary):
                raise ValueError('invalid segment bounds')
            if fileoff and filesize:
                starts.append(fileoff)
            for index in range(sections):
                section = 72 + 80 * index
                section_size = struct.unpack_from('<Q', command, section + 40)[0]
                offset = struct.unpack_from('<I', command, section + 48)[0]
                flags = struct.unpack_from('<I', command, section + 64)[0]
                if section_size and (flags & 0xff) not in (1, 0xc, 0x12):  # zero-fill sections have no file data.
                    if not offset or offset + section_size > len(binary):
                        raise ValueError('invalid file-backed section')
                    starts.append(offset)
        if cmd in DYLIB_LOAD_COMMANDS:
            path = _command_path(command, 24)
            if PurePosixPath(path).name.casefold() == 'aresvk.dylib':
                raise ValueError('main image already loads AresVK')
        if cmd == LC_RPATH:
            rpath = rpath or _command_path(command, 12).encode('utf-8') in FRAMEWORK_RPATHS
        if cmd in (0x21, 0x2c):  # Fail on encrypted input; never change cryptid.
            if length < 20 or struct.unpack_from('<I', command, 16)[0]:
                raise ValueError('encrypted or malformed main image')
        position += length
    if position != end or not starts or min(starts) < end:
        raise ValueError('ambiguous header padding')
    addition = _path_command(LC_LOAD_DYLIB, LIBRARY_PATH)
    if not rpath:
        addition += _path_command(LC_RPATH, FRAMEWORK_PATH)
    if end + len(addition) > min(starts) or any(binary[end:end + len(addition)]):
        raise ValueError('insufficient zero header padding; relocation is not supported')
    result = bytearray(binary)
    struct.pack_into('<2I', result, 16, count + (1 if rpath else 2), size + len(addition))
    result[end:end + len(addition)] = addition
    if result[32:end] != binary[32:end] or result[min(starts):] != binary[min(starts):]:
        raise ValueError('unexpected change to existing commands or file data')
    return bytes(result)


def assemble(source, library, output, expected_library_sha256, revision):
    source, library, output = (Path(p).resolve() for p in (source, library, output))
    if output in (source, library) or output.exists():
        raise ValueError('output must be a new file distinct from both inputs')
    if not output.parent.is_dir() or not re.fullmatch(r'[0-9a-f]{40}', revision):
        raise ValueError('existing output directory and exact source revision are required')
    if not re.fullmatch(r'[0-9a-f]{64}', expected_library_sha256):
        raise ValueError('exact expected library SHA256 is required')
    device_input = inspect_ipa(source, mode='device-input')
    if device_input['platform_preflight'] != 'PASS':
        raise ValueError('input failed exact device-host preflight')
    lib = library.read_bytes()
    if hashlib.sha256(lib).hexdigest() != expected_library_sha256:
        raise ValueError('library SHA256 differs from the checked build')
    records = slices(io.BytesIO(lib), len(lib))
    if len(records) != 1 or (records[0]['cpu'], records[0]['platform'], records[0]['filetype'], records[0]['ares_install_name']) != (ARM64, 2, 6, True):
        raise ValueError('expected the checked thin ARM64 iOS AresVK dylib')
    created = False
    try:
        with zipfile.ZipFile(source) as incoming:
            entries = incoming.infolist()
            for entry in entries:
                name = entry.filename
                if not name or name.startswith('/') or '//' in name or '\\' in name or ':' in name or any(part in ('.', '..') for part in name.split('/')):
                    raise ValueError('noncanonical archive path')
                if stat.S_ISLNK(entry.external_attr >> 16):
                    raise ValueError('symbolic archive entries are not supported')
            import plistlib
            manifest_name, = (e.filename for e in entries if re.fullmatch(r'Payload/[^/]+\.app/Info\.plist', e.filename))
            manifest = plistlib.loads(incoming.read(manifest_name))
            if tuple(manifest.get(k) for k in ('CFBundleIdentifier', 'CFBundleShortVersionString', 'CFBundleVersion')) != HOST_IDENTITY:
                raise ValueError('unexpected host identity')
            prefix = manifest_name.rsplit('/', 1)[0] + '/'
            main_name = prefix + manifest['CFBundleExecutable']
            main = incoming.read(main_name)
            if hashlib.sha256(main).hexdigest() != HOST_SHA256:
                raise ValueError('main image differs from the exact supplied build')
            patched = _embed_load_command(main)
            if shutil.disk_usage(output.parent).free < sum(e.file_size for e in entries) + len(lib) + 64 * 1024 * 1024:
                raise ValueError('insufficient assembly storage reserve')
            with output.open('xb') as destination:
                created = True
                with zipfile.ZipFile(destination, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=6) as outgoing:
                    outgoing.comment = incoming.comment
                    for entry in entries:
                        cloned = copy.copy(entry)
                        if entry.filename == main_name:
                            outgoing.writestr(cloned, patched)
                        else:
                            with incoming.open(entry) as before, outgoing.open(cloned, 'w') as after:
                                shutil.copyfileobj(before, after, 1024 * 1024)
                    embedded = zipfile.ZipInfo(prefix + ARES_DYLIB, incoming.getinfo(main_name).date_time)
                    embedded.create_system = 3
                    embedded.external_attr = (stat.S_IFREG | 0o755) << 16
                    embedded.compress_type = zipfile.ZIP_DEFLATED
                    outgoing.writestr(embedded, lib)
        checked = inspect_ipa(output, mode='device-assembled', expected_dylib_sha256=expected_library_sha256)
        if checked['platform_preflight'] != 'PASS':
            raise ValueError('assembled package failed independent preflight')
        digest = hashlib.sha256()
        with output.open('rb') as binary:
            for chunk in iter(lambda: binary.read(1024 * 1024), b''):
                digest.update(chunk)
        package_hash = digest.hexdigest()
        return {'source_revision': revision, 'source_main_sha256': HOST_SHA256,
                'assembled_main_sha256': hashlib.sha256(patched).hexdigest(),
                'library_sha256': expected_library_sha256, 'package_sha256': package_hash,
                'requires_legitimate_resigning': True, 'signature_validation': 'NOT RUN',
                'device_launch': 'NOT RUN', 'preflight': checked}
    except BaseException:
        if created:
            output.unlink()  # Only the single new file opened exclusively above.
        raise


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source_ipa')
    parser.add_argument('library')
    parser.add_argument('output_ipa')
    parser.add_argument('--expected-dylib-sha256', required=True)
    parser.add_argument('--source-revision', required=True)
    args = parser.parse_args()
    receipt = assemble(args.source_ipa, args.library, args.output_ipa, args.expected_dylib_sha256, args.source_revision)
    print(json.dumps(receipt, ensure_ascii=False, indent=2))


if __name__ == '__main__':
    main()
