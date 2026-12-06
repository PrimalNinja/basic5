10 ' MOUSE.BAS - MODE 9: which button was pressed, and on what
20 ' © 2026 Cyborg Unicorn Pty Ltd
30 ' A SYMBiFACE II or MultiPlay mouse: left, middle and right buttons.
40 ' The keyboard: COPY is left, CONTROL+COPY is right.
50 ' Press on the window's close gadget with the left button to end.
60 IF BASIC<5 THEN PRINT "This program needs BASIC5":END
70 DIM c%(3),b$(3):b$(1)="Left":b$(2)="Right":b$(3)="Middle"
80 MODE 9
90 WINDOW NEW 1,1,0,20,6,40,12,"Mouse buttons"
100 WINDOW NEW 2,4,1,3,3,0,0,"Press a button anywhere"
110 WINDOW NEW 3,4,1,3,5,0,0,"Left:   0"
120 WINDOW NEW 4,4,1,3,6,0,0,"Middle: 0"
130 WINDOW NEW 5,4,1,3,7,0,0,"Right:  0"
140 WINDOW NEW 6,2,1,3,9,0,0,"A button"
150 WINDOW INPUT i%,b%
160 c%(b%)=c%(b%)+1
170 WINDOW WRITE 3,"Left:  "+STR$(c%(1))
180 WINDOW WRITE 4,"Middle:"+STR$(c%(3))
190 WINDOW WRITE 5,"Right: "+STR$(c%(2))
200 IF i%=0 THEN o$="the screen" ELSE o$="object"+STR$(i%)
210 WINDOW WRITE 2,b$(b%)+" on "+o$
220 IF i%<>1 OR b%<>1 THEN 150
230 MODE 2:PRINT "Left";c%(1);"Middle";c%(3);"Right";c%(2)
