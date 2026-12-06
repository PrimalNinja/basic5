1 REM lrbench2.bas - a second BASIC program that times itself (1/300ths of a second): the
2 REM things a program does that aren't maths or drawing. Run on BASIC 1.1 or BASIC5, with
3 REM the Amstrad lower ROM and with the new one. © 2026 Cyborg Unicorn Pty Ltd
10 DIM r(12):n=0
20 t=TIME:FOR i=1 TO 5000:NEXT:GOSUB 900
30 t=TIME:FOR i%=1 TO 3000:a%=a%+i% AND 7:NEXT:GOSUB 900
40 t=TIME:FOR i=1 TO 800:a$=MID$("abcdefghij",3,4)+STR$(i):NEXT:GOSUB 900
50 t=TIME:FOR i=1 TO 1500:GOSUB 800:NEXT:GOSUB 900
60 t=TIME:FOR i=1 TO 600:IF INKEY$="x" THEN a=1
65 NEXT:GOSUB 900
70 MODE 1:t=TIME:FOR i=1 TO 300:LOCATE 1+(i MOD 30),1+(i MOD 20):PRINT "*";:NEXT:GOSUB 900
80 t=TIME:FOR i=1 TO 40:PRINT "scrolling line of text number";i:NEXT:GOSUB 900
90 t=TIME:FOR i=1 TO 200:a=INT(RND*100):b=a^2:NEXT:GOSUB 900
100 MODE 2:PRINT "FOR";r(1);"INT";r(2);"STR";r(3);"GOSUB";r(4);"INKEY";r(5)
110 PRINT "LOCATE";r(6);"SCROLL";r(7);"RND POW";r(8)
120 END
800 RETURN
900 n=n+1:r(n)=TIME-t:RETURN
