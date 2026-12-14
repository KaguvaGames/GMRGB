#!/bin/bash
# Copies the repo (no .git, no build trees) to the Mac mini: ~/Github/GMRGB
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
tar --exclude=.git --exclude=out --exclude=build --exclude=_work_mac -cf - . | ssh -o BatchMode=yes macmini 'mkdir -p ~/Github/GMRGB && cd ~/Github/GMRGB && tar xf -'
