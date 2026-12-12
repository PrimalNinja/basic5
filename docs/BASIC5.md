# BASIC5: how it works

BASIC5 is a BASIC for the Amstrad CPC 6128 and 6128 Plus, written from scratch. It runs
Locomotive BASIC 1.1 programs and reads and writes BASIC 1.1's files. It was written from:

- what BASIC 1.1 does (the screen results of the regression tests in `test/`)
- the token format of programs and `.BAS` files
- the firmware's documented calls

None of Locomotive's code is in it.

## The memory

The program lives in five 16K blocks, and each block is seen in turn in the window at
&4000-&7FFF. Blocks are numbered as Amstrad numbers them: 0-3 are main RAM's 64K, 4-7 the
second 64K. The program uses them in this order:

| order | block | RAM config | |
|---|---|---|---|
| 1st | 1 | &C0 | main RAM's own &4000-&7FFF |
| 2nd-5th | 4, 5, 6, 7 | &C4, &C5, &C6, &C7 | the second 64K |

That gives 80K for the program, less 552 bytes: 8 at the start of each block for the memory
slots' record and 512 in the first block for the typed-line history (`CODEMEM` says how much is left). GRAPHICS USING can give
some of them away:

- **The second screen:** `GRAPHICS USING 1` takes block 1 for it. The program's blocks in use
  move up one (block 1's 16K to block 4, 4's to 5, and so on) and the program has blocks 4-7
  (64K). `GRAPHICS USING 0` moves them back down.
- **On a 128K machine,** `GRAPHICS USING d,s,r` gives blocks from the end (7, then 6, 5, 4) to
  the data memory's S: and R: drives. See "The second screen and the memory's layout" below.

The banks above the second 64K (those of banks 1-7 fitted, including a silicon disc's 4-7,
then bank 8 up as far as they go) are the store,
for tagged data: see `docs/STORE.md`.

Start-up, and every reset, is `GRAPHICS USING 0,0,0` on a 128K machine and
`GRAPHICS USING 0,0` with an expansion: 80K for the program, no second screen, and an empty
store. A reset keeps the stack area from &BE80 and (with ROM C) the program and the memory
slots: see "checkpoints, and what a reset keeps" under What's new.

- **No line crosses a block.** A block's lines end with a 0 word (the end of the program) or
  &FFFF (go on at the start of the next block).
- **The program runs where it is.** The window just holds the block of the line that's running,
  so lines are never copied anywhere.
- **Everything else stays visible.** All of BASIC5's own RAM, the variables, arrays, strings,
  stacks, the firmware and the screen are outside the window.

Main RAM (outside the window):

| from | to | what |
|---|---|---|
| &0040 | &016F | the typed line, tokenised (a direct command runs from here) |
| &0170 | &075F | BASIC5's own variables, the line cache, the value stack, two line buffers |
| &0760 | &175F | the two 2K file buffers (OPENIN/LOAD and OPENOUT/SAVE) |
| &1760 | &3FFF | the variables, then the arrays |
| &8000 | HIMEM | arrays that don't fit below &4000, then free space, then the strings (down from HIMEM) |
| &AC00 | &B0FF | the workspace; where BASIC 1.1 kept something programs are known to PEEK, it is at the same place |

