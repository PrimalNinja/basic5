10 ' READTEST.BAS - two memory slots each reading its own file, swapping as they go
20 ' © 2026 Cyborg Unicorn Pty Ltd
30 ' A check for any drive (disc, hard disc, M4, PI:): each slot reads 1000 numbered lines,
40 ' leaving for the other slot every 125, and counts the lines that aren't the one expected.
50 ' Both counts should be 0. RUN "READTEST" (READ2.BAS on the same drive is slot 2's half).
60 IF BASIC<5 THEN PRINT "This program needs BASIC5":END
70 ON ERROR GOTO 100
80 DATA CLEAR "R:"
90 MEMORY USING 2
95 GOTO 110
100 RESUME 110
110 ON ERROR GOTO 0
120 PRINT "Making N1.TXT and N2.TXT..."
130 FOR f=1 TO 2:OPENOUT "N"+CHR$(48+f)+".TXT"
140 FOR i=1 TO 1000:PRINT #9,CHR$(64+f);RIGHT$("000"+MID$(STR$(i),2),4):NEXT
150 CLOSEOUT:NEXT
160 RUN "READ2",2,1
170 PRINT "Reading, a slot at a time..."
180 OPENIN "N1.TXT":n=0:b=0
190 WHILE NOT EOF:LINE INPUT #9,a$:n=n+1:IF a$<>"A"+RIGHT$("000"+MID$(STR$(n),2),4) THEN b=b+1
200 IF n MOD 125=0 THEN MEMORY SWAP 2
210 WEND:CLOSEIN:PRINT "Slot 1 read";n;"lines, wrong:";b
220 MEMORY SWAP 2
230 PRINT "Both done. Slot 2's count is on its screen: CONTROL+2."
