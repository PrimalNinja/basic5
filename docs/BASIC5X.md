# BASIC5X: extension ROMs

BASIC5 itself is four ROMs in a row, and that is all its gate handles. A BASIC5X ROM is a
fifth, sixth, tenth: any ROM in any slot from 1 to 251 whose name starts `BASIC5X.` adds
to BASIC5. Needs ROM D.

| ROM | file | adds |
|---|---|---|
| `BASIC5X.DATA` | `build/basic5x_data.rom` (English), `basic5x_data_fr.rom`, `basic5x_data_es.rom` | the errors' words and the online help (`CAT HELP`) |
| `BASIC5X.ZOSCII` | `build/basic5x_zoscii.rom` | KEY's and DATA's network words (`docs/ZOSCII.md`) |
| `BASIC5X.FLOPPY` | `build/basic5x_floppy.rom` | `FLOPPY`'s commands |
| `BASIC5X.MUSIC` | `build/basic5x_music.rom` | `MUSIC`'s commands |
| `BASIC5X.SPEECH` | `speech/build/speech3x.rom` | `SPEECH`'s commands and `SAY` (`speech/README.md`) |
| `BASIC5X.SAYDATA` | `speech/build/saydatax.rom` | the voice's tables, for `SPEECH PREPARE` |

- The firmware leaves them alone: they are extension ROMs (type 2), so they are not started,
  not given memory at start-up, and BASIC 1.1 cannot call them.
- They take no memory of their own. BASIC5 keeps one byte for each (below).
- BASIC5 looks through the ROMs once, the first time a command is not found (or an error's
  words, the help, or a KEY or DATA network word is wanted), and keeps the numbers of up to 8
  BASIC5X ROMs. The first named `BASIC5X.DATA` and the first named `BASIC5X.ZOSCII` are the
  two BASIC5 itself calls: their numbers are kept apart.
- A ROM board that only looks at the low bits of the ROM number shows the same ROM again in
  higher slots. A slot that shows a lower slot's ROM again is skipped.

## How a command is found

A statement that starts with a plain name is looked for in this order:

1. BASIC5's keywords
2. BASIC5's own commands (FIND, REPLACE and the rest) and the RSXs
3. the BASIC5X ROMs' commands, in ROM number order
4. Syntax error

A command can be more than one word: `FLOPPY TRACK READ`. The words after the first can be
BASIC keywords (READ, WRITE, SAVE). The first word cannot be a keyword.

A BASIC5X command takes about 15 ms to reach on a 6128, against 6 ms for an RSX and half a
millisecond for a keyword. Most of it is the firmware looking for an RSX of that name first.

## The ROM's layout

| address | what |
|---|---|
| &C000 | 2 (an extension ROM), then mark, version, modification |
| &C004 | the address of the name: `BASIC5X.name`, the last letter with bit 7 set, then a 0 |
| &C006 | a `jp`: the ROM's service. BASIC5 calls it in `BASIC5X.DATA` and `BASIC5X.ZOSCII` (below); in any other ROM it is not called |
| &C009 | the address of the command table |
| &C00B | a `jp` for each command, in the table's order |

The command table: for each command a length, then that many bytes; a 0 ends the table.

- A word is capital letters and digits, with one space between words.
- A word that is a BASIC keyword is its token (READ is &C3, WRITE &D9, SAVE &CB).
- Where two commands start alike, the longer goes first (`FLOPPY TRACK READ` before `FLOPPY`).
- A command is up to 39 bytes.

## How a command is called

As an RSX is: A = how many parameters, IX at the last one (the first is at IX+2(n-1)); a
number as 2 bytes, a string as the address of its descriptor. The first parameter needs no
comma in front: `FLOPPY TRACK READ 5,&8000`. The ROM is selected, with main RAM at
&4000-&7FFF, and returns with `ret`.

## BASIC5's block for them

Fixed addresses a BASIC5X ROM may read and use:

| address | what |
|---|---|
| &B079 | how many BASIC5X ROMs were found |
| &B07A | their ROM numbers (8 bytes) |
| &B082 | 3 bytes for a far address (for `rst &18`), free for the ROM that is running |
| &B085 | one byte for each ROM (8 bytes, in the same order as &B07A), 0 after the search |

A ROM finds its own byte by looking for its number (`KL CURR SELECTION`) at &B07A.

## BASIC5X.DATA

The errors' words and the online help: text BASIC5 keeps out of its own ROMs. One ROM a
language (`src/x/data.asm`, `data_fr.asm`, `data_es.asm`; the code they share is
`src/x/inc/datacode.asm`), all with the same name: fit one, and BASIC5 uses the first it
finds. Another language is another ROM; BASIC5 never changes. Each is about 5K.

