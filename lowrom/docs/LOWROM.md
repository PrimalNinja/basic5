# The lower ROM: a firmware for the CPC 6128 (and the 6128 Plus's cartridge page 0)

`lowrom/build/lowrom.rom` (16K) is a lower ROM written from the published firmware specification: the
same jumpblocks, entry and exit conditions and documented behaviour as the 6128's firmware, with
its own code (and the Amstrad character set, or its own font: see "The font"). It isn't "clean room": the original's code was read to see how AMSDOS
and BASIC 1.1 call the firmware and what they rely on, and where a result has to be the
original's to the bit the original's method is the one used: the maths functions do the 6128's
sums in the 6128's order with its constants, and the default inks and keys are its tables.

It runs BASIC 1.1 (the 6128's), the 6128 Plus's BASIC (1.1, ROM version 1.20), BASIC5 and
AMSDOS, on a 6128 and as page 0 of a 6128 Plus cartridge. Built with `node tools/lrbuild.js` in
`lowrom/`; the source is `lowrom/src/`.

`lowrom/` is its own project (`src`, `tools`, `build`, `docs`) inside BASIC5's folder: its tools
run from `lowrom/` (`node tools/lrbuild.js`, `python3 tools/lrmtest.py ...`), and use BASIC5's
runner (`../tools/b5run.py`), jumpblock list and ROMs. BASIC5's own commands below
(`tools/regress.js`, `tools/mkcpr.js`) run from BASIC5's folder.

## What's where

- **ROM:** the restarts at &0000-&003F, the code up to &37FF, the font at &3800-&3FFF.
- **RAM:** the variables from &B100 to &B8FF, the high kernel at &B900-&BAFF (its code ends
  at &BAE5: &BAF7 up is left clear, UniDOS keeps a tag there), the jumpblock at &BB00-&BDF7 (as
  the 6128's, with the indirections at &BDCD), the stack below &C000. A foreground program
  gets DE = &0040, HL = &ABFF.
- **RAM that other ROMs use** is where the 6128's firmware has it (`src/vars.asm`), because
  ROMs such as UniDOS and its DOS nodes read and write it directly:
  - &B118-&B1EC, the 6128's cassette area, holds nothing of this ROM's: UniDOS uses &B13B and
    &B180 in it as work space and reads the file headers at &B11A up. It's the tape's when the
    tape is written.
  - &B8B4 the time; &B8C3 16 bytes (the 6128's command name buffer, left for ROMs' use);
    &B8D3 the head of the commands' chain; &B8D6 the upper ROM selected; &B8D9 the foreground
    ROM; &B8DA each background ROM's area (16 addresses); &B8FA 6 bytes UniDOS uses.
- **The commands' chain** is the 6128's: KL LOG EXT's tables and the background ROMs are links
  in one chain (4 bytes each: the next link, then a table's address, or a ROM's number and 0).
  KL INIT BACK puts a ROM's link in the 4 bytes under the ROM's area, and only when the ROM's
  start returns carry. KL FIND COMMAND searches the chain, then the foreground ROMs. UniDOS
  finds AMSDOS through this chain, links itself into it, and swaps its head to search one ROM.
- **The font:** two font files in `fonts/`, each all 256 characters as text (a line `:` and
  the character's number, then 8 lines of 8, X = set):
  - `fonts/amstrad.txt`: the Amstrad CPC character set, as printed in the manuals. The
    default: `node tools/lrbuild.js` builds `build/lowrom.rom` with it.
  - `fonts/cyborg.txt`: this ROM's own font. `tools/lrfont.js` makes it from `src/font.txt`
    (characters 32-126, drawn here) and its own shapes for the rest: boxed control codes
    (0-31), block graphics, lines, £ (&A3), © (&A4), arrows (&F0-&F3).
  `node tools/lrbuild.js --font=fonts/cyborg.txt` (or env LRFONT) builds with that file, or
  any other in the same form. `build/lowrom_cyborg.rom` is that build kept beside
  `build/lowrom.rom`: the code is the same, only &3800-&3FFF differs.
- **The maths constants** (`mconst.asm`) are made by `tools/lrconst.js`.
- **The jumpblock** is packed in the ROM (each address as its difference from the one before)
  and made at &BB00 by JUMP RESTORE: RST 1 (LOW JUMP) entries, but the maths entries
  (&BD61-&BDCC), which are RST 5 (FIRM JUMP) entries as on the 6128.

## How it's built

- **The ROM state** (which ROMs are on, the screen mode) is kept in BC' (B' = &7F, the gate
  array's port; C' = its mode/ROM byte), as the firmware specification says: programs must
  leave BC' and AF' alone, as with the original. A change is made with interrupts off (DI,
  EXX, the change, OUT (C),C, EXX, EI). The upper ROM selected is in a variable.
- **LOW JUMP, FIRM JUMP, FAR CALL, SIDE CALL** and the rest are in the high kernel. A firmware
  call through the jumpblock costs about 76 microseconds on top of the routine (the original:
  about 80), a maths call about 47 (the same), a far call into a ROM 148 (161).
  FAR CALL's routine sees three words above its return (its way back, the ROM and state, IY):
  AMSDOS counts on that. A far call sets IY to a background ROM's area.
- **The maths entries are FIRM JUMPs**, so they run with the upper ROM as the caller has it:
  BASIC 1.1 hands them reals that are in its own ROM.
- **The maths basics** (`mbase.asm`: copy, compare, sign, negate, add, subtract, multiply,
  divide, the whole-number conversions) work in the registers on the 5-byte reals themselves.
  Their results are the original's bit for bit, and so are the registers and flags a caller
  uses (HL kept, carry for "it went well", Z for a division by zero and S for an overflow when
  it didn't, the sign from REAL TO INTEGER, B and C from REAL TO BINARY / FIX / INT).
- **The maths functions** (`maths.asm`) give the 6128's results bit for bit: each does the
  same steps as the 6128's, on the real itself, with the 6128's constants (`tools/lrconst.js`
  holds them as their bytes: a series' coefficients are its fitted ones):
  - LOG and LOG10: the number as f * 2^n with f from sqrt(1/2) to sqrt 2, t = (f - 1) / (f + 1),
    log2 f = t P(t^2); then (that + n) times ln 2 or log10 2.
  - EXP: x / ln 2 = n + f; 2^f from two short series in f^2 (one over the other); the exponent
    has n added.
  - SIN and COS: the angle in half turns (x / pi, or / 180 in degrees), the nearest whole
    number taken off, a series in the rest; COS is SIN a quarter turn on. TAN is SIN / COS.
  - ATN: a series for 0 to 1; above 1, pi/2 less that of 1 / x.
  - A power: a whole one below 39 by multiplying up (squares from its top bit down); else
    e^(y ln x). SQR is the power 1/2 (so it's as the 6128's: not always the nearest).
  - Times a power of ten: by 10^13 for each 13 in it, then once by the rest's, from a table of
    10^1 to 10^13. Number-to-text's first step uses that, as the 6128's does.
- **Multiply** adds the one number's mantissa in for each 1 bit of the other's, a byte at a
  time (a zero byte is just a move); **divide** makes a bit at a time, looking at the
  remainder's top byte first (below the divisor's: a 0 without more ado). Both keep a number's
  bytes in IXL, IXH and IYL (the undocumented half registers).
- **Text** is drawn a mode at a time (mode 2: the matrix row is the byte; mode 1: each half of
  it a byte; mode 0: a pair of bits a byte), the cursor and box fills a line of bytes at a time.
- **Lines:** one whose two ends are beyond the same side of the window isn't drawn at all; one
  straight across or straight up (the mask whole) is drawn a byte or a line at a time; one with
  both ends in the window isn't tested point by point.
- **The interrupt** runs 300 times a second: the time, the fast tickers, the keyboard and the
  tickers (50 a second), the sound (100 a second), the frame flyback events. It works in the
  other register set (as the 6128's does: HL' and DE' are the interrupt's, BC' the ROM state),
  so a tick with nothing to do saves nothing: the program's registers are brought back and
  kept only round a piece of real work (a ticker's list, the key scan, a sound that's playing,
  an event). It costs a program less than the 6128's does (249 microseconds a tick on average
  for 264): before this it was 369, which made everything 3% slower.
- **The inks** are kept as the hardware's numbers, the first colours and the second (as the
  6128 keeps them), so the flyback only sends the set that's due; SCR GET INK looks the
  firmware's numbers up again. A mode change shows every ink as the first's colour while
  it's done, as on the 6128.
- **Text:** TXT WR CHAR writes nothing when the VDU is disabled, and TAG is TXT OUTPUT's
  business alone (in TAG it draws everything, control codes too, at the graphics cursor), as
  on the 6128. With the cursor off, a line feed below the bottom line doesn't roll the screen:
  the next character does.
- **Sound:** the next sound in a channel's queue starts in the tick the one before ends (no
  gap between notes), and a sound lasts its whole time.
- **The break** is a synchronous express event (the program takes it when it polls), kicked
  once and disarmed, with &EF put in the key buffer after Escape itself; KM DISARM BREAK drops
  one that's waiting. An event routine is entered as the original enters it (a far one with
  HL = its block + 4, a near one with DE = its block + 5).
