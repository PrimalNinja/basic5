# test/manual

Test programs written by hand on 2026-12-07 and run by hand (no tool makes them, and no suite
runs them). They are source. They were kept in `build/test` until the build of 2026-12-08 23:45,
where the test run cleared that folder and took them with it; they are here now, byte for byte
as they were in the drop of 2026-12-08 12:13.

Each is an ASCII BASIC file (CR LF line ends, &1A at the end), as the tests on the discs are.

| files | what they try |
|---|---|
| `FS1.BAS`, `FS2.BAS` | a file open for output in slot 1 while slot 2 writes and reads a file of its own (`MEMORY SWAP` in the middle of the writing); then both files read back and counted |
| `FR1.BAS`, `FR2.BAS` | a file open for input in slot 1 (`T1.TXT`), a swap to slot 2 that reads `T2.TXT`, and back: the next line of the first file |
| `FN1.BAS`, `FN2.BAS` | two long files (`N1.TXT`, `N2.TXT`: lines `A0001` on and `B0001` on) read in turns, a swap every 250 lines, every line checked |
| `HLA.BAS`, `HLB.BAS` | two short programs for two slots, used to see what each slot's screen shows after a swap |

How to run: put the pair on a disc (`node tools/mkdsk.js out.dsk FS1.BAS=test/manual/FS1.BAS@ascii
FS2.BAS=test/manual/FS2.BAS@ascii`), load the first into slot 1 and the second into slot 2
(`MEMORY SWAP 2`, `LOAD`), go back to slot 1 and `RUN`. FR and FN need their text files made first.

© 2026 Cyborg Unicorn Pty Ltd
