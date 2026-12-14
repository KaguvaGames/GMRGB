#!/bin/bash
# Builds libGMRGB.dylib (universal arm64 + x86_64) on the Mac mini. Run there from the repo: bash tools/mac/build_mac.sh
set -eu
export PATH="$HOME/tools/bin:$PATH"
REPO=$(cd "$(dirname "$0")/../.." && pwd)
cd "$REPO/source/GMRGB_gml/extensions/GMRGB/source"
cmake --preset macos-release > /tmp/gmrgb_cmake.log 2>&1 || { tail -30 /tmp/gmrgb_cmake.log; exit 1; }
cmake --build --preset macos-release 2>&1 | grep -E "error|warning|FAILED|Linking" | head -60
ls -la ../libGMRGB.dylib && lipo -info ../libGMRGB.dylib && otool -L ../libGMRGB.dylib | head