- **The default keys** (the three translation tables, the repeats, the expansion strings) are
  the original's, the joystick's included.

## How it's tested

- **BASIC 1.1 on it** (a 6128): `B5LOWER=lowrom/build/lowrom.rom node tools/regress.js lr11
  "0:src/orig/Amstrad CPC 6128 BASIC (1986).rom" --noram -- ARRAYS EDITOR ESCAPE EVENTS FILES
  FLOW FORSKIP GFX MATHS MEMORY ONERROR REMBAR STRINGS TEXT TOKENS TYPED` against the results
  from the original firmware (`test/expected`). 15 of the 16 are the same to the letter, screens
  included. The other is ESCAPE: LIST gets a line further before the Escape, because text is
  faster. (Built with the own font, GFX and TEXT differ too: the screen's digest and a row of
  TAG text.)
- **The 6128 Plus's BASIC on it** (a cartridge: this ROM as page 0, the system cartridge's
  other pages): `node tools/regress.js lrp11 --cart=FILE.cpr --noram -- (the same tests)`: the
  same but for the same tests (run with the own font: 13, with GFX, TEXT and ESCAPE differing).
- **UniDOS on it:** BASIC 1.1 and BASIC5 with UniDOS, the cyborgpi DOS node and a Pi: CAT,
  LOAD, SAVE, `PI:` files, memory slot swaps with the discs used in each slot, and BASIC5's
  ZOSCII tests (`B5LOWER=lowrom/build/lowrom.rom node tools/ztest.js`, 25 checks) all pass.
