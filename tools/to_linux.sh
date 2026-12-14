#!/bin/bash
# Copies the repo (no .git, no build trees) to the Ubuntu VM: ~/Github/GMRGB
set -eu
cd "$(dirname "$0")/.."
tar --exclude=.git --exclude=out --exclude=build --exclude=_work_mac -cf - . | ssh -o BatchMode=yes ubuntuvm 'mkdir -p ~/Github/GMRGB && cd ~/Github/GMRGB && tar xf -'
