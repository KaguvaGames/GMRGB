#!/bin/bash
# Regenerates the extgen glue on the Mac mini (extgen runs there: ~/tools/extgen/extgen) and copies the generated
# files back. Run from Git Bash on the laptop:   bash tools/extgen.sh
# Sends spec.gmidl, config.json and the extension .yy; brings back only generated files (never src/), then
# tools/sync_yy.py fixes up the .yy (desktop targets only).
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REMOTE='~/Github/GMRGB'
EXTREL=source/GMRGB_gml/extensions/GMRGB
cd "$ROOT"
tar cf - "$EXTREL/source/spec.gmidl" "$EXTREL/source/config.json" "$EXTREL/GMRGB.yy" "$EXTREL/GMRGB.ext" |
    ssh -o BatchMode=yes macmini "mkdir -p $REMOTE && cd $REMOTE && tar xf - && cd $EXTREL/source && ~/tools/extgen/extgen --config config.json | tail -5"
ssh -o BatchMode=yes macmini "cd $REMOTE && tar cf - $EXTREL/source/code_gen $EXTREL/source/CMakeLists.txt $EXTREL/source/CMakePresets.json \
    $EXTREL/source/cmake $EXTREL/source/config.json $EXTREL/injections $EXTREL/GMRGB.yy \
    source/GMRGB_gml/scripts/GMRGB_API/GMRGB_API.gml source/GMRGB_gml/scripts/ExtensionCore_api/ExtensionCore_api.gml \
    docs/extgen_docs.js" | tar xf -
python "$ROOT/tools/sync_yy.py"
