#!/bin/bash
# On the Linux machine, after the demo was copied to ~/run/gmrgb and tests/native/run.sh was run:
# the game lights a fake OpenRGB server and is killed, then ends in the usual way.
D=~/run/gmrgb; FAKE=~/Github/GMRGB/tests/native/build/fake_openrgb; OUT=~/run/gmrgb_crash; mkdir -p $OUT
for HOW in killed quit; do
  $FAKE 16999 150 $OUT/crash_$HOW.log & FAKEPID=$!
  lxrun gmrgb GMRGB_CRASH=16999 "GMRGB_CRASH_QUIT=$([ $HOW = quit ] && echo 1)" > /dev/null 2>&1 &
  # Wait until it lights something: a busy computer can take long to start the game
  for _ in $(seq 240); do [ "$(grep -c 'id=1050' "$OUT/crash_$HOW.log")" -ge 3 ] 2>/dev/null && break; sleep 0.5; done; sleep 2
  [ $HOW = killed ] && kill -9 "$(pgrep -o -x GMRGB)"
  wait $FAKEPID; cp ~/run/gmrgb.runner.log $OUT/runner_$HOW.log
  echo "---- the game was $HOW"; cut -c1-150 $OUT/crash_$HOW.log
done
sleep 1; echo "guards left running: $(pgrep -x GMRGB | wc -l)"
