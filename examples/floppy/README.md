# FLOPPY: the first BASIC5X extension ROM

`build/basic5x_floppy.rom` goes in any ROM slot from 1 to 251. BASIC5 finds it by its name
(`BASIC5X.FLOPPY`) and its commands then work as if they were BASIC5's own
(`docs/BASIC5X.md`).

- `TRACK0.BAS` reads track 0 of a data disc into an array with `FLOPPY TRACK READ` and prints
  the file names from the directory in it, without asking AMSDOS for a catalogue.

`floppy.dsk` has it: `RUN "TRACK0"`.

A program that takes an array's address (`@b%(0)`) must make its other variables first: a new
variable moves the arrays, and the address with them.
