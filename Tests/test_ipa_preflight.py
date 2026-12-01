import io
import pathlib
import plistlib
import struct
import sys
import tempfile
import unittest
import zipfile
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]/'Tools'))
from ipa_preflight import ARM64,X86_64,inspect_ipa,slices

def thin(cpu=ARM64,platform=7):
    cmd=b'' if platform is None else struct.pack('<6I',0x32,24,platform,0x110600,0x1b0000,0)
    return struct.pack('<8I',0xfeedfacf,cpu,0,2,int(bool(cmd)),len(cmd),0,0)+cmd

class PreflightTests(unittest.TestCase):
    def package(self,images):
        with tempfile.TemporaryDirectory() as d:
            p=pathlib.Path(d)/'fixture.ipa'
            with zipfile.ZipFile(p,'w') as z:
                z.writestr('Payload/Fixture.app/Info.plist',plistlib.dumps({'CFBundleExecutable':'Fixture','CFBundleIdentifier':'org.ares.fixture'}))
                for n,b in images.items():z.writestr('Payload/Fixture.app/'+n,b)
                z.writestr('Payload/Fixture.app/data.txt','not a binary')
            return inspect_ipa(p)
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
    def test_truncated(self):
        data=thin()[:-1]
        with self.assertRaises(ValueError):slices(io.BytesIO(data),len(data))

if __name__=='__main__':unittest.main()
