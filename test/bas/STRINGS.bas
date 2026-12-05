10 REM strings
20 MODE 2
30 a$="Hello, World":PRINT LEN(a$);LEFT$(a$,5);"|";RIGHT$(a$,5);"|";MID$(a$,4,3);"|";MID$(a$,8)
40 PRINT INSTR(a$,"o");INSTR(6,a$,"o");INSTR(a$,"z");UPPER$(a$);" ";LOWER$(a$)
50 b$=a$:MID$(b$,1,5)="Jelly":PRINT b$:MID$(b$,8)="Earthling":PRINT b$
60 PRINT STRING$(5,"*");STRING$(3,65);SPACE$(3);"|";ASC("A");CHR$(66)
70 c$="":FOR i=1 TO 50:c$=c$+CHR$(64+(i MOD 26)+1):NEXT:PRINT c$
80 DIM s$(100):FOR i=0 TO 100:s$(i)=STR$(i)+STRING$(i MOD 7,"x"):NEXT
90 t=0:FOR i=0 TO 100:t=t+LEN(s$(i)):NEXT:PRINT "total";t
100 FOR k=1 TO 300:d$=STRING$(200,"q")+STR$(k):NEXT:PRINT LEN(d$);RIGHT$(d$,4)
110 PRINT FRE("")>0;FRE(0)>0
120 x$="Zebra":y$="apple":IF x$<y$ THEN PRINT "Z<a" ELSE PRINT "Z>=a"
130 PRINT "a"+"b"+"c";"x";
140 PRINT
150 e$=STRING$(255,"e"):PRINT LEN(e$)
160 ON ERROR GOTO 200
170 f$=e$+"x"
180 PRINT "no error":END
200 PRINT "error";ERR;"at";ERL:RESUME 180
