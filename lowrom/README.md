# lowrom - a lower ROM (firmware) for the Amstrad CPC 6128 and the 6128 Plus cartridge

Its own project inside BASIC5's folder. What it is, how it's built and tested, and what's still
to do: docs/LOWROM.md.

- `src/`    the source (Z80, sjasmplus): lowrom.asm and its parts; `inc/` the jumpblock lists
- `fonts/`  the font files: amstrad.txt (the Amstrad character set, the default) and
            cyborg.txt (its own): `node tools/lrbuild.js --font=fonts/cyborg.txt --name=lowrom_cyborg`
            builds with it (`--name=`: what the .rom, .sym and .lst are called)
- `tools/`  lrbuild.js (builds it: run from here, `node tools/lrbuild.js`), lrconst.js and
            lrfont.js (the maths constants and the font, made by lrbuild), lrcall.py (calls
            firmware entries directly), and each against the original firmware: lrmexact.py
            (the maths functions bit for bit, random values), lrmtest.py (every maths entry's
            results), lracc.py (the functions against the true values), lrmregs.py (the maths'
            registers and flags), lrregs.py and lrkeep.py (every entry's registers), lrhw.py
            (what the sound chip and the inks are made to do), lrtrace.py (what BASIC asks of
            the firmware, call by call), lrtime.py (the times), lrtnarrow.js (a timings
            file set out for a narrow screen), lrbench.bas (a BASIC 1.1 program that times
            itself)
- `build/`  lowrom.rom, lowrom.sym, lowrom.lst (the Amstrad font) and lowrom_cyborg.rom,
            lowrom_cyborg.sym, lowrom_cyborg.lst (the Cyborg font)
- `docs/`   LOWROM.md; `timings/` the routine-by-routine times against the original

Its tests use BASIC5's runner and core (`../tools/b5run.py`) and, for BASIC5 on it, BASIC5's
regression (`B5LOWER=lowrom/build/lowrom.rom node tools/regress.js ...` from BASIC5's folder).

© 2026 Cyborg Unicorn Pty Ltd
