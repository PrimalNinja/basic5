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
- **Start-up:** BASIC5 starts in MODE 3: mode 2's screen as a text mode, where BASIC5 writes the
  text itself (strings 7.6 times as quick as MODE 2, a listing 2.4 times). No TAG, windows or
  transparent writing there: with those the text is written as in MODE 2. `MODE 2` is still MODE 2.
- **Sprites:** SPRITE (with SPRITE ANIMATE for the frame) and HIT() drive a VDP: the Pi's (through cyborgpi), or BASIC5's
  own on the CPC's screen (software sprites) and the Plus's ASIC (hardware sprites too), with
  `GRAPHICS "cpc"` / `"asic"`. `examples/sprites` shows them all.
- **ZOSCII:** KEY and DATA have more words (the `BASIC5X.ZOSCII` extension ROM): `KEY SWAP`, `KEY CHAIN`, `KEY RESTORE`,
  `KEY LOAD`, `KEY SAVE`, `KEY LIST`, `KEY DELETE`, `KEY READ`, `KEY WRITE`, `DATA READ`,
  `DATA WRITE`. The Pi (through cyborgpi) holds the keys and encodes; the M4 carries what is
  sent. `docs/ZOSCII.md`. The scheme letters: H rolling hash, Z / z ZOSCII / microZOSCII,
  U / u UNSIGNAL / microUNSIGNAL, B / b BRICS / microBRICS, T / t BRICS2 / microBRICS2.
- **Online help and languages:** `CAT HELP` lists every word, `CAT HELP word` shows its syntax.
  The help and the errors' words are in the `BASIC5X.DATA` extension ROM, in English, French or
  Spanish; with none fitted an error is its number (`GURU MEDITATION ERROR #0002`).
- **A GUI:** `MODE 9` (mode 2's screen) with windows, buttons, tick boxes, labels and fields
  made by `WINDOW NEW` and worked with a pointer (`WINDOW INPUT`); plus `GRAPHICS FRAME`,
  `FILL`, `ROUND` and `GRAPHICS READ`. `docs/GUI.md` has it; `examples/gui` shows it.
- **`RUN "file",n`** runs a program in another memory slot (`examples/slots`).
- **Clocks:** `TIME$` and `DATE$` read a SYMBiFACE II's, a Nova's, the M4's, the Pi's or a
  LambdaSpeak 3's clock (`TIME USING n` says which), and `TIME$=` and `DATE$=` set the first two.
- **More ROMs than four:** a ROM named `BASIC5X.something`, in any slot from 1 to 251, adds
  commands to BASIC5 (`docs/BASIC5X.md`). `build/basic5x_floppy.rom` is the first: `FLOPPY d`,
  `FLOPPY TRACK READ`, `FLOPPY TRACK WRITE`, `FLOPPY TRACK FORMAT` (`examples/floppy`).
- **More sound chips:** `SOUND USING` sends `SOUND` to a PlayCity's two chips and a
  Speak&SID's SID as well as the CPC's own: up to twelve tone channels and three noise
  generators, with `SQ`, `ON SQ`, `RELEASE`, `ENV` and `ENT` working on all of them
  (`examples/sound`).
- **MP3 music:** `build/basic5x_music.rom` adds `MUSIC PLAY`, `LOOP`, `STOP`, `PAUSE`, `CONT`
  and `VOLUME`: tracks played by a LambdaSpeak 3's MP3 module or by the Pi, under the
  program's own sound effects (`examples/music`).
- **Speech:** `speech/build/speech3x.rom` and `speech/build/saydatax.rom` add `SPEECH PREPARE`,
  which makes a voice saying any English text into the data memory, and `SAY`, which says it
  on the CPC's sound chip. A voice saves and loads as any entry does (`speech/README.md`).
- **MIDI tunes and samples:** `MUSIC PLAY "R:name"` plays a tune on Willy's MIDI, a
  LambdaSpeak 3's MIDI out or the Music Machine, and a sample on the Music Machine's DAC, an
  Amdrum or the CPC's own sound chip (`MUSIC USING` says which; `tools/mkmusic.js` makes the
  files from a .MID or a .WAV).
- **Tables:** `DATA FETCH`, `DATA FIND` and `DATA NEXT` read the ROMs fitted (`"ROM:"`), the
  disc's catalogue (`"CAT:"`) and a Multiface II's record of the hardware's settings
  (`"MF2:"`) as records (`examples/tables`).
- **A quick reference:** `docs/BASIC5-REFERENCE.txt` lists only what BASIC5 adds to Locomotive
  BASIC or does differently, in the Locomotive BASIC Command Reference's layout.

The details are in `docs/BASIC5.md`. `docs/hardware.md` lists CPC expansion hardware, how each device is
programmed and which BASIC5 supports.

## Using it

