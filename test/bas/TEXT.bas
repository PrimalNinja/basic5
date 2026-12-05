10 REM text output, windows, streams
20 MODE 1:INK 0,1:INK 1,24
30 PRINT "Zones:";1;2;3:ZONE 5:PRINT "a","b","c":ZONE 13
40 PRINT TAB(10);"tab10";SPC(3);"spc"
50 LOCATE 30,5:PRINT "at 30,5";POS(#0);VPOS(#0)
60 WINDOW #1,2,20,8,12:PAPER #1,1:PEN #1,0:CLS #1:PRINT #1,"window one text that wraps around"
70 WINDOW #2,22,39,8,12:PRINT #2,"win2":PRINT #2,POS(#2);VPOS(#2)
80 LOCATE 1,14:WRITE 1,"two",3.5
90 PRINT CHR$(24);"inverse";CHR$(24);" normal"
100 PRINT USING "\   \";"abcdefgh"
110 PRINT USING "!";"xyz"
120 PRINT USING "&";"amp"
130 LOCATE 1,17:PRINT "copy:";COPYCHR$(#0)
140 LOCATE 5,18:PRINT "line18":LOCATE 1,19:a$=COPYCHR$(#0)
150 TAG:MOVE 100,50:PRINT "tagged";:TAGOFF
160 LOCATE 1,21:PRINT "end"