- **Errors.** With the ROM an error reads as words (`Syntax error in 120`, `Erreur de syntaxe
  en 120`, `Error de sintaxis en 120`). Without it, its number: `GURU MEDITATION ERROR #0002
  in 120`. `ERR`, `ERL` and `ON ERROR GOTO` are the same either way.
- **`CAT HELP`** lists the help's words across the screen; **`CAT HELP word`** shows the syntax
  of each form the word has, a line each, with a name for every value (in the ROM's language).
  ESC pauses, ESC again stops. Improper argument without the ROM or for a word it hasn't.
- **It has no commands.** BASIC5 (ROM D, `data_call`) far-calls its service at &C006:

  | A | in | out |
  |---|---|---|
  | 0 | E = an error's number, HL = a buffer | its words in the buffer, a 0 after them; carry set. 254 is the word before a line number (" in "); a number with no message has "Unknown error" |
  | 1 | BC = n (0 up), HL = a buffer | the help's nth word; carry set, or clear past the last |
  | 2 | DE = a word (capitals, a 0 after it), BC = n, HL = a buffer | the word's nth line; carry set, or clear past its last line (or if the help hasn't the word) |

- **The text** is `src/x/help/`: `errors.txt` (each message in the three languages), `help.txt`
  (a word, a tab, a syntax line: keywords in capitals, a value's name in small letters) and
  `words.txt` (each value's name in French and Spanish). `tools/mkhelp.js` (run by
  `tools/xbuild.js`) packs them into `help/gen_en.asm`, `gen_fr.asm`, `gen_es.asm`:
  - a dictionary of the 128 pieces of text that save the most, end to end, each one's last
    character with bit 7 set; a byte from &80 up in a line is piece number byte - &80;
  - the messages, one after another, a 0 after each;
  - the help's index: each word (its last character with bit 7 set) with the address of its
    lines straight after it, and a 0 at the end, as an RSX's name table with an address a name;
  - each word's lines, a 13 between them and a 0 after the last.
- **A new keyword needs its help:** `mkhelp.js` stops if a keyword in `tools/keywords.txt` or a
  command in `docs/BASIC5-REFERENCE.txt` has no line in `help.txt`.
- **Another language:** a column more in `errors.txt` and `words.txt`, its name in
  `mkhelp.js`'s list, and a `src/x/data_xx.asm` that includes its `gen_xx.asm`.

## BASIC5X.ZOSCII

`build/basic5x_zoscii.rom`: KEY's words (`KEY SWAP`, `CHAIN`, `RESTORE`, `LOAD`, `SAVE`, `LIST`,
`DELETE`, `READ`, `WRITE`) and `DATA READ` / `DATA WRITE` (`docs/ZOSCII.md`). Without it they
are Unknown command. About 4K.

- **It goes with one build of BASIC5.** It is the code that was in ROM D, and it still calls
  BASIC5's own routines (the expression evaluator, the errors, the Pi and M4 routines ROM D
  keeps) by their addresses. So it is built with BASIC5 (`node tools/v5build.js` makes it from
  `src/v5/z/`), not by `tools/xbuild.js`, and must be the one from the same build as ROMs A to D.
  The word at its &C00E is that build's mark (every address it calls, added up); ROM D
  checks it and refuses another build's ROM: "The ZOSCII ROM is another BASIC5's".
- **How it calls BASIC5:** its stubs have the same shape as BASIC5's own, but its gate
  (`src/v5/z/zgate.asm`) is the firmware's far call, since it can be in any slot: ROM A's
  number is put at &AE5D by ROM D as it calls in, and the far address goes in the block's 3
  bytes at &B082.
- **How BASIC5 calls it:** KEY's second word and DATA's READ / WRITE reach ROM D's `key_cmd`
  and `data_rw`, which far-call the ROM's &C006 and &C00B (HL at the word, A = it). Its
  command table is empty.

## Listing them

`DATA FETCH "ROM:"` lists every ROM, the BASIC5X ones among them (`examples/tables/ROMS.BAS`).

## Building

    node tools/xbuild.js

