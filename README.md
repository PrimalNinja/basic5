# BASIC5

A BASIC for the Amstrad CPC 6128 and 6128 Plus, written from scratch, that runs Locomotive
BASIC 1.1 programs and reads and writes BASIC 1.1's `.BAS` files. It has the same keywords, the
same tokens and the same 5-byte reals. None of Locomotive's code is in it, so it can be passed
on freely.

© 2026 Cyborg Unicorn Pty Ltd

## What's different from BASIC 1.1

- **80K for the program:** main RAM's block 1 (&4000-&7FFF) plus the second 64K (blocks 4-7),
  seen through the window. `GRAPHICS USING d,s,r` can give some of it to a second screen and
  to the data memory's drives.
- **Variables:** variables, arrays and strings have main RAM to themselves.
- **CODEMEM** says how much program space is left, **STOREMEM** and **SPRITEMEM** how much the
  data memory's R: and S: drives have.
- **PEEK and POKE** take a third parameter: 1 means the second 64K.
- **Start-up:** BASIC5 starts in MODE 2.
- **Sprites:** SPRITE (with SPRITE ANIMATE for the frame) and HIT() drive a VDP: the Pi's (through cyborgpi), or BASIC5's
  own on the CPC's screen (software sprites) and the Plus's ASIC (hardware sprites too), with
  `GRAPHICS "cpc"` / `"asic"`. `examples/sprites` shows them all.
- **ZOSCII:** KEY and DATA have more words (ROM D): `KEY SWAP`, `KEY CHAIN`, `KEY RESTORE`,
  `KEY LOAD`, `KEY SAVE`, `KEY LIST`, `KEY DELETE`, `KEY READ`, `KEY WRITE`, `DATA READ`,
  `DATA WRITE`. The Pi (through cyborgpi) holds the keys and encodes; the M4 carries what is
  sent. `docs/ZOSCII.md`. The scheme letters: H rolling hash, Z / z ZOSCII / microZOSCII,
  U / u UNSIGNAL / microUNSIGNAL, B / b BRICS / microBRICS, T / t BRICS2 / microBRICS2.
