10 ' WINDOWS.BAS - MODE 9: a window of controls, worked with the pointer
20 ' © 2026 Cyborg Unicorn Pty Ltd
30 ' Cursor keys move the pointer, COPY picks, CONTROL+COPY only reports.
40 ' ESC breaks out; CONT comes back.
50 IF BASIC<5 THEN PRINT "This program needs BASIC5":END
60 MODE 9
70 WINDOW NEW 1,1,0,10,4,44,14,"Settings"
80 WINDOW NEW 2,4,1,3,3,0,0,"Name:"
90 WINDOW NEW 3,5,1,10,3,20,1,"Julian"
100 WINDOW NEW 4,3,1,3,5,0,0,"Sound on"
110 WINDOW NEW 5,3,1,3,6,0,0,"Joystick"
120 WINDOW NEW 6,4,1,3,8,0,0,"Clicks: 0"
130 WINDOW NEW 7,2,1,3,10,0,0,"OK"
140 WINDOW NEW 8,2,1,12,10,0,0,"Cancel"
150 WINDOW NEW 9,1,0,50,16,26,6,"Last"
160 WINDOW NEW 10,4,9,3,3,0,0,"Nothing yet"
170 WINDOW WRITE 4,1
180 WINDOW INPUT i%,b%
190 WINDOW WRITE 10,"Object"+STR$(i%)+" button"+STR$(b%)
200 IF b%=2 THEN 180
210 IF i%=7 THEN n%=n%+1:WINDOW WRITE 6,"Clicks:"+STR$(n%)
220 IF i%=9 THEN WINDOW ERASE 9
230 IF i%<>8 AND i%<>1 THEN 180
240 WINDOW READ 3,v%,n$:WINDOW READ 4,s%:WINDOW READ 5,j%
250 MODE 2
260 PRINT "Name: ";n$:PRINT "Sound:";s%:PRINT "Joystick:";j%:PRINT "Clicks:";n%
