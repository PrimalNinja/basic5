10 ' READ2.BAS - READTEST's other half: slot 2 reads N2.TXT (loaded by READTEST.BAS)
20 ' © 2026 Cyborg Unicorn Pty Ltd
30 OPENIN "N2.TXT":n=0:b=0
40 WHILE NOT EOF:LINE INPUT #9,a$:n=n+1:IF a$<>"B"+RIGHT$("000"+MID$(STR$(n),2),4) THEN b=b+1
50 IF n MOD 125=0 THEN MEMORY SWAP 1
60 WEND:CLOSEIN:PRINT "Slot 2 read";n;"lines, wrong:";b
70 MEMORY SWAP 1