- **BASIC5 on it:** `B5LOWER=lowrom/build/lowrom.rom node tools/regress.js lr
  0:build/basic5a.rom 1:build/basic5b.rom 2:build/basic5c.rom 3:build/basic5d.rom --noram
  --alt=test/expected-v5`: 32 of the 34 are the same: ESCAPE as above, and SLOTKEY5 (its
  program prints faster here, so its screen has scrolled further when the hot key swaps). On
  a Plus cartridge, run with the own font
  (`tools/mkcpr.js --sys=SYSTEM.cpr --os=lowrom/build/lowrom.rom`, `regress.js --cart=...`): 28
  of 32, the fourth being TOOLS5, which fails with the Amstrad firmware on a cartridge too (see
  docs/BASIC5.md).
- **The maths, bit for bit against the original:** `python3 tools/lrmexact.py` puts random
  values through every function (SQR, LOG, LOG10, EXP, SIN, COS, TAN and ATN in radians and in
  degrees, powers, times a power of ten, number-to-text's first step, FIX, INT, to a 4-byte
  whole number) and writes the result's 5 bytes, the flags (carry, zero, sign), HL and what
  else the entry gives back (one firmware a run: `lrmexact.py --n 3000 > a.txt`, `lrmexact.py
  build/lowrom.rom --n 3000 > b.txt`, `lrmexact.py --compare a.txt b.txt`). 186348 results
  (3000 rounds): none differs. (A zero is compared as a zero: the original leaves what was
  there in its mantissa.)
- **`tools/lrmtest.py`** runs every maths entry with a spread of fixed values, and `--random N`
  adds N random pairs to + - * / and compare: 27397 results (1500 pairs), none differs; RND
  and RANDOMIZE give the original's numbers.
- **`tools/lracc.py`** measures the functions against the true values (in units of the last
  place): now that they're the 6128's own, it gives the 6128's figures for both.