- **HIMEM** is the top of the variable and string space, as in BASIC 1.1 (42619 after
  start-up, with AMSDOS and SYMBOL AFTER 240; lower by 416 to 599 bytes with a PlayCity or
  a Speak&SID fitted: `SOUND USING`'s queues).
- **FRE(0)** is the free variable space: below &4000 and between the high arrays and the strings.
- **The largest array** is about 10K (it has to fit below &4000, or between &8000 and HIMEM).

## The ROMs

| file | what | slot |
|---|---|---|
| `build/basic5a.rom` | ROM A: the core, everything that has to run at full speed (start-up and Ready, expressions, variables, arrays, strings, the statement loop, LET, IF, GOTO, GOSUB, FOR, WHILE, ON, plain PRINT, READ/DATA, PEEK/POKE, CLS, LOCATE, MID$, INSTR, MIN/MAX, UPPER$/LOWER$, INKEY, the common functions, errors, the event and Break runtime; also the data memory (the store, its DATA commands and drives) and GRAPHICS USING/START/STOP/SWAP, moved here for room). A foreground ROM named BASIC5 | n |
| `build/basic5c.rom` | ROM C: BASIC5's own VDP for the CPC's screen and the 6128 Plus's ASIC sprites (GRAPHICS "cpc" / "asic"; see "Sprites on the CPC and the Plus"), the toolkit commands (FIND, REPLACE, XREF, LCOPY, LMOVE, RSX), MEMORY's map and the memory slots (MEMORY USING / SWAP), and MODE 3's text writer. An extension ROM (type 2). Only needed for those: without it, GRAPHICS "cpc" and MEMORY's map, USING and SWAP are Improper argument, FIND and the rest are looked for as RSXs, BASIC5 starts in MODE 2 and `MODE 3` is MODE 2, and everything else works | n+2 |
| `build/basic5d.rom` | ROM D: the errors' words and the help asked of the BASIC5X.DATA ROM, the way into the BASIC5X.ZOSCII ROM (and the Pi and M4 routines the two share), and the GUI: MODE 9, GRAPHICS FRAME, FILL, ROUND and READ (`docs/GUI.md`). Also the BASIC5X extension ROMs' commands and DATA's tables (FETCH, FIND, NEXT). An extension ROM (type 2). Only needed for those: without it they are Unknown command (a BASIC5X command is a Syntax error), and everything else works | n+3 |
| `build/basic5b.rom` | ROM B: the tokeniser, LIST, the line editor, NEW, DELETE, RENUM, AUTO, EDIT, files, graphics, sound, and what doesn't need full speed: PRINT USING, DEC$, WRITE, INPUT, an error's number shown (its words are the BASIC5X.DATA ROM's), DIM, ERASE, DEFINT etc, setting up AFTER/EVERY/ON SQ/ON BREAK, SYMBOL, MEMORY, CALL, `\|commands`, PEN, PAPER, WINDOW, CURSOR, BIN$, HEX$, ROUND, STRING$ and others. An extension ROM (type 2) | n+1 |

- **More ROMs:** past these four, BASIC5X extension ROMs add to BASIC5 from any slot up to 251
  (`docs/BASIC5X.md`):
  - `build/basic5x_data.rom`: the errors' words and the online help (`CAT HELP`). Also
    `basic5x_data_fr.rom` (French) and `basic5x_data_es.rom` (Spanish): fit one. Without one,
    errors show as numbers (`GURU MEDITATION ERROR #nnnn`).
  - `build/basic5x_zoscii.rom`: KEY's and DATA's network words (`docs/ZOSCII.md`). From the
    same build as ROMs A to D.
  - `build/basic5x_floppy.rom` (FLOPPY) and `build/basic5x_music.rom` (MUSIC).
- **Slots:** ROM B must be in the slot straight after ROM A, ROM C straight after ROM B, and ROM D straight after ROM C. The gate handles these four ROMs in a row (64K), and no more.
- **Starting it:** from BASIC 1.1, `|BASIC5` starts BASIC5 and `|BASIC` goes back. With ROM A in
  slot 0 and ROM B in slot 1, the machine starts in BASIC5.
- **Start-up:** BASIC5 starts in MODE 3 (mode 2's screen as a text mode: see What's new) with `BASIC 5.0 © Cyborg Unicorn Pty Ltd.`, a
  blank line, then the memory line, each figure to the nearest K: CODEMEM, FRE(0), and
  STOREMEM when there's a store. For example (576K):
  `80K Code, 20K Variable and 432K Data Memory Available.`. On a 128K machine:
  `80K Code, 20K Variable Memory Available.`.
- **Disc ROMs written for BASIC 1.1 (UniDOS):**
  - ROM A's header has BASIC 1.1's numbers (mark 1, version 2). UniDOS refuses to start
    ("Incompatible BASIC") unless it finds them.
  - UniDOS also far-calls three fixed addresses in the BASIC ROM, so ROM A has entries there:
    - &D297 is CAT (for `|CAT`).
    - &F56E sets HIMEM to DE, as MEMORY does, and gives DE back unchanged (`|COPY` and FORMAT
      borrow memory with it).
    - &F763 frees a file buffer (A = &FE input, &FD output). BASIC5's buffers are fixed, so
      it only marks the file closed.
  - UniDOS reads HIMEM at &AE5E, where BASIC5 keeps it too.
  - `v5.asm` places these entries. ROM A's free space is in two parts: below &F56E and above
    the entries.
  - `test/unidos/UNIDOS.tst` tests `|CAT`, `|COPY`, `|ERA` and LOAD with UniDOS in slot 6. Run
    it with `tools/b5run.py`, giving it your UniDOS.rom without its 128-byte header and a disc
    made with `node tools/mkdsk.js t.dsk HELLO.BAS=test/unidos/HELLO.BAS@ascii`.
    `test/unidos/UNIDOS.txt` holds the result.
  - `tools/unlha.py` unpacks .lha archives (UniDOS's sources come as those).
- **Calls between the ROMs:** a routine in the other ROM is called through a stub of the same
  name. The stubs hold the other ROM's addresses, so the ROMs only work together from the same
  build. The gate is at &FF00 in every ROM. `tools/v5far.js` makes the stubs.

## What's new

- **Added (2026-12-12): speech. `SPEECH PREPARE` makes a voice into the data memory and `SAY` says it.**
  - **Two extension ROMs in their own folder, `speech/`** (beside `flexdos/`):
    `speech/build/speech3x.rom` (`BASIC5X.SPEECH`) and `speech/build/saydatax.rom`
    (`BASIC5X.SAYDATA`, the voice's tables). It is Cyborg Speech's voice: any English text, no
    recordings. `speech/README.md` has all of it.
  - **`SPEECH PREPARE "R:name",text[,1]`** makes the voice into an R: entry; **`SAY "R:name"`**
    says it on the CPC's sound chip (three channels); **`SPEECH PITCH n`** sets the pitch;
    **`SPEECH USING 0`** is the only player yet.
  - **Why prepare and say are apart:** Cyborg Speech's CPC ROM makes the voice into the second
    64K, which BASIC5 uses itself. Here the voice is an ordinary entry, so `DATA SAVE`,
    `DATA LOAD` and `DATA COPY` work on it, and a program can load phrases made earlier.
  - **ROM D changed:** a new entry at &C022 (`src/v5/d/speech.asm`) that writes an R: entry
    for an extension ROM, and the sample player (`src/v5/d/music.asm`) plays on three
    channels when bit 6 of the device is set. ROM D is 396 bytes bigger (1,894 free).
  - **The help has `SAY` and `SPEECH`** in English, French and Spanish.
  - **Tests:** `test/ext/SPEECH.tst` and `SPEECH0.tst` (`node tools/xtest.js`).
  - **Build:** `tools/buildall.js` step 11 runs `speech/tools/build.js`.
- **Changed (2026-12-12, build 20261212-0558): FLOPPY drives the disc controller itself: four drives, both sides, any track shape.**
  - **`FLOPPY 0` to `FLOPPY 3`:** 0 (A) and 1 (B) are the Amstrad controller's drives, 2 (C) and
    3 (D) the Vortex interface's (&FBF6, &FBF7). The same code for all four.
  - **The side** is a last, optional value on the three track commands:
    `FLOPPY TRACK READ t,address[,s[,side]]`, `FLOPPY TRACK WRITE t,address[,s[,side]]`,
    `FLOPPY TRACK FORMAT t[,s[,side]]`. 0 or 1; 0 when left out.
  - **`FLOPPY USING n[,size]`** (new): the shape of a track: n sectors (1 to 26) of size bytes
    (256, 512 or 1024). 9 of 512 to start with. With the size left out: 1024 for 1 to 5 sectors,
    512 for 6 to 10, 256 for 11 or more. READ and WRITE go by the size the disc's own sectors
    say; FORMAT makes them this size.
  - **The first sector's number** left out of READ and WRITE (or 0) is now the lowest number on
    the track (before: &C1, &41 and &01 were tried in turn).
  - **How:** `build/basic5x_floppy.rom` (version 1.1.0, about 1.7K) has its own uPD765 code
    (`src/x/inc/fdc.asm`) in place of the disc ROM's hidden commands. So it works with AMSDOS,
    UniDOS or neither, on 80 tracks, and on discs AMSDOS can't read (16 sectors of 256 bytes,
    10 of 512). A controller that isn't there is "the track could not be done", not a hang.
  - **Not yet:** stepping twice for a 40-track disc in an 80-track drive. The motor is turned on
    and off for each command.
  - **Help:** `CAT HELP FLOPPY` has the new forms in the three `BASIC5X.DATA` ROMs (English,
    French, Spanish).
  - **Tests:** `node tools/xtest.js` runs FLOPPY on discs of four shapes made by the new
    `tools/mkimg.js` (`test/ext/FLOP1` to `FLOP4`), one of them with the controller at the
    Vortex ports.
  - (Build 20261212-0449, sent earlier the same day, had `FLOPPY SIDE` and `FLOPPY SECTORS`
    in place of the side value and `FLOPPY USING`. They are gone.)
- **Changed (2026-12-11, build 20261211-1913): cyborgpi's devices have short names, and BASIC5 opens them by those.**
  - **The names:** `GFX:` (was `GRAPHICS:`), `SPCH:` (was `SPEECH:`), `MUS:` (was `MUSIC:`),
    `STRM:` (was `STREAMER:`), `ZSC:` (was `ZOSCII:`). `PI:` is as it was.
  - **Why:** UniDOS's device list call gives every device name in the machine 63 bytes between
    them, and the six long names took 35. With other devices fitted the list overran: the
    machine reset at start-up (UniTools' scan) and at `|DRIVE`.
  - **What changed in BASIC5:** the sprite commands (`STRM:`, `GFX:`), the KEY and DATA commands
    and `TIME$`'s Pi clock (`ZSC:`), and the `BASIC5X.MUSIC` extension ROM (`MUS:`).
  - **It needs Cyborg Pi build 20261211-2 or later** (its `cyborgpi.rom` with the new names). An
    older `cyborgpi.rom` with these BASIC5 ROMs, or the other way round, says "Pi not found" /
    "the Pi's MUS: device did not open".
  - **A program that opens the devices itself** (`OPENOUT "MUSIC:CMD"`, `|COPY,...,"graphics:"`)
    has to use the new names.
- **Changed (same build): `TIME$`, `DATE$` and the KEY and DATA commands with the cyborgpi ROM fitted and no Pi.**
  - The Pi counts as there only when the ROM is fitted and the link's status port says it is
    ready. Before, the ROM alone was enough, and with no Pi `TIME$` waited on it.
- **Added (same build): the `flexdos/` folder** (beside `lowrom/`): FLEXDOS, a UniDOS driver ROM for
  floppy discs on the Amstrad controller and the Vortex interface's. A skeleton so far (the
  devices are listed, nothing is read). Its own README says where it is up to.
- **Tools (same build):** `tools/b5run.py` has `--vortex` (the disc controller answers at the
  Vortex interface's ports, &FBF6 and &FBF7) and `--linkfloat=HEX` (what the Pi link's ports read
  with nothing fitted). The emulator patch in `tools/cap32_test_hooks.patch` carries both.
- **MODE 3: a text mode, and the mode BASIC5 starts in (2026-12-11, build 20261211-1052).**
  - **What it is:** mode 2's screen (80 x 25, two inks). The firmware's mode is 2, so
    everything that draws works as in MODE 2. The difference is how text gets to the screen:
    BASIC5 writes it itself (`src/v5/c/mode3.asm`, ROM C) instead of handing each character to
    the firmware.
  - **How it's quick:**
    - a mode 2 character is one byte wide, so a character is 8 bytes copied from the font
      (the firmware's at &3800, or SYMBOL AFTER's table) to the screen;
    - a row's leftmost address comes from a table (`m3_rows`, a word a row: a character's
      other 7 screen lines are each &800 on from the one above, so 25 entries do it and
      the 200 aren't needed), plus the screen's offset, which moves when the screen rolls;
    - the screen rolls by the hardware, with no wait for the frame flyback (the firmware waits
      for it at every roll: 50 rolls a second at most);
    - a string goes to the writer in one go: one trip to ROM C a string, not one a character;
    - LIST gathers a line's text and writes it in one go.
  - **How much** (`tools/m3test.js`, 300ths of a second, MODE 2 then MODE 3):

    | what | MODE 2 | MODE 3 | |
    |---|---|---|---|
    | 4000 characters in 16 strings | 2242 | 294 | 7.6 times |
    | 100 short lines (`PRINT "Hello world, line";i`) | 1800 | 698 | 2.6 times |
    | LIST of 60 long lines | 6672 | 2801 | 2.4 times |
    | 200 numbers, one a PRINT | 959 | 655 | 1.5 times |
    | 2000 single characters, one a PRINT | 2863 | 2661 | 1.1 times |

    One character a PRINT gains little: the statement, and reading the firmware's cursor
    and giving it back, cost more than the character. In LIST most of what's left is finding
    each keyword's word.
  - **What it has:** plain text that wraps at the right edge and rolls the screen at the
    bottom, CR and LF, PEN 1 on PAPER 0 or PEN 0 on PAPER 1 (inverse), SYMBOL's characters.
    The cursor stays the firmware's: LOCATE, POS, VPOS, the line editor, INPUT and machine
    code's own text calls all fit in with it (the writer reads the firmware's cursor at the
    start of a run of text and gives it back at the end).
  - **What it hasn't** (no bells and whistles): TAG, transparent writing, windows, pen and paper
    the same ink, a cursor that shows while a program prints (CURSOR 1), a second screen
    (GRAPHICS START). None of them breaks: while any is in use, and for every control code but
    CR and LF, the text goes to the firmware as in MODE 2, at MODE 2's speed. A window set
    with WINDOW (or control code 26) keeps it so until the next MODE.
  - **The same screen as MODE 2:** `tools/m3test.js` runs two programs in both modes, on the
    6128's firmware and on the project's lower ROM, and every screen must be the same, picture
    for picture: control codes with parameters, a window, inverse, user-defined characters,
    zones, TAB, PRINT USING, TAG, CURSOR, INPUT, LIST, 60 lines rolling the screen, and lines
    that end at the right edge and at the bottom (where the firmware leaves the cursor off
    the screen until the next character: MODE 3 does the same). A session typed at Ready is
    compared the same way, cursor and all: lines typed and listed, a line put right with the
    cursor keys and DEL, RUN rolling the screen, INPUT, EDIT, commands typed on the bottom row
    (the firmware's editor rolls the screen, the writer goes on from there), an error, a line
    wider than the screen. 42 checks.
  - `MODE 2` is still there, as it was. `MODE 3` typed with ROM C not fitted is MODE 2, and
    BASIC5 starts in MODE 2 then.
  - **Limits:** what machine code changes behind BASIC5's back by calling the firmware
    itself (TXT SET PEN, TXT WIN ENABLE, TXT SET M TABLE, SCR SET MODE) isn't seen: BASIC5
    notes these from its own statements and the control codes it prints. The cursor and the
    screen's offset are asked of the firmware each time, so text and rolling done by machine
    code fit in.
  - **Also:** SYMBOL AFTER keeps its first character at &B075 (`symbol_after`; it was never
    set before). ROM B has its own `out_char` for text gathered in INBUF (EDIT, and MODE 3's
    LIST): no trip to ROM A a character. Each ROM's own messages (Ready, the errors, the
    memory line) go out 16 characters at a time, not one: ROM B's to ROM A's `out_bytes` in
    every mode, ROM A's to the writer in MODE 3, by way of 16 bytes on the stack.
  - **Fixed: a hidden load (`RUN "file",n,1`) could reset the machine.** `slot_swap`
    (`src/v5/c/slots.asm`) used the alternate registers (EXX) for three instructions with the
    interrupts on. An interrupt landing between the two EXX found BASIC5's registers where the
    firmware keeps BC' for itself, and the machine reset (about 1 chance in 4000 a hidden
    load; on either firmware). The DI that came after the second EXX now comes before the
    first. It showed here because this build's timing put an interrupt there in SLOTLOAD5 on
    the project's lower ROM, every run.
  - **Expected files made again, for timing alone:** `test/expected5/SLOTKEY5.txt` (one line:
    a `PRINT "run";:GOTO 10` loop caught two characters further on) and `test/snd/S1.txt`,
    `S2`, `S3`, `M1`, `M3`, `M4`, `M5` (the same writes to the sound boards in the same order,
    some a frame earlier or later; M5's note lasts 16 frames, was 15). Text reaches the screen
    at a different speed now, so what a test catches part-way through moves.
  - **SPRCOMP is built with NTC 20261210-1** (the one before: 20261209-1): `sprcomp/SPRCOMP.BIN`,
    `.ASM`, `.sym`, `.lst` and `sprcomp.dsk` differ for that alone; its source is the same.

- **Fixed (2026-12-10, build 20261210-0052): SPRCOMP said "The ROMs' RAM reaches down to #A309: no room for this program".**
  - **The cause:** SPRCOMP's arrays came to &A529 (the .SPR file 8,448 bytes, its pixels a byte
    each 8,192, the compiled sprite 16,384, after 9K of code from &0040). A machine with many ROMs
    has their RAM below that (&A309 there), so NTC's start-up check refused to run it.
  - **Now it ends at &85FB:** the pixels are spread out in the array the file was loaded into
    (`sprcomp/SPRCOMP.BAS`, LoadSpr), so the second 8K array is gone. What it compiles is the
    same, byte for byte.
  - **BUILD ALERT:** SPRCOMP must end at or below &9FFF, so it starts on a machine whose ROMs'
    RAM reaches down to &A000. `tools/sprcompbuild.js` stops the build with a `BUILD ALERT` line
    if it doesn't, and `tools/dropcheck.js` stops a drop the same way.
  - `tools/sprcomptest.js` (new, in `tools/testall.js`), 16 checks: SPRCOMP run in the emulator -
    the six example images for modes 0 and 1 and the largest images there can be (8192 pixels) at
    4 bits and at 1 bit, each the same as `tools/sprcomp.js` makes; it starts with BASIC5's ROMs,
    its six extension ROMs and UniDOS fitted; it ends below &A000.
  - No ROM changed. `sprcomp/SPRCOMP.BIN` (with its `.ASM`, `.sym`, `.lst`) and `sprcomp.dsk` did.
- **Added (2026-12-10, build 20261210-0008): `DATA READ USING n` - the Pi can carry what the M4 carries.**
  - **`DATA READ USING n`** (or `DATA WRITE USING n`) says what carries `DATA READ`, `DATA WRITE`,
    `KEY SWAP`, `KEY WRITE` and `KEY READ`: 0 the M4 (as BASIC5 starts), 1 the Pi's own network.
    Other numbers are Improper argument (kept for other carriers). The choice is kept, a memory
    slot its own (&AC13).
  - **With the Pi** the commands, addresses, files, queues and errors are the same, and so are
    the bytes on the wire: a machine on its Pi and a machine on its M4 send to each other.
    A file named with `PI:` moves from or into where it is; any other file goes through
    `PI:TMP/NET.OUT` or `PI:TMP/NET.IN`. Escape stops it. All of it: `docs/ZOSCII.md`, "By the Pi".
  - **The Pi has to allow it:** Cyborg Pi build 20261210-1 or later, its cosd started with
    `--net` (off by default there). Without it: `The Pi's network is off`.
  - It is in the BASIC5X.ZOSCII ROM (`src/v5/z/zpinet.asm`; the ROM is 4,791 bytes). ROM D
    changed only by that ROM's stamp; ROMs A, B and C are the same, byte for byte.
  - The help has the line (`CAT HELP`: DATA READ USING carrier), so the three BASIC5X.DATA ROMs
    changed and the four help screens in `test/ext` were written again (that line is the only
    difference).
  - `tools/ztest.js`: 55 checks (25 before): the M4's as before; the same programs with the Pi
    carrying (two Pis; a queue; files on the disc; Escape; the Pi's network off); one machine
    on its Pi and the other on its M4, both ways round. `tools/b5run.py` takes `B5COSDARGS`.
- **Tested (2026-12-09, 22:51) against Cyborg Pi build 20261209-1**, which has the `clock`
  service and the audio service's `LOOP` that `TIME USING 4` and `MUSIC LOOP` need (the Cyborg
  Pi builds named here before, 20261207-1 and -2, are in no Cyborg Pi archive). No BASIC5 file
  changed but this document and the test run's files: the build is still 20261209-1929.
  - TPI (`tools/timetest.js`) and MPI (`tools/sndtest.js`) pass again; the test report has no
    counted failure.
  - **Known, not changed:** that Cyborg Pi's clock is "not set" until a machine gives it the
    time (`SET`) or the Pi has a clock chip; the Pi's own time is not believed. With the Pi's
    clock not set, `TIME$` and `DATE$` stop with the Pi's answer as the error ("Notset the
    clock is not set"), also when the Pi was found without `TIME USING`. BASIC5 can't set the
    Pi's clock yet (`TIME$=` with clock 4 is Improper argument).
- **Fixed (2026-12-09, 19:29): the builders keep every build output, and no tool deletes what it didn't make.**
  No ROM changed: all 75 files the 03:48 build made are the same, byte for byte.
  - **Kept and delivered now** (17 files the builders made and threw away, or never wrote):
    `sprcomp/SPRCOMP.ASM` (the assembly NTC writes), `SPRCOMP.sym`, `SPRCOMP.lst`;
    `build/basic5x_data`, `_data_fr`, `_data_es`, `_floppy`, `_music` `.sym` and `.lst`;
    `lowrom/build/lowrom_cyborg.sym` and `.lst` (the Cyborg font's build wrote them under the
    Amstrad font's names and the second build wrote over them: `lrbuild.js --name=`);
    `tools/fwprobe/probe.sym` and `.lst`. All are in `build/BUILD.txt`.
  - **`tools/buildall.js`** no longer clears `build/` first, and **`tools/testall.js`** no longer
    clears `build/test` and `test/out/v5`, `lr`, `lr11`. Each writes its own files over the ones
    of the same name and leaves every other file alone. `build/test/MADE.txt` (new) lists the
    files the test run wrote.
  - **`tools/dropcheck.js`** stops on ANY file of the previous drop that is missing (the tests'
    files and work files too: before, those were only noted), on a built ROM or BIN with no
    `.sym`, and when no previous drop is named. It lists the files under `build/test` and
    `test/out` that the test run didn't write, and every new file.
  - **`test/manual`** (new): the 8 test programs written by hand on 2026-12-07 (`FS1`, `FS2`,
    `FR1`, `FR2`, `FN1`, `FN2`, `HLA`, `HLB` `.BAS`), from the 12:13 drop, with a README. They are
    source and were in `build/test`, a work folder.
  - **testall runs the statement timings** (`tools/bastime.js`, a record), so its files are in
    `build/test` again (`BTIME.BAS`, `bastime.dsk`, `bastime.tst`, `bastime_b11.txt`,
    `bastime_b5.txt`, and `bastime.txt`).
- **Removed by the build of 2026-12-08 23:45, and not said here then** (263 files that the
  2026-12-08 12:13 drop had; none a tool, a source file of a program, or a product):
  - The 8 hand-written `.BAS` files in `build/test`: back, in `test/manual` (above).
  - The 5 `bastime` work files in `build/test`: made again by this drop's test run (above).
  - 122 work discs in `build/test` from regression runs made by hand under other run names
    (`ab_` 33, `cpa_` 32, `cpl_` 32, `cpl2_` 10, `lr2_` 7, `cpa2_` 3, `lr3_` 2, `lrx_` 2, `h5_` 1).
    Not made again: what those runs were (their ROMs and options) is not written down anywhere
    in the project.
  - 127 work discs in `build/test` from six runs started with a test's name where the run's
    name goes (`MEMCOPY5_` 22, and 21 each of `MEMSLOT5_`, `RESET5_`, `SDRIVE5_`, `SLOTKEY5_`,
    `SLOTSAVE5_`), and the six empty folders of those names under `test/out`. Not made again.
  - `test/out/v5/SLOTFILE5_red.png`: a screenshot from a 2026-12-07 run of SLOTFILE5 with a
    `png red` step and `--png`. The test has no such step now, so nothing makes it.
- **Fixed (2026-12-09, 18:59): the ZOSCII tests' files keep their names.** `tools/ztest.js` kept
  each test machine's Pi store in a folder with a random name (`build/test/zoscii/NAME/tmp/b5cosd...`)
  and the queue's messages under the time of day. Now the store is always
  `build/test/zoscii/NAME/pi`, and the messages are named from a set time. No ROM changed.
- **Fixed (2026-12-09, 03:48): a speech synthesizer spoke at start-up.** Two causes, both gone:
  - With a speech board answering at &FBEE, start-up took a PlayCity to be there as well and
    set its chips up: 116 bytes to &F88x / &F98x, which an SSA-1 (it decodes only A10, A4 and
    A0) speaks. Now the PlayCity's port (&F882) is read first: the same byte as &FBEE is the
    speech board again, so there is no PlayCity and nothing is written; anything else and the
    PlayCity is looked for as usual. (No PlayCity taken on trust also gives back the 1K of
    variable memory its channels took.)
  - The count of the memory's banks writes to all eight ports, &7F down to &78, and the port's
    low byte was the configuration itself (&C4, &CC ...). Through &7B to &78 A10 is low and the
    SSA-1 took 48 of those bytes at every start-up (more on 4MB). Every bank select outside the
    sprite routines now goes through the port's low byte &FD (`BANK_LO`), which nothing known
    answers at: the count, the program's blocks, R: and S:, the slots' saves and copies, files,
    MUSIC. The sprite routines are on the To do.
  - Test: `test/snd/SSA` (tools/sndtest.js), an SSA-1 on a 4MB machine: start-up, slot 6 with a
    file into R:, MEMORY SAVE 7, MEMORY COPY 6,8. The 12:13 build sent it 203, 657, 464 and 131
    bytes at the four points; this one 0 at each.
- **New (2026-12-08, 23:45): one builder, one test run, one check; every tool supplied.**
  No ROM changed. `tools/buildall.js` makes every built file again from source (ROMs, the
  cartridge, the lower ROM in both fonts, SPRCOMP, the examples' generated files, every disc)
  and writes `build/BUILD.txt`; `tools/testall.js` runs every suite and writes
  `build/test/REPORT.txt`; `tools/dropcheck.js` checks the drop and writes `build/FILES.txt`.
  New tools: `mkexamples.js` (the discs had no builder), `dsklist.js`, and `tools/1984`
  (the 1984 emulator's patch, build script, binary and runner) and `tools/cap32` (Caprice32's
  build script and binary). `tools/README.md` has an entry for every tool. `examples/balls/BALLS.DSK`
  changed: it held an older BALLS.BAS than the folder's.
- **Fixed (2026-12-08, 23:45): the RESET5 test's expected result was wrong.** From the 09:35 build
  on, `test/expected5/RESET5.txt` had been made from a run in which a `CALL 0` in slot 2 ended at
  `Press PLAY then any key:` instead of a reset, so the test passed on a wrong screen. The cause is
  not in BASIC5: the firmware's code at &0000 turns the lower ROM on and then jumps into it, and an
  interrupt between those two instructions turns it off again (about 1 `CALL 0` in 3000; where it
  falls moves with the code's size). The test now presses the reset button (b5run's `reset`), and
  its expected result is the right one again (the same as the 07:15 build's). DATA5, HIST5,
  SDRIVE5, STORE5 and USING128 still use `CALL 0` (HIST5 needs it typed) and can be caught the
  same way by a later build.
- **Changed (2026-12-08, 12:20): CONTROL + the slot's own number always goes back.**
  - The check that refused it when the program had been edited since the save is gone:
    the slot goes back to its last save (CONTROL+9, `MEMORY SAVE`, or when it was last
    left) whatever has been done since.
- **New (2026-12-08, 09:45): `MEMORY COPY source,destination`.**
  - Any memory slot copied over any other, from whichever slot is in use: `MEMORY COPY 3,4`
    typed in slot 2 makes slot 4 a copy of slot 3 and leaves slots 2 and 3 as they were.
  - Between two other slots, main RAM's first 16K carries the pages. It is kept in the last
    page of the destination's backup bank meanwhile and put back at the end.
  - A slot can't be copied over one with fewer banks: Memory full, from `MEMORY COPY` and
    from `MEMORY SAVE n`.
  - `test/tst/MEMCOPY5.tst` tests it.
- **2026-12-08: memory slots, the sign-on, the `ROM:` table (as it stands at 07:30).**
  - **A memory slot is the 512K behind one port.** Slot 1 is port &7F's 512K, slot 2 is
    &7E's, and so on to slot 8 (&78). Over 512K, start-up makes them: 1MB has 2 slots, 2MB
    4, 4MB 8. Each slot has the banks fitted behind its port: 8 banks give a program, a
    backup and 368K of data memory; a machine with 15 expansion banks has a slot of 8 and a
    slot of 7 (304K of data). A second slot needs two banks behind &7E at least (its
    program's and its backup).
  - **512K or less: one slot with all the memory** (banks that aren't fitted are skipped),
    and `MEMORY USING 2` or `4` splits it, as before.
  - **Over 512K `MEMORY USING` is refused** (Improper argument): the slots are the ports'.
    `MEMORY NEW` still makes one slot of everything. The arrangements where a slot is more
    than one port's 512K are behind `BIG_SLOTS equ 0` in `src/v5/c/slots.asm`.
  - **Behind ports &7E to &78 the banks are counted from the port's first up to the first
    one that isn't fitted.** (Behind &7F any of banks 1 to 7 may be missing.)
  - **Bank selection is as it was on 2026-12-07.** The code that kept track of the 512K lot
    that was on (`ram_sel`, `ram_main`, `lot_on`), put in on 2026-12-08 for slots over
    several ports, is gone, with the changes it brought to the sprites' routines in RAM
    (`src/v5/c/vdraw.asm`, `vdp.asm`, `vops.asm`, `vimg.asm` are the 2026-12-07 files).
  - **CONTROL + the slot's own number** goes back to the slot's last save (CONTROL+9,
    `MEMORY SAVE`, or the last time it was left), whatever has been done since.
    CONTROL+9 saves the slot. A reset comes up in slot 1, clean; the other slots are as last
    saved. `MEMORY CLEAR n` makes slot n as if it had never run.
  - **The sign-on:** `BASIC 5.0 © Cyborg Unicorn Pty Ltd.` (no year), a blank line, then
    `Memory slot 1 of 8, 79K Code, 20K Variable and 368K Data Memory Available.` The slot
    is always shown (`Memory slot 1 of 1` with one). `MEMORY` prints that line, then the
    map. A slot gone to for the first time shows `BASIC 5.0 memory slot n`.
  - **Fixed: a crash on the first error message or `CAT HELP`** with a ROM board that shows
    its ROMs again at higher numbers. The `ROM:` table change had left five bytes of text
    in the middle of the routine that tells a repeated ROM from the first one (ROM D,
    `x_probe`); the processor ran them as code. `tools/xtest.js` has a test for it
    (`HELPREP`: the same ROM at 9 and 41).
  - **Tools:** `tools/b5matrix.js` runs a grid of machines (CPC 6128 and 6128 Plus; 128K,
    576K, 1MB, 4MB) against a reference build: the sign-on, `s` + Enter, `CAT HELP`, the
    map, CONTROL+n, CONTROL+9 and back, and the sprite demo's loop count and the man's
    movement in slot 1 and slot 2. `tools/b5run.py` has `--fill=` (the RAM at power-on: a
    byte, or `rand`).
  - **A 6128 Plus with the Amstrad system cartridge and an AMSDOS in ROM-board slot 7**
    stops at the Amstrad sign-on: the cartridge's firmware calls its own AMSDOS (version
    0.7, cartridge page 3) at &C072 before any program is started, and with another ROM
    answering as ROM 7 that address isn't code (in AMSDOS 0.5 it is the ROM's name). Leave
    slot 7 empty with that cartridge (its AMSDOS is ROM 7), or use the BASIC5 cartridge,
    where an AMSDOS in slot 7 is what gives it discs.
  - **`ROM:` table: only ROMs that are there.** An empty slot shows the machine's own BASIC,
    which with BASIC5 on a ROM board isn't ROM 0's, so those slots were listed as ROMs. Now:
    a foreground ROM named BASIC anywhere but slot 0 is taken as nothing fitted, and a ROM
    must have a name of 1 to 16 printable characters with its table in the ROM.
  - **`DATA COPY` goes through a buffer.** It moved a byte at a time (about 4.5 seconds for
    9K). Now a buffer-full at a time: the two file buffers side by side (4K) when no file is
    open, the free one (2K) when one is, the 256-byte line buffer when both are. Within a
    buffer-full each 1K block's bytes are one LDIR. 70 copies of an 8K entry: 11 seconds
    (0.16 seconds each). The loop is in ROM D (`src/v5/d/dcopy.asm`). CONTROL+n already
    copied a slot 16K at a time.
  - `tools/b5run.py --lots` gives the emulator a separate latch for each lot, and `reset` is
    the reset button (RAM kept).
- **Added (2026-12-07, late): MIDI tunes and samples under `MUSIC`; a reset comes up in slot 1; `MEMORY CLEAR`.**
  - **`MUSIC PLAY "R:name"`** plays a file from the data memory on the device `MUSIC USING`
    chose. Details in `BASIC5X.md`.
    - `MUSIC USING`: 3 Willy's MIDI, 4 a LambdaSpeak 3's MIDI out, 5 the Music Machine (MIDI
      out, and its DAC for samples), 6 an Amdrum, 7 the CPC's own sound chip. 1 and 2 as before.
    - A tune (from a .MID) goes to a MIDI device. The program waits; ESC stops it.
    - A sample (from a .WAV) goes to a DAC or the sound chip, start to end with interrupts
      off. No ESC, no mixing.
    - `tools/mkmusic.js` makes both kinds of file; `DATA LOAD` puts them in the data memory.
    - On the Pi (2) the name is a file in its store: the Pi plays MP3, MIDI and samples itself.
    - The player is in ROM D (`src/v5/d/music.asm`, 1,455 bytes with its table; ROM D has
      2,546 free). The MUSIC ROM calls it at &C01F.
    - `examples/music` has a tune and a drum sample, their sources and `TUNES.BAS`.
  - **A reset comes up in slot 1, clean.** With memory slots (`MEMORY USING`), every reset
    starts in slot 1 with no program and no variables, whichever slot it was pressed in.
    Before, it restarted in the slot it was pressed in.
    - Every other slot is as it was last saved: by a swap out of it, `MEMORY SAVE` or
      CONTROL+9. CONTROL + its number goes to it.
    - The slots' records are still what tells start-up which `MEMORY USING` arrangement is
      in place.
    - The slot the reset was pressed in is checked: if it was never saved (come to for the
      first time and not left), it is marked as not run and starts afresh when gone to.
    - With one slot (no `MEMORY USING`) a reset keeps the program, as before.
    - "9 held at a reset" is gone. A number 1 to 8 held at a reset still copies that slot's
      checkpoint, now over slot 1; ESC held still starts with nothing kept.
  - **CONTROL+9 saves the current slot** without leaving it: the save a swap out of it
    makes, so the dummy swap before a reset isn't needed. In slot 3: CONTROL+9, reset (slot
    1), CONTROL+3, and slot 3 is as it was at CONTROL+9.
  - **`MEMORY CLEAR slot`**: from any slot, makes another slot as if it had never run. It
    starts afresh the next time it is gone to. Improper argument for the slot it is typed in.
- **Added (2026-12-07, night): the words out of the ROMs, the help, ZOSCII's own ROM, and more for the memory slots.**
  - **The errors' words are in an extension ROM, `BASIC5X.DATA`.** ROM B no longer has them
    (it had 20 bytes free, now 500).
    - An error's words are asked of that ROM (its number in the BASIC5X ROMs' search is kept:
      `data_rom`); the " in " before a line number too.
    - With no such ROM, or no ROM D (which does the asking), an error shows as its number:
      `GURU MEDITATION ERROR #0002` is Syntax error. `ERR`, `ERL`, `ERROR` and `ON ERROR GOTO`
      are the same either way; `Break` and `Ready` are BASIC5's own.
    - **Three ROMs, one name:** `build/basic5x_data.rom` (English), `basic5x_data_fr.rom`
      (French), `basic5x_data_es.rom` (Spanish). Fit one; BASIC5 itself is the same for all.
      No accents: the CPC's own character set has none.
    - The text is in `src/x/help/` (`errors.txt`, `help.txt`, `words.txt`); `tools/mkhelp.js`
      packs it with a dictionary of 128 pieces (6.3K of English into 4.8K).
  - **`CAT HELP`: the online help**, from the same ROM.
    - `CAT HELP` lists every word it has (180), across the screen, in the window's width.
    - `CAT HELP word` shows the syntax of each of the word's forms, a line each, with names for
      the values: `CAT HELP SOUND` gives `SOUND channels,period[,duration[,volume[,env[,ent[,noise]]]]]`
      and `SOUND USING chip[,chip...]`. The names are in the ROM's language.
    - It only lists: no clearing, no waiting for a key. ESC pauses, a second ESC stops (LIST's
      own check).
    - Every keyword and every command in the reference has its lines: `mkhelp.js` stops the
      build if one hasn't.
  - **ZOSCII is an extension ROM, `BASIC5X.ZOSCII`** (`build/basic5x_zoscii.rom`, 4K): KEY's
    words and `DATA READ` / `DATA WRITE`. Without it they are Unknown command.
    - ROM D keeps the part it uses itself (the Pi's service, the M4's commands, the errors'
      texts: `src/v5/d/zcore.asm`, for the clocks, the tables and the GUI); the rest is
      `src/v5/z/`. ROM D has 4,001 bytes free (it had 688).
    - The ROM calls BASIC5's routines by their addresses, through the firmware's far call
      (`z/zgate.asm`), so it is built with BASIC5 and goes with that build only: its mark
      (`ZSTAMP`, every address it calls added up) is checked, and another build's ROM is
      refused ("The ZOSCII ROM is another BASIC5's").
    - `tools/ztest.js`: the same 25 checks, with the ROM in slot 20.
  - **`RUN "file",n,how`: a slot loaded without leaving this one.**
    - how 1: the file is loaded into slot n now; this slot stays on the screen and goes
      straight on. Slot n runs the program the first time it is gone to (CONTROL+n, MEMORY
      SWAP). how 2: the same, only if slot n has not run yet.
    - A program can load its other slots one after another and show how far it has got:
      `examples/slots/TABS.BAS` does (its tabs are loaded as it starts, and each tab's button is
      a plain `MEMORY SWAP`).
    - An error in the load is the `RUN` statement's (ON ERROR GOTO sees it; the disc ROM's
      own message is shown where it would be).
    - How: a swap that leaves block 3 (the picture) and the display alone; the other slot
      loads with `slot_trap` set, so its Ready or its error comes back instead of being shown.
  - **A slot saved to itself: CONTROL+9, `MEMORY SAVE`** (no number, or this slot's own).
    - The slot's main RAM goes into its own backup bank, where a swap puts it. After a reset
      (which comes up in slot 1: see the entry above) a swap to the slot goes on from there:
      the program carries on at that statement, its variables and screen as they were
      (`MEMORY SAVE ,v`: v is 0 as it goes on, 1 when it is come back to).
    - The backup bank is also written each time the slot is left.
    - Open files, sound and network links are not part of it.
  - **Files and the slots.**
    - A file being read stays open across a swap and goes on when the slot comes back.
    - A file being written keeps the slot where it is: `MEMORY SWAP`, `RUN "file",n` and
      `MEMORY SAVE` are File already open, and CONTROL+1 to 9 only flash the border red. (Each
      slot's disc ROM keeps what it has given a file in the slot's own memory: two slots
      writing to one disc gave the same blocks out twice.)
    - **The drive's motor** is made what the slot coming in believes (AMSDOS's note of it,
      &BE5F, is in each slot's memory): on, with a second to get to speed if it had been
      stopped, or off. Before, a slot left with the motor running came back to "disc missing"
      once another slot's time-out had stopped it.
    - `examples/slots/READTEST.BAS`: two slots each read their own 1000-line file, swapping
      every 125 lines, and count the wrong lines (0 and 0). For any drive.
  - **The sprite demos** ask for 32K of S: (`GRAPHICS USING 1,32`), not 112K: a memory slot's
    S: is 16K for each of its data banks, so 112K was Memory full in a slot.
  - **The cartridge** (`tools/mkcpr.js`) carries BASIC5X ROMs in pages 8 up (`--x=`): left to
    itself, the English `BASIC5X.DATA`. `build/basic5.cpr` has it.
  - **Tests:** SLOTLOAD5, SLOTSAVE5, SLOTFILE5 (the regression suite: 37, run with ROM D and
    the English `BASIC5X.DATA` fitted); `tools/xtest.js` runs `test/ext/HELP.tst` with each
    language's ROM and with none (HELP, HELPFR, HELPES, GURU).
- **Added (2026-12-07): clocks (`TIME USING`, `TIME$ =`, `DATE$`) and the `MF2:` table.**
  - **`TIME USING n`** chooses the clock `TIME$` and `DATE$` use:

    | n | clock | read | set |
    |---|---|---|---|
    | 0 | none: the firmware's own timer | yes | yes |
    | 1 | SYMBiFACE II | yes | yes |
    | 2 | Nova | yes | yes |
    | 3 | M4 (network time) | yes | no |
    | 4 | the Pi (`cyborgpi.rom`) | yes | no |
    | 5 | LambdaSpeak 3 | yes | no |

  - **Without it** the first `TIME$` or `DATE$` looks for a clock in that order and keeps the
    first one that gives a time. The LambdaSpeak's is not looked for (that is a write to
    &FBEE, which makes other speech boards talk): `TIME USING 5` says it. The choice is kept
    until a reset.
  - **`TIME$="HH:MM:SS"` and `DATE$="YYYY-MM-DD"`** set the clock. Improper argument on the
    three that can't be set from here, and for a string that isn't a time or a date.
  - **`DATE$`** is new: "YYYY-MM-DD", or an empty string when there is no date. `DATE$` can
    no longer be a variable's name.
  - **One clock set from another:**
    `TIME USING 3:t$=TIME$:d$=DATE$:TIME USING 2:TIME$=t$:DATE$=d$` puts network time in a Nova.
  - **With no clock (0)** `TIME$` counts in the firmware's timer: the time since switch-on
    until it is set, and setting it moves `TIME` too. `DATE$` gives back the date it was
    given and is not moved on at midnight.
  - **The Nova** is read with its page 3 mapped at &6000 for a moment, interrupts off; the
    memory's own 8 bytes there are put back after.
  - **The LambdaSpeak 3's** is read in its Epson or DECtalk mode only (the board's rule). Its
    own set commands speak a prompt before each byte and take seconds, so it isn't set here.
  - **The Pi's** needs Cyborg Pi's `clock` service (cyborg-pi build 20261209-1 or later). It asks
    through the ZSC: device's channel, so BASIC's files must be closed, and with the Pi
    chosen but not answering the error is ZOSCII's "Pi not found".
  - The clock code is ROM C's (`src/v5/c/time.asm`); `TIME$` no longer needs ROM D.
  - **`DATA FETCH "MF2:",n,name$,value`** reads what a Multiface II has recorded of the chips
    that can't be read back, 42 records:

    | records | name$ | value |
    |---|---|---|
    | 1 | MODE | the screen mode |
    | 2 | BORDER | its hardware colour number (0-31) |
    | 3-18 | INK 0 to INK 15 | the same |
    | 19 | PEN | the pen last chosen (16: the border) |
    | 20 | RAM | the RAM configuration (0-63) |
    | 21 | CRTC | the CRTC register last chosen |
    | 22-37 | CRTC 0 to CRTC 15 | the CRTC's registers |
    | 38 | PPI | the 8255's control byte |
    | 39 | GA | the Gate Array's mode byte as it is now (the firmware's own copy) |
    | 40 | GA SEEN | that byte as the Multiface has it |
    | 41, 42 | BORDER 3FDF, CRTC 1 1DB1 | the other addresses the notes give for those two |

    - Each record is read from the Multiface when it is fetched. With no Multiface (or one
      that is hiding) the table has no records.
    - Some of it is BASIC5's own doing at that moment: GA SEEN always shows the lower ROM
      on, because reading the Multiface needs it on; RAM is what BASIC5 has banked in to
      run the statement; PEN is the last pen the firmware's ink flash touched.
    - Records 41 and 42 are there to settle which addresses a real unit uses: BORDER reads
      &3FD0 and CRTC n reads &3DB0 + n. If 41 and 42 hold the border and 40 (CRTC 1) on your
      unit and 2 and 23 do not, the table wants changing.
  - `node tools/timetest.js` tests all of it, with stand-ins for the clocks and the
    Multiface in the emulator (`tools/b5run.py --clk=`, `--mf2`).
  - ROM A has 424 bytes left, ROM B 20, ROM C 3,462, ROM D 688.

