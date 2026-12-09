10 REM SOUND USING: the same four notes on each chip in turn
20 REM (0 the CPC's own, 1 and 2 a PlayCity's left and right, 3 a Speak&SID's SID)
30 FOR c=0 TO 3
40 SOUND USING c
50 RESTORE:FOR i=1 TO 4:READ p:SOUND 1,p,25,12:NEXT
60 WHILE SQ(1)>127:WEND
70 NEXT
80 SOUND USING 0
90 DATA 478,379,319,239
