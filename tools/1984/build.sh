#!/bin/sh
# tools/1984/build.sh - builds the 1984 emulator with the trace patch, for tools/1984/run1984.js.
# © 2026 Cyborg Unicorn Pty Ltd
#
#   sh tools/1984/build.sh SRCDIR
#
# SRCDIR: 1984's source, version 0.4.20 (configure.ac: AC_INIT([1984], [0.4.20])) - the src
# folder of the src.zip supplied on 8 Dec 2026 (its src/cpc.c is dated 29 Oct 2026). The patch
# (1984_trace.patch) is applied to a copy of it in /tmp/1984-build; SRCDIR is not changed.
# Needs gcc, make, autoconf, automake, pkg-config, cairo's headers and SDL3 (README.md says how
# SDL3 was built). Writes tools/1984/1984.
set -e
[ -f "$1/configure.ac" ] || { echo "sh tools/1984/build.sh SRCDIR   (1984 0.4.20's source)"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=/tmp/1984-build
rm -rf "$WORK"
cp -r "$1" "$WORK"
cd "$WORK"
patch -p1 < "$HERE/1984_trace.patch"
autoreconf -i >/dev/null 2>&1
./configure >/dev/null
make -j4 >/dev/null 2>&1
cp 1984 "$HERE/1984"
echo "built: $HERE/1984"
