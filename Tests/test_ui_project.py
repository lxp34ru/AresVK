"""Portable structural preflight; does not compile or run an iOS application."""
import json
import pathlib
import platform
import re
import struct
import subprocess
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parents[1]
GEN = ROOT / 'Tools/generate_ui_project.py'
CPU = {'arm64': 0x100000c, 'aarch64': 0x100000c, 'x86_64': 0x1000007, 'amd64': 0x1000007}[platform.machine().lower()]
OTHER_CPU = 0x1000007 if CPU == 0x100000c else 0x100000c
# Independently derive the source list from the ordinary simulator build.
SOURCES = re.findall(r'Tests/[\w/]+\.m\b', (ROOT / 'build-test-host.sh').read_text())

def image(cpu=CPU, build_platform=7):
    # Header-only synthetic metadata, not a linkable library.
    cmd = b'' if build_platform is None else struct.pack('<6I', 0x32, 24, build_platform, 0x110600, 0x1b0000, 0)
    return struct.pack('<8I', 0xfeedfacf, cpu, 0, 6, int(bool(cmd)), len(cmd), 0, 0) + cmd

def fat(a, b):
    offset = 48
    return (struct.pack('>2I', 0xcafebabe, 2) + struct.pack('>5I', CPU, 0, offset, len(a), 0)
            + struct.pack('>5I', OTHER_CPU, 0, offset+len(a), len(b), 0) + a + b)

class ProjectTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix='ares project ')
        self.addCleanup(self.tmp.cleanup)
        base = pathlib.Path(self.tmp.name).resolve()
        self.root = base / 'fixture data'
        self.project = base / 'AresVKHost.xcodeproj'
        self.dylib = base / 'AresVK.dylib'
        self.dylib.write_bytes(image())
        self.assertEqual(len(SOURCES), len(set(SOURCES)))
        self.assertGreaterEqual(len(SOURCES), 10)
        for path in SOURCES + ['Tests/UI/HostUITests.swift', 'Tests/Simulator/Info.plist']:
            self.assertTrue((ROOT / path).is_file(), path)
            dst = self.root / path
            dst.parent.mkdir(parents=True, exist_ok=True)
            dst.touch()  # Only paths are exercised by the generator.
        (self.root / 'Sources').mkdir()

    def generate(self, expected=True, optimized=False, path=None):
        args = [sys.executable] + (['-O'] if optimized else [])
        result = subprocess.run(args + [str(GEN), str(self.root), str(path or self.project), str(self.dylib)],
                                capture_output=True, text=True, timeout=15)
        self.assertEqual(result.returncode == 0, expected, result.stdout + result.stderr)
        return result

    def test_graph_scheme_and_deterministic_generation(self):
        self.generate()
        pbx = self.project / 'project.pbxproj'
        scheme = self.project / 'xcshareddata/xcschemes/AresVKHost.xcscheme'
        first = (pbx.read_bytes(), scheme.read_bytes())
        self.generate(optimized=True)
        self.assertEqual(first, (pbx.read_bytes(), scheme.read_bytes()))
        # Use Apple's property-list format implementation, not a regex parser.
        graph = json.loads(subprocess.check_output(['plutil', '-convert', 'json', '-o', '-', str(pbx)], text=True, timeout=15))
        objects = graph['objects']
        project = objects[graph['rootObject']]
        self.assertEqual(project['isa'], 'PBXProject')
        self.assertEqual(len(project['targets']), 2)
        targets = {objects[k]['name']: (k, objects[k]) for k in project['targets']}
        app_id, app = targets['AresVKFixture']
        ui_id, ui = targets['AresVKHostUITests']
        def config(obj):
            conf = objects[obj['buildConfigurationList']]['buildConfigurations']
            self.assertEqual(len(conf), 1)
            return objects[conf[0]]['buildSettings']
        def phases(obj):
            return {objects[k]['isa']: objects[k] for k in obj['buildPhases']}
        def refs(phase):
            return [objects[objects[k]['fileRef']] for k in phase['files']]
        self.assertEqual(config(project)['SDKROOT'], 'iphonesimulator')
        self.assertEqual(config(project)['SUPPORTED_PLATFORMS'], 'iphonesimulator')
        expected_arch = 'arm64' if CPU == 0x100000c else 'x86_64'
        for target in (project, app, ui):
            self.assertEqual(config(target)['ARCHS'], expected_arch)
            self.assertEqual(config(target)['ONLY_ACTIVE_ARCH'], 'YES')
        self.assertEqual(config(app)['PRODUCT_BUNDLE_IDENTIFIER'], 'org.aresvk.fixture')
        self.assertEqual(config(ui)['TEST_TARGET_NAME'], 'AresVKFixture')
        self.assertEqual(config(ui)['PRODUCT_BUNDLE_IDENTIFIER'], 'org.aresvk.fixture.uitests')
        ap, up = phases(app), phases(ui)
        self.assertEqual({x['path'] for x in refs(ap['PBXSourcesBuildPhase'])}, {str(self.root/p) for p in SOURCES})
        self.assertEqual([x['path'] for x in refs(up['PBXSourcesBuildPhase'])], [str(self.root/'Tests/UI/HostUITests.swift')])
        self.assertEqual([x['path'] for x in refs(ap['PBXFrameworksBuildPhase'])], [str(self.dylib)])
        embed = ap['PBXCopyFilesBuildPhase']
        self.assertEqual(str(embed['dstSubfolderSpec']), '10')
        self.assertEqual([x['path'] for x in refs(embed)], [str(self.dylib)])
        self.assertEqual(objects[embed['files'][0]]['settings']['ATTRIBUTES'], ['CodeSignOnCopy'])
        self.assertEqual(refs(up['PBXFrameworksBuildPhase']), [])
        dep = objects[ui['dependencies'][0]]
        self.assertEqual(dep['target'], app_id)
        self.assertEqual(objects[dep['targetProxy']]['remoteGlobalIDString'], app_id)
        self.assertEqual(project['attributes']['TargetAttributes'][ui_id]['TestTargetID'], app_id)
        xml = ET.parse(scheme).getroot()
        self.assertEqual({e.attrib['BlueprintIdentifier'] for e in xml.findall('./BuildAction/BuildActionEntries/BuildActionEntry/BuildableReference')}, {app_id, ui_id})
        test = xml.find('./TestAction/Testables/TestableReference/BuildableReference')
        self.assertEqual(test.attrib['BlueprintIdentifier'], ui_id)
        self.assertEqual(xml.find('./LaunchAction/BuildableProductRunnable/BuildableReference').attrib['BlueprintIdentifier'], app_id)
        for ref in xml.iter('BuildableReference'):
            self.assertEqual(ref.attrib['ReferencedContainer'], 'container:AresVKHost.xcodeproj')

    def test_wrong_platform_cpu_and_invalid_images(self):
        invalid = [image(build_platform=2), image(build_platform=None), image(cpu=OTHER_CPU),
                   image()[:40], b'not Mach-O', fat(image(), image(cpu=OTHER_CPU, build_platform=2))]
        for data in invalid:
            with self.subTest(data=data[:16].hex()):
                self.dylib.write_bytes(data)
                self.generate(expected=False, optimized=True)
                self.assertFalse(self.project.exists())
        self.dylib.write_bytes(fat(image(), image(cpu=OTHER_CPU)))
        self.generate()

    def test_missing_inputs_and_wrong_output(self):
        for name in ['Tests/UI/HostUITests.swift', 'Tests/Simulator/Info.plist', SOURCES[0]]:
            with self.subTest(name=name):
                path = self.root / name
                path.unlink()
                self.generate(expected=False, optimized=True)
                self.assertFalse(self.project.exists())
                path.touch()
        wrong = self.project.with_suffix('.txt')
        self.generate(expected=False, path=wrong)
        self.assertFalse(wrong.exists())
        self.dylib.unlink()
        self.generate(expected=False, optimized=True)
        self.assertFalse(self.project.exists())

if __name__ == '__main__':
    unittest.main(verbosity=2)
