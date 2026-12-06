10 ' MENUS.BAS - MODE 9: drop-down menus, windows that move and overlap
20 ' © 2026 Cyborg Unicorn Pty Ltd
30 ' Press a menu's title to open it. Hold a window's title bar to move it.
40 ' Press on a window to bring it to the front. File, Quit ends.
50 IF BASIC<5 THEN PRINT "This program needs BASIC5":END
60 MODE 9
70 WINDOW NEW 20,11,0,1,1,0,0,"File"
80 WINDOW NEW 21,12,20,0,1,0,0,"New window"
90 WINDOW NEW 22,12,20,0,2,0,0,"Close window"
100 WINDOW NEW 23,12,20,0,4,0,0,"Quit"
110 WINDOW NEW 30,11,0,7,1,0,0,"Sound"
120 WINDOW NEW 31,12,30,0,1,0,0,"Low"
130 WINDOW NEW 32,12,30,0,2,0,0,"High"
140 WINDOW NEW 1,1,0,5,4,40,12,"One"
150 WINDOW NEW 2,2,1,3,3,0,0,"Beep"
160 WINDOW NEW 3,4,1,3,5,0,0,"Nothing picked yet"
170 WINDOW NEW 4,1,0,30,9,40,12,"Two"
180 WINDOW NEW 5,3,4,3,3,0,0,"A tick box"
190 WINDOW NEW 6,4,4,3,5,0,0,"Move me by my title bar"
200 n%=0:p%=200
210 WINDOW INPUT i%,b%
220 WINDOW WRITE 3,"Object"+STR$(i%)+" button"+STR$(b%)
230 IF b%<>1 THEN 210
240 IF i%=2 THEN SOUND 1,p%,10
250 IF i%=31 THEN p%=400
260 IF i%=32 THEN p%=100
270 IF i%=21 AND n%<3 THEN n%=n%+1:WINDOW NEW 40+n%,1,0,10+n%*6,12+n%,24,6,"Extra"+STR$(n%)
280 IF i%=22 AND n%>0 THEN WINDOW ERASE 40+n%:n%=n%-1
290 IF i%>40 AND i%<44 THEN WINDOW ERASE i%
300 IF i%<>23 THEN 210
310 MODE 2
