# sprites: BASIC5's sprites on every display

`SPRITES.BAS` is a performance demo for BASIC5's SPRITE keywords on the display you choose:
the CPC (software sprites), the 6128 Plus (the ASIC's hardware sprites too), or one of the Pi's
VDPs (V9990, ZX Spectrum Next, Mega Drive, 720p) through cyborgpi.

1. **The display,** then **installing the images:** on the CPC and the Plus, the compiled
   sprites (.SC0, mode 0) go from the disc into S: (DATA LOAD); on the Pi, the .SPR files go
   into its store as `PI:SPRITES/R/` (`|COPY`). Say N if they're there already (S: keeps them
   over RUN; a reset empties it).
2. **The keys** are shown; any key starts it.
3. **Each screen:**
   - **The level:** a brick wall round the screen with a hole in the middle, platforms and
     lanterns. All of it is stamps (SPRITE STAMP), timed: the top line shows the build time.
   - **Autonomous balls** (SPRITE SPEED, AUTO) bounce in the hole (SPRITE AREA), at about a
     pixel a frame (faster, they jump between the CPC's drawing steps):
     - 16 "hardware" balls (the ASIC's on the Plus; the Pi's);
     - 8 software ones.
   - **The man:** the arrow keys move him (SPRITE MOVE).
   - **Two rocks** head for the man by themselves (SPRITE HOME).
   - **The lanterns** animate: each is a hidden sprite stamped again with its next frame
     (FREEZE, STAMP), every 24/300 s.
   - **The second line:** the BASIC loop's passes a second, and the hits counted.
4. **The screens,** SPACE for the next:
   - **Sprites:** no hit tests.
   - **Player hits:** the man against everything (a HIT rule, SPRITE HITS each pass).
   - **Bounce off:** the balls against each other, not passing (+128): they bounce.
   - **Near checks:** only the man against the two rocks (HIT(a,b)).
5. **Keys:**
   - M: the man and the rocks on/off.
   - H: the hardware balls on/off.
   - S: the software balls on/off.
   - D: double buffering on/off (the display opened again).
   - Q: the end.

## Files

| file | what |
|---|---|
| `SPRITES.BAS` | the program (ASCII) |
| `SPRITES4.BAS` | a small variant for the CPC's display: 4 software balls moving by themselves and the man on the arrow keys, with the loop's passes a second (Q ends) |
| `SPRITESP.BAS` | the same for the 6128 Plus: 8 balls and the man, all ASIC hardware sprites |
| `BALL.SPR` | 16 x 16, 4 frames: a ball whose highlight turns |
| `MAN.SPR` | 16 x 16, 2 frames: walking |
| `ROCK.SPR` | 24 x 24, 2 frames: too big for a hardware sprite |
| `TILE.SPR` | 16 x 16, 2 frames: bricks, a block (every pixel set) |
| `LAMP.SPR` | 8 x 16, 3 frames: a lantern's flame (every pixel set) |
| `STAR.SPR` | 8 x 8, 1 frame |
| `*.SC0`, `*.SC1` | the images compiled for modes 0 and 1 (`docs/SPRITES.md`): the demo uses .SC0 |
| `sprites.dsk` | the three programs, the .SPR files and the .SC0 files |

The images are 4 bits a pixel (pens 1-15, 0 clear). `node tools/mksprites.js examples/sprites`
makes them again; `node tools/sprcomp.js 0 BALL.SPR BALL.SC0` (or SPRCOMP on the CPC, in
`sprcomp/`) compiles them. The disc: `node tools/mkdsk.js sprites.dsk SPRITES.BAS@ascii SPRITES4.BAS@ascii SPRITESP.BAS@ascii BALL.SPR
MAN.SPR ROCK.SPR TILE.SPR LAMP.SPR STAR.SPR BALL.SC0 MAN.SC0 ROCK.SC0 TILE.SC0 LAMP.SC0 STAR.SC0`.

## What it needs

- **The CPC and the Plus:** BASIC5's three ROMs (A, B and C in three slots in a row) and an
  expansion (S: and R: are in its RAM: `GRAPHICS USING 1,32` gives S: 32K, which holds all the images and fits in a memory slot too).
- **The Pi:** cyborgpi and UniDOS too, a CPC-CPLink, and the Pi running Cyborg Pi (cosd).

Run it with `RUN"SPRITES"`.