- **A GUI:** `MODE 9` (mode 2's screen) with windows, buttons, tick boxes, labels and fields
  made by `WINDOW NEW` and worked with a pointer (`WINDOW INPUT`); plus `GRAPHICS FRAME`,
  `FILL`, `ROUND` and `GRAPHICS READ`. `docs/GUI.md` has it; `examples/gui` shows it.
- **`RUN "file",n`** runs a program in another memory slot (`examples/slots`); **`TIME$`** reads
  a SYMBiFACE II's clock.
- **A quick reference:** `docs/BASIC5-REFERENCE.txt` lists only what BASIC5 adds to Locomotive
  BASIC or does differently, in the Locomotive BASIC Command Reference's layout.

The details are in `docs/BASIC5.md`.

## Using it

| file | slot |
|---|---|
| `build/basic5a.rom` | n (a foreground ROM: `\|BASIC5` starts it, `\|BASIC` goes back to BASIC 1.1) |
| `build/basic5b.rom` | n+1 (straight after ROM A) |
| `build/basic5c.rom` | n+2 (straight after ROM B): BASIC5's own VDP; only needed for `GRAPHICS "cpc"` / `"asic"` |
| `build/basic5d.rom` | n+3 (straight after ROM C): ZOSCII; only needed for KEY's and DATA's network words |

With ROM A in slot 0 and ROM B in slot 1, the machine starts in BASIC5; ROM C then goes in slot 2
and ROM D in slot 3.

Always use the ROMs from the same build. Each ROM calls into the others by address, so a
change to one moves addresses the others use. A mixed set crashes.

## Debugging: Break, look, CONT, in any slot

A windowed program is still a BASIC program underneath, so it's debugged like one.

- **Break a GUI.** ESC while a MODE 9 program waits (`WINDOW INPUT`) is a Break: you're at
  Ready with the program and its variables as they were. The windows aren't lost: the display
  keeps them as objects, not as a picture.
- **Look and change.** `LIST`, `PRINT` a variable, give a variable a new value, change MODE,
  list another part, break out of the listing. Then `CONT`: the screen goes back to MODE 9, the
  windows are drawn again and the program carries on from where it was, with the new values.
- **Editing a line** ends CONT for that program, as it always has in BASIC: after an edit it's
  `RUN`. Only that slot's program starts again; the others are as they were.
- **Every slot is its own program.** With memory slots (`MEMORY USING k`), CONTROL + 1 to 8
  goes to another slot from anywhere: Ready, a running program, or inside `WINDOW INPUT`. Each
  slot has its own program, variables, screen, windows and CONT.
- **Multi-slot, multi-tab editing.** An application spread over slots as tabs
  (`examples/slots`: `RUN "file",n` and `MEMORY SWAP n`) can be worked on a tab at a time while
  the rest stay live: break tab 1, look, `CONT`; CONTROL + 2, break tab 2, edit a line, `RUN`
  it; CONTROL + 1 and tab 1 is still where you left it. A tab that was edited and run again
  starts fresh; a tab that was only broken and continued keeps everything.
- **A checkpoint before something risky:** `MEMORY SAVE n` copies this slot over slot n; hold
  n through a reset (or `MEMORY SWAP n`) to go back to it.

## Building and testing

    node tools/v5build.js
    node tools/regress.js v5 0:build/basic5a.rom 1:build/basic5b.rom 2:build/basic5c.rom 3:build/basic5d.rom --noram --alt=test/expected-v5
    node tools/ztest.js

All 34 regression tests pass: the BASIC 1.1 tests (some with the differences in
`test/expected-v5/README.md`) and the BASIC5-only tests (`test/expected5`). What each does is
in `test/tst/*.tst`.

`ztest.js` is the ZOSCII commands' tests (25 checks, `test/zoscii`): one and two machines, each
with a Pi (Cyborg Pi's cosd) and an M4, and a queue server. It needs the cyborg-pi project beside
this one (or `CYBORGPI=`) and `unidos.rom` (`UNIDOS=`).

## Folders

- cyborgpi (it was called Streamer), the UniDOS node ROM for the Pi's services (`cyborgpi.rom`), is
  not here any more: it is in Cyborg Pi, the cyborg-pi project, as `clients/unidos` (its own src,
  build, docs, examples, tools and test: see `cyborg-pi/clients/unidos/README.md`).
  Cyborg Pi's repository: https://github.com/PrimalNinja/cyborgpi
- `sprcomp`: SPRCOMP, the sprite compiler (NTC BASIC): .SPR images into the compiled sprites ROM
  C draws (`sprcomp/README.md`, `docs/SPRITES.md`)
- `src/v5`: the source
  - `a/`: ROM A
  - `b/`: ROM B
  - `c/`: ROM C (BASIC5's own VDP: the CPC's software sprites, the ASIC's hardware sprites)
  - `d/`: ROM D (ZOSCII: the Pi's zoscii service, the M4's sockets, ZOSCII MQ)
  - `common/`: in every ROM (the gate between them)
  - `inc/`: RAM layout, error numbers, keywords, firmware calls
- `tools`:
  - `v5build.js` (build)
  - `v5far.js` (the calls between the ROMs)
  - `v5jrfix.py` (turns out-of-range jr into jp)
  - `mktokens.js` and `keywords.txt` (the keyword tables)
  - `regress.js`, `b5run.py` and `mkdsk.js` (the tests)
  - `ztest.js` (the ZOSCII commands' tests) and `mqstub.js` (a stand-in ZOSCII MQ server for them)
  - `mkbig.js` (makes `test/bas5/BIG.bas`)
  - `mksprites.js` (makes `examples/sprites`' images)
  - `sprcomp.js` (the sprite compiler, the same as SPRCOMP: for building discs) and
    `sprcompbuild.js` (builds SPRCOMP with NTC)
  - `v5diff.sh` (shows a test's differences)
  - `mkcpr.js` (a 6128 Plus cartridge: BASIC5 with the Amstrad or the new lower ROM)
  - `bastime.js` (statement timings: BASIC5 against BASIC 1.1)
- `test`: the regression tests, their programs and expected screens, and a benchmark
- `examples`: `sprites` and `balls` (sprites on every display) and `zoscii` (a message from one
  CPC to another: `FRED.BAS` and `BARNEY.BAS`)

## Licence

BASIC5 is under the licence in `LICENSE`: the MIT License, and the UNINTELLIGENCE Software
License v2.0 (no rebranding; attribution). © 2026 Cyborg Unicorn Pty Ltd.

## ZOSCII's licences

BASIC5's ZOSCII commands use the ZOSCII family. Those have their own licences:

- **ZOSCII** is under the MIT License: https://github.com/PrimalNinja/cyborgzoscii
- **Some of the ZOSCII protocols** (BRICS and BRICS2 among them) are under the UNINTELLIGENCE
  Software License: https://github.com/PrimalNinja/cyborgzoscii-u

ROM D holds none of the encoding itself: the Pi (Cyborg Pi's `zoscii` service,
https://github.com/PrimalNinja/cyborgpi) does it. ROM D
gives the commands, talks to the Pi and carries what is sent over the M4.

