import io
import pathlib
import plistlib
import struct
import sys
import tempfile
import unittest
import zipfile
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]/'Tools'))
from ipa_preflight import ARM64,X86_64,inspect_ipa,slices,HOST_IDENTITY,HOST_UUID,HOST_FRAMEWORK_UUIDS

def thin(cpu=ARM64,platform=7,uuid=None,filetype=2,extra=()):
    cmds=[] if platform is None else [struct.pack('<6I',0x32,24,platform,0x110600,0x1b0000,0)]
    if uuid is not None:cmds.append(struct.pack('<2I',0x1b,24)+bytes.fromhex(uuid))
    cmds.extend(extra)
    cmd=b''.join(cmds)
    return struct.pack('<8I',0xfeedfacf,cpu,0,filetype,len(cmds),len(cmd),0,0)+cmd

class PreflightTests(unittest.TestCase):
    def package(self,images,manifest=None,mode='simulator'):
        with tempfile.TemporaryDirectory() as d:
            p=pathlib.Path(d)/'fixture.ipa'
            with zipfile.ZipFile(p,'w') as z:
                z.writestr('Payload/Fixture.app/Info.plist',plistlib.dumps(manifest if manifest is not None else {'CFBundleExecutable':'Fixture','CFBundleIdentifier':'org.ares.fixture'}))
                for n,b in images.items():z.writestr('Payload/Fixture.app/'+n,b)
                z.writestr('Payload/Fixture.app/data.txt','not a binary')
            return inspect_ipa(p,mode=mode)
    def test_device_is_not_simulator(self):
        r=self.package({'Fixture':thin(platform=2),'Frameworks/AresVK.dylib':thin()})
        self.assertEqual(r['platform_preflight'],'BLOCKED')
        self.assertEqual(r['incompatible_images'],['Fixture'])
    def test_nested_dependency_is_checked(self):
        r=self.package({'Fixture':thin(),'Frameworks/AresVK.dylib':thin(),'Frameworks/X.framework/X':thin(platform=2)})
        self.assertEqual(r['platform_preflight'],'BLOCKED')
        self.assertEqual(r['image_count'],3)
    def test_missing_platform_and_arch(self):
        for data in [thin(platform=None),thin(cpu=X86_64)]:
            self.assertEqual(self.package({'Fixture':data,'Frameworks/AresVK.dylib':thin()})['platform_preflight'],'BLOCKED')
    def test_arm64_legacy_iphoneos_is_device_only(self):
        legacy=struct.pack('<4I',0x25,16,0x090000,0x1a0000)
        manifest,images=self.device_fixture()
        images['Legacy.dylib']=thin(platform=None,filetype=6,extra=(legacy,))
        r=self.package(images,manifest,'device-input')
        self.assertEqual(r['platform_preflight'],'PASS')
        self.assertEqual(r['legacy_ios_images'],['Legacy.dylib'])
        r=self.package({'Fixture':thin(),'Frameworks/AresVK.dylib':thin(),'Legacy.dylib':images['Legacy.dylib']})
        self.assertEqual(r['incompatible_images'],['Legacy.dylib'])
        self.assertEqual(r['platform_preflight'],'BLOCKED')
        data=thin(cpu=X86_64,platform=None,extra=(legacy,))
        self.assertIsNone(slices(io.BytesIO(data),len(data))[0]['platform'])
    def test_legacy_and_build_platform_conflict_or_invalid_size(self):
        ios=struct.pack('<4I',0x25,16,0x090000,0x1a0000)
        macos=struct.pack('<4I',0x24,16,0x0b0000,0x0c0000)
        for data in (thin(extra=(ios,)), thin(platform=None,extra=(ios,ios)), thin(platform=None,extra=(ios,macos))):
            with self.assertRaisesRegex(ValueError,'ambiguous build platform'):
                slices(io.BytesIO(data),len(data))
        invalid=thin(platform=None,extra=(struct.pack('<3I',0x25,12,0x090000),))
        with self.assertRaisesRegex(ValueError,'invalid legacy version command'):
            slices(io.BytesIO(invalid),len(invalid))
    def test_invalid_build_version_tool_count(self):
        data=bytearray(thin())
        struct.pack_into('<I',data,52,1)
        with self.assertRaisesRegex(ValueError,'invalid build version tools'):
            slices(io.BytesIO(data),len(data))
    def test_missing_ares(self):
        self.assertEqual(self.package({'Fixture':thin()})['platform_preflight'],'BLOCKED')
    def test_compatible_platform_only(self):
        self.assertEqual(self.package({'Fixture':thin(),'Frameworks/AresVK.dylib':thin()})['platform_preflight'],'PASS')
    def test_fat(self):
        a,b=thin(cpu=X86_64),thin()
        offset=48
        data=struct.pack('>2I',0xcafebabe,2)+struct.pack('>5I',X86_64,0,offset,len(a),0)+struct.pack('>5I',ARM64,0,offset+len(a),len(b),0)+a+b
        self.assertEqual(len(slices(io.BytesIO(data),len(data))),2)
        self.assertEqual(self.package({'Fixture':data,'Frameworks/AresVK.dylib':thin()})['platform_preflight'],'PASS')
    def test_nested_executable_missing_or_not_macho(self):
        base={'Fixture':thin(),'Frameworks/AresVK.dylib':thin(),
              'PlugIns/Widget.appex/Info.plist':plistlib.dumps({'CFBundleExecutable':'Widget'})}
        for extra in ({},{'PlugIns/Widget.appex/Widget':b'not Mach-O'}):
            r=self.package({**base,**extra})
            self.assertEqual(r['platform_preflight'],'BLOCKED')
            self.assertEqual(r['nested_bundle_issues'],[{'bundle':'PlugIns/Widget.appex','reason':'missing executable Mach-O','executable':'PlugIns/Widget.appex/Widget'}])
    def test_nested_manifest_missing_or_invalid(self):
        base={'Fixture':thin(),'Frameworks/AresVK.dylib':thin(),'Frameworks/X.framework/X':thin()}
        for extra in ({},{'Frameworks/X.framework/Info.plist':b'invalid'},
                      {'Frameworks/X.framework/Info.plist':b'<?xml version="1.0"?><plist><dict>'},
                      {'Frameworks/X.framework/Info.plist':plistlib.dumps({'CFBundleExecutable':'../X'})}):
            r=self.package({**base,**extra})
            self.assertEqual(r['platform_preflight'],'BLOCKED')
            self.assertEqual(r['nested_bundle_issues'][0]['bundle'],'Frameworks/X.framework')
    def test_complete_nested_bundles_and_resource_bundle(self):
        r=self.package({'Fixture':thin(),'Frameworks/AresVK.dylib':thin(),
            'Frameworks/X.framework/Info.plist':plistlib.dumps({'CFBundleExecutable':'X'}),'Frameworks/X.framework/X':thin(),
            'PlugIns/Widget.appex/Info.plist':plistlib.dumps({'CFBundleExecutable':'Widget'}),'PlugIns/Widget.appex/Widget':thin(),
            'Resources/Strings.bundle/Info.plist':plistlib.dumps({'CFBundleIdentifier':'org.ares.strings'})})
        self.assertEqual(r['nested_bundle_issues'],[])
        self.assertEqual(r['platform_preflight'],'PASS')
    def test_overlapping_fat_slices(self):
        a=thin(); offset=48
        data=struct.pack('>2I',0xcafebabe,2)+struct.pack('>5I',ARM64,0,offset,len(a),0)*2+a
        with self.assertRaisesRegex(ValueError,'overlapping fat slices'):
            slices(io.BytesIO(data),len(data))
    def device_fixture(self):
        manifest=dict(zip(('CFBundleIdentifier','CFBundleShortVersionString','CFBundleVersion'),HOST_IDENTITY))
        manifest['CFBundleExecutable']='Fixture'
        images={'Fixture':thin(platform=2,uuid=HOST_UUID)}
        for path,uuid in HOST_FRAMEWORK_UUIDS.items():
            images[path]=thin(platform=2,uuid=uuid,filetype=6)
            prefix,name=path.rsplit('/',1)
            images[prefix+'/Info.plist']=plistlib.dumps({'CFBundleExecutable':name})
        return manifest,images
    def test_exact_device_identity(self):
        manifest,images=self.device_fixture()
        self.assertEqual(self.package(images,manifest,'device-input')['platform_preflight'],'PASS')
        for field in ('CFBundleIdentifier','CFBundleShortVersionString','CFBundleVersion'):
            wrong=dict(manifest);wrong[field]='wrong'
            self.assertEqual(self.package(images,wrong,'device-input')['platform_preflight'],'BLOCKED')
        for path in ['Fixture',*HOST_FRAMEWORK_UUIDS]:
            for replacement in [thin(platform=2),thin(platform=2,uuid='00'*16),thin(platform=7,uuid=HOST_UUID)]:
                bad=dict(images);bad[path]=replacement
                self.assertEqual(self.package(bad,manifest,'device-input')['platform_preflight'],'BLOCKED')
        self.assertEqual(self.package({**images,'Unknown.dylib':thin(platform=None)},manifest,'device-input')['platform_preflight'],'BLOCKED')
    def test_device_assembled_requires_exact_library(self):
        manifest,images=self.device_fixture()
        self.assertEqual(self.package(images,manifest,'device-assembled')['platform_preflight'],'BLOCKED')
        lib=thin(platform=2,filetype=6)
        assembled={**images,'Frameworks/AresVK.dylib':lib}
        self.assertEqual(self.package(assembled,manifest,'device-assembled')['platform_preflight'],'PASS')
        self.assertEqual(self.package(assembled,manifest,'device-input')['platform_preflight'],'BLOCKED')
        for extra in ({'AresVK.dylib':lib},{'Frameworks/AresVK.dylib':thin(platform=7,filetype=6)},
                      {'Frameworks/AresVK.dylib':thin(platform=2,filetype=2)}):
            self.assertEqual(self.package({**assembled,**extra},manifest,'device-assembled')['platform_preflight'],'BLOCKED')
    def test_duplicate_uuid_is_rejected(self):
        a=thin(uuid=HOST_UUID)
        duplicate=a[56:80]
        bad=bytearray(a+duplicate)
        struct.pack_into('<II',bad,16,3,72)
        with self.assertRaisesRegex(ValueError,'ambiguous build platform or UUID'):
            slices(io.BytesIO(bad),len(bad))
    def test_truncated(self):
        data=thin()[:-1]
        with self.assertRaises(ValueError):slices(io.BytesIO(data),len(data))

if __name__=='__main__':unittest.main()
