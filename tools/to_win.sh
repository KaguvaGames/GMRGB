#!/bin/bash
# Copies the repo (no .git, no build trees) to the Windows PC: C:\gmx\rgb\repo
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
ssh -o BatchMode=yes windowspc "powershell -NoProfile -Command \"New-Item -ItemType Directory -Force C:\gmx\rgb\repo | Out-Null\""
tar --exclude=.git --exclude=out --exclude=build --exclude=_work_mac -cf - . | ssh -o BatchMode=yes windowspc "tar xf - -C C:/gmx/rgb/repo"
