# BASIC5's tools

Everything the project is built and tested with. Each tool has an entry here: what it does, how
it is built (most are scripts: nothing to build), how it is run. All are run from the project's
folder (`basic5`).

**Needs:** node (v22 was used), python3 (3.13), sjasmplus v1.24.1
(https://github.com/z00m128/sjasmplus; `SJASMPLUS=` its path if it isn't
`/home/claude/tools/sjasmplus/sjasmplus`), and for SPRCOMP, NTC (`--ntc=DIR` or `NTC=`).
The emulator tests need the patched Caprice32 core (`tools/cap32`) and, for the 1984 runs, the
patched 1984 (`tools/1984`): each has its own README, patch, build script and built binary.

## The order for a drop

    node tools/buildall.js --ntc=DIR                      everything built from source; build/BUILD.txt
    node tools/testall.js --unidos=UNIDOS.ROM --old=DIR   every suite; build/test/REPORT.txt
    node tools/dropcheck.js --prev=DIR                    the checks; build/FILES.txt

## Building

- `buildall.js`: the builder. Makes every built file again from source, in order (the steps
  are listed at its top), stops if a file isn't made, and deletes nothing it doesn't make
  itself. Every program comes with its `.sym` and `.lst` (and SPRCOMP with NTC's `.ASM`). It
  writes `build/BUILD.txt` (the build's stamp, each built file's size, MD5 and the tool that
  made it). Run: `node tools/buildall.js [--ntc=DIR]`.
- `v5build.js`: BASIC5's ROMs A, B, C, D and the BASIC5X.ZOSCII ROM from `src/v5`, with
  `build/v5.sym` and `build/v5.lst`. Run: `node tools/v5build.js`.
- `v5far.js`: the far-call stubs between the ROMs (`src/v5/*/far_*.asm`). Run by v5build.
- `v5jrfix.py`: turns a `jr` that can't reach into a `jp` in the source. Run by v5build
  (from `src/v5`).
- `mktokens.js`: `src/v5/inc/keywords.asm` from `keywords.txt`. Run: `node tools/mktokens.js`.
- `keywords.txt`: the keywords and their tokens (mktokens' input; not a program).
- `xbuild.js`: the extension ROMs (`src/x/*.asm` into `build/basic5x_*.rom`, each with its
  `basic5x_*.sym` and `basic5x_*.lst`). Run:
  `node tools/xbuild.js`.
- `mkhelp.js`: packs the errors' words and the help (`src/x/help/*.txt`) into
  `src/x/help/gen_*.asm` for the BASIC5X.DATA ROMs. Run by xbuild.
- `mkcpr.js`: a 6128 Plus cartridge with BASIC5 in it. Run:
  `node tools/mkcpr.js build/basic5.cpr --os=lowrom/build/lowrom.rom` (its top lists the options).
- `mkdsk.js`: a CPC data format disc image with files on it. Run:
  `node tools/mkdsk.js out.dsk FILE[=path][@load[,run]|@ascii|@basic] ...`.
- `mkimg.js`: a disc image of any shape (tracks, sides, sectors a track, sector size, first
  sector number), as a `.dsk` or a raw `.img`, every sector marked with where it is or filled
  with a byte. For the FLOPPY ROM's tests (`xtest.js` uses it) and FLEXDOS's. Run:
  `node tools/mkimg.js OUT.dsk|OUT.img [--tracks=40] [--sides=1] [--sectors=9] [--size=512] [--first=0xC1] [--fill=mark|HEX]`.
- `dsklist.js`: lists the files on a disc image (size, header, MD5), or says whether two
  discs hold the same files. Run: `node tools/dsklist.js FILE.dsk ...` or
  `node tools/dsklist.js --same A.dsk B.dsk`.
- `mkexamples.js`: every generated file in `examples/`, and every disc (examples, `sprcomp`,
  `test/sprites`), from their sources. Run: `node tools/mkexamples.js` (`--list`: what goes on
  each disc).
- `mksprites.js`: draws the sprite example's images (.SPR). Run: `node tools/mksprites.js OUTDIR`.
- `sprcomp.js`: the sprite compiler (.SPR into .SC0 / .SC1 / .SC2), the same as SPRCOMP.
  Run: `node tools/sprcomp.js MODE in.spr out.scN`.
- `sprcompbuild.js`: builds SPRCOMP (`sprcomp/SPRCOMP.BAS`) with NTC into `sprcomp/SPRCOMP.BIN`
  and its disc, and keeps beside it `SPRCOMP.ASM` (the assembly NTC wrote), `SPRCOMP.sym` and
  `SPRCOMP.lst`. It stops with a `BUILD ALERT` line if the program ends above &9FFF (it must
  start on a machine whose ROMs' RAM reaches down to &A000); `dropcheck.js` checks the same. Run: `node tools/sprcompbuild.js NTCDIR [SJASMPLUS]`.
- `mkmusicdemo.js`: writes the music example's TUNE.MID and DRUM.WAV. Run:
  `node tools/mkmusicdemo.js [folder]`.
- `mkmusic.js`: a .MID into a tune (.B5M), a .WAV into a sample (.B5S), for `MUSIC PLAY`.
  Run: `node tools/mkmusic.js in.mid out.b5m` or `node tools/mkmusic.js in.wav out.b5s [--rate=N]`.
- `guidemo.js`: writes the GUI example's DEMO.VDU and DEMOL.VDU. Run: `node tools/guidemo.js`.
- `cspc.js`: a picture as text into a CPC compiled sprite (.CSP), and a set of them (BALLS'
  files). Run: `node tools/cspc.js in.txt out.csp` or `node tools/cspc.js --set out.cpc a.csp ...`.
- `patc.js`: pictures as text into each Pi profile's pattern file (BALLS' files). Run:
  `node tools/patc.js V38|V99|ZXN|PI out.file palette.txt pic.txt ...`.
- `mkbig.js`: writes `test/bas5/BIG.bas`, a program over several 16K blocks. Run:
  `node tools/mkbig.js`.

## Testing

- `testall.js`: runs every suite on the build in `build/` and writes `build/test/REPORT.txt`
  (a line a suite, with the command that produced it) and `build/test/MADE.txt` (every file
  under `build/test` and `test/out` that the run wrote). It deletes nothing: a file there that
  it doesn't make (another run's, or one put there by hand) is left as it is. Run:
  `node tools/testall.js [--unidos=UNIDOS.ROM] [--old=DIR] [--quick]`.
- `dropcheck.js`: checks a drop before it is zipped and writes `build/FILES.txt`. It stops on:
  a built file that isn't the one in `build/BUILD.txt`; a built file nobody made; a file in
  `build/test/MADE.txt` that is missing or older than the build; ANY file of the previous drop
  that is missing (the tests' files and work files too); a built ROM or BIN with no `.sym`; a
  tool with no entry here. It lists (without stopping) the files under `build/test` and
  `test/out` that this drop's test run didn't write, and every file new since the previous
  drop. It deletes nothing. Run: `node tools/dropcheck.js --prev=DIR|FILES.txt`.
- `regress.js`: the regression tests (`test/tst/*.tst` against `test/expected`,
  `test/expected5`, `test/expected-v5`). Run:
  `node tools/regress.js v5 0:build/basic5a.rom 1:build/basic5b.rom 2:build/basic5c.rom 3:build/basic5d.rom 9:build/basic5x_data.rom --noram --alt=test/expected-v5 [-- TEST ...]`.
  `--expect5 NAME ROMS...` writes the BASIC5-only tests' expected results.
- `b5run.py`: runs a test script on a CPC 6128 or 6128 Plus in the Caprice32 core
  (`tools/cap32`), typing like a person, and writes the screens as text. Every suite uses it.
  Run: `python3 tools/b5run.py script.tst out.txt --rom=slot:file,... [options]` (its top lists
  the options and the script's commands). `CAP32CORE=` another core; `B5COSDARGS=` more options
  for the cosd that `--cosd=` starts (ztest gives `--net=ADDR` there).
- `b5matrix.js`: a build checked on a grid of machines (6128 and 6128 Plus, 128K, 576K, 1MB,
  4MB) against an older build: sign-on, s + Enter, CAT HELP, the memory map, the CONTROL keys,
  the sprite demo's speed in slots 1 and 2. Run: `node tools/b5matrix.js NEWDIR OLDDIR [OUTDIR]`.
- `xtest.js`: the extension ROMs, the tables and CAT HELP. Run:
  `node tools/xtest.js [UNIDOS.ROM] [update]`.
- `timetest.js`: the clocks and the MF2: table. Run: `node tools/timetest.js [UNIDOS.ROM] [update]`.
- `sndtest.js`: SOUND USING and BASIC5X.MUSIC. Run: `node tools/sndtest.js [UNIDOS.ROM] [update]`.
- `sprcomptest.js`: SPRCOMP run in the emulator: every example image compiled for modes 0 and
  1 and the largest 4-bit and 1-bit images, each against `sprcomp.js`'s file; that it starts
  with every ROM of the project fitted; that it ends below &A000 (16 checks). Run:
  `node tools/sprcomptest.js [UNIDOS.ROM]`.
- `m3test.js`: MODE 3 checked against MODE 2 in the emulator: `test/mode3/SCREEN.BAS` and
  `EDGE.BAS` run in both modes (the mode is POKEd at &BE80, so the program and its listing are
  the same), on the 6128's firmware and on the project's lower ROM; every screen's text and
  picture must be the same. The same for a session typed at Ready (lines typed and listed, a
  line put right with the cursor keys and DEL, RUN rolling the screen, INPUT, EDIT, commands
  typed on the bottom row, an error, a line wider than the screen): the pictures have the
  cursor in them. Also that BASIC5 starts in MODE 3, and the speed
  (`test/mode3/SPEED.BAS`: `build/test/mode3/speed.txt`; 4000 characters must be at least 4 times
  as quick, the rest is a record). 42 checks. Its files go in `build/test/mode3`. Nothing to
  build. Run: `node tools/m3test.js`.
- `ztest.js`: the ZOSCII commands (needs Cyborg Pi beside the project and a UniDOS ROM): by the
  M4 (KEYS REFUSE FLOW FIRST QUEUE), by the Pi (NETOFF PIREFUSE PIFLOW PIFIRST PIQUEUE PIDISC)
  and one end on each (MIXFLOW MIXFIRST). Run:
  `UNIDOS=unidos.rom node tools/ztest.js [TEST ...]`.
- `mqstub.js`: a stand-in ZOSCII MQ server for ztest. Started by ztest.
- `unidostest.js`: UniDOS's seek / read / write calls from BASIC5 (writes
  `test/unidos/SEEKTEST.txt`). Run: `node tools/unidostest.js [UNIDOS.ROM] [none]`.
- `bastime.js`: statement timings, BASIC5 against BASIC 1.1 (`docs/timings`). Its work files
  (`BTIME.BAS`, `bastime.dsk`, `bastime.tst`, `bastime_b11.txt`, `bastime_b5.txt`) go in
  `build/test`. testall runs it into `build/test/bastime.txt`. Run:
  `node tools/bastime.js [out.txt] [--lower]`.
- `v5diff.sh`: shows a test's expected and actual output where they differ. Run:
  `bash tools/v5diff.sh TEST [v5]`.
- `cpcrun.py`: runs a disc in the Caprice32 core and takes screenshots and the sound (the
  runner before b5run.py; the lower ROM's tools use it). Run:
  `python3 tools/cpcrun.py disc.dsk [options]` (listed at its top).
- `cap32_test_hooks.patch`: the patch to Caprice32 the runners need (`tools/cap32/README.md`).

## Phase 1 (BASIC 1.1 split over two ROMs: `src/orig`, `src/basic5`, `docs/PHASE1.md`)

- `build.js`: builds `build/stock.rom` (BASIC 1.1 from `src/orig`, checked byte for byte) and
  the phase 1 ROMs. It writes `build/basic5a.rom` and `basic5b.rom` too, so run
  `node tools/buildall.js` after it. Run: `node tools/build.js`.
- `xref.js`: reads the BASIC 1.1 source into chunks and what each refers to. Used by split.js.
- `splitplan.js`: works out which chunk goes in which ROM. Used by split.js.
- `split.js`: makes the phase 1 source (`src/basic5`) from `src/orig` by the plan. Run:
  `node tools/split.js`.
- `split.json`: the plan (split.js's input; not a program).
- `unlha.py`: unpacks an LHA archive (needs python's lhafile). Run:
  `python3 -I tools/unlha.py archive.lha outdir`.

## Folders

- `cap32/`: the Caprice32 core the tests run in: README.md, build.sh, cap32_libretro.so.
- `1984/`: the 1984 emulator with the trace patch, and its runner: README.md, build.sh,
  1984_trace.patch, run1984.js, shots1984.js, 1984.
- `fwprobe/`: a firmware maths probe: README.md, probe.asm, probe.bin.
