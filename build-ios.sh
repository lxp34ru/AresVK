#!/bin/sh
set -eu
cd "$(dirname "$0")"
sh build-library.sh iphoneos arm64-apple-ios17.6 build/AresVK.dylib
