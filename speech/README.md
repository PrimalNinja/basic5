# BASIC5's speech ROMs

© 2026 Cyborg Unicorn Pty Ltd

Cyborg Speech's voice for BASIC5: any English text said with no recordings and no word list.
Two BASIC5 extension ROMs (`docs/BASIC5X.md`), each in any ROM slot from 1 to 251.

| ROM | file | what |
|---|---|---|
| `BASIC5X.SPEECH` | `build/speech3x.rom` | the commands, the text end, the voice, the player's tables |
| `BASIC5X.SAYDATA` | `build/saydatax.rom` | the voice's tables (16K): needed to make a voice, not to say one |

## The commands

```
SPEECH PREPARE "R:HELLO","Hello. I am your Amstrad."
SAY "R:HELLO"
DATA SAVE "R:HELLO","HELLO.SPK"
DATA LOAD "R:HELLO","HELLO.SPK"
SPEECH PREPARE "R:PH","HH EH L OW , W ER L D .",1
SPEECH PITCH 140
SPEECH USING 0
```

- **`SPEECH PREPARE "R:name",text[,1]`** makes the voice saying text and keeps it in the data
  memory as name. With `,1` the text is phoneme names. One of that name already there is
  replaced.
- **`SAY "R:name"`** says it.
- **`SPEECH PITCH n`** is the pitch for the prepares that follow: 62 to 250 Hz, 0 the usual (108).
- **`SPEECH USING d`** chooses the player. 0, the CPC's sound chip, is the only one yet.

## How it differs from Cyborg Speech's CPC ROM

Cyborg Speech's CPC ROM (`|CY`) makes the voice into the second 64K and plays it from there,
and keeps nothing. BASIC5 uses that memory itself, so here the two halves are apart:

- **Prepare** makes the voice into an entry in the data memory (R:).
- **Say** plays an entry.

So a voice is made once and said as often as wanted, at once. It is an ordinary entry:

- `DATA SAVE`, `DATA LOAD`, `DATA COPY`, `DATA RENAME`, `DATA DELETE` and `DATA` work on it.
- A program can load phrases made earlier and say them with only `speech3x.rom` fitted.
- It is a sample as `tools/mkmusic.js` makes them: "B5S", 1, the period (128 microseconds, 2
  bytes), then 8-bit samples at 7812.5 a second. So `MUSIC PLAY "R:name"` plays it too (on one
  channel, or on a DAC), and `SAY` says any sample made at `--rate=7812`.
- A second of speech is about 7.8K.

## What they use

- **No memory of their own.** `BASIC5X.SPEECH`'s one byte in BASIC5's block is the pitch.
- **Prepare** works in BASIC5's two file buffers (&0760-&175F), so File already open if a file
  is being read or written. Interrupts are off but for the moments it hands samples to BASIC5.
  It takes about as long as the text takes to say. `TIME` loses that long.
- **Say** copies its three volume tables (768 bytes) into the input file's buffer, so both
  files must be closed. Interrupts are off while it speaks and no key is looked at. The sound
  chip's registers 7 to 10 are put back after.
- **Keys pressed while either works are lost.**
- **BASIC5's ROM D does the writing and the playing** (`src/v5/d/speech.asm` at &C022,
  `src/v5/d/music.asm` at &C01F with bit 6 of the device set). So these ROMs need a BASIC5 of
  build 20261212 or later.
- **A plain 128K machine has no data memory:** Data memory full, unless `GRAPHICS USING` gives it some.

## What it says when it can't

| message | when |
|---|---|
| File already open | prepare, with a file being read or written |
| SPEECH: close the files first | say, the same |
| Improper argument | `"S:name"`; a name that isn't a tag; say, an entry that isn't a sample |
| Tag not found | say, no entry of that name |
| Data memory full | prepare, no room (what was written is given back) |
| SPEECH: the BASIC5X.SAYDATA ROM is not fitted | prepare, with no tables |

A wrong count of values, a pitch out of range or a player other than 0 shows how the commands go.

## Not done yet

- **The 6128 Plus's DMA as a player** (`SPEECH USING 1`). The plan: the same entry, fed to the
  DMA from a small buffer, so a program carries on while it speaks.
- **A voice longer than 255 characters of text** is made as several entries.

## The files

| | |
|---|---|
| `src/speech3x.asm` | `BASIC5X.SPEECH`: the commands, and the part that runs in the file buffers |
| `src/saydatax.asm` | `BASIC5X.SAYDATA`: the tables with an extension ROM's header |
| `src/v3core.asm`, `v3front.asm`, `core.asm`, `v3vars.inc` | Cyborg Speech's voice, its text end and the NRL rules' code, as they are in its project (`cpc/src`) |
| `src/gen/rules.inc`, `v3data.bin`, `v3tab.inc` | the rules, the tables and where things are in them, as Cyborg Speech's builder makes them (`cpc/build/gen`). To change the voice, build it there and copy the three across |
| `tools/build.js` | builds both ROMs: `node tools/build.js` (sjasmplus on the path, or `SJASMPLUS=`). BASIC5's `tools/buildall.js` runs it |
| `build/` | `speech3x.rom`, `saydatax.rom`, each with its `.sym` and `.lst`; `gen/tab3.inc`, the player's volume tables, worked out from `v3data.bin` |

`node tools/xtest.js` in BASIC5 tests them (`test/ext/SPEECH.tst`, `SPEECH0.tst`).
