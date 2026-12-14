#!/bin/bash
# Build the GMRGB demo with Igor on macOS and run it, by default its unattended autotest.
#   bash tools/mac/run_mac.sh [seconds=240] [autotest=1] [folder of GMRGB.yyp]
# Then the crash test, if tests/native/run.sh has been run: the game lights a fake OpenRGB server and is killed.
# Needs GameMaker's runtime in /Users/Shared/GameMakerStudio2/Cache/runtimes and someone logged in at the Mac (the game opens
# a window: it is started through `open`, as a GUI app started straight from SSH crashes).
# Output (Igor log, runner log, autotest log + screenshots) in /tmp/gmrgb_mac/out.
set -u
SECS="${1:-240}"; AUTOTEST="${2:-1}"
REPO="$(cd "$(dirname "$0")/../.." && pwd)"
PROJECT="${3:-$REPO/source/GMRGB_gml}"
WORK=/tmp/gmrgb_mac; COPY="$WORK/project"; OUT="$WORK/out"
rm -rf "$WORK/cache" "$WORK/temp" "$WORK/bin" "$OUT"; mkdir -p "$COPY" "$OUT" "$WORK/bin"

RT=$(ls -d /Users/Shared/GameMakerStudio2/Cache/runtimes/runtime-* | sort -V | tail -1)
IGOR="$RT/bin/igor/osx/arm64/Igor"
UF=$(dirname "$(ls -t "$HOME/Library/Application Support/GameMakerStudio2"/*/licence.plist | head -1)")
rsync -a --delete "$PROJECT/" "$COPY/"
echo "building the demo with $(basename "$RT") ..."
( cd "$WORK" && "$IGOR" -j=8 "--project=$COPY/GMRGB.yyp" --config=Default "--rp=$RT" "--uf=$UF" "--cache=$WORK/cache" \
  "--temp=$WORK/temp" "--of=$WORK/bin/game.ios" "--tf=$WORK/bin/game.zip" -r=VM -- mac PackageZip ) > "$OUT/igor.log" 2>&1
if [ ! -f "$WORK/bin/game.zip" ] && [ ! -f "$WORK/bin/assets/game.ios" ]; then echo "COMPILE FAILED"; grep -iE "error" "$OUT/igor.log" | head -30; tail -20 "$OUT/igor.log"; exit 1; fi
echo "build ok"
# Igor's .app step stops at code signing over SSH (locked keychain). Run the way the IDE does: the YoYo Runner with
# -game on the built assets (game.ios + the extension dylib side by side).
if [ -f "$WORK/bin/game.zip" ]; then ( cd "$WORK/bin" && rm -rf zipx && mkdir zipx && cd zipx && unzip -q ../game.zip ); GAME="$WORK/bin/zipx/assets"; else GAME="$WORK/bin/assets"; fi
ls "$GAME" | grep -i -E "dylib|ios" | sed 's/^/  game: /'
xattr -cr "$GAME"
RUNNER_APP="$RT/mac/YoYo Runner.app"
SAVE="$HOME/Library/Application Support/com.yoyogames.macyoyorunner"
rm -f "$SAVE"/gmrgb_autotest_* 2>/dev/null
pkill -f "game $GAME/game.ios" 2>/dev/null; sleep 1
echo "running for up to ${SECS}s (autotest=$AUTOTEST) ..."
open -n -W -a "$RUNNER_APP" --env "GMRGB_AUTOTEST=$([ "$AUTOTEST" = 1 ] && echo 1)" --stdout "$OUT/runner.log" --stderr "$OUT/runner.log" \
  --args -game "$GAME/game.ios" $([ "$AUTOTEST" = 1 ] && echo -rgb_autotest) &
OPENPID=$!
T=0
while kill -0 $OPENPID 2>/dev/null && [ $T -lt "$SECS" ]; do sleep 1; T=$((T + 1)); done
if kill -0 $OPENPID 2>/dev/null; then echo "TIMEOUT after ${SECS}s: killing"; screencapture -x "$OUT/timeout_screen.png" 2>/dev/null; pkill -f "game $GAME/game.ios"; fi
wait $OPENPID 2>/dev/null
cp "$SAVE"/gmrgb_autotest_* "$OUT/" 2>/dev/null
LATEST_CRASH=$(ls -t "$HOME/Library/Logs/DiagnosticReports/"Mac_Runner* 2>/dev/null | head -1)
if [ -n "$LATEST_CRASH" ] && [ "$(find "$LATEST_CRASH" -newer "$OUT/igor.log" 2>/dev/null)" ]; then echo "CRASH REPORT: $LATEST_CRASH"; cp "$LATEST_CRASH" "$OUT/"; fi
echo "---- runner log (filtered)"; grep -iE "GMRGB|error|fail|dylib|exception|unhandled" "$OUT/runner.log" | grep -v "autotest\] PASS" | head -60
echo "---- autotest log"; cat "$OUT/gmrgb_autotest_log.txt" 2>/dev/null || echo "(none)"
echo "---- out: $OUT"

# --- the crash test ---
FAKE="$REPO/tests/native/build/fake_openrgb"
if [ "$AUTOTEST" != 1 ] || [ ! -x "$FAKE" ]; then exit 0; fi
for HOW in killed quit; do
  "$FAKE" 16999 150 "$OUT/crash_$HOW.log" & FAKEPID=$!
  open -n -a "$RUNNER_APP" --env GMRGB_CRASH=16999 --env "GMRGB_CRASH_QUIT=$([ $HOW = quit ] && echo 1)" --stdout "$OUT/crash_runner.log" --stderr "$OUT/crash_runner.log" --args -game "$GAME/game.ios"
  # Wait until it lights something: a busy computer can take long to start the game
  for _ in $(seq 240); do [ "$(grep -c 'id=1050' "$OUT/crash_$HOW.log")" -ge 3 ] 2>/dev/null && break; sleep 0.5; done; sleep 2
  # The guard is a child with the same command line: only the oldest of the two is the game
  [ $HOW = killed ] && kill -9 "$(pgrep -o -f "game $GAME/game.ios")"
  wait $FAKEPID
  echo "---- the game was $HOW"; cut -c1-150 "$OUT/crash_$HOW.log"
done
sleep 1; echo "guards left running: $(pgrep -f "game $GAME/game.ios" | wc -l)"
