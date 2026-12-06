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
  start-up, with AMSDOS and SYMBOL AFTER 240).
- **FRE(0)** is the free variable space: below &4000 and between the high arrays and the strings.
- **The largest array** is about 10K (it has to fit below &4000, or between &8000 and HIMEM).

## The ROMs

| file | what | slot |
|---|---|---|
| `build/basic5a.rom` | ROM A: the core, everything that has to run at full speed (start-up and Ready, expressions, variables, arrays, strings, the statement loop, LET, IF, GOTO, GOSUB, FOR, WHILE, ON, plain PRINT, READ/DATA, PEEK/POKE, CLS, LOCATE, MID$, INSTR, MIN/MAX, UPPER$/LOWER$, INKEY, the common functions, errors, the event and Break runtime; also the data memory (the store, its DATA commands and drives) and GRAPHICS USING/START/STOP/SWAP, moved here for room). A foreground ROM named BASIC5 | n |
| `build/basic5c.rom` | ROM C: BASIC5's own VDP for the CPC's screen and the 6128 Plus's ASIC sprites (GRAPHICS "cpc" / "asic"; see "Sprites on the CPC and the Plus"), the toolkit commands (FIND, REPLACE, XREF, LCOPY, LMOVE, RSX), MEMORY's map and the memory slots (MEMORY USING / SWAP). An extension ROM (type 2). Only needed for those: without it, GRAPHICS "cpc" and MEMORY's map, USING and SWAP are Improper argument, FIND and the rest are looked for as RSXs, and everything else works | n+2 |
| `build/basic5d.rom` | ROM D: ZOSCII - KEY's and DATA's network words (KEY SWAP, CHAIN, RESTORE, LOAD, SAVE, LIST, DELETE, READ, WRITE; DATA READ, WRITE; `docs/ZOSCII.md`) - and the GUI: MODE 9, GRAPHICS FRAME, FILL, ROUND and READ (`docs/GUI.md`). An extension ROM (type 2). Only needed for those: without it they are Unknown command, and everything else works | n+3 |
| `build/basic5b.rom` | ROM B: the tokeniser, LIST, the line editor, NEW, DELETE, RENUM, AUTO, EDIT, files, graphics, sound, and what doesn't need full speed: PRINT USING, DEC$, WRITE, INPUT, the error messages, DIM, ERASE, DEFINT etc, setting up AFTER/EVERY/ON SQ/ON BREAK, SYMBOL, MEMORY, CALL, `\|commands`, PEN, PAPER, WINDOW, CURSOR, BIN$, HEX$, ROUND, STRING$ and others. An extension ROM (type 2) | n+1 |

- **Slots:** ROM B must be in the slot straight after ROM A, ROM C straight after ROM B, and ROM D straight after ROM C. The gate handles these four ROMs in a row (64K), and no more.
- **Starting it:** from BASIC 1.1, `|BASIC5` starts BASIC5 and `|BASIC` goes back. With ROM A in
  slot 0 and ROM B in slot 1, the machine starts in BASIC5.
- **Start-up:** BASIC5 starts in MODE 2 with `BASIC 5.0 ©2026 Cyborg Unicorn Pty Ltd.`, a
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
| `GRAPHICS:` | the display: a line written there opens the Pi's VDP, `vdp profile=v9990 game=BALLS`; a .cfg copied there does the same |
| `STREAMER:` | the VDP's command bytes written; its events and answers read back, a line each (an OPENIN waits for one line; the reads after it take what has come, then give the end of the file) |
| `SPEECH:` | &85 TARGET n (0 an SSA-1, 1 a DK'tronics card, 2 VOTRAX on the Pi), then the bytes |
| `MUSIC:` | &80 OPEN "audio", then a line a request; the answers read back |
| `PI:path` | the Pi's store as files: SAVE, LOAD, CAT, OPENOUT, OPENIN, `|COPY`; `LOAD"pi:"` makes it the current drive |

BASIC5's own commands fit in alongside:

- **DATA SAVE and DATA LOAD** move data memory entries to and from the Pi with no file on disc
  in between, for example `DATA SAVE "R:sprites","PI:GAME/SPRITES"`. See `docs/STORE.md`.
- **TYPE** shows a text file from the Pi's store: `TYPE "PI:NOTES/README.TXT"`.
- **Implied RSXs** let UniDOS's commands be typed without the bar: `drive`, `dir`, `cd "games"`.

### Sprites: GRAPHICS, SPRITE, HIT

BASIC5's keywords write the Pi VDP's sprite-file opcodes for you. They go to `STREAMER:`
through the output file, opened by the first sprite command and closed (so cyborgpi sends them)
by SPRITE ANIMATE, SPRITE HITS and HIT(). A range is `a TO b`, or one ID.

| BASIC5 | does | opcode |
|---|---|---|
| `GRAPHICS "vdp profile=v9990 game=BALLS"` | the display (the line written to GRAPHICS:); a string variable works too | |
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
    node tools/regress.js v5 0:build/basic5a.rom 1:build/basic5b.rom 2:build/basic5c.rom --noram --alt=test/expected-v5

(A test with a `#slots` line gets the ROMs past the ones it names in the slots after them. The
suite also passes with ROM A and ROM B alone, but for TOOLS5, MEMSLOT5, RESET5, HIST5 and one
line of USING128.)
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