| file | slot |
|---|---|
| `build/basic5a.rom` | n (a foreground ROM: `\|BASIC5` starts it, `\|BASIC` goes back to BASIC 1.1) |
| `build/basic5b.rom` | n+1 (straight after ROM A) |
| `build/basic5c.rom` | n+2 (straight after ROM B): BASIC5's own VDP (`GRAPHICS "cpc"` / `"asic"`), the toolkit commands, the memory slots and MODE 3's text writer (without it BASIC5 starts in MODE 2) |
| `build/basic5d.rom` | n+3 (straight after ROM C): the GUI (MODE 9), DATA's tables, the extra sound chips, and the BASIC5X extension ROMs |
| `build/basic5x_data.rom` | any slot from 1 to 251: the errors' words and `CAT HELP` (English; `basic5x_data_fr.rom` French, `basic5x_data_es.rom` Spanish: fit one). Without one, errors show as `GURU MEDITATION ERROR #nnnn` |
| `build/basic5x_zoscii.rom` | any slot from 1 to 251: KEY's and DATA's network words (ZOSCII). From the same build as ROMs A to D |
| `build/basic5x_floppy.rom`, `build/basic5x_music.rom` | any slot from 1 to 251: `FLOPPY` and `MUSIC` |
| `speech/build/speech3x.rom`, `speech/build/saydatax.rom` | any slot from 1 to 251: `SPEECH` and `SAY`, and the voice's tables |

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
- **A slot can be loaded from another and saved to itself.** `RUN "file",n,1` loads slot n
  while this one stays on the screen (a program loads its tabs with a progress bar);
  CONTROL + 9 (or `MEMORY SAVE`) saves the slot you are in without leaving it. A reset comes
  up in slot 1, clean; CONTROL + a slot's number then brings that slot back as it was last
  saved. `MEMORY CLEAR n` empties another slot.
- **Multi-slot, multi-tab editing.** An application spread over slots as tabs
  (`examples/slots`: `RUN "file",n` and `MEMORY SWAP n`) can be worked on a tab at a time while
  the rest stay live: break tab 1, look, `CONT`; CONTROL + 2, break tab 2, edit a line, `RUN`
  it; CONTROL + 1 and tab 1 is still where you left it. A tab that was edited and run again
  starts fresh; a tab that was only broken and continued keeps everything.
- **A checkpoint before something risky:** `MEMORY SAVE n` copies this slot over slot n; hold
  n through a reset (or `MEMORY SWAP n`) to go back to it.

## Building and testing

    node tools/buildall.js --ntc=DIR
    node tools/testall.js --unidos=UNIDOS.ROM --old=DIR
    node tools/dropcheck.js --prev=DIR

`buildall.js` makes every built file again from source (`build/BUILD.txt` lists them: every
program with its `.sym` and `.lst`), `testall.js` runs every suite (`build/test/REPORT.txt`,
and `MADE.txt`: the files it wrote), `dropcheck.js` checks the result. None of the three
deletes a file it didn't make. Test programs written by hand are source: `test/manual`.
`tools/README.md` has an entry for every tool. The steps one at a time:

    node tools/v5build.js
    node tools/xbuild.js
    node tools/regress.js v5 0:build/basic5a.rom 1:build/basic5b.rom 2:build/basic5c.rom 3:build/basic5d.rom 9:build/basic5x_data.rom --noram --alt=test/expected-v5
    node tools/ztest.js
    node tools/xtest.js
    node tools/sndtest.js
    node tools/timetest.js

All 38 regression tests pass: the BASIC 1.1 tests (some with the differences in
`test/expected-v5/README.md`) and the BASIC5-only tests (`test/expected5`). What each does is
in `test/tst/*.tst`.

