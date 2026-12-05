# BALLS - shoot the bouncing balls, on any of cyborgpi's screens

**Out of date:** this game was written for an earlier cyborgpi (its GRAPHICS:CMD and
GRAPHICS:CONFIG files, and CPC and ASIC targets inside cyborgpi). cyborgpi now has GRAPHICS:
(the display) and STREAMER: (the commands), and the CPC and ASIC targets are moving into
BASIC5. It will be rewritten with BASIC5's GRAPHICS, SPRITE and ANIMATE keywords when they are.

A BASIC5 game that shows the same sprite commands drawing on whichever screen is chosen at
the start:

- **1-7: the Pi** (through cyborgpi and a CPC-CPLink), in any of its display profiles: V9938,
  V9990, ZX Spectrum Next, Mega Drive, 720, 1080 or 2160 lines.
- **8: the 6128 Plus's ASIC** hardware sprites.
- **9: the CPC 6128's own screen,** with compiled sprites, double buffered (`GRAPHICS USING 1`,
  `GRAPHICS START`, `GRAPHICS SWAP`).

Q A O P move the cross-hair, Space shoots, Esc stops.

## How it works

Everything goes to cyborgpi through files, the same way for each target:

- **GRAPHICS:CONFIG** gets `TARGET=PI`, `CPC` or `ASIC`. For the CPC and the ASIC it also gets
  `MEMORY=start,length`: memory the game keeps free with MEMORY, where cyborgpi keeps its
  tables and the patterns.
- **The patterns** (`BALLS.` + the target's extension) are LOADed and SAVEd into the target's
  folder: `GRAPHICS:V9990/PAT`, `GRAPHICS:CPC/PAT`, `GRAPHICS:ASIC/PAT` and so on, and the
  palette into `.../PAL`. (PAT and PAL are PATTERNS and PALETTE: BASIC5 keeps 20 characters of
  a file name.) For the Pi, the profile is then opened with the &80 OPEN opcode.
- **A frame** is the cross-hair's and the balls' POS commands and a COMMIT, kept in a string;
  the positions are POKEd into it. The game moves the balls itself and bounces them off the
  edges. It's sent with `OPENOUT "graphics:cmd": PRINT #9,a$+f$;: CLOSEOUT`.
- **Space** checks which balls are under the cross-hair's middle; a shot ball gets a SHOW 0
  and comes back later with a new SPR.
- Only the setting up is different for each target. The game loop is the same.

## The files

| file | what |
|---|---|
| `BALLS.BAS` | the game (an ASCII listing; `RUN"BALLS"`) |
| `BALL.TXT`, `CROSS.TXT` | the two pictures, as text (16 x 16, a pen a character) |
| `BALLC.TXT`, `CROSSC.TXT` | the same for the CPC's mode 0, 8 x 16 (its pixels are twice as wide) |
| `PALETTE.TXT` | their pens' colours (red green blue) |
| `BALL.CSP`, `CROSS.CSP` | the pictures as compiled sprites for the CPC (mode 0, XOR) |
| `BALLS.CPC` | both compiled sprites as one set, the file for GRAPHICS:CPC/PATTERNS |
| `BALLS.V38`, `.V99`, `.ZXN`, `.PI` | both pictures in each Pi profile's pattern format (`.V99` is the ASIC's too) |
| `BALLS.DSK` | the game and its pattern files on a disc |
| `test/` | the emulator scripts it was tried with |

Made from the pictures with:

    node tools/cspc.js examples/balls/BALLC.TXT examples/balls/BALL.CSP
    node tools/cspc.js examples/balls/CROSSC.TXT examples/balls/CROSS.CSP
    node tools/cspc.js --set examples/balls/BALLS.CPC examples/balls/BALL.CSP examples/balls/CROSS.CSP
    node tools/patc.js V38 examples/balls/BALLS.V38 examples/balls/PALETTE.TXT examples/balls/BALL.TXT examples/balls/CROSS.TXT
    (and the same for V99, ZXN and PI)
    node tools/mkdsk.js examples/balls/BALLS.DSK BALLS.BAS=examples/balls/BALLS.BAS@ascii BALLS.CPC=examples/balls/BALLS.CPC BALLS.V38=examples/balls/BALLS.V38 BALLS.V99=examples/balls/BALLS.V99 BALLS.ZXN=examples/balls/BALLS.ZXN BALLS.PI=examples/balls/BALLS.PI

## Running it

ROMs: basic5a.rom and basic5b.rom in slots 0 and 1, UniDOS, and cyborgpi.rom (cyborgpi: Cyborg Pi's
clients/unidos/build) in a free slot. For the Pi, the Pi must be running Cyborg Pi (cosd).

In the emulator (from the BASIC5 folder; UniDOS.rom without its 128-byte header):

    python3 tools/b5run.py examples/balls/test/CPC.tst out.txt --rom=0:build/basic5a.rom,1:build/basic5b.rom,5:PATH/cyborgpi.rom,6:PATH/unidos.rom --disc=examples/balls/BALLS.DSK --png=out
    python3 tools/b5run.py examples/balls/test/ASIC.tst out.txt --model=6128+ --rom=(the same) --disc=examples/balls/BALLS.DSK --png=out
    python3 tools/b5run.py examples/balls/test/PI.tst out.txt --rom=(the same) --disc=examples/balls/BALLS.DSK --cosd=PATH/cyborg-pi --png=out

## Speed

BASIC is the limit: the game moves six balls and the cross-hair itself and sends a frame
through UniDOS (about 25 ms of it). On the CPC's screen that's about 2 frames a second.
