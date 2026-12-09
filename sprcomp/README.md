# SPRCOMP: BASIC5's sprite compiler

SPRCOMP makes a .SPR image (the same file the Pi's displays use) into a compiled sprite for one
screen mode: NAME.SC0, NAME.SC1 or NAME.SC2. BASIC5's own VDP (ROM C: `GRAPHICS "cpc"`,
`"asic"`) draws compiled sprites straight from S::

```
DATA LOAD "S:BALL","BALL.SC0"
SPRITE USE 1 TO 8,"ball"
```

The layout of the files is in `../docs/SPRITES.md`. SPRCOMP makes method 0, XOR.

## Running it

`sprcomp.dsk` has SPRCOMP.BIN and the sprites example's images. Put your .SPR files on a disc
with SPRCOMP.BIN (or SPRCOMP.BIN on the disc with them), then:

```
RUN"SPRCOMP
```

- **Image:** a name without its .SPR (BALL). Enter on its own ends.
- **Modes:** the modes to compile it for, as digits: `0`, or `01`, or `012`.
- It writes NAME.SC0 / SC1 / SC2 to the same disc and says how big each is. More than 16K
  (one S: entry) isn't written.

A 16 x 16 sprite with 4 frames takes about 4 seconds in mode 0, 5 in mode 1 and 7 in mode 2.

It runs with BASIC 1.1 or BASIC5 (it starts AMSDOS again itself after `RUN"`), and needs 42K
below &A600.

## Files

| file | what |
|---|---|
| `SPRCOMP.BAS` | the source: NTC BASIC, platform cpcfw |
| `SPRCOMP.BIN` | built |
| `sprcomp.dsk` | SPRCOMP.BIN with the example's .SPR files |

## Building it

With NTC (the folder that has `test/cli.js`) and sjasmplus:

```
node tools/sprcompbuild.js PATH/TO/ntc [PATH/TO/sjasmplus]
```

That compiles `SPRCOMP.BAS` for cpcfw into `SPRCOMP.ASM`, assembles it to `SPRCOMP.BIN` (with
`SPRCOMP.sym` and `SPRCOMP.lst`) and makes `sprcomp.dsk`.

`tools/sprcomp.js` is the same compiler in JavaScript, for building discs on a PC:
`node tools/sprcomp.js 0 BALL.SPR BALL.SC0`. Its output and SPRCOMP's are the same, byte for
byte.
