import io
from pathlib import Path
import struct
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'Tools'))
from ipa_preflight import ARM64, HOST_UUID, LC_LOAD_DYLIB, LC_RPATH, slices
from package_authorized_host import LIBRARY_PATH, FRAMEWORK_PATH, _path_command, _embed_load_command, assemble


def executable(extra=(), padding=256):
    tail = b'unchanged native file data and signature blob'
    build = struct.pack('<6I', 0x32, 24, 2, 0x110600, 0x1a0500, 0)
    uuid = struct.pack('<2I', 0x1b, 24) + bytes.fromhex(HOST_UUID)
    start = 32 + 152 + len(build) + len(uuid) + 16 + sum(map(len, extra)) + padding
    signature = struct.pack('<4I', 0x1d, 16, start + len(tail) - 4, 4)
    segment = struct.pack('<2I16s4Q4I', 0x19, 152, b'__TEXT', 0x100000000, 0x4000, 0, start + len(tail), 7, 5, 1, 0)
    section = struct.pack('<16s16s2Q8I', b'__text', b'__TEXT', 0x100000000 + start, len(tail), start, 2, 0, 0, 0, 0, 0, 0)
    commands = segment + section + build + uuid + signature + b''.join(extra)
    return struct.pack('<8I', 0xfeedfacf, ARM64, 0, 2, 4 + len(extra), len(commands), 0, 0) + commands + bytes(padding) + tail


class AssemblyTests(unittest.TestCase):
    def test_exact_load_and_runpath_preserve_native_commands_data_uuid_and_signature_record(self):
        before = executable()
        after = _embed_load_command(before)
        end = 32 + struct.unpack_from('<I', before, 20)[0]
        self.assertEqual(len(before), len(after))
        self.assertEqual(before[32:end], after[32:end])
        self.assertEqual(before[-43:], after[-43:])
        self.assertEqual(struct.unpack_from('<I', after, 16)[0], 6)
        record, = slices(io.BytesIO(after), len(after))
        self.assertEqual(record['ares_loads'], [True])
        self.assertTrue(record['framework_rpath'])
        self.assertEqual(record['uuid'], HOST_UUID)
        self.assertEqual(record['platform'], 2)

    def test_existing_framework_runpath_is_retained_once(self):
        before = executable((_path_command(LC_RPATH, FRAMEWORK_PATH),))
        after = _embed_load_command(before)
        self.assertEqual(struct.unpack_from('<I', after, 16)[0], 6)
        self.assertEqual(after.count(FRAMEWORK_PATH.encode()), 1)

    def test_loader_relative_runpath_is_also_supported(self):
        before = executable((_path_command(LC_RPATH, '@loader_path/Frameworks'),))
        after = _embed_load_command(before)
        self.assertEqual(struct.unpack_from('<I', after, 16)[0], 6)

    def test_preexisting_library_reference_is_rejected(self):
        for kind in (LC_LOAD_DYLIB, 0x80000018):
            with self.assertRaises(ValueError):
                _embed_load_command(executable((_path_command(kind, LIBRARY_PATH),)))

    def test_insufficient_padding_never_relocates_native_data(self):
        before = executable(padding=0)
        with self.assertRaises(ValueError):
            _embed_load_command(before)
        self.assertEqual(before, executable(padding=0))

    def test_nonzero_padding_is_not_overwritten(self):
        before = bytearray(executable())
        end = 32 + struct.unpack_from('<I', before, 20)[0]
        before[end] = 1
        snapshot = bytes(before)
        with self.assertRaises(ValueError):
            _embed_load_command(before)
        self.assertEqual(bytes(before), snapshot)

    def test_malformed_commands_and_section_bounds_are_rejected(self):
        for offset, value in ((16, 5000), (20, 1), (36, 7), (96, 2), (152, 0xffffffff)):
            before = bytearray(executable())
            struct.pack_into('<I', before, offset, value)
            with self.assertRaises(ValueError):
                _embed_load_command(before)

    def test_encrypted_input_is_rejected_without_changing_cryptid(self):
        command = struct.pack('<6I', 0x2c, 24, 0, 0, 1, 0)
        before = executable((command,))
        with self.assertRaises(ValueError):
            _embed_load_command(before)
        self.assertIn(command, before)

    def test_non_arm64_and_non_executable_are_rejected(self):
        for offset, value in ((0, 0xcafebabe), (4, 0x1000007), (12, 6)):
            before = bytearray(executable())
            struct.pack_into('<I', before, offset, value)
            with self.assertRaises(ValueError):
                _embed_load_command(before)

    def test_existing_output_and_inplace_inputs_are_preserved(self):
        with tempfile.TemporaryDirectory() as directory:
            source, library, output = (Path(directory) / n for n in ('source.ipa', 'AresVK.dylib', 'output.ipa'))
            for path, data in ((source, b'original'), (library, b'library'), (output, b'previous output')):
                path.write_bytes(data)
            for target in (output, source, library):
                with self.assertRaises(ValueError):
                    assemble(source, library, target, '0' * 64, '0' * 40)
            self.assertEqual(source.read_bytes(), b'original')
            self.assertEqual(library.read_bytes(), b'library')
            self.assertEqual(output.read_bytes(), b'previous output')


if __name__ == '__main__':
    unittest.main()
