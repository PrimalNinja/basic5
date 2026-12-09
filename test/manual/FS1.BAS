10 OPENOUT "X.TXT":FOR i=1 TO 150:PRINT #9,"line";i;"of the first file, padded out to be long":NEXT
20 MEMORY SWAP 2
30 FOR i=151 TO 300:PRINT #9,"line";i;"of the first file, padded out to be long":NEXT:CLOSEOUT
40 OPENIN "X.TXT":n=0:b=0:WHILE NOT EOF:LINE INPUT #9,a$:n=n+1:IF LEFT$(a$,4)<>"line" THEN b=b+1
50 WEND:CLOSEIN:PRINT "X lines";n;"bad";b
60 OPENIN "Y.TXT":n=0:b=0:WHILE NOT EOF:LINE INPUT #9,a$:n=n+1:IF LEFT$(a$,3)<>"two" THEN b=b+1
70 WEND:CLOSEIN:PRINT "Y lines";n;"bad";b
80 OPENIN "X.TXT":LINE INPUT #9,a$:PRINT a$:MEMORY SWAP 2:LINE INPUT #9,a$:PRINT a$:CLOSEIN
