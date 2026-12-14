#!/bin/bash
# Builds and runs the native tests on macOS / Linux: bash tests/native/run.sh
set -eu
cd "$(dirname "$0")"; S=../../source/GMRGB_gml/extensions/GMRGB/source; mkdir -p build
CXX=${CXX:-$(command -v clang++ || command -v g++)}
$CXX -std=c++17 -Wall -Wextra -O1 -o build/guard_test guard_test.cpp $S/src/native/rgb_guard.cpp -lpthread
$CXX -std=c++17 -Wall -Wextra -O1 -o build/fake_openrgb fake_openrgb.cpp
./build/guard_test