`ztest.js` is the ZOSCII commands' tests (55 checks, `test/zoscii`): one and two machines, each
with a Pi (Cyborg Pi's cosd) and an M4, and a queue server; the same again with the Pi carrying
what is sent (`DATA READ USING 1`), and with one machine on its Pi and the other on its M4. It needs the cyborg-pi project beside
this one (or `CYBORGPI=`) and `unidos.rom` (`UNIDOS=`).

`xbuild.js` builds the BASIC5X extension ROMs (`src/x`: `build/basic5x_floppy.rom`,
`build/basic5x_music.rom`, and the three `BASIC5X.DATA` ROMs, `build/basic5x_data.rom`,
`basic5x_data_fr.rom`, `basic5x_data_es.rom`, whose text `mkhelp.js` packs first from
`src/x/help`). `xtest.js` tests FLOPPY, DATA's tables, and the errors and `CAT HELP` with
each language's ROM and with none (`test/ext`). `build/basic5x_zoscii.rom` is built by
`v5build.js`, with BASIC5.
`sndtest.js` tests `SOUND USING` and `MUSIC` (`test/snd`): `b5run.py --snd=` fits stand-ins
for a PlayCity, a Speak&SID and a LambdaSpeak 3 and logs what is written to them. With a
UniDOS ROM named it also runs `MUSIC` against the Pi. `timetest.js` tests the clocks and the
`MF2:` table (`test/time`) the same way (`--clk=`, `--mf2`). `unidostest.js` is the UniDOS seek test
(`docs/UNIDOS-RANDOM-ACCESS.md`).

## Folders

- cyborgpi (it was called Streamer), the UniDOS node ROM for the Pi's services (`cyborgpi.rom`), is
  not here any more: it is in Cyborg Pi, the cyborg-pi project, as `clients/unidos` (its own src,
  build, docs, examples, tools and test: see `cyborg-pi/clients/unidos/README.md`).
  Cyborg Pi's repository: https://github.com/PrimalNinja/cyborgpi
- `sprcomp`: SPRCOMP, the sprite compiler (NTC BASIC): .SPR images into the compiled sprites ROM
  C draws (`sprcomp/README.md`, `docs/SPRITES.md`)
- `speech`: BASIC5's speech ROMs, BASIC5X.SPEECH and BASIC5X.SAYDATA: Cyborg Speech's voice
  (`speech/README.md`; its own src, tools and build)
- `src/v5`: the source
  - `a/`: ROM A
  - `b/`: ROM B
  - `c/`: ROM C (BASIC5's own VDP: the CPC's software sprites, the ASIC's hardware sprites)
  - `d/`: ROM D (the GUI, the tables, the sound chips, the BASIC5X ROMs; the Pi and M4 routines it shares with ZOSCII)
  - `z/`: the BASIC5X.ZOSCII extension ROM (the Pi's zoscii service, the M4's sockets, ZOSCII MQ)
  - `common/`: in every ROM (the gate between them)
  - `inc/`: RAM layout, error numbers, keywords, firmware calls
- `src/x`: the BASIC5X extension ROMs (`floppy.asm`: BASIC5X.FLOPPY; `music.asm`: BASIC5X.MUSIC;
  `data.asm`, `data_fr.asm`, `data_es.asm`: BASIC5X.DATA in English, French and Spanish, with
  their code in `inc/datacode.asm` and their text in `help/`; `docs/BASIC5X.md`)
- `tools`:
  - `v5build.js` (build)
  - `v5far.js` (the calls between the ROMs)
  - `v5jrfix.py` (turns out-of-range jr into jp)
  - `mktokens.js` and `keywords.txt` (the keyword tables)
  - `regress.js`, `b5run.py` and `mkdsk.js` (the tests)
  - `mkhelp.js` (packs the errors' words and the help for the BASIC5X.DATA ROMs)
  - `xbuild.js` (builds the extension ROMs), `xtest.js`, `sndtest.js` and `timetest.js` (their tests, SOUND USING's, the clocks' and MF2:'s)
  - `ztest.js` (the ZOSCII commands' tests) and `mqstub.js` (a stand-in ZOSCII MQ server for them)
  - `mkbig.js` (makes `test/bas5/BIG.bas`)
  - `mksprites.js` (makes `examples/sprites`' images)
  - `sprcomp.js` (the sprite compiler, the same as SPRCOMP: for building discs) and
    `sprcompbuild.js` (builds SPRCOMP with NTC)
  - `v5diff.sh` (shows a test's differences)
  - `mkcpr.js` (a 6128 Plus cartridge: BASIC5 with the Amstrad or the new lower ROM)
  - `bastime.js` (statement timings: BASIC5 against BASIC 1.1)
  - `buildall.js` (the builder: everything from source), `testall.js` (every suite),
    `dropcheck.js` (the checks before a drop), `mkexamples.js` (the examples' files and the
    discs), `dsklist.js` (what is on a disc), `b5matrix.js` (a build on a grid of machines)
  - `cap32/` (the Caprice32 core the tests run in: patch, build script, binary) and `1984/`
    (the 1984 emulator with its trace patch, build script, binary and `run1984.js`)
  - `README.md`: every tool - what it does, how it is built, how it is run
- `test`: the regression tests, their programs and expected screens, and a benchmark
- `examples`: `tables` (the ROMs and the catalogue read as data), `floppy` (the FLOPPY extension ROM), `sound` (SOUND USING: more sound chips), `music` (the MUSIC extension ROM), `sprites` and `balls` (sprites on every display) and `zoscii` (a message from one
  CPC to another: `FRED.BAS` and `BARNEY.BAS`)

## Licence

BASIC5 is under the licence in `LICENSE`: the MIT License, and the UNINTELLIGENCE Software
License v2.0 (no rebranding; attribution). © 2026 Cyborg Unicorn Pty Ltd.

## ZOSCII's licences

BASIC5's ZOSCII commands use the ZOSCII family. Those have their own licences:

- **ZOSCII** is under the MIT License: https://github.com/PrimalNinja/cyborgzoscii
- **Some of the ZOSCII protocols** (BRICS and BRICS2 among them) are under the UNINTELLIGENCE
  Software License: https://github.com/PrimalNinja/cyborgzoscii-u

The `BASIC5X.ZOSCII` ROM holds none of the encoding itself: the Pi (Cyborg Pi's `zoscii` service,
https://github.com/PrimalNinja/cyborgpi) does it. The ROM
gives the commands, talks to the Pi and carries what is sent over the M4.