- **Added (2026-12-07): `SOUND USING` (up to four sound chips) and `MUSIC` (MP3 tracks).**
  - **`SOUND USING chip`** chooses the chip that `SOUND`, `SQ`, `ON SQ` and `RELEASE` use:
    - 0: the CPC's own, as at start-up and as BASIC 1.1.
    - 1 and 2: a PlayCity's two chips (left and right outputs).
    - 3: a Speak&SID's SID.
    - Channel numbers stay as they are (1, 2, 4 and their sums, rendezvous, hold, flush), and
      the 15 `ENV` and 15 `ENT` envelopes are shared by every chip.
  - **`SOUND USING a,b[,c[,d]]`** makes the chips listed one run of plain channel numbers,
    three a chip in the order given. After `SOUND USING 0,1,2,3` channels 1 to 3 are the
    CPC's own, 4 to 6 the PlayCity's left chip, 7 to 9 its right and 10 to 12 the SID.
    - That is twelve tone channels and three noise generators: the CPC's own chip and each
      PlayCity chip has one noise generator, shared by its three channels. A SID voice
      given a noise period plays noise in place of its tone.
    - +64 (hold) and +128 (flush) can still be added. The rendezvous values can not.
    - `RELEASE 0` starts every held channel on every chip listed in the same 1/100 second.
  - **An event's subroutine** (`AFTER`, `EVERY`, `ON SQ`) can change `SOUND USING` as it
    likes: its `RETURN` puts it back, so the main program's next `SOUND` goes where it meant.
    Music on one chip from `EVERY` and effects on another from the main program need no care.
  - **`RUN`, `NEW` and `CLEAR`** go back to chip 0 and empty chips 1 to 3's queues.
  - **How it works:** the CPC's own chip stays the firmware's. Chips 1 to 3 are played by
    ROM D: four sounds queued a channel, stepped 100 times a second, `SOUND` waiting when a
    queue is full, exactly as on the CPC's own chip. A tight loop of `SOUND`s keeps the same
    time on any chip. Its ticker is only in the kernel's list while one of those chips has a
    sound playing or waiting, so it costs a program nothing the rest of the time.
  - **The SID** plays as a plain three-voice chip: a pulse wave at the note's pitch, noise
    when the `SOUND` has a noise period, the volume as the voice's sustain level. A volume
    that goes up restarts the voice. While the SID is on the board's speech is off; `RUN`,
    `NEW` and `CLEAR` give the board back to speech.
  - **Memory:** the RAM comes from the top of memory at start-up, only for chips found: 50
    bytes, and 183 for each chip (416 with a PlayCity, 599 with a Speak&SID too; HIMEM is
    that much lower). With no board fitted nothing is taken. A chip not fitted is ignored,
    so one program runs on any machine.
  - **Finding the boards** (`docs/hardware.md` has the detail): a Speak&SID answers a read of
    &FBDE. The PlayCity is found by starting and reading its timer at &F882, unless a speech
    board other than a Speak&SID answers at &FBEE (an SSA-1 answers at the PlayCity's ports
    too and would speak): then the PlayCity is taken to be there.
  - **Entries at fixed addresses in ROM D** (&C013 queue, &C016 check, &C019 release, &C01C
    reset: `src/v5/d/snd.asm`) take a chip and a channel, for a compiled program later.
  - **`MUSIC`** is a new extension ROM, `build/basic5x_music.rom` (BASIC5X.MUSIC,
    `src/x/music.asm`): `MUSIC PLAY n[,folder]`, `MUSIC LOOP n[,folder]`, `MUSIC STOP`,
    `MUSIC PAUSE`, `MUSIC CONT`, `MUSIC VOLUME 0-15`, `MUSIC USING d`.
    - It tells a player that already holds the files which track to play: a LambdaSpeak 3's
      MP3 module (its own microSD card), or the Pi (`cyborgpi.rom`'s `MUS:` device).
    - Tracks are numbered files in numbered folders, the same on both: folder 01 to 99, file
      001.MP3 to 255.MP3. A game keeps to its own folder, so several games' music shares one
      card. On the Pi the folders are under its store's `MUSIC/MP3/`.
    - With no player fitted the commands do nothing.
    - `MUSIC LOOP` on the Pi needs Cyborg Pi's audio service with its new `LOOP` request
      (cyborg-pi build 20261209-1 or later).
  - **Fixed: `ENT` was stored as a volume envelope.** `ENT n,...` went to `ENV n`'s table, so
    tone envelopes did nothing and overwrote the volume envelope of the same number.
  - `examples/sound`, `examples/music`; `node tools/sndtest.js` tests all of it, with
    stand-ins for the boards in the emulator (`tools/b5run.py --snd=`).
  - ROM A has 508 bytes left, ROM B 33, ROM C 4,674, ROM D 1,069.

- **Added (2026-12-07): `docs/hardware.md`.** CPC expansion hardware by kind (memory, clocks,
  mice, light guns, storage, sound, speech, serial): each device's ports, how it is
  programmed, and whether BASIC5 supports it yet.
- **Added (2026-12-07): BASIC5X extension ROMs, FLOPPY, and DATA's tables.**
  - **BASIC5X extension ROMs** (`docs/BASIC5X.md`): any ROM in any slot from 1 to 251 whose name
    starts `BASIC5X.` adds commands to BASIC5, past the four ROMs the gate handles. A name that
    is no keyword and no RSX is looked for in their command tables before it is a Syntax
    error. A command can be several words (`FLOPPY TRACK READ`). They take no memory and the
    firmware leaves them alone. Needs ROM D.
  - **`build/basic5x_floppy.rom`** (BASIC5X.FLOPPY) is the first: `FLOPPY d`,
    `FLOPPY TRACK READ t,address[,s]`, `FLOPPY TRACK WRITE t,address[,s]`,
    `FLOPPY TRACK FORMAT t[,s]`. Built by `node tools/xbuild.js` from `src/x/floppy.asm`.
  - **DATA's tables**: `DATA FETCH`, `DATA FIND` and `DATA NEXT` read two read-only tables:
    - `"ROM:"`: every ROM fitted (ROM numbers 0 to 251). Fields: number, name$, kind$ (F
      foreground, B background, X extension), version$.
    - `"CAT:"`: the current drive's files, read without showing anything. Fields: name$, size
      in K.
    - `DATA FIND "t:",0[,r]` goes to the first record (r = 1, or 0 if there is none).
      `DATA NEXT "t:",0[,r[,step]]` goes to the next (step -1: the one before); r = its number,
      or 0 past the end. `DATA FETCH "t:",n,variables...` reads record n's fields (n = 0: the
      record FIND or NEXT is at); fewer variables than fields is allowed. Past the last
      record is EOF met.
    - `CAT:` is read from the disc by FIND, and again by itself if a file has been read since.
    - A DATA line whose first item is the word FETCH, FIND or NEXT is now one of these
      commands, as CLEAR, LOAD, SAVE, DELETE, COPY and RENAME already were.
    - `examples/tables`, `examples/floppy`; `node tools/xtest.js` tests all of it.
  - ROM D's check (is ROM D there) moved from ROM B to ROM A, for room in ROM B.
