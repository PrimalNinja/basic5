10 ' TABS.BAS - memory slots as tabs: this is tab 1 (slot 1)
20 ' © 2026 Cyborg Unicorn Pty Ltd
30 ' Each tab is a program in its own memory slot, with its own menus and
40 ' windows. The buttons along the bottom go between them. RUN "TABS".
50 IF BASIC<5 THEN PRINT "This program needs BASIC5":END
60 ON ERROR GOTO 100
70 DATA CLEAR "R:"
80 MEMORY USING 2
90 GOTO 110
100 RESUME 110
110 ON ERROR GOTO 0
120 MODE 9
130 WINDOW NEW 20,11,0,1,1,0,0,"File"
140 WINDOW NEW 21,12,20,0,1,0,0,"About"
150 WINDOW NEW 22,12,20,0,3,0,0,"Quit"
160 WINDOW NEW 30,11,0,7,1,0,0,"Colour"
170 WINDOW NEW 31,12,30,0,1,0,0,"Yellow on blue"
180 WINDOW NEW 32,12,30,0,2,0,0,"Green on black"
190 WINDOW NEW 1,1,0,6,4,46,12,"Tab 1: an address"
200 WINDOW NEW 2,4,1,3,3,0,0,"Name:"
210 WINDOW NEW 3,5,1,11,3,28,1,"Julian"
220 WINDOW NEW 4,4,1,3,5,0,0,"Town:"
230 WINDOW NEW 5,5,1,11,5,28,1,"Morwell"
240 WINDOW NEW 6,3,1,3,7,0,0,"Send post"
250 WINDOW NEW 7,4,1,3,9,0,0,"Slot 1. Tab 2 is slot 2.               "
260 WINDOW NEW 40,4,0,1,25,0,0,">Tab 1<"
270 WINDOW NEW 41,2,0,10,25,0,0,"Tab 2"
274 ' the other tabs (nt% of them: here one) are loaded into their slots now, this one staying on
276 ' the screen: RUN file,n,2 loads a slot that hasn't run yet; the tab starts when it's first gone to
278 nt%=2:FOR t%=2 TO nt%:WINDOW WRITE 7,"Loading"+STR$(t%-1)+" of"+STR$(nt%-1)+" "+STRING$((t%-1)*8,"#")+STRING$((nt%-t%)*8,".")
279 RUN "TAB"+CHR$(48+t%),t%,2:NEXT:WINDOW WRITE 7,"Slot 1. Tab 2 is slot 2."
290 WINDOW INPUT i%,b%
300 IF b%<>1 THEN 290
310 IF i%=41 THEN MEMORY SWAP 2:GOTO 290
330 IF i%=21 THEN WINDOW WRITE 7,"A program a slot: RUN file,n,2"
340 IF i%=31 THEN INK 0,1:INK 1,24:BORDER 1
350 IF i%=32 THEN INK 0,0:INK 1,18:BORDER 0
360 IF i%<>22 THEN 290
370 MODE 2:PRINT "Tab 2 is still in slot 2: CONTROL+2 to see it."