makes `build/basic5x_NAME.rom` from each `src/x/NAME.asm` (after `tools/mkhelp.js` has packed
the `BASIC5X.DATA` ROMs' text). `node tools/xtest.js` tests them: the FLOPPY ROM and the
tables (EXT), and the errors and the help with each language's `BASIC5X.DATA` and with none
(HELP, HELPFR, HELPES, GURU). `BASIC5X.ZOSCII` is built by `node tools/v5build.js` and tested
by `node tools/ztest.js`.

## BASIC5X.FLOPPY

`build/basic5x_floppy.rom`, the first one (`src/x/floppy.asm`). As it stands, a track at a time,
whatever is on the disc (it knows nothing of files):

| command | does |
|---|---|
| `FLOPPY d` | the drive the commands below use: 0 (A) and 1 (B) on the Amstrad controller, 2 (C) and 3 (D) on the Vortex interface's |
| `FLOPPY USING n[,size]` | the shape of a track: n sectors (1 to 26) of size bytes (256, 512 or 1024); 9 of 512 to start with |
| `FLOPPY TRACK READ t,address[,s[,side]]` | track t's sectors into memory from address, in the order of their numbers (9 of 512 bytes: 4608 bytes) |
| `FLOPPY TRACK WRITE t,address[,s[,side]]` | the same bytes from memory onto track t |
| `FLOPPY TRACK FORMAT t[,s[,side]]` | track t made new: empty sectors numbered from s (&C1 if left out) |

- s is the first sector's number: &C1 a data disc, &41 a system disc, &01 an IBM one (a +3's, a
  PCW's, an SC-3000's). Left out of READ and WRITE, or 0, it is the lowest number on the track.
- side is 0 or 1, and 0 when left out. To give a side and have the first sector found:
  `FLOPPY TRACK READ 5,a,0,1`.
- `FLOPPY USING` with the size left out: 1024 bytes for 1 to 5 sectors a track, 512 for 6 to 10
  and 256 for 11 or more. READ and WRITE go by the size the sectors' own headers say; FORMAT
  makes them the size given. (A name for a known disc, and working the shape out from the disc,
  come with the layers below.)
- The ROM drives the uPD765 itself (`src/x/inc/fdc.asm`), not through the disc ROM. So it does
  both controllers (the Amstrad one at &FB7E and &FB7F, the Vortex interface's at &FBF6 and
  &FBF7; the motor latch &FA7E is the same for both), both sides, 80 tracks and any sector
  count and size, with AMSDOS or UniDOS fitted or neither.
- The motor is turned on for a command and off after it.
- When a track cannot be done it says so and puts the head back over track 0 (the disc ROM
  tells a disc's format from the track under the head). A controller that isn't there (drive
  2 or 3 with no Vortex interface) is "the track could not be done" too: every wait has an end.
- A 40-track disc in an 80-track drive is not stepped twice yet.
- It is about 1.7K. Its one byte in BASIC5's block holds the drive and the track's shape.
- `node tools/xtest.js` tests it on discs of four shapes made by `tools/mkimg.js`, and with
  the controller at the Vortex ports (`tools/b5run.py --vortex`).

## BASIC5X.MUSIC

`build/basic5x_music.rom` (`src/x/music.asm`): MP3 tracks played by a player that already
holds the files. The CPC only says which track.

| command | does |
|---|---|
| `MUSIC PLAY n[,folder]` | track n (1 to 255) of the folder (1 to 99; 1 if left out), once |
| `MUSIC LOOP n[,folder]` | the same, over and over |
| `MUSIC STOP` | no music |
| `MUSIC PAUSE` | the track held where it is |
| `MUSIC CONT` | on from there |
| `MUSIC VOLUME v` | 0 (silent) to 15 |
| `MUSIC PLAY "R:name"` | a tune (MIDI) or a sample from the data memory, on device 3 to 7; on the Pi (2) the name is a file in its store |
| `MUSIC LOOP "R:name"` | the same; a tune over and over until ESC |
| `MUSIC USING d` | the player: 1 the LambdaSpeak's module, 2 the Pi, 3 Willy's MIDI, 4 a LambdaSpeak's MIDI out, 5 the Music Machine, 6 an Amdrum, 7 the CPC's own sound chip, 0 look again |

- **Two players:**
  - A LambdaSpeak 3's Catalex MP3 module, with its own microSD card. For each command the
    board is put in its serial mode (&F1 to &FBEE), the module's 8-byte command sent, and
    the board taken out again (&FF, 20). The module plays on by itself, so the board's
    speech still works over the music.
  - The Pi, through `cyborgpi.rom`'s `MUS:` device under UniDOS. The channel to the Pi's
    audio service is opened by the first command; each command after is one line
    (`PLAY MUSIC/MP3/02/003.MP3`, `LOOP ...`, `STOP`, `PAUSE`, `RESUME`, `VOL n`). Nothing but
    that line crosses the link. BASIC's output file must be closed when a command runs.
- **The files** are the same on both: folders `01` to `99`, each with `001.MP3` to `255.MP3`
  (the module only looks at the three digits a name starts with, so `001.MP3` suits both).
  On the Pi they are under its store's `MUSIC/MP3/`. A game keeps to one folder number, so
  several games' music shares one card.
- **Finding the player:** the first command looks for `cyborgpi.rom` (the Pi), then for a
  LambdaSpeak (it answers 16 at &FBEE once &F1 is sent). `MUSIC USING` says which when both
  are fitted, and `MUSIC USING 0` looks again. With no player the commands do nothing.
- **Timing:** a track starts some tenths of a second after its command, so it is for a
  level's music under effects from `SOUND`, not for anything on the beat.
- Its one byte in BASIC5's block: bit 7 a player was looked for, bits 0-2 which, bit 3 the
  Pi's channel is open. It is 1,198 bytes.

### Tunes and samples from the data memory

`MUSIC PLAY "R:name"` plays a file the CPC holds itself, on the device `MUSIC USING` chose.
The device says where the sound goes; the file says what it is.

| device | tunes (MIDI) | samples |
|---|---|---|
| 3 Willy's MIDI (its wavetable card) | &FEAC data, &FEAD control and status | - |
| 4 a LambdaSpeak 3's MIDI out | &FBEE in its serial mode at 31,250 baud | - |
| 5 the Music Machine | its 6850 at &F8EC-&F8EF | its DAC at &F8F0 |
| 6 an Amdrum | - | &FFxx |
| 7 the CPC's own sound chip (6128 and Plus) | - | channel B's volume, 16 levels |

- **Making the files:** `node tools/mkmusic.js in.mid out.b5m` and
  `node tools/mkmusic.js in.wav out.b5s [--rate=8000]`. Then
  `DATA LOAD "R:TUNE","OUT.B5M"` puts one in the data memory, as a compiled sprite is.
- **A tune** is "B5M", 1, 0, 0, then records: a wait (2 bytes, 300ths of a second since the
  record before), a count, that many MIDI bytes. The tool works the tempo out and gives every
  message its status byte, so the player only waits and sends. The program waits while the
  tune plays. ESC stops it, with every channel told "all notes off", and the program goes on.
- **A sample** is "B5S", 1, the period (2 bytes, microseconds a sample), then 8-bit unsigned
  samples, one channel. It plays from start to end with interrupts off, and no key is looked
  at: the processor has no time for either. One sample at a time, no mixing. Up to 640K.
  On the CPC's own chip a sample is 4 bits (the chip's 16 volume levels); channel B's tone
  and noise are off while it plays, and registers 7 and 9 are put back after.