- **Added (2026-12-07): `MEMORY NEW`, and the windows' kept background.**
  - **`MEMORY NEW`** goes back to one memory slot with all the memory, as at start-up: the other
    slots are forgotten (their programs and screens with them) and the data memory is emptied.
    This slot's program and variables stay. Only from slot 1 (Improper argument in another).
    `MEMORY USING k` works again after it, so the memory can be shared out again without a
    reset.
  - **MODE 9: the front window's background is kept in R:**, so moving or erasing it draws
    nothing else again (`docs/GUI.md`).
  - **Leaving MODE 9** removes its entries from the data memory, so `MEMORY USING` isn't
    refused (Data memory in use) after a windows program. A Break waiting for CONT keeps them.
  - ROM B has 30 bytes left, ROM C 4,700, ROM D 5,179.
- **Changed (2026-12-07): `RUN "file",n`, SPRITE ANIMATE, and &E9 as a prefix.**
  - **`RUN "file",n`** runs the file in memory slot n (1 to k): the slot's program and variables
    are replaced by it. This slot stops there, as at `MEMORY SWAP`, and goes on from the next
    statement when something swaps back to it. So one program can start sections in other slots
    and they can hand control round with `MEMORY SWAP n`, each keeping its own variables, screen
    and windows. It works to a slot that has never run, too. To this slot it is plain
    `RUN "file"`. Improper argument for a slot past k, or without ROM C. `examples/slots`.
  - **ANIMATE is now `SPRITE ANIMATE`** (a word after SPRITE, no token of its own). A program
    typed in or loaded from ASCII needs the word changed; one saved tokenised still runs.
  - **&E9 is free again as the prefix of a second set of words** (see "New statement
    tokens").
  - **`TIME$`** (&E9 &80, ROM D), the set's first word: the time of day from a SYMBiFACE II's
    clock as "HH:MM:SS", always in 24 hours whichever way the clock is set (BCD or binary, 12
    or 24 hours). An empty string with no clock, so `IF TIME$>"" THEN` tells whether there is
    one. TIME (the 300ths since switch-on) is as it was. `time$` can no longer be a variable.
  - A number after a string in a statement is no longer taken for a line number by the
    tokeniser (`RUN "file",2`).
- **Fixed (2026-12-07): the first swap to a slot isn't seen either.** A slot that hadn't run
  showed the old slot's picture for a few frames before its own MODE 2. The old picture is now
  cleared and the inks kept at the border's colour until the new slot sets its own.
- **Fixed (2026-12-07): CONT after a direct command's Break or error.** Breaking a LIST (or any
  direct command), or an error in one, used to make CONT "Cannot CONTinue". They leave CONT as
  it was now, as BASIC 1.1 does: Break a program, LIST, Escape out of the listing, CONT.
- **MODE 9: windows and controls (2026-12-07).** `docs/GUI.md` has it all.
  - `WINDOW NEW id,kind,parent,x,y,w,h[,"text"]` makes a window, button, tick box, label or
    field; `WINDOW WRITE` changes its text or value; `WINDOW READ` reads them back;
    `WINDOW INPUT v[,b]` waits for the user to pick something with the pointer (cursor keys,
    COPY, CONTROL + COPY); `WINDOW ERASE id` takes it away.
  - The display draws and works everything; the program only says what there is. Each
    statement is a record of a few bytes (the protocol for a display on another machine).
  - ESC breaks; `CONT` (or `MODE 9` typed) puts the screen back. The objects are in `R:GUI`.
  - `GRAPHICS READ` also takes `"R:tag"` and `"S:tag"`; `GRAPHICS FILL` on whole cells is fast.
  - Mice work the pointer with nothing to set: a SYMBiFACE II's PS/2 mouse and a MultiPlay's
    two ports, whichever moves.
  - Drop-down menus (kinds 11 and 12), windows that overlap in an order, come to the front
    when pressed and move by their title bars; CONTROL + 1 to 8 works inside `WINDOW INPUT`.
  - ROM D: 5,975 bytes left. ROM B: 59. `examples/gui/WINDOWS.BAS`.
