10 ' TAB2.BAS - memory slots as tabs: tab 2 (slot 2), run by TABS.BAS
20 ' © 2026 Cyborg Unicorn Pty Ltd
30 MODE 9
40 WINDOW NEW 20,11,0,1,1,0,0,"Edit"
50 WINDOW NEW 21,12,20,0,1,0,0,"Add one"
60 WINDOW NEW 22,12,20,0,2,0,0,"Take one"
70 WINDOW NEW 23,12,20,0,3,0,0,"Clear"
80 WINDOW NEW 1,1,0,24,5,36,9,"Tab 2: a counter"
90 WINDOW NEW 2,4,1,3,3,0,0,"Count: 0"
100 WINDOW NEW 3,2,1,3,5,0,0,"Add one"
110 WINDOW NEW 4,4,1,3,7,0,0,"The count stays between visits"
120 WINDOW NEW 40,2,0,1,25,0,0,"Tab 1"
130 WINDOW NEW 41,4,0,11,25,0,0,">Tab 2<"
140 n%=0
150 WINDOW INPUT i%,b%
160 IF b%<>1 THEN 150
170 IF i%=40 THEN MEMORY SWAP 1:GOTO 150
180 IF i%=21 OR i%=3 THEN n%=n%+1
190 IF i%=22 THEN n%=n%-1
200 IF i%=23 THEN n%=0
210 WINDOW WRITE 2,"Count:"+STR$(n%)
220 GOTO 150
