# tools/1984 - the 1984 emulator, patched, and its runner

**What it is:** 1984 version 0.4.20 (`configure.ac`: `AC_INIT([1984], [0.4.20])`), from the
`src.zip` supplied on 8 Dec 2026 (its `src/cpc.c` is dated 29 Oct 2026), with `1984_trace.patch`
applied. That source already has a trace in `src/cpc.c`; the patch makes the trace's ring also
record which upper ROM is selected (bits 10-13) and whether a ROM board's ROM answers (bit 14).
Nothing else is changed.

**How to build it:** `sh tools/1984/build.sh SRCDIR` (SRCDIR: that source's `src` folder). It
copies the source to `/tmp/1984-build`, applies the patch, runs `autoreconf -i`, `./configure`,
`make`, and writes `tools/1984/1984`. It needs gcc, make, autoconf, automake, pkg-config,
cairo's headers and SDL3. SDL3 was built from https://github.com/libsdl-org/SDL at commit
`402fc52af4e731184ad6a704068b5ccd27d8f1b8`:

    cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DSDL_UNIX_CONSOLE_BUILD=ON -DSDL_X11=OFF -DSDL_WAYLAND=OFF -DSDL_OPENGL=OFF -DSDL_ALSA=OFF -DSDL_PULSEAUDIO=OFF
    cmake --build build -j4 && cmake --install build        (into /usr/local)

**How to run it:** `run1984.js` runs it with no window, types at it and saves the screen as a
PNG:

    node tools/1984/run1984.js --roms=DIR --out=shot.png --model=6128 --ram=1024 --paste='s\ncat help\n' --frames=900
    node tools/1984/run1984.js --roms=DIR --out=shot.png --model=6128plus --ram=1024 --cart=build/basic5.cpr --slot=7:DIR/AMSDOS.ROM --key='6:memory\n'

`--roms=DIR` is 1984's own `roms` folder (OS_6128.ROM, BASIC_1.1.ROM, AMSDOS.ROM: they come with
1984, not with this project). The options are listed at the top of run1984.js. BASIC5's ROMs go
in ROM slots 0-3 with the DATA ROM in 9 (`--build=DIR`, this project's `build` if left out), or
a cartridge is given with `--cart=`.

`shots1984.js` starts the build in `build/` on a CPC 6128 with 128K, 576K and 1024K and on a
6128 Plus with the cartridge, types s + Enter, `CAT HELP MEMORY` and `MEMORY`, and saves the
screens in `build/test/1984`:

    node tools/1984/shots1984.js --roms=DIR

**The trace** (env, passed through by run1984.js): `MYHIT=addr,addr` prints when the program
counter reaches an address; `MYTRACE=frame` keeps a ring of the last instructions from that
frame; `MYPC=addr` or `MYEND=frame` stops and prints the ring; `MYFR=1` prints a line a frame.

**The binary here:** `1984`, Linux x86-64, built by build.sh; it needs the SDL3 above
(`/usr/local/lib/libSDL3.so.0`) and cairo.