- **MODE 9, the GUI's mode: the first part (2026-12-07).** `docs/GUI.md` has the design and
  what's built.
  - `MODE 9` is mode 2's screen, for the GUI.
  - `GRAPHICS FRAME x,y,w,h`, `GRAPHICS FILL x,y,w,h` and `GRAPHICS ROUND x,y,r` draw an
    outlined box, a filled box and a circle, in any mode, in the graphics pen.
  - `GRAPHICS READ "file"` draws a screen from a text file of the VDU protocol's lines (the
    word form or the letter form), from the current drive or `PI:`.
  - They're in ROM D (1.3K of it; 10,107 bytes are left there). `examples/gui` shows them.
- **Memory slots, tidied (2026-12-06).**
  - **No `*Break*` at a hot key.** CONTROL + 1 to k at Ready used to end the line editor with
    Escape, which put `*Break*` on the screen before the swap and gave up the line being typed.
    Now nothing is shown, and the half-typed line is back in the editor when the slot returns.
    It uses KEY 28 (expansion token &9C) while Ready reads a line.
  - **The swap isn't seen.** The screen is blanked to the border's colour for the copy, so the
    other slot's picture no longer wipes in, or shows for a moment in the old slot's mode,
    colours or position.
  - A new test, SLOTKEY5.
- **ZOSCII (2026-12-05, ROM D): KEY and DATA have network words.** `KEY SWAP`, `KEY CHAIN`,
  `KEY RESTORE`, `KEY LOAD`, `KEY SAVE`, `KEY LIST`, `KEY DELETE`, `KEY READ`, `KEY WRITE`,
  `DATA READ` and `DATA WRITE`: all in `docs/ZOSCII.md`.
  - Their error is **38**, with its own text each time (`ERR` is 38; the text is what's shown).
  - `DATA READ "..."` and `DATA WRITE "..."` as the first thing in a DATA line are now commands,
    as DATA LOAD and the rest already are (a DATA list that starts with the bare word READ or
    WRITE needs it in quotes).
  - `KEY n,"text"` and `KEY DEF` are as they were.
- **Fixed (2026-12-05): PRINT #9 put a line end in after 255 characters.** A file's line is as
  long as what's printed, as in BASIC 1.1 (so is the printer's with WIDTH 255): 600 characters
  printed to a file are 600 bytes.
- **PEEK(address, 1) and POKE address, value, 1** read and write the second 64K by its own
  address (0-&FFFF). Without the third parameter (or with 0) they work on main RAM, as before:
  for &4000-&7FFF, main RAM is put in the window for the moment.
- **CALL** runs with main RAM in the window. So do `|commands` (RSXs).
- **LOAD of a binary file** goes into main RAM. LOAD of a BASIC program goes into the program's
  blocks.
- **LOAD, RUN "file" and SAVE of a tokenised program** go in one go (CAS IN DIRECT / CAS OUT
  DIRECT), as BASIC 1.1 does: a program up to 16K straight into, or out of, the program's first
  block; a bigger one (LOAD) into the variables' space first (its lines then put in the blocks).
  MERGE, CHAIN and ASCII files are read a byte at a time (CHAIN keeps the variables).
- **RUN "file" on a binary** works as in BASIC 1.1: main RAM goes back in the window, then the
  firmware's MC BOOT PROGRAM shuts everything down (sound, events, the ROMs), a small loader
  (in BASIC's workspace at &AC24, just above the disc ROM's RAM, so no file can load across
  it; the stack area from &BE80 is left alone, as programs keep things there over a reset)
  loads the file, and MC START PROGRAM resets the
  machine and starts it, ROMs off. If the load fails, BASIC starts again.
- **CODEMEM** (token &FF &4A) is the free program space in bytes.
- **STOREMEM** (token &FF &4B) is R:'s free space in K (0 with no R: drive).
- **SPRITEMEM** (token &FF &4C) is S:'s free space in K (0 with no S: drive).
- **CHAIN and CHAIN MERGE** replace or merge the program and keep the variables. Nothing moves:
  the variables don't share space with the program.
- **The store (the data memory):** every 64K bank above the program's, up to 4032K with a
  4MB expansion (448K on a 576K machine), kept as tagged data. A reset makes it empty. When
  there is one, the sign-on's memory line says how much is free
  (`... and 432K Data Memory Available.`).
  - **STOREMEM** (token &FF &4B) is R:'s free K, **SPRITEMEM** (&FF &4C) S:'s.
  - **Two drives:** R: for data (always there with an expansion: the store less S:), and with
    `GRAPHICS USING d,s` an S: drive of s K for compiled sprites (page 3 of the first s/16 of
    banks 1-7: 112K at most, on 512K or more).
  - **A 128K machine** has a small store when GRAPHICS USING gives it blocks of the second
    64K: S: in block 7, R: in the blocks below.
  - **DATA's own commands** look after it, every tag naming its drive: `DATA` (the list),
    `DATA CLEAR "R:"`, `DATA LOAD "R:tag","file"`, `DATA SAVE "R:tag","file"`,
    `DATA DELETE "S:tag"`, `DATA COPY "R:from","S:to"`, `DATA RENAME "R:old","R:new"`.
  - BASIC5's own errors are 33 Tag not found, 34 Tag already exists, 35 Data memory full and
    37 Data memory in use (and 36 END IF missing, for block IF).
  - All of it is in `docs/STORE.md`.
- **TYPE "file"[, range][, #stream]** (token &E2, a new statement) shows an ASCII file's text
  straight from the disc or tape, leaving the program and variables alone.
  - The range is the file's own line numbers, from 1: `n`, `n-m`, `-m` or `n-`, as LIST's.
  - The text goes to the stream given (`TYPE "notes.txt",10-20,#1`), as LIST's does.
  - A CR, an LF or a CR LF ends a line, and a &1A or the file's end ends the file. TAB becomes
    a space; other control characters aren't sent.
  - A file with a non-ASCII header (a tokenised program, a binary) is a File type error.
  - Escape pauses, and a second Escape breaks.
  - TYPE is a keyword now, so `type` can't be a variable name in a typed-in or ASCII-loaded
    program.
- **Block IF:** `IF cond THEN` with nothing after THEN starts a block, ended by `END IF` on a
  line of its own. Any number of `ELSE IF cond THEN` lines and one `ELSE` line can come
  between, each on a line of its own. Blocks nest.

  ```
  10 IF a=1 THEN
  20   PRINT "one"
  30 ELSE IF a=2 THEN
  40   PRINT "two"
  50 ELSE
  60   PRINT "other"
  70 END IF
  ```

  - **A false condition** skips forward to the block's next ELSE IF (and tries its condition),
    ELSE (the lines after it run) or END IF. Nested blocks are counted on the way.
  - **Running into the block's own ELSE IF or ELSE** (a branch has been taken) skips to its
    END IF. END IF itself does nothing.
  - **Nothing is kept on a stack,** so a GOTO out of a block, or an error in one, leaves
    nothing behind.
  - **How a line is read while skipping:**
    - A line opens a block when its last item is THEN.
    - An ELSE, ELSE IF or END IF counts when it's the line's first statement. ELSE in a
      one-line IF works as before.
  - **No new tokens:** these are all existing ones (IF, THEN, ELSE, END), so LIST shows them as
    keywords. `END` on its own is still END.
  - **Errors:** an END IF that isn't there gives `END IF missing` (error 36, BASIC5's own).
  - **Direct mode:** a block IF typed as a direct command does nothing when false, since there
    are no lines to skip.
- **Implied RSXs:** a statement that's a plain name (no `%`, `$` or `!`) with no `=` or `(`
  after it would be a Syntax error in BASIC 1.1. In BASIC5 it calls the RSX of that name, if
  there is one.
  - `dir` is `|DIR`, and `ren "new.bas","old.bas"` is `|REN,"new.bas","old.bas"` (no comma
    needed before the first parameter). `era,"x"` and a name on its own work too.
  - With no such RSX it's still Syntax error.
  - LET, and anything with `=` or `(`, is an assignment as before.
  - Nothing new is stored: the line is a name and its parameters, so LIST shows it as typed and
    BASIC 1.1 loads it (and gives its Syntax error).
  - Names that are keywords (`|MODE`, `|CLS`) still need the `|`.
- **New statement tokens: &E9 is the prefix of a second set.** Every one-byte token is in use.
  `&E9 nn` is a statement of the second set (nn from &80 up, so the old one-byte ANIMATE, a bare
  &E9, is still told apart), and `&E9 &E9` is kept as the way into a third. The tokeniser, LIST,
  the abbreviations and the code that steps over a statement all know the prefix. Its first
  word is `TIME$` (&E9 &80, a function). A word is added as a line `E9:nn NAME` in
  `tools/keywords.txt` and its entry in ROM A (`_exec_ext` a statement, `_primary_ext` a
  function). Compound words built from existing tokens (DATA LOAD, GRAPHICS USING 1) and
  implied RSXs still come first.
- **The second screen and the memory's layout: `GRAPHICS USING d[,s[,r]]`.** Normally
  everything is drawn on, and shown from, &C000.
  - **The program's blocks** are 1, 4, 5, 6, 7, in that order, less block 1 for the second
    screen and less the blocks the store takes from the end.
  - **d = 1** takes block 1 for a second screen. The blocks the program is using move up one
    (16K at a time, through the 4K of file buffers, or 256 bytes at a time through a line
    buffer while a file is open): about a second for 64K. CODEMEM counts 16K less.
    Block 1 is then cleared (it held program lines), so the second screen starts blank.
  - **d = 0** gives block 1 back (a STOP first), and the blocks move back down.
  - **Moving keeps BASIC5's own block numbers,** so a running program carries on: line 10 can
    be `GRAPHICS USING 1` even though line 10 is in block 1.
  - **s and r** are the sizes in K of the data memory's S: and R: drives: multiples of 16
    (Improper argument if not), Memory full if there isn't that much (a program can ask for
    any amount). Left out, they stay as they are.
    - **With an expansion** s is S:'s size: page 3 of the first s/16 of banks 1-7 (112K at
      most, 16K for each of them fitted). R: is always there: the rest of the store (r isn't
      used). S: changes size only while it's empty, and its new pages must hold none of R:'s
      data (Data memory in use). See `docs/STORE.md`.
    - **On a 128K machine** they're taken from the end. S: is block 7 (s: 0 or 16), R: the
      blocks below it (r: 0, 16, 32, 48 or 64; s + r 64 at most). The first 1K of block 7 is the
      small store's directory, so the drive there has 15K. Changing s or r makes the store
      again: what it had is lost.
  - **The program on a 128K machine:**

    | d | s | r | S: | R: | the program's blocks | CODEMEM |
    |---|---|---|---|---|---|---|
    | 0 | 0 | 0 | | | 1, 4, 5, 6, 7 | 80K |
    | 0 | 0 | 16 | | 7 | 1, 4, 5, 6 | 64K |
    | 0 | 16 | 0 | 7 | | 1, 4, 5, 6 | 64K |
    | 0 | 16 | 16 | 7 | 6 | 1, 4, 5 | 48K |
    | 0 | 16 | 32 | 7 | 5, 6 | 1, 4 | 32K |
    | 0 | 16 | 48 | 7 | 4, 5, 6 | 1 | 16K |
    | 0 | 0 | 64 | | 4, 5, 6, 7 | 1 | 16K |
    | 1 | 0 | 0 | | | 4, 5, 6, 7 | 64K |
    | 1 | 16 | 32 | 7 | 5, 6 | 4 | 16K |

    The other mixes follow the same rule. With d = 1 and all of blocks 4-7 given away, there's
    no program left: Memory full.
  - **The program must fit** in the blocks it keeps. If it doesn't, a direct command packs
    its lines down first; it's Memory full if it still doesn't fit, or if a running program
    doesn't (its lines can't be packed under it). Nothing changes when it's Memory full.
  - **Errors:** d not 0 or 1, or on a 128K machine s not 0 or 16, or r not 0-64 in 16s, or
    s + r over 64: Improper argument.
  - **GRAPHICS START** shows &C000 and draws (text and graphics) on &4000. It needs USING 1
    (Improper argument if not).
  - **GRAPHICS STOP** shows and draws on &C000.
  - **GRAPHICS SWAP** waits for the frame flyback, then shows the screen being drawn on and
    draws on the other. It needs a START (Improper argument if not).
  - USING, STOP and SWAP are existing tokens. START is stored as a name, so LIST shows it as
    typed.
  - An error message, and Ready, does a STOP first, so they're seen.
  - Both screens share the firmware's one text cursor and scroll offset: a CLS on one moves
    the cursor for both, and scrolling text moves both.
  - BASIC5 does the firmware's drawing with main RAM at &4000 (printing, CLS, CLG, MODE, PLOT,
    DRAW, MOVE, FILL, TEST, COPYCHR$ and the cursor), so drawing on &4000 reaches the second
    screen. The program's block, which is in that window while it runs, is never drawn on.
    A machine code routine that draws on &4000 itself (a CALL) gets main RAM there too, as it
    always has.
- **NEW** in a direct command carries on with the rest of the line (`new:load"x"` works).
- **A program that switches RAM banks itself** (OUT &7F00,&C4 and the like) will crash BASIC5,
  because the program itself is in those banks.

- **Fixed (2026-12-01; each with a regression test where it says):**
  - `ON ERROR GOTO 0` with more statements after it on the line (it lost its place: Syntax
    error), and in an error handler (the error is reported at its own line). ONERROR.
  - A comment (`'` or REM) with a `|` in it: the next line was skipped. REMBAR.
  - An ASCII program line over 255 characters is "Line too long" (it was cut short).
  - With UniDOS, a file command in a program (LOAD of a binary file, OPENOUT, CLOSEOUT, PRINT #9
    and the rest) could end the program: UniDOS leaves main RAM in the window the program runs
    in. The program's block is put back after each file call.
