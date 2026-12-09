#!/bin/sh
# tools/cap32/build.sh - builds the patched Caprice32 libretro core the tests run in.
# © 2026 Cyborg Unicorn Pty Ltd
#
#   sh tools/cap32/build.sh [WORKDIR]
#
# Upstream: https://github.com/libretro/libretro-cap32 at commit
# 06ad0da5d003ab8f2359300ebce4cf31d4c55b6e (30 Oct 2026). The patch is tools/cap32_test_hooks.patch.
# Needs git, make and gcc. Writes tools/cap32/cap32_libretro.so.
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${1:-/tmp/cap32-build}
rm -rf "$WORK"
git clone -q https://github.com/libretro/libretro-cap32.git "$WORK"
cd "$WORK"
git checkout -q 06ad0da5d003ab8f2359300ebce4cf31d4c55b6e
git apply "$HERE/../cap32_test_hooks.patch"
make -j4 >/dev/null
cp cap32_libretro.so "$HERE/cap32_libretro.so"
echo "built: $HERE/cap32_libretro.so"
