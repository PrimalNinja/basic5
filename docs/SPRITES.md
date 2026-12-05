# Compiled sprites: the .SC0 / .SC1 / .SC2 files

BASIC5's own VDP (ROM C: `GRAPHICS "cpc"`, `"asic"`, `"asic soft"`) draws sprites that were
compiled ahead of time, from the same .SPR images the Pi's displays use. A compiled sprite is
one file for one screen mode: NAME.SC0 for mode 0, NAME.SC1 for mode 1, NAME.SC2 for mode 2.

- **Making them:** SPRCOMP, the utility in `sprcomp/` (NTC BASIC, run on the CPC from
  `sprcomp/sprcomp.dsk`), or `node tools/sprcomp.js MODE NAME.SPR NAME.SCn` (the same compiler,
  for building discs). Their output is the same, byte for byte.
- **Using them:** a program puts the file in S: and uses the image by name:

  ```
  GRAPHICS USING 1,112
  DATA LOAD "S:BALL","BALL.SC0"
  MODE 0:GRAPHICS "cpc"
  SPRITE USE 1 TO 8,"ball"
  ```

  USE finds the name in S: (Tag not found if it isn't there) and checks the header (File type
  error if it isn't one ROM C draws: see the checks below). Every ID using a name shares it.
- **They stay in S:** over GRAPHICS, UNUSE and RUN, until DATA DELETE, DATA CLEAR "S:" or a
  reset.
- **One file is one S: entry,** so 16K at most. An S: entry is one run of blocks in one page.

## The layout

All offsets are from the file's start (the image's base in S:). Words are low byte first.

| offset | size | what |
|---|---|---|
| 0 | 1 | W: width in pixels (1-64) |
| 1 | 1 | H: height in pixels (1-64) |
| 2 | 1 | N: frames |
| 3 | 1 | WB: bytes across in the code: (W + 2 x SH - 2) / SH |
| 4 | 1 | SH: pixels a byte, which is how many pixel shifts there are: 2 (mode 0), 4 (mode 1), 8 (mode 2) |
| 5 | 1 | MODE: the screen mode it's for (0, 1, 2) |
| 6 | 1 | DELAY: frames between sequence steps (1 up; a .SPR's 0 is 1) |
| 7 | 1 | SEQN: sequence steps (1-16) |
| 8 | 16 | SEQ: the steps: a frame (1 up), or 256 - n to go back to step n (255: step 1) |
| 24 | 4 | HB: the hit box x, y, w, h (all 0: the whole image) |
| 28 | 2 | RAW: the pixels' offset |
| 30 | 2 | MAGIC: "SC" |
| 32 | 1 | VER: the layout's version, 1 |
| 33 | 1 | METHOD: how the code draws: 0 XOR |
| 34 | 2 | VWRAP: the address the code calls to step past a character row |
| 36 | 2 | SAVE: bytes the method keeps for each sprite and screen (0 for XOR) |
| 38 | 2 x N x (SH + 1) | OFS: each code's offset. Frame f (0 up), shift s (0 to SH - 1): entry f x (SH + 1) + s. Entry f x (SH + 1) + SH is frame f's stamp |
| RAW | W x H x N | the pixels, a byte each (the pen, 0 clear), frame after frame, row after row. Hardware sprites (the ASIC's) are copied from these |
| after | | the code |

**The sequence** is the .SPR's, up to 16 steps (more are dropped). A .SPR with none gets 1, 2,
... N (15 at most) and then 255 (over again).

## The code (method 0: XOR)

Each frame has a routine for each pixel shift: shift s puts the frame's left pixel at pixel s of
its first byte, so a sprite can be at any pixel. Each routine is called with HL = the screen
byte of its top left, both ROMs off, its own page in at &4000 or &C000. It draws by XOR, so
calling it again takes it off ("off" is the same code as "on"; nothing is kept).

For each row:

- the row's bytes that aren't 0, taken from whichever end is nearer where HL is (the rows go
  back and forth: no PUSH or POP), with `INC HL` (&23) or `DEC HL` (&2B) to each, and for each
  `LD A,(HL) / XOR n / LD (HL),A` (&7E &EE n &77);
- then the step down a line: `LD A,H / ADD A,8 / LD H,A / AND &38 / CALL Z,VWRAP` (&7C &C6 &08
  &67 &E6 &38 &CC, VWRAP's address). The call is taken only past a character row.

After the last row with any bytes: `RET` (&C9); the steps after it are left out.

**The stamp** (entry SH of each frame) is the frame at shift 0 written into the picture: the
same rows and steps, with `LD (HL),n` (&36 n) for a byte the frame fills, else
`LD A,(HL) / AND m / OR n / LD (HL),A` (&7E &E6 m &F6 n &77), m the mask of the pixels it
doesn't have (pen 0 leaves what's there). ROM C also reads a stamp's code as data, to stamp at
a pixel that isn't the start of a byte.

**A pixel's bits** in a byte (pixel 0 is the left):

- mode 0 (2 a byte): pen bits 0, 1, 2, 3 go to bits 7, 3, 5, 1 of pixel 0, and one lower for
  pixel 1;
- mode 1 (4 a byte): pen bits 0, 1 to bits 7, 3 of pixel 0, one lower for each pixel to the
  right;
- mode 2 (8 a byte): pen bit 0 to bit 7 - the pixel.

## What ROM C checks at USE

- MAGIC is "SC" and VER is 1;
- METHOD is 0 and SAVE is 0 (the only method it draws yet);
- MODE is the screen's mode at the GRAPHICS;
- VWRAP is its own runner's (&0508). A compiled sprite calls it by address, so a ROM C whose
  runner moved needs its sprites compiled again; the check stops a wrong one being run.

Anything else is File type error.

## Later methods

The header has room for other ways of drawing, chosen by the compiler that makes the file:
masked sprites (AND / OR) that keep the bytes under them (SAVE bytes for each sprite and screen)
and put them back to take themselves off, plain copies, and so on. A method that doesn't take
itself off by drawing again would add its "off" codes after the "on" ones. ROM C draws only
method 0 now.