- **Added (2026-12-04): BASIC5 on a 6128 Plus cartridge, with no ROM board (ROM A).**
  - On a cartridge, logical ROMs 0-127 are all page 1 (7 is page 3, AMSDOS), so the ROM
    after ROM A is ROM A again. **ROM A's start-up** (cart_fix) looks: when ROM B isn't the
    ROM after it, but cartridge page 5 (ROM &85) is ROM B, ROM A goes on from its copy in
    page 4 (it selects ROM &84 and carries on in the same code there). BASIC5 finds its ROMs
    from its own number, so B is &85, C &86 and D &87, and the firmware's far calls back to BASIC5
    (events, Break) go to &84. Anywhere else (a ROM board, or a cartridge that isn't laid out
    so) nothing changes.
  - **`node tools/mkcpr.js OUT.cpr --sys=SYSTEM.cpr [--os=FILE]`** makes the cartridge from a
    system cartridge: page 0 its firmware (or `--os`, e.g. `lowrom/build/lowrom.rom`), 1 ROM A, 2 as
    it was, 3 its AMSDOS, 4 ROM A, 5 ROM B, 6 ROM C, 7 ROM D. With `--os` and no `--sys` it has no
    Amstrad code in it at all (and so no AMSDOS): `build/basic5.cpr` is that, with the new
    lower ROM (lowrom/docs/LOWROM.md).
  - The regression runs on a cartridge with `--cart=FILE.cpr` (no ROM arguments): with the
    Amstrad firmware all but TOOLS5 pass (its ROM list shows slots 0-15, and BASIC5's ROMs B
    and C are &85 and &86 there).
