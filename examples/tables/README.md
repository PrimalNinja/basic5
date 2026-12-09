# Tables: ROMs, the catalogue and a Multiface's record as data

`DATA FETCH`, `DATA FIND` and `DATA NEXT` read three tables BASIC5 makes up as it is asked:
`"ROM:"` (every ROM fitted), `"CAT:"` (the current drive's files) and `"MF2:"` (what a
Multiface II has recorded of the hardware's settings). Needs ROM D.

- `ROMS.BAS` lists every ROM: its number, name, kind (F foreground, B background,
  X extension) and version. BASIC5X extension ROMs show here too, by name.
- `CAT.BAS` lists the disc's files with their sizes and adds the sizes up. Nothing appears on
  the screen until the program prints it, so a program can put the list where it likes (a
  window, say).

- `MF2.BAS` lists a Multiface II's 42 records: the screen mode, the border and the inks as
  hardware colour numbers, the RAM configuration, the CRTC's registers, each with its value
  in decimal and hex. With no Multiface it says so.

`tables.dsk` has them: `RUN "ROMS"`, `RUN "CAT"`, `RUN "MF2"`.

The loop is the same for all three, and will be the same for records in the data memory:

    DATA FIND "CAT:",0,r%
    WHILE r%>0
    DATA FETCH "CAT:",0,f$,k%
    PRINT f$;k%
    DATA NEXT "CAT:",0,r%
    WEND
