#!/usr/bin/env python3
"""Generate a small, deterministic Xcode project for the synthetic UIKit host.
The separately built simulator dylib is linked/embedded without source changes.
No package dependencies or network fetches. The project is disposable.
"""
import json
import pathlib
import sys
import xml.etree.ElementTree as ET

def main():
    if len(sys.argv) != 4:
        raise SystemExit("usage: generate_ui_project.py repo-root project-directory simulator-dylib")
    root, project, dylib = [pathlib.Path(p).resolve() for p in sys.argv[1:]]
    assert dylib.is_file() and dylib.name == "AresVK.dylib"
    project.mkdir(parents=True, exist_ok=True)
    objects = {}
    def add(isa, **fields):
        key = f"{len(objects)+1:024X}"
        objects[key] = {"isa": isa, **fields}
        return key
    def file(path, typ, source="<absolute>"):
        return add("PBXFileReference", lastKnownFileType=typ, path=str(path), sourceTree=source)
    def build(ref, **kw):
        return add("PBXBuildFile", fileRef=ref, **kw)
    app_sources = [
        "Tests/test_runtime_policy.m", "Tests/test_photo_policy.m",
        "Tests/test_audio_export.m", "Tests/test_video_policy.m", "Tests/test_media_lease.m",
        "Tests/Simulator/Accountless.m", "Tests/Simulator/TestHost.m",
        "Tests/Simulator/PhotosFixture.m", "Tests/Simulator/FilesFixture.m",
        "Tests/Simulator/main.m",
    ]
    assert all((root / p).is_file() for p in app_sources)
    source_refs = [file(root / p, "sourcecode.c.objc") for p in app_sources]
    ui_ref = file(root / "Tests/UI/HostUITests.swift", "sourcecode.swift")
    lib_ref = file(dylib, "compiled.mach-o.dylib")
    app_product = add("PBXFileReference", explicitFileType="wrapper.application",
                      path="AresVKFixture.app", sourceTree="BUILT_PRODUCTS_DIR")
    test_product = add("PBXFileReference", explicitFileType="wrapper.cfbundle",
                       path="AresVKHostUITests.xctest", sourceTree="BUILT_PRODUCTS_DIR")
    products = add("PBXGroup", name="Products", children=[app_product,test_product], sourceTree="<group>")
    group = add("PBXGroup", children=source_refs+[ui_ref,lib_ref,products], sourceTree="<group>")
    app_src = add("PBXSourcesBuildPhase", buildActionMask=2147483647,
                  files=[build(r) for r in source_refs], runOnlyForDeploymentPostprocessing=0)
    app_link = add("PBXFrameworksBuildPhase", buildActionMask=2147483647,
                   files=[build(lib_ref)], runOnlyForDeploymentPostprocessing=0)
    embed = add("PBXCopyFilesBuildPhase", buildActionMask=2147483647, dstPath="",
                dstSubfolderSpec=10, files=[build(lib_ref, settings={"ATTRIBUTES":["CodeSignOnCopy"]})],
                name="Embed AresVK simulator dylib", runOnlyForDeploymentPostprocessing=0)
    ui_src = add("PBXSourcesBuildPhase", buildActionMask=2147483647, files=[build(ui_ref)],
                 runOnlyForDeploymentPostprocessing=0)
    ui_link = add("PBXFrameworksBuildPhase", buildActionMask=2147483647, files=[],
                  runOnlyForDeploymentPostprocessing=0)
    def configs(settings):
        config = add("XCBuildConfiguration", buildSettings=settings, name="Debug")
        return add("XCConfigurationList", buildConfigurations=[config], defaultConfigurationIsVisible=0,
                   defaultConfigurationName="Debug")
    project_config = configs({
        "SDKROOT":"iphonesimulator", "SUPPORTED_PLATFORMS":"iphonesimulator",
        "IPHONEOS_DEPLOYMENT_TARGET":"17.6", "TARGETED_DEVICE_FAMILY":"1",
        "CLANG_ENABLE_MODULES":"YES", "CLANG_ENABLE_OBJC_ARC":"YES",
        "SWIFT_VERSION":"5.0", "CODE_SIGN_IDENTITY":"-", "CODE_SIGN_STYLE":"Automatic",
        "DEBUG_INFORMATION_FORMAT":"dwarf", "ENABLE_TESTABILITY":"YES",
    })
    app_config = configs({
        "PRODUCT_NAME":"AresVKFixture", "PRODUCT_BUNDLE_IDENTIFIER":"org.aresvk.fixture",
        "INFOPLIST_FILE":str(root/"Tests/Simulator/Info.plist"),
        "GENERATE_INFOPLIST_FILE":"NO", "HEADER_SEARCH_PATHS":[str(root/"Sources")],
        "LD_RUNPATH_SEARCH_PATHS":["$(inherited)","@executable_path/Frameworks"],
        "OTHER_LDFLAGS":["$(inherited)","-framework","Foundation","-framework","UIKit",
                         "-framework","CoreGraphics","-framework","ImageIO","-framework","Photos","-framework","QuartzCore"],
        "ALWAYS_EMBED_SWIFT_STANDARD_LIBRARIES":"YES",
    })
    ui_config = configs({
        "PRODUCT_NAME":"AresVKHostUITests", "PRODUCT_BUNDLE_IDENTIFIER":"org.aresvk.fixture.uitests",
        "GENERATE_INFOPLIST_FILE":"YES", "TEST_TARGET_NAME":"AresVKFixture",
        "LD_RUNPATH_SEARCH_PATHS":["$(inherited)","@executable_path/Frameworks","@loader_path/Frameworks"],
    })
    app = add("PBXNativeTarget", buildConfigurationList=app_config,
              buildPhases=[app_src,app_link,embed], buildRules=[], dependencies=[],
              name="AresVKFixture", productName="AresVKFixture", productReference=app_product,
              productType="com.apple.product-type.application")
    ui = add("PBXNativeTarget", buildConfigurationList=ui_config, buildPhases=[ui_src,ui_link],
             buildRules=[], dependencies=[], name="AresVKHostUITests", productName="AresVKHostUITests",
             productReference=test_product, productType="com.apple.product-type.bundle.ui-testing")
    proj = add("PBXProject", attributes={"LastUpgradeCheck":"2700","TargetAttributes":{
        app:{"CreatedOnToolsVersion":"27.0"},ui:{"CreatedOnToolsVersion":"27.0","TestTargetID":app}}},
        buildConfigurationList=project_config, compatibilityVersion="Xcode 14.0",
        developmentRegion="en", hasScannedForEncodings=0, knownRegions=["en","Base"],
        mainGroup=group, productRefGroup=products, projectDirPath="", projectRoot="", targets=[app,ui])
    proxy = add("PBXContainerItemProxy", containerPortal=proj, proxyType=1,
                remoteGlobalIDString=app, remoteInfo="AresVKFixture")
    objects[ui]["dependencies"]=[add("PBXTargetDependency", target=app, targetProxy=proxy)]
    def val(v):
        if isinstance(v, dict):
            return "{ " + " ".join(f"{json.dumps(k)} = {val(x)};" for k,x in v.items()) + " }"
        if isinstance(v, list):
            return "(" + ", ".join(val(x) for x in v) + ")"
        return str(v) if isinstance(v,int) else json.dumps(str(v),ensure_ascii=False)
    pbx = {"archiveVersion":1,"classes":{},"objectVersion":56,"objects":objects,"rootObject":proj}
    (project/"project.pbxproj").write_text("// !$*UTF8*$!\n"+val(pbx)+"\n",encoding="utf-8")
    scheme=ET.Element("Scheme",LastUpgradeVersion="2700",version="1.7")
    def ref(parent, target, name, product):
        ET.SubElement(parent,"BuildableReference",BuildableIdentifier="primary",
                      BlueprintIdentifier=target,BuildableName=product,BlueprintName=name,
                      ReferencedContainer="container:"+project.name)
    build_action=ET.SubElement(scheme,"BuildAction",parallelizeBuildables="NO",buildImplicitDependencies="YES")
    entries=ET.SubElement(build_action,"BuildActionEntries")
    for target,name,product in [(app,"AresVKFixture","AresVKFixture.app"),(ui,"AresVKHostUITests","AresVKHostUITests.xctest")]:
        entry=ET.SubElement(entries,"BuildActionEntry",buildForTesting="YES",buildForRunning="YES",
                            buildForProfiling="NO",buildForArchiving="NO",buildForAnalyzing="YES")
        ref(entry,target,name,product)
    test_action=ET.SubElement(scheme,"TestAction",buildConfiguration="Debug",
                              selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB",
                              selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB",
                              shouldUseLaunchSchemeArgsEnv="YES")
    testable=ET.SubElement(ET.SubElement(test_action,"Testables"),"TestableReference",skipped="NO",parallelizable="NO")
    ref(testable,ui,"AresVKHostUITests","AresVKHostUITests.xctest")
    macro=ET.SubElement(test_action,"MacroExpansion");ref(macro,app,"AresVKFixture","AresVKFixture.app")
    launch=ET.SubElement(scheme,"LaunchAction",buildConfiguration="Debug",
                         selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB",
                         selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB",
                         launchStyle="0",useCustomWorkingDirectory="NO",ignoresPersistentStateOnLaunch="NO",
                         debugDocumentVersioning="YES",allowLocationSimulation="YES")
    run=ET.SubElement(launch,"BuildableProductRunnable",runnableDebuggingMode="0")
    ref(run,app,"AresVKFixture","AresVKFixture.app")
    dest=project/"xcshareddata"/"xcschemes";dest.mkdir(parents=True,exist_ok=True)
    ET.ElementTree(scheme).write(dest/"AresVKHost.xcscheme",encoding="utf-8",xml_declaration=True)
    print("Generated",project)
if __name__=="__main__":
    main()