- **The hardware, against the original:** `python3 tools/lrhw.py` runs BASIC 1.1 programs that
  make sounds and change inks, and writes every change of the sound chip's registers and of
  the gate array's inks with the time since the one before (`lrhw.py > a.txt`, `lrhw.py
  build/lowrom.rom > b.txt`, `lrhw.py --compare a.txt b.txt`). The same, to the register and
  the order they're written in: three channels' tones, a queue of six notes, a held sound and
  its release, a rendezvous. Different: sounds with envelopes and the "no envelope, no
  duration" sound (see below); the inks' colours and flash times are the same, the instant a
  SPEED INK or MODE takes hold is a few ticks apart.
- **`tools/lrmregs.py`**: the maths entries' registers and flags on exit, both firmwares.
- **`tools/lrkeep.py`**: every other entry called with real arguments (event blocks, tickers,
  buffers, windows ...): the registers the original keeps and this one doesn't, and where a
  value or flag given back differs. What's left on its first list: A kept by the original and
  not here in KL SYNC RESET, KL DONE SYNC, KL EVENT DISABLE / ENABLE, KL ROM DESELECT, SOUND
  CONTINUE, SCR SET / GET FLASHING, SCR FLOOD BOX, SCR CHAR INVERT, SCR REPACK, KM SET LOCKS,
  KM GET STATE, KM SET / GET DELAY, SCR CHAR LIMITS; HL in GRA WIN HEIGHT.
- **`tools/lrtrace.py`**: types a line at BASIC and writes every firmware call BASIC makes
  (registers in and out), for the two firmwares to be compared call by call: how the BASIC 1.1
  faults were found (`--esc=N` presses Escape twice, `--stamp` numbers the steps).
- **Lines and fills, against the original:** the same pixels (lines along the longer side the
  way it goes up, a half rounded on, the mask from that end; clipped lines; FILL).
- **The time, against the original:** `python3 tools/lrtime.py` times every jumpblock entry
  with the same registers on each, and the busy ones with real work, in microseconds:
  `lrtime.py > a.txt`, `lrtime.py build/lowrom.rom > b.txt`, `lrtime.py --compare a.txt b.txt`.
  Each time is the quickest of three calls. The latest table is in `docs/timings/`, with a
  BASIC 1.1 program's times (`tools/lrbench.bas`) under it.
- **`tools/lrcall.py`** calls firmware entries directly (registers in, registers and RAM out),
  for the tools above (env `LRDISC`: another disc in the drive).

## The speed now

Of the 235 entries timed, 189 are as fast as the original's or faster, 31 are slower by a tenth
or more, 15 by less than a tenth. The interrupt costs a running program less than the
original's (see above), so everything that isn't a firmware call is a little faster too.

- **Faster:** every plain call (the jumpblock's own cost), far calls, text (a character 860
  microseconds for 2959, a line feed on the bottom line and the next character 6080 for 14762,
  the cursor 608 for 863), the maths: every function (SQR, LOG, EXP,
  SIN, COS, TAN, ATN and powers: 4 to 16% quicker), multiply and divide (2 to 11%, a division
  by a whole number below 65536 a quarter quicker), add, subtract, RND, REAL TO INTEGER,
  number-to-text; MC SET INKS; CLS.
- **The same, within a few per cent:** compare, FIX, INT, a slanting line from corner to
  corner, a line straight across.
- **Slower:** FILL (2.75 times), GRA WR CHAR (text at the graphics cursor: 3.4 to 7.75 times),
  lines that aren't straight across, straight up or steep (a shallow slanting line about
  1.7), short lines and lines straight up (1.2), GRA PLOT / TEST called directly (1.1 to 1.7),
  TXT RD CHAR (1.2), KM INITIALISE, JUMP RESTORE, SCR REPACK, and a few short entries by 10 to
  45 microseconds (TXT INVERSE, TXT GET WINDOW, GRA FROM USER, SOUND CHECK / HOLD / RELEASE,
  the envelopes, KL EVENT DISABLE / ENABLE).
- **In the tables** "Amstrad" is the 6128's own lower ROM and "new" is this one.
  `node tools/lrtnarrow.js docs/timings/FILE.txt` sets a table out for a narrow screen (a
  routine's name on one line, its two times on the next).

## Not done / differences

- **Tape:** the cassette's file and block routines (CAS IN OPEN ... CAS CATALOG, CAS READ,
  WRITE, CHECK) aren't written: they return "not done". AMSDOS patches the file ones, so discs
  work; with no AMSDOS there's no file system. The motor routines are there.
- **Sound envelopes:** a sound with a volume or tone envelope isn't the 6128's step for step:
  the 6128 makes an envelope's first step as the sound starts and then waits, this ROM waits
  and then steps (the shape is the same, one pause late), and a tone envelope can end a step
  or two short. A sound with no envelope and no duration lasts 2 seconds on the 6128 and ends
  at once here. Hardware envelopes aren't done. A sound's 100ths of a second are counted from
  a different tick, so a note can start or end up to a 100th apart from the 6128's.
- **Room:** 409 bytes are left in the ROM (the high kernel: 26).
- **The sign-on:** the firmware prints nothing of its own at start-up (BASIC prints its line).
- **A mode change** leaves every stream's cursor off and its VDU enabled, as the 6128 does;
  the 6128 also enables the cursor (TXT CUR ENABLE's flag) on every stream, and that isn't done:
  with it three of BASIC5's tests (ESCAPE, FILES, TOKENS) come out different, not yet traced.

## Still to do (in this order)

1. **Sound, as the 6128's:** the envelopes and the default sound above, done the 6128's way
   (as the maths was) and checked with `tools/lrhw.py` until every program in it is the same.
2. **Speed, with the room there is now:** FILL a line of bytes at a time; lines stepped from
   dot to dot (the address and mask moved, not worked out again for each dot); GRA WR CHAR
   through the text's character drawing; PLOT and TEST; the short entries above.
3. **Tape** (reading and writing, for the Bluetooth cassette adapters as well): needed, not
   optional.