- **Added (2026-12-03, night): the typed-line history (ROM C).** HIST5.
  - At Ready, **CONTROL+<** puts the line before into the line being typed, **CONTROL+>** the
    one after; past the newest is an empty line, past the oldest stays on the oldest. The
    cursor goes to the end of the line brought back, so it can be added to or edited, and
    Return runs it as typed.
  - **Only direct commands go in:** not a line starting with a line number, not an empty line,
    and not the same line as the newest one again. A line that Escape ends isn't kept.
  - **512 bytes, in front of the program:** at &4008-&4207 of the program's first block (block
    1, or 4 with GRAPHICS USING 1; each slot's own), after the slot's record. The first block's
    lines start at &4208 (BLK0_LO); the other blocks' still at &4008. CODEMEM is 512 less (the sign-on says 79K); the expected results with the figures
    have the new ones. A program on disc is the same as before (BASIC 1.1's), the history
    isn't in it. The oldest lines go when a new one doesn't fit.
  - **It goes with the slot's program:** kept over MEMORY SWAP, MEMORY SAVE and a reset that
    keeps the program; emptied when a reset doesn't keep it (Escape held, or no valid
    program) and by a cold start.
  - **Only while Ready reads a line** (and AUTO's lines): CONTROL with , and . give the
    expansion tokens &9E and &9D then, each a mark and Return; their own translations are put
    back after. INPUT, LINE INPUT and EDIT don't have it.
  - Without ROM C, Ready reads a line as before (no history).
- **Changed (2026-12-03, evening): checkpoints, and what a reset keeps.**
  - **Each program block's lines start at &4008** (BLK_LO), not &4000: its first 8 bytes are
    kept for the memory slots' record. The program has 8 bytes less in each block (CODEMEM 40
    less with 5 blocks); BIG, GFXBUF5, STORE5 and USING128's expected results have the new
    figures. LOAD and SAVE of a program up to a block's size still go in one go, from &4008.
  - **The record:** 8 bytes at the start of each slot's first bank (its program bank, page 0,
    &4000): "B5", k, the banks each slot has, the slots that have run, the slot running, that
    slot's second screen (GRAPHICS USING 1), a check. All but the second screen are the same in
    every slot. They're written at MEMORY USING, at every swap, MEMORY SAVE and GRAPHICS USING.
    MEMORY USING clears the records at every other place a slot could start.
  - **A reset** (with ROM C) reads the records. For k = 2, 4 and 8 it looks at where each slot
    would start; the k most of them agree on wins (so one damaged slot is outvoted). With no
    such k, slot 2's record on its own; then slot 1's with one slot; with none, it's as after a
    power-off (a power-off leaves no records that agree). With records:
    - the memory slots are kept, and the hot keys work again;
    - the slot that was running starts again (it's slot 1 unless you were in another), with
      its store emptied, as before;
    - its program is kept, if it's whole: every line's length, its 0 at the end, its number
      above the last, each block ending properly. A program that was under a second screen has
      its blocks moved back down (start-up has no second screen). Otherwise NEW.
    - **A number held** (1 to k) through the reset: that slot, if it has run, is copied over
      the one running (its program bank, its store's pages in use and its backup bank), and the
      one running goes on as that slot was when it was last swapped out or saved. It's the
      way back to a checkpoint after a crash. The slot copied stays as it was, so it can be put
      back again.
    - **Escape held** through the reset: nothing is kept (as after a power-off), and the other
      slots' records are cleared.
    - The keys are read from the keyboard itself (through the PPI), after waiting for two of the
      firmware's scans: the firmware doesn't see a key held through a reset as held.
  - **`MEMORY SAVE n[,v]`** copies this slot over slot n (1 to k, not this one: Improper
    argument): its main RAM into slot n's backup bank, then its program bank and the pages of
    its store that are in use (its store's FAT says which; the rest are free in the copy too).
    Slot n is then a checkpoint: `MEMORY SWAP n` (or CONTROL + n) goes on from just after the
    MEMORY SAVE, with everything as it was then. v, a numeric variable, is 0 here after the
    save and 1 in the copy when it goes on, so a program can tell which it is. The copy is made
    slot n's (its slot number, its banks; with slots of under 8 banks its VDP is closed, since
    its pages were the other slot's). It takes about a second with an empty store, more with
    data in it (each 16K page in use about 0.2 s).
  - **Fixed:** BASIC5's VDP closed or stopped (at a swap) while its flyback event was waiting
    in the firmware's queue left it there, and setting the event up again broke the queue: the
    keyboard stopped (after MEMORY SAVE with the sprites example running). The event is now
    taken out of the queue too, in VDP close as well.
  - **Tests:** RESET5 (a reset keeping the program; Escape; MEMORY SAVE and v; a reset in slot 2;
    2 held at a reset). Without ROM C the suite passes but for TOOLS5, MEMSLOT5, RESET5 and
    USING128's line after its reset (no program is kept without ROM C).
- **Changed (2026-12-03, later): the toolkit commands and the memory slots.**
  - **Abbreviations:** a keyword's first letters and a dot: `P."hi"` is PRINT "hi", `L.` LIST,
    `G.30` GOTO 30, `GOS.100` GOSUB 100, `E.` END, `RET.` RETURN. The dot is stored as a space,
    so LIST shows `GOTO 30` (typed in again it's the same line). Which keyword: the first of
    PRINT LIST GOTO GOSUB RUN INPUT LOAD SAVE NEXT RETURN RENUM DELETE END EDIT CLS MODE LOCATE
    INK PAPER PEN BORDER CAT DATA READ RESTORE FOR THEN ELSE STOP CONT DIM POKE CALL AUTO NEW
    SOUND DRAW MOVE PLOT WINDOW WHILE WEND MERGE CHAIN SPRITE GRAPHICS MEMORY that starts with
    the letters, else the first statement that does, else the first function. A letter after
    the dot makes it a name (`A.B` is a variable, as in BASIC 1.1).
  - **BASIC5's own commands** (ROM C), typed as implied RSXs (`FIND "x"`) or with a bar
    (`|FIND,"x"`). They're found before the ROMs' RSXs. They use TOKBUF (a direct command runs
    from it), so they end at Ready, as RENUM does:
    - `FIND "text"[,from[,to]]` lists the lines whose text, as LIST shows it, has the text in
      it: as typed, or as LIST would show it typed in a line (`FIND "print"` finds PRINT, and
      print in a string or a REM).
    - `REPLACE "old","new"[,from[,to]]`: in each line's listing, old (as typed, or as LIST
      shows it) becomes new, and the line is typed in again; each line changed is listed. A
      line too long to edit (255 characters) is left as it is. Line too long if the new text
      is. The variables are cleared.
    - `XREF` lists every line number the program names (GOTO, GOSUB, THEN, ELSE, RESTORE,
      RESUME...) with the lines that name it (a `?` after one that isn't there), then every
      variable (in capitals, with its % $ or !) with the lines it's in. It works in the free
      space between the variables and the strings: Memory full if there isn't room.
    - `LCOPY from,to,new[,step]` copies the lines from to to as new, new+step... (step 10 if
      left out); in the copies, a line number that names a line copied names its copy.
      `LMOVE from,to,new[,step]` moves them, and every line number in the program that names a
      line moved names it where it went. The new numbers' range must have no lines in it
      (Improper argument), and they mustn't pass 65535. The variables are cleared.
    - `RSX` lists every ROM fitted (0-15): its number, F (foreground), B (background) or X
      (extension), its name and version, then its `|commands` (names that start with a control
      character are hidden ones, and aren't shown).
  - **`MEMORY`** on its own: the memory line (as at start-up), `Memory slot n of k` with slots,
    then the memory's map. Its first line is main RAM's four 16K blocks, then one character for
    each 16K page of the banks fitted, 64 to a line (bank 0, the second 64K, first: up to 4
    lines with 4MB):
    - V variables and BASIC5's own, P the program's, D a screen;
    - R and S the store's R: and S: pages (r and s with nothing in them), * the store's own
      page (its directory);
    - B a slot's backup bank, 1-8 another slot's banks, - not in use, . not fitted.
  - **Memory slots:** `MEMORY USING k` (k = 1, 2, 4 or 8) makes k BASIC5s, each with its own
    program, variables, screen, store and VDP. The banks (without a gap from bank 0) are shared
    out: each slot has n of them (the banks / k, down to a power of 2): its program bank
    first, its store, then its backup bank last. 4MB in 8: 512K each (a 384K store); 576K in 2:
    256K each (a 128K store); 576K in 4: 128K each (no store).
    - Only while slot 1 is the only one that has run (Improper argument after), and with the
      store empty (Data memory in use). Memory full if a slot wouldn't have 2 banks; a 128K
      machine has only 1. The store is made empty for its new size.
    - `MEMORY SWAP n[,then]` goes to slot n: this slot's main RAM (all 64K) goes into its
      backup bank and slot n's comes back from its own, and slot n goes on from where it was
      swapped out (at Ready, in the middle of a program, or after its own MEMORY SWAP). A slot
      that hasn't run starts afresh (`BASIC 5.0 memory slot n`, MODE 2, no program, its store
      empty; the firmware's settings, KEY and so on, are the slot's it came from). then: 0
      (the default) nothing more, 1 slot n RUNs its program, 2 it CONTinues. Improper argument
      for a slot past k; to this slot it does nothing.
    - `MEMORY COPY source,destination` copies a whole slot over another, from any slot: its
      program, the pages of its data memory that are in use, and its main RAM as it was last
      saved or left. Neither has to be the slot being used. From this slot it is
      `MEMORY SAVE destination`. To this slot, this slot goes on as the source was left. The
      source must have run and the two must differ (Improper argument); the destination can't
      have fewer banks than the source (Memory full; `MEMORY SAVE n` checks that too). A
      smaller slot copied over a bigger one keeps the smaller one's data memory size.
    - **CONTROL + this slot's own number** goes back to the slot's last save (CONTROL+9,
      `MEMORY SAVE` with no slot, or when the slot was last left), whatever has been done
      since. With no save yet the border flashes red.
    - **CONTROL + 1 to k** does the same as `MEMORY SWAP n`, at Ready or while a program runs
      (between its statements). At Ready nothing is shown and the line being typed is kept:
      it is in the editor again, as it was, when the slot comes back. (While Ready reads a line,
      CONTROL with the keys 1 to k gives expansion token &9C, KEY 28: a mark and Return, as the
      history's keys do. In INPUT and LINE INPUT they are Escape. The keys go back as they were
      with `MEMORY USING 1`.)
    - The swap isn't seen: at the frame flyback every pen is given the border's colour, the
      copy is made and the other slot's mode and screen are set, and its inks go out at the next
      flyback, so its picture appears whole.
    - At a swap BASIC5's VDP stops and the ASIC's hardware sprites go off; when the slot comes
      back they go on again from where they were. Sound is held, and goes on when the slot
      comes back. A program that's waiting at an INPUT when CONTROL + n is pressed gets the
      Escape (Break).
    - Each slot's program bank and banks 1-7 are seen through its own port (&7F less its first
      bank / 8), as are the VDP's runner and the compiled sprites in S:.
  - **ROM C** has the toolkit commands, MEMORY's map and the slots. Start-up looks for it
    (`romc_ok`); without it those are Improper argument (FIND and the rest are looked for as
    RSXs) and everything else works as before. The regression tests run with all three (ROM C
    goes in the slot after ROM B's).
  - **Tests:** TOOLS5 (abbreviations, RSX, FIND, REPLACE, XREF, LCOPY, LMOVE and their errors)
    and MEMSLOT5 (MEMORY's map, MEMORY USING / SWAP, the hot keys). DATA5 now waits for its
    program's output (until `free on R:`) rather than a fixed 300 frames: the run finished about
    10 frames later than before (the window was a few frames wide), and its expected screen is
    taken a little later.
- **Changed (2026-12-03):**
  - **Sprites are compiled ahead of time:** SPRCOMP (`sprcomp/`, NTC BASIC, on its own disc)
    makes NAME.SC0 / SC1 / SC2 from NAME.SPR, one for each screen mode; `tools/sprcomp.js` is
    the same compiler for building discs. DATA LOAD puts them in S:, and SPRITE USE finds them
    there. ROM C's own compiler is gone (1.2K less), and with it the second or so each image's
    first USE took: the sprites example starts in 1.1 s after its key, not 6.3. The layout is
    `docs/SPRITES.md`. SPRCOMP's output, the JS compiler's and ROM C's old one are the same
    byte for byte (all six example images, modes 0, 1 and 2; ROM C couldn't make the ball in
    mode 2 at all: its size estimate went past 16K, the real size is 12K).
  - The compiled sprites stay in S: over GRAPHICS (it replaces only its table) and UNUSE.
  - A USE name with no dot has no extension (it was .SPR): `SPRITE USE 1,"ball"` is S:BALL.
  - The sprites example and the C5 / SPEED tests load .SC0 / .SC1 files into S:.
- **Changed (2026-12-02, later):**
  - `GRAPHICS USING d,s,r`: s and r are sizes in K on every machine, multiples of 16 (Improper
    argument if not), Memory full when there isn't that much (on a 128K machine too: it was
    Improper argument). With an expansion, s K of S: is page 3 of the first s/16 of banks 1-7
    (112K at most); R: is always there, the rest of the store. `GRAPHICS USING 1,1` is now
    Improper argument: `GRAPHICS USING 1,112` is what it did. Tests SDRIVE5, SILICON5 and
    USING128 changed to match.
  - ROM C: the main RAM's config (&C0) goes in before the ASIC's registers are switched in at
    &4000. With the sprite table's expansion page there, a real Plus with an external
    expansion can let the expansion's RAM answer instead of the ASIC (the hardware sprites'
    writes corrupted the table, and the program crashed).
  - ROM C's crashes (at random, after a reset, after Q and RUN, after Escape and something
    typed): its drawing runner lives in MOVEBUF, which VAL, |commands' parameters, DATA LOAD
    and line editing also write, from its start. Only the runner's last 8 bytes were checked
    before a draw, so a runner written over at its start went unnoticed and the draw jumped
    into it. Its first 8 bytes are checked too now, and a reset marks it as gone.
  - RUN, NEW, LOAD, MERGE and MODE close BASIC5's VDP (its flyback event off): a new program,
    or a screen in another mode, never has the old sprites still being drawn into it. A reset
    has it off too. (Escape and END leave it open, for CONT.)
  - GRAPHICS USING 1 clears block 1 as it becomes the second screen. It kept the program's
    lines that had just moved out of it, and they showed on every other frame when double
    buffered (D in the demo).
  - `examples/sprites`: waits for a key after the keys are shown; the balls are slower (about
    1 pixel a frame: at 2.5-3.5 they jumped 10 pixels and more between the CPC's drawing
    steps); `GRAPHICS USING 1,112` before the install.
- **Changed (2026-12-02):**
  - ROM C: BASIC5's own VDP for the CPC's screen (compiled sprites) and the Plus's ASIC
    (hardware sprites), with the same SPRITE keywords as the Pi's. GRAPHICS "cpc", "asic",
    "asic soft".
  - SPRITE SPEED (autonomous movement) and SPRITE STAMP (a sprite's frame drawn into the
    picture), on all the VDPs (the Pi's too: opcodes &1F and &0A).
  - LOAD, RUN "file" and SAVE of a tokenised program in one go (CAS IN DIRECT / CAS OUT
    DIRECT), as BASIC 1.1 does.
  - A FOR loop that runs no times (`FOR i=1 TO 0:...:NEXT`) went wrong ("NEXT missing"): it
    goes on after its NEXT now. Test FORSKIP.
  - `examples/sprites`: one program through all of it, on any of the displays.
  - ROM C faster:
    - **Autonomous sprites move at their SPEED.** The flyback step counted only the frames
      since the last step ended, so time spent drawing was lost: they went at a third or less
      of their speed. It now counts from where the last count left off, and moves each sprite
      by all those frames at once.
    - **A flyback that comes while a step runs is let go.** The statements get the rest of
      that frame.
    - **Double buffered, the step doesn't wait for the flyback:** the screen it drew is shown
      from the next frame, and the next step waits for that.
    - **The compiled code goes back and forth along the rows,** with the line step inline. It
      no longer does PUSH/POP and a CALL on every row; the call is only past a character row.
    - **Each sprite's record keeps what drawing and moving it need:** its frame's code
      offsets, shift, mode and limits. A step only reads the image's page when the frame
      changes.
    - **The screen address is worked out in ROM C,** not through SCR DOT POSITION.
    - **A hardware sprite's frame goes straight from S: into the ASIC** when it changes.
    - **ROM B holds each opcode's bytes until it's whole,** then makes one call to ROM C (it
      was a call through the gate for every byte).
  - **Arrays faster:** an element's address took two 16-step multiplications. The
    multiplication now stops when the multiplier's bits run out (an index of 0, a size of 2 or
    5).
  - **Fixed:** SPRITE HITS on BASIC5's own VDP gave a count with a wrong high byte (1284 for
    4).
  - **Stamps:**
    - At a byte's start, a stamp runs compiled code of its own, made with the sprite's: `LD
      (HL),n` for a byte it fills, a mask for the rest. Elsewhere VSTAMP reads the sprite's XOR
      code as data. Same pixels as before (checked).
    - A 16 x 16 tile is about 3 ms. 110 of them as a wall: 0.37 s (1.6 s before).
    - STAMP takes the drawn sprites off and leaves them for the next SPRITE ANIMATE or flyback step
      to draw.
    - STAMP works on hidden sprites too. An animated lantern is a hidden sprite stamped again.
  - **New SPRITE keywords:** AREA (0B) and HOME (22), on every VDP.
  - **A hit rule that doesn't pass (+128):** autonomous sprites now bounce off each other
    (both turn round); others go back as before.
  - **Pi:**
    - A STAMP's bitmap goes to the page with the next frame, once, not with every stamp.
    - A VDP display opened again starts with no bitmap.
  - **Fixed, ROM C (from the 0439 build):**
    - USE wrote a sprite's animation count while its image's page was in the window. That
      corrupted the image's compiled code once images were in another page than the table,
      which crashed.
  - **Examples:** `examples/sprites` is now one level screen with wall, platforms and lanterns,
    all stamps, with its build time shown. In it:
    - autonomous balls (16 hardware on the Plus and the Pi, 8 software);
    - the man (the arrow keys);
    - two rocks that HOME on him.
    - Keys: M, H, S switch groups; SPACE the next screen (Sprites, Player hits, Bounce off,
      Near checks); D double buffering. New TILE.SPR and LAMP.SPR.
  - **Tests:** FILES, DATA5 and IMPLIED5's expected results now include FORSKIP.BAS on the
    test disc. They failed in the 0439 build because of it.
- **Changed (2026-12-01):**
  - `GRAPHICS USING d[,s[,r]]`: r turns R: on or off with an expansion; on a 128K machine s
    and r are sizes in K, taken from blocks 7, 6, 5 and 4 for a small store. USING128.
  - The program's blocks are used in the order 1, 4, 5, 6, 7 (block 1 was last). The second
    screen moves the blocks in use up one, and back down.
  - SPRITEMEM (&FF &4C): S:'s free K.
  - cyborgpi moved here from NTC: `streamer/`, beside `src`. (2026-12-03: it has moved again, to
    Cyborg Pi's `clients/unidos`, and its ROM is `cyborgpi.rom`.)
  - GRAPHICS "text", SPRITE (&E8) ..., ANIMATE (&E9 then; SPRITE ANIMATE now) and HIT(a,b) (&FF &1E): the Pi VDP's
    sprite-file opcodes from BASIC, through cyborgpi. BASIC (&FF &4D): 5.
  - A reset no longer keeps the store: start-up makes it empty, and GRAPHICS USING goes back
    to 80K for the program with no second screen. The settings at &7FFE/&7FFF (block 7's top)
    are gone, so `PEEK(&FFFE,1)` and `PEEK(&FFFF,1)` no longer tell you anything, and the
    program gets those 2 bytes back.

## Using cyborgpi (cyborgpi.rom) with BASIC5

cyborgpi (it was called Streamer; it is in Cyborg Pi, the cyborg-pi project: `clients/unidos`) is a
UniDOS node ROM. What it shows of the Pi - a game's assets, storage, dumb devices - is set out in
Cyborg Pi's `docs/model.md`. It gives a CPC with a CPC-CPLink (or CPLink2) the Pi's services
as UniDOS devices, written to and read from like files: the Pi's VDPs, speech, music and the
Pi's tagged store. The VDPs are the ZX Spectrum Next (ZXN), V9990, V9938, the Pi's own (720,
1080 or 2160 lines) and the Mega Drive, each with its own asset format behind the same
commands. It works with BASIC5 as with BASIC 1.1, because it only sees the firmware's
file calls.

### Setting it up

1. **ROMs:**
   - basic5a.rom in slot 0 and basic5b.rom in slot 1 (they're a pair).
   - UniDOS and its other nodes where you have them now.
   - cyborgpi.rom in any free slot, as any UniDOS node.
2. **Starting up:**
   - UniDOS starts with BASIC5 in slot 0, because ROM A's header has BASIC 1.1's numbers and the
     fixed entries UniDOS calls (see "The two ROMs").
   - `|DRIVE` (or just `drive`, see below) lists cyborgpi's devices.
3. **cyborgpi's memory:**
   - cyborgpi is a background ROM: it takes 97 bytes below HIMEM at boot for its state, and swaps
     it into UniDOS's temp store (&B180) only while a node call runs. It keeps nothing at &BE80.
   - BASIC5 leaves &BE80 up alone: even the RUN"file" loader goes in BASIC's workspace, not
     there.

### From BASIC

cyborgpi's devices are written to and read from like files (its `docs/streamer.md` has every
command byte):

| device | what |
|---|---|
| `GFX:` | the display: a line written there opens the Pi's VDP, `vdp profile=v9990 game=BALLS`; a .cfg copied there does the same |
| `STRM:` | the VDP's command bytes written; its events and answers read back, a line each (an OPENIN waits for one line; the reads after it take what has come, then give the end of the file) |
| `SPCH:` | &85 TARGET n (0 an SSA-1, 1 a DK'tronics card, 2 VOTRAX on the Pi), then the bytes |
| `MUS:` | &80 OPEN "audio", then a line a request; the answers read back |
| `PI:path` | the Pi's store as files: SAVE, LOAD, CAT, OPENOUT, OPENIN, `|COPY`; `LOAD"pi:"` makes it the current drive |

BASIC5's own commands fit in alongside:

- **DATA SAVE and DATA LOAD** move data memory entries to and from the Pi with no file on disc
  in between, for example `DATA SAVE "R:sprites","PI:GAME/SPRITES"`. See `docs/STORE.md`.
- **TYPE** shows a text file from the Pi's store: `TYPE "PI:NOTES/README.TXT"`.
- **Implied RSXs** let UniDOS's commands be typed without the bar: `drive`, `dir`, `cd "games"`.

### Sprites: GRAPHICS, SPRITE, HIT

BASIC5's keywords write the Pi VDP's sprite-file opcodes for you. They go to `STRM:`
through the output file, opened by the first sprite command and closed (so cyborgpi sends them)
by SPRITE ANIMATE, SPRITE HITS and HIT(). A range is `a TO b`, or one ID.

| BASIC5 | does | opcode |
|---|---|---|
| `GRAPHICS "vdp profile=v9990 game=BALLS"` | the display (the line written to GFX:); a string variable works too | |
| `SPRITE USE a TO b,"ball"` | the IDs show sprite file BALL.SPR, copied from the game's R to S the first time | 11 |
| `SPRITE UNUSE [a TO b]` | let go (none given: every ID); an image no ID uses leaves S | 12 |
| `SPRITE SHOW a TO b[,x,y]` | visible (at x, y) | 13 |
| `SPRITE HIDE a TO b` | hidden | 14 |
| `SPRITE MOVE a TO b,dx,dy` | moved by dx, dy | 15 |
| `SPRITE NEXT a TO b,step` | the sequence from that step (1 up) | 16 |
| `SPRITE FREEZE a TO b[,frame]` | the sequence stopped (on that frame) | 17 |
| `SPRITE HIT n,a TO b,c TO d,method` | hit rule n: method 0 the sprites' own boxes, 1 whole, 2 hit boxes; +128 does not pass | 18 |
| `SPRITE UNHIT [n]` | rule n taken away (none given: every rule) | 19 |
| `SPRITE HITS h(0)` | the rules tested now: h(0) how many hits, then rule, a, b for each, as many as h() holds (integer or real) | 1A |
| `SPRITE ANIMATE` | the frame: the explicit sprites step, everything is drawn | 1B |
| `SPRITE BACK a TO b` | back where they were at the last SPRITE ANIMATE | 1C |
| `SPRITE AUTO a TO b,on` | 1 autonomous, 0 explicit | 1D |
| `SPRITE HITBOX id,x,y,w,h` | a sprite's hit box | 10 |
| `HIT(a,b)` | -1 if sprites a and b touch now (their hit boxes), else 0 | 1E |

- **SPRITE** is token &E8 (free in BASIC 1.1); **HIT** is &FF &1E. The words after SPRITE (USE,
  SHOW, ANIMATE and so on) are names, so they cost no tokens; MOVE, NEXT and AUTO are their own
  tokens. (ANIMATE was a keyword of its own, token &E9, until 2026-12-07: a program saved with
  that token still runs and lists as SPRITE ANIMATE.)
- **The output file is the program's one:** while sprite commands are waiting (before the
  SPRITE ANIMATE), an OPENOUT of the program's own is File already open.
- **A game's sprite files** are installed on the Pi once:
  `|COPY,"ball.spr","pi:balls/r/ball.spr"`. cyborgpi's `tools/mkspr.js` makes a .SPR from a
  PNG sheet (`cyborg-pi/clients/unidos/tools`). `test/sprites/` is a whole run (`s5.tst`).
- **SPRITE SPEED and SPRITE STAMP** (opcodes &1F and &0A) work on the Pi and on BASIC5's own
  VDP: see the next section.
- `examples/balls` still uses the old cyborgpi devices (GRAPHICS:CMD) and needs rewriting with
  these keywords; `examples/sprites` is the one to look at.

### Sprites on the CPC and the Plus: GRAPHICS "cpc" / "asic"

ROM C is a VDP of BASIC5's own that takes the same opcode bytes as the Pi's. GRAPHICS with
"cpc", "asic" or "asic soft" opens it instead of the Pi's, and from then on the SPRITE keywords
go to it directly (no file, no cyborgpi). Everything in the table above works the same, plus:

| BASIC5 | does | opcode |
|---|---|---|
| `GRAPHICS "cpc"` | BASIC5's own VDP: software (compiled) sprites on the CPC's screen | |
| `GRAPHICS "asic"` | the same on a 6128 Plus, with a sprite 16 x 16 or less one of the ASIC's 16 hardware sprites while there's one free (Improper argument if it isn't a Plus) | |
| `GRAPHICS "asic soft"` | the Plus, all its sprites software | |
| `SPRITE SPEED a TO b,dx,dy[,edge]` | autonomous movement: dx, dy in 16ths of a pixel a frame; at the screen's edge: 0 nothing, 1 wrap, 2 hide, 3 stop, 5 bounce (the default) | 1F |
| `SPRITE STAMP a TO b` | their frames drawn into the picture where they are, shown or hidden (both screens when double buffered); they're picture from then on. Pen 0 leaves what's there | 0A |
| `SPRITE AREA x0,y0,x1,y1` | where the edge rules keep the autonomous sprites (x1, y1: the first pixel outside); `SPRITE AREA` alone: the screen | 0B |
| `SPRITE HOME a TO b,t[,speed]` | they head for sprite t (0: no more) at speed (16ths of a pixel a frame each axis, 16 if left out); autonomous ones by themselves | 22 |

- **It needs S:** (`GRAPHICS USING d,s`: s K, e.g. `GRAPHICS USING 1,112`; on a 128K machine
  `GRAPHICS USING d,16`). GRAPHICS "cpc" keeps the VDP's table there (S:VDP.TAB: 64 sprite
  IDs, 16 images, 16 hit rules; an old one is replaced), beside the compiled sprites, so
  SPRITEMEM is what's left.
- **The images are compiled sprites in S:,** made ahead of time from the .SPR files (the Pi's
  images) by SPRCOMP, a utility on its own disc (`sprcomp/`, NTC BASIC), or `tools/sprcomp.js`:
  one file for each screen mode, NAME.SC0, NAME.SC1, NAME.SC2. A program puts them in S: with
  DATA LOAD and uses them by name: `DATA LOAD "S:BALL","BALL.SC0" : SPRITE USE 1,"ball"`. Their
  layout is in `docs/SPRITES.md`.
  - **USE finds the name in S:** (Tag not found if it isn't there) and checks the file's header:
    File type error if it isn't a compiled sprite this ROM draws (another layout or method, or
    a mode that isn't the screen's at the GRAPHICS). Nothing is made: a USE takes no time, and
    every ID using an image shares it.
  - **The compiled sprites stay in S:** over GRAPHICS, UNUSE and RUN, until DATA DELETE, DATA
    CLEAR "S:" or a reset: a second level or a second run needn't load them again.
  - **ROM C has no compiler of its own** any more (it was about 1.2K): how a sprite is drawn is
    decided by the compiler that made it. Method 0 is XOR, the only one ROM C draws yet; the
    header has room for others (masked, with bytes kept for each sprite).
- **Software sprites** are compiled code that draws a frame by XOR, one version for each pixel
  position in a byte. Each sprite's record keeps what was drawn on each screen, and it's drawn
  again to take it off. Where sprites overlap, or cross text or stamps, the colours mix while
  they're there and come back after. The code runs where it is in S: (S:'s pages are page 3 of
  a bank, so they can be at &4000 or &C000), with both ROMs off, from a small runner in
  MOVEBUF.
  - **Each row** is its bytes that aren't 0, from whichever end is nearer: `LD A,(HL) / XOR n /
    LD (HL),A`, with `INC HL` or `DEC HL` between them.
  - **Then the step down a line,** inline: `LD A,H / ADD A,8 / LD H,A / AND &38 / CALL Z,VWRAP`.
    The call is only made past a character row.
- **Hardware sprites (ASIC):** a 16 x 16 or smaller image, while one of the 16 is free. Its
  frame is copied to the ASIC when it changes; its place, and its size (x4, x2 or x1 across for
  the mode), are set each frame. Their pens 1-15 take the screen's inks at the GRAPHICS.
- **Double buffered:** with GRAPHICS START on (GRAPHICS USING 1 first), the VDP draws on the
  screen not shown and then shows it (as GRAPHICS SWAP). Without it, it draws on the one screen.
  - SPRITE ANIMATE waits for the flyback to show it.
  - The autonomous step doesn't wait: what it drew is shown from the next frame, and it only
    draws again after that.
- **Autonomous sprites** (SPRITE AUTO on) move by their SPEED and animate by their delay by
  themselves. A frame flyback event (synchronous, so it runs between statements) does it:
  - Each sprite moves by all the frames gone by since the last count, so the speed is right
    however long drawing takes.
  - Then everything is drawn.
  - A flyback that comes while a step is drawing is let go, so the statements get the rest of
    that frame.
  - They move while the program runs, not at Ready or while a statement waits (INPUT).
- **Explicit sprites** step their sequence at each SPRITE ANIMATE, as on the Pi. It also draws.
- **Coordinates** are the mode's pixels (x across, y down from the top). A sprite partly off
  the screen isn't drawn (a hardware sprite is, at a positive place).
- **The screen** must not be scrolled while sprites are on it (BASIC's text scrolling moves the
  screen in hardware): PRINT with LOCATE, as the example does.
- **Speed** (6128, measured in the emulator):

  | | updates a second |
  |---|---|
  | one 16 x 16 autonomous ball, software, single or double buffered | 50 |
  | eight 16 x 16 balls (mode 0), software, single buffered | 25 (a step takes about 1.1 frames) |
  | eight 16 x 16 balls (mode 0), software, double buffered | 25 |
  | eight balls as Plus hardware sprites | 50 |

  - For a 16 x 16 mode 0 ball, the XOR drawing is most of the cost: taking it off and putting
    it back is about 1,800 NOPs. Eight of them are about 0.75 of a frame before anything else.
  - SPRITE MOVE takes about 5 ms a statement. Most of that is BASIC reading its numbers.
  - SPRITE ANIMATE of six 16 x 16 sprites takes 16 ms.
  - A USE takes no time: the image was compiled ahead of time (SPRCOMP: about 4 seconds for a
    16 x 16 sprite with 4 frames in mode 0, on the CPC).
- **What's where:** `src/v5/c/` (vdp.asm the entries and helpers, vops.asm the opcodes, vimg.asm
  finding a compiled image, vdraw.asm drawing, the ASIC, stamps). Its RAM: &B0D1-&B0FF (the opcode
  being held, the event's block) and, while an opcode runs, SPILLBUF and MOVEBUF.

### BASIC: which BASIC is running

`BASIC` (&FF &4D) is 5 in BASIC5. BASIC 1.1 has no such word and reads it as a variable, 0. A
program BASIC 1.1 saved has `basic` as a variable too, and BASIC5 gives that variable 5 as
well, so one small loader saved from BASIC 1.1 can check and run the right program:
`10 IF basic=5 THEN RUN "game5" ELSE RUN "game11"`.

### Limits

- **File names are cut at 20 characters** at the moment, for every file command (BASIC5's name
  buffer).
- **Only one file is open each way at a time:** one input and one output, as in BASIC 1.1.

## How it's done

- **Numbers:** reals are BASIC 1.1's 5-byte format, worked out by the firmware's maths.
  - The firmware reads its operands with the lower ROM switched in. So anything handed to it has
    to be above &3FFF, and BASIC5 works on copies in its workspace.
  - Integers use their own fast paths.
- **Printing numbers:** 9 significant digits. Numbers print in full while the part before the
  point has 9 digits or fewer, otherwise in E form with 6 digits (1.23457E+09), as BASIC 1.1
  prints them.
- **Variables:** a list for each first letter.
  - Each variable in the program's text keeps 2 bytes saying where its variable is, so a lookup
    is usually one check of its type.
  - Those bytes are cleared whenever the variables are (RUN, CLEAR, NEW, loading, editing a
    line).
- **Strings:** a heap below HIMEM, with a garbage collector.
  - Every string in use is reachable from a variable, an array, the value stack or the
    accumulator.
  - Assignment copies a string unless it's a new one.
- **GOTO and GOSUB:** a 32-entry line cache, cleared when the program changes. Line numbers stay
  as line numbers in the text, so SAVE and LIST never need to convert anything back.
- **Errors, ON ERROR, RESUME, CONT, events (AFTER, EVERY, ON SQ, ON BREAK) and Break:** as in
  BASIC 1.1.
  - Events are the firmware's synchronous events, checked before each statement.
  - One event handler runs at a time.

## Building and testing

    node tools/v5build.js
    node tools/xbuild.js
    node tools/regress.js v5 0:build/basic5a.rom 1:build/basic5b.rom 2:build/basic5c.rom 3:build/basic5d.rom 9:build/basic5x_data.rom --noram --alt=test/expected-v5

(A test with a `#slots` line gets the ROMs past the ones it names in the slots after them. The
expected screens have the errors' words, so the suite is run with ROM D and the English
`BASIC5X.DATA` ROM fitted: without them every error is a `GURU MEDITATION ERROR` number.)
ROM C's VDP isn't in the regression tests. Each of these is run by hand with
`tools/b5run.py` (the command is at the top of each `.tst`):
- `examples/sprites` runs it, on a 6128 (`--model=6128`) and a 6128 Plus (`--model=6128+`), with
  `--rom=0:...a.rom,1:...b.rom,2:...c.rom`.
- `test/sprites/c5.tst`: its keywords and their answers, as the Pi gives them (`s5.tst`).
- `test/sprites/speed.tst`: its speed.
- **`prof N`** in a b5run script times the next N instructions by routine (with `B5SYM` set to
  `build/v5.sym`).

- **Building** needs node, python3 and sjasmplus (set `SJASMPLUS` if it isn't at
  `/home/claude/tools/sjasmplus/sjasmplus`).
- **Testing** needs the Caprice32 libretro core (set `CAP32CORE`), built with
  `tools/cap32_test_hooks.patch` (`git apply --ignore-whitespace`). The patch adds four test
  hooks; without it those tests can't do what they say, and everything else runs as before:
  - **Banks not fitted:** a test with an `#absent HEX` line runs with those banks missing (bit
    n: bank n). SILICON5's `#absent E` is a 256K silicon disc (banks 4-7 only).
  - **A smaller machine:** a test with a `#ram N` line runs with N K (64, 128, 192 or 576, the
    default) and gets `test/bas128` on its disc instead of `test/bas5`. USING128 is a 128K
    6128.
  - **A CPC-CPLink at &FD80/&FD81:** `tools/b5run.py --cosd=DIR` starts a cosd (Cyborg Pi)
    from DIR, the cyborg-pi folder, and joins the two. `pistate` writes the Pi's VDP sprites, `pipng NAME` draws
    its screen as the viewer page does, and `linkstat` shows what's waiting on the link.
  - **An M4 board's command ports (&FExx, &FCxx):** `tools/b5run.py --m4=ADDR[,slot]` gives the
    machine an M4's network side: its ROM (the name, the link table at &FF00, the answer, the
    sockets' states) and TCP sockets at ADDR on this computer (127.0.0.1, 127.0.0.2... a machine
    each). `m4log` writes the M4 commands given. `tools/ztest.js` runs the ZOSCII commands' tests
    with it (and `tools/mqstub.js`, a stand-in ZOSCII MQ server).
  - **An expansion ROM board on the 6128 Plus:** with `--model=6128+`, ROMs given in slots
    answer for them as a ROM board does, so BASIC5 (slots 0 and 1) and cyborgpi run on the Plus.
