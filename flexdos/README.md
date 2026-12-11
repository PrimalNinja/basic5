# FLEXDOS - a UniDOS driver ROM for floppy discs

One uPD765 disc controller, several disc formats, the format found from the disc itself.
UniDOS is the DOS; FLEXDOS is a driver ROM it calls, as it calls its Albireo, FatFs, M4 and
Nova ones.

**Where it is up to:** the skeleton. The ROMs start, UniDOS lists them (`|NODE`) and their
devices (`|DRIVE`). Nothing is read from a disc yet: the controller code and the filing code
come next.

## The ROMs

One source (`src/flexdos.asm`), a ROM for each drive. UniDOS allows a driver ROM 8 devices,
and a drive has 7.

| ROM | drive | controller |
|---|---|---|
| `build/flexdosa.rom` | DFA | the Amstrad one: &FB7E status, &FB7F data, unit 0 |
| `build/flexdosb.rom` | DFB | the same, unit 1 |
| `build/flexdosc.rom` | DFC | the Vortex interface's: &FBF6 status, &FBF7 data, unit 0 |
| `build/flexdosd.rom` | DFD | the same, unit 1 |

The motor latch is &FA7E for both controllers. The code is the same in all four: the two port
numbers and the unit are the only difference.

UniDOS asks its driver ROMs for a drive name before its own, so with `flexdosa.rom` fitted
`DFA:` is FLEXDOS's and AMSDOS is no longer used for it. The same goes for `DFB:`.

## A drive's devices

x is A, B, C or D. UniDOS allows a device name 8 characters, so the Sega one is `.SC3K`.

| device | format |
|---|---|
| `DFx:` | found from the disc in the drive |
| `DFx.178:` | CPC Data: 40 tracks, 1 side, 9 sectors of 512 numbered from &C1, 178K |
| `DFx.CPM:` | CPC CP/M (System / Vendor): the same numbered from &41, 2 reserved tracks, 169K |
| `DFx.CPMV:` | CP/M Vendor, 80 tracks, 2 sides, 9 sectors of 512 numbered from 1, 704K |
| `DFx.ZX:` | ZX Spectrum +3: the disc's own specification (in its first sector) |
| `DFx.PCW:` | Amstrad PCW: the disc's own specification |
| `DFx.SC3K:` | Sega SC-3000 (SF-7000): 40 tracks, 1 side, 16 sectors of 256 numbered from 1 |

## Building

    node tools/build.js

It needs sjasmplus (`SJASMPLUS=` names it if it isn't on the path) and writes the four ROMs to
`build/`, each with its `.sym` and `.lst`.

## The folders

- `src/`    flexdos.asm
- `build/`  the ROMs, their symbols and listings
- `tools/`  build.js
- `docs/`, `test/`  empty until the controller and filing code are in