- **Wrong pairing** (a sample to Willy, a tune to the Amdrum) is Improper argument. So is a
  file that is neither. Tag not found if the name isn't in the data memory.
- **The player is in BASIC5's ROM D** (`src/v5/d/music.asm`, entry at &C01F), because it reads
  the data memory. The MUSIC ROM far-calls it: ROM A's number is at &AE5D when an extension
  ROM's command is called, and ROM D is three above it. So the MUSIC ROM and BASIC5 must be
  of the same build date or later.
- **While it plays** the output file's 2K buffer is used, so File already open if a file is
  being written.
- **Willy and the Music Machine are not looked for.** A missing board is not an error: the
  bytes go nowhere. A LambdaSpeak that doesn't answer plays nothing.
- **The Pi (device 2)** plays the file itself: `MUSIC PLAY "MUSIC/MIDI/TUNE.MID"` sends
  `PLAY MUSIC/MIDI/TUNE.MID` (a `PI:` in front of the name is left off). The file is in the
  Pi's store; nothing but that line crosses the link.

## BASIC5X.SPEECH and BASIC5X.SAYDATA

`speech/build/speech3x.rom` and `speech/build/saydatax.rom`, in their own folder (`speech/`,
beside `flexdos/`): Cyborg Speech's voice. `speech/README.md` has all of it.

| command | does |
|---|---|
| `SPEECH PREPARE "R:name",text[,1]` | the voice saying text (any English; with `,1` phoneme names) made into the data memory as name |
| `SAY "R:name"` | it is said: the CPC's sound chip, three channels, 7812.5 samples a second |
| `SPEECH PITCH n` | the pitch for the prepares that follow: 62 to 250 Hz, 0 the usual (108) |
| `SPEECH USING d` | the player: 0 the CPC's sound chip, the only one yet |

- **A voice is an ordinary entry,** a sample as `tools/mkmusic.js` makes them, about 7.8K a
  second. `DATA SAVE`, `DATA LOAD`, `DATA COPY` and the rest work on it, and `MUSIC PLAY` plays it.
