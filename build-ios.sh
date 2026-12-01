#!/bin/sh
set -eu
cd "$(dirname "$0")"
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
mkdir -p build
xcrun --sdk iphoneos clang -arch arm64 -isysroot "$SDK" -miphoneos-version-min=17.6 \
  -dynamiclib -fobjc-arc -Wall -Wextra -Wno-unused-parameter \
  -framework Foundation -framework UIKit -framework CoreGraphics -framework UniformTypeIdentifiers -framework SafariServices -framework AVFoundation -framework Photos \
  -install_name @rpath/AresVK.dylib Sources/AresCore.c Sources/AresRuntime.m Sources/AresUI.m Sources/AresPreferences.m Sources/AresLinks.m Sources/AresHost.m Sources/AresCategories.m Sources/AresImageGuard.c Sources/AresHostProbe.m Sources/AresHostCalls.m Sources/AresHostVisibility.m Sources/AresPlayerGesture.m Sources/AresAudioExportFile.m Sources/AresAudioExport.m Sources/AresStoryVisibility.m Sources/AresDirectAudioPolicy.m Sources/AresDirectAudioDownload.m Sources/AresHostMusic.m Sources/AresHostLinks.m Sources/AresHostControls.m Sources/AresScreenshotPrivacy.m Sources/AresCache.m Sources/AresHostCache.m Sources/AresVisibilityPolicy.m Sources/AresHostLists.m Sources/AresFeedPolicy.c Sources/AresHostFeed.m Sources/AresProfilePolicy.m Sources/AresHostProfile.m Sources/AresMethodPolicy.m Sources/AresTextPolicy.m Sources/AresHostExtras.m Sources/AresTabPolicy.m Sources/AresHostTabs.m Sources/AresHostWidgets.m Sources/AresHostTracking.m Sources/AresHostFeedContext.m \
  -o build/AresVK.dylib
