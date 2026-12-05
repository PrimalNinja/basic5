# Where BASIC5 is meant to differ from BASIC 1.1

`node tools/regress.js v5 0:build/basic5a.rom 1:build/basic5b.rom 2:build/basic5c.rom --noram --alt=test/expected-v5`
compares these tests with the files here instead of test/expected (made from BASIC 1.1).
Each one was checked by hand; the reason it differs:

- TYPED.txt - the last line PEEKs &170-&172, where BASIC 1.1 keeps the program. BASIC5 keeps
  the program in its own 80K, so those bytes are BASIC5's own variables there.
- GFX.txt - the picture on the screen is the same (compared pixel by pixel). The screen RAM
  differs in 39 bytes, all in the 48 bytes of each 2K that the screen doesn't show after the
  hardware scroll; what scrolling leaves there differs.