- **On a 6128 Plus cartridge:** `node tools/regress.js NAME --cart=FILE.cpr --noram
  --alt=test/expected-v5` (FILE from tools/mkcpr.js, made with `--sys` so it has AMSDOS: the
  tests load from disc). The tests that put BASIC5 in other slots (SLOTS) are left out.
- **With the new lower ROM** (lowrom/docs/LOWROM.md): `B5LOWER=lowrom/build/lowrom.rom` before the regression
  (or b5run's `--lower=`). `B5SLOW=2` makes every wait twice as long, to tell a slower
  firmware's timing from a fault.
- **What it compares:** each test's screens with BASIC 1.1's results in `test/expected`.
  - `test/expected5` holds the BASIC5-only tests (those with a `#slots` line).
  - `test/expected-v5` holds the tests where BASIC5 is meant to differ (TYPED and GFX), with the reasons.
- **Making `test/expected` again** (`--expect`) needs the real BASIC 1.1 ROM as
  `build/stock.rom`. It isn't included.

## Speed

Statement by statement: `node tools/bastime.js [out.txt]` times about 90 statements and functions
on BASIC 1.1 and BASIC5 (both on the Amstrad firmware) and BASIC5 on the new lower ROM, and
writes two tables: where BASIC5 is slower than BASIC 1.1, and where it's the same or faster.

`test/bench/BENCH.bas`, in TIME units (1/300 s):

| test | BASIC 1.1 | BASIC5 |
|---|---|---|
| FOR loop with sums, STR$ and IF | 8034 | 8071 |
| GOSUB to a 3-line subroutine, 300 times | 468 | 558 |

## Not done yet / known gaps

- **Speed:** GOSUB-heavy code is about 20% slower than BASIC 1.1. Most of the time goes in the
  firmware's maths, which both BASICs call the same way.
- **ENV and ENT** take the usual step sections. The hardware envelope sections (`=reg,period`)
  aren't read.
- **Events:** a higher-priority event doesn't interrupt a lower one's handler. It waits until
  that handler RETURNs.
- **Not covered by the regression tests:**
  - Run once by hand without trouble: KEY, KEY DEF, SPEED, WINDOW SWAP, CURSOR, MASK's second
    parameter, ORIGIN's window, FRAME, RELEASE, ON SQ and SAVE ,B.
  - Not run at all yet: WAIT and SAVE ,P.
- **UniDOS:** ROM A finds ROM B by slot number (A+1). It doesn't yet look for it by its name.
- **On a cartridge**, the ROM list (TOOLS5's) shows slots 0-15 only, not BASIC5's B and C at
  &85 and &86.

## To do

- **Speech on the 6128 Plus's DMA** (`SPEECH USING 1`): the same R: entry fed to the DMA from
  a small buffer in main memory, refilled on an interrupt, so a program carries on while it
  speaks. Needs about 700 bytes of main memory and the refill code in ROM D.
- **Machine code tasks (from MCP).** Assembly language programs that each sit in a 16K block
  of expansion memory and all run at once from the fast ticker, outside the slots, so every
  slot shares them: a music player, an internet connection, a data feed.
  - A memory-using command gives blocks to tasks, in the way `GRAPHICS USING` lays out the
    memory for the screen and the drives.
  - Commands to list the tasks, and to kill, pause and resume one.
  - A task can be set to carry on running after a reset.
  - A slot swap leaves the tasks alone.
  - Planned as an extension ROM (see `BASIC5X.md`).
- **Music in the background.** `MUSIC PLAY "R:name"` holds the program while a tune plays.
  A tune only needs feeding every 50th of a second, so it could run from an interrupt (or as
  a machine code task, above) while the program carries on.
- **MIDI in.** Reading a keyboard or another instrument.
- **Amdrum mixing.** Several samples at once, mixed in software as the Amdrum's own program
  does, for a drum machine. Today one sample plays at a time.
- **`GOSUB line,slot`.** A subroutine in another memory slot's program: swap to that slot,
  run from the line to its RETURN, swap back. With fixed slots a slot can be a library. Each
  slot has its own variables, so values would cross through the data memory or a shared area.
- **Big memory arrangements again** (`BIG_SLOTS`): a slot over several 512K lots, or one slot
  with all of a 4MB expansion's memory, if something needs more than 368K of data in a slot.
- **An `RSX:` table.** The |commands of each ROM as records for `DATA FETCH`, `DATA NEXT`
  and `DATA FIND` (`DATA FETCH "RSX:",n,rom,name$`), beside `ROM:`. Today only the `RSX`
  command lists them, on the screen.
- **Banks that aren't fitted behind ports &7E to &78 skipped.** Behind &7F they are; behind
  the others a slot's banks are counted up to the first one missing.
- **`MEMORY USING 1/2/4/8` over 512K again.** A slot of more than one port's 512K needs the
  ports switched as it goes from one to the next.
- **The port's low byte in the sprites' bank selects.** The sprite routines that run from RAM
  (`src/v5/c/vdraw.asm`, the 7 Dec 21:37 ones) select their pages, and switch the ROMs, through
  the memory slot's port with the low byte left as it happens to be. In slots 1 to 4 (ports &7F to
  &7C) that harms nothing. In slots 5 to 8 (ports &7B to &78, machines over 2MB) A10 is low: an
  SSA-1 speech synthesizer takes those bytes (the sprite demo run once in slot 6 sent it 14844
  bytes), and a low byte under &80 is also a disc controller port. Everything else was put
  right on 2026-12-09; these routines were left as they are.
- **The sprites' cost in ASIC mode.** With the demo's 16 hardware sprites, 8 compiled ones,
  the stamps and the man, the program gets about one turn of its loop every 3 to 5 seconds.
- **A check at start-up that ROMs A to D are of one build.**
- **A BASIC5 cartridge with a disc ROM in it** (`tools/mkcpr.js --amsdos=`).
- **`examples/balls/BALLS.BAS` with `cyborgpi.rom`** stops.
- **Save every memory slot to a file.** All the slots (each one's memory, program and data
  memory) written to the SD card or hard disc and loaded back later, so a set of programs
  half way through carries over a power off. Perhaps on CONTROL+0.
