# tools/cap32 - the Caprice32 core the tests run in

**What it is:** the Caprice32 libretro core (https://github.com/libretro/libretro-cap32) at
commit `06ad0da5d003ab8f2359300ebce4cf31d4c55b6e` (30 Oct 2026), with
`tools/cap32_test_hooks.patch` applied. The patch adds what `tools/b5run.py` and
`tools/cpcrun.py` drive: ROMs in any slot, RAM up to 4MB with banks left out, a Plus ROM board,
the CPC-CPLink and M4 hooks, the sound boards' and clocks' logs, an SSA-1 speech synthesizer that counts what it is sent,
a Multiface II, the disc controller at a Vortex board's ports.

**How to build it:** `sh tools/cap32/build.sh [WORKDIR]` (needs git, make, gcc). It clones
upstream at that commit, applies the patch, builds, and writes `tools/cap32/cap32_libretro.so`.

**How to run it:** it isn't run by itself. `tools/b5run.py` and `tools/cpcrun.py` load
`tools/cap32/cap32_libretro.so` (or the core named by `CAP32CORE=` or `--core=`).

**The binary here:** `cap32_libretro.so`, Linux x86-64, built by build.sh from the commit and
patch above.

The screen's text is read with the Amstrad font. With the core's source beside it the runners
take it from `cap32/rom/6128.h`; here they take it from `lowrom/build/lowrom.rom` (&3800), which
has the same font.
