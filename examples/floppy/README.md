# FLOPPY: the first BASIC5X extension ROM

`build/basic5x_floppy.rom` goes in any ROM slot from 1 to 251. BASIC5 finds it by its name
(`BASIC5X.FLOPPY`) and its commands then work as if they were BASIC5's own
(`docs/BASIC5X.md`).

- `TRACK0.BAS` reads track 0 of a data disc into an array with `FLOPPY TRACK READ` and prints
  the file names from the directory in it, without asking AMSDOS for a catalogue.

`floppy.dsk` has it: `RUN "TRACK0"`.

`FLOPPY 0` to `FLOPPY 3` picks the drive (0 and 1 the Amstrad controller's, 2 and 3 the Vortex
interface's), `FLOPPY USING` how many sectors a track has and their size, and a fourth value
on `FLOPPY TRACK READ` the side: the same program reads track 0 of any disc the drive can turn.

A program that takes an array's address (`@b%(0)`) must make its other variables first: a new
variable moves the arrays, and the address with them.
