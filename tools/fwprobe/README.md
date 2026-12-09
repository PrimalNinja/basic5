# tools/fwprobe - a probe of the firmware's maths jumpblock

**What it is:** `probe.asm`, a short Z80 program that calls the 6128 firmware's maths entries
(&BD64 on: INTEGER TO REAL, REAL TO INTEGER, REAL FIX ...) with set values and stores the
results from &9000 on, to see what the original firmware gives.

**How to build it:** `node tools/buildall.js` (step 6), or in this folder:
`sjasmplus --nologo --raw=probe.bin --sym=probe.sym --lst=probe.lst probe.asm`. It makes
`probe.bin` (loads and runs at &8000), `probe.sym` (its labels) and `probe.lst` (its listing).

**How to run it:** load `probe.bin` at &8000 on a CPC 6128 (or in an emulator), `CALL &8000`,
and read the results from &9000.
