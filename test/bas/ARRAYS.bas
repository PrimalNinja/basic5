10 REM arrays and variable types
20 MODE 2
30 DIM a(10),b%(5,5),c$(3,2)
40 FOR i=0 TO 10:a(i)=i*1.5:NEXT:FOR i=0 TO 5:FOR j=0 TO 5:b%(i,j)=i*j:NEXT j,i
50 FOR i=0 TO 3:FOR j=0 TO 2:c$(i,j)=CHR$(65+i)+CHR$(48+j):NEXT j,i
60 PRINT a(10);b%(5,5);b%(3,4);c$(3,2);c$(0,0)
70 ERASE a:DIM a(3):PRINT a(3)
80 DEFINT x:DEFSTR s:DEFREAL r
90 x=7.6:s="str":r=1/3:PRINT x;s;r
100 longvariablename=123:longvariablenam2=456:PRINT longvariablename;longvariablenam2
110 v=1:v%=2:v$="3":v!=4:PRINT v;v%;v$;v!
120 DIM big(2000):FOR i=0 TO 2000:big(i)=i:NEXT:t2=0:FOR i=0 TO 2000:t2=t2+big(i):NEXT:PRINT t2
130 PRINT @v>0;@v%>0;@v$>0
140 z=5:w=9:t=z:z=w:w=t:PRINT z;w
150 ON ERROR GOTO 200
160 PRINT a(9)
170 DIM a(5)
180 PRINT "end":END
200 PRINT "err";ERR;ERL:RESUME NEXT
