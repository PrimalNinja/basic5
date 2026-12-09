10 REM a data disc's files, read from its directory with FLOPPY TRACK READ
20 REM (needs the BASIC5X.FLOPPY ROM: build/basic5x_floppy.rom, in any slot)
30 e=0:p=0:i=0:n$="":a=0:DIM b%(2303):a=@b%(0):REM (the variables first: a new one moves the arrays)
40 FLOPPY 0
50 FLOPPY TRACK READ 0,a
60 FOR e=0 TO 63
70 p=a+e*32
80 IF PEEK(p)<>0 OR PEEK(p+12)<>0 THEN 120
90 n$=""
100 FOR i=1 TO 11:n$=n$+CHR$(PEEK(p+i) AND 127):NEXT
110 PRINT LEFT$(n$,8);".";RIGHT$(n$,3)
120 NEXT
