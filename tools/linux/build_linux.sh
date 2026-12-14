#!/bin/bash
# Builds libGMRGB.so on the Ubuntu VM, then runs the native unit tests. Uses the Ubuntu 22.04 build area (jammy) when
# it exists, so the library also loads on 22.04. Run there from the repo: bash tools/linux/build_linux.sh </dev/null
set -eu
REPO=$(cd "$(dirname "$0")/../.." && pwd)
J=$(command -v jammy || true)
cd "$REPO/source/GMRGB_gml/extensions/GMRGB/source"
$J cmake --preset linux-clang-x64-release > /tmp/gmrgb_cmake.log 2>&1 || { tail -30 /tmp/gmrgb_cmake.log; exit 1; }
$J cmake --build --preset linux-clang-x64-release -j2 2>&1 | grep -iE "error|warning|FAILED|Linking" | head -60 || true
SO=../libGMRGB.so
ls -la "$SO"
objdump -p "$SO" | grep -E "NEEDED|RPATH|RUNPATH"
echo "newest glibc symbol:     $(objdump -T "$SO" | grep -o 'GLIBC_[0-9.]*' | sort -Vu | tail -1)"
echo "newest libstdc++ symbol: $(objdump -T "$SO" | grep -o 'GLIBCXX_[0-9.]*' | sort -Vu | tail -1)"
$J bash "$REPO/tests/native/run.sh"