- **Making one needs both ROMs; saying one needs only `BASIC5X.SPEECH`.**
- **They take no memory.** Prepare works in the two file buffers and say in the input file's,
  so the files must be closed. Interrupts are off while either works.
- **ROM D does the writing and the playing.** Two entries at fixed addresses:
  - &C022 `x_speech` (`src/v5/d/speech.asm`): a new R: entry written a piece at a time. A = 0
    begin (HL = the tag's descriptor; HL back = the entry), 1 add (DE = bytes, BC = how many),
    2 make (HL = the entry), 3 give up. Any extension ROM that makes data can use it.
  - &C01F `x_music` with bit 6 of the device set: a sample on all three channels, a sample
    every 128 microseconds, each channel's volume from the caller's tables at &0800, &0900 and
    &0A00.
- `BASIC5X.SAYDATA` has no commands. `BASIC5X.SPEECH` finds it by the "S3DT" at its &C013.

## Where FLOPPY goes next

The aim: one ROM that reads and writes the discs of other machines in a CPC's drive.

### What a CPC's drive can and cannot read

- The CPC's controller is a uPD765A with a double-density (MFM) data separator. Anything
  double-density at 250 kbit/s can be read at the sector level, whatever the machine.
- Single density (FM: BBC DFS, early TRS-80, 8" CP/M) cannot. Neither can Apple or Commodore
  discs (not sectors as the 765 knows them), nor high density.
- Drive A is 40 tracks, one side. An 80-track double-sided 3.5" drive as B reads the bigger
  formats, and reads 40-track discs by stepping twice.

### Three layers

1. **Sectors.** Its own controller code in place of the disc ROM's hidden commands: done for
   whole tracks (above), any sector size (256, 512, 1024), any numbering, both sides, 80
   tracks, both controllers. Still to come: `FLOPPY TRACK VERIFY`, `FLOPPY SECTOR READ / WRITE`,
   and the sector headers handed to the program so it can find out what a disc is.
2. **The disc's shape.** A small record for each known format: tracks, sides, sectors a
   track, sector size, first sector number, reserved tracks, block size, directory entries,
   and which filing system. `FLOPPY USING "name"` picks one; `FLOPPY USING` with no name
   works it out from the sector headers and the boot sector.
3. **Files.** `FLOPPY DIR`, `FLOPPY FILE READ`, `FLOPPY FILE SAVE`. Two filing systems cover
   most of it:
   - **CP/M's directory**: CPC, Spectrum +3, Amstrad PCW, Tatung Einstein, Kaypro, the
     SC-3000's SF-7000 under CP/M. One piece of code; only the numbers in the shape differ.
   - **FAT12**: MSX, PC 360K and 720K, Atari ST.
   Others (the SF-7000's Disk BASIC, TR-DOS, MGT +D and SAM Coupe) are each their own small
   piece and can come later.

### The formats, briefly

| disc | sectors | filing | notes |
|---|---|---|---|
| CPC data | 9 x 512, &C1-&C9 | CP/M, no reserved tracks | AMSDOS's 128-byte file header |
| CPC system | 9 x 512, &41-&49 | CP/M, 2 reserved tracks | |
| Spectrum +3, PCW 180K | 9 x 512, 1-9 | CP/M, 1 reserved track | the shape is in the boot sector; +3DOS's own 128-byte file header |
| PCW 720K | 9 x 512, 80 tracks, 2 sides | CP/M | needs an 80-track drive |
| SC-3000 SF-7000 | 16 x 256, 1-16 | Disk BASIC's own, or CP/M | 256-byte sectors: needs layer 1 |
| Einstein | 10 x 512, 0-9 | CP/M | |
| Kaypro II | 10 x 512, 0-9 | CP/M | 5.25" |
| MSX, PC, Atari ST | 9 x 512, 1-9 | FAT12 | the shape is in the boot sector |

### What it needs from BASIC5

- **A buffer.** A ROM with no memory cannot hold a sector or a directory. Either the program
  gives an address (as now), or FLOPPY keeps its buffer as an entry in the data memory, as
  the windows do.
- **Entry points.** To give a proper BASIC error, hand a string back, or use the data memory,
  an extension ROM has to call into BASIC5. A short table of entries at a fixed place is
  the next thing to add.
- **Tables from extension ROMs.** A ROM could offer a table as well as commands. Then
  `DATA FETCH "FLOPPY:"` would list a foreign disc's files with the same loop as `"CAT:"`,
  and a list of the known formats could be a table too.

### What it gives

- A +3 or PCW disc's files copied onto a CPC disc (and back) by a short BASIC program.
- Whole-disc copies and images, track by track, into the data memory or to a file on a
  UniDOS drive.
- More drives than two, once the drive select code is in.
