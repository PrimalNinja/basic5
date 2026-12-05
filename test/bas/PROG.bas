10 REM a program to list, renumber and edit
20 PRINT "hello"
30 FOR i=1 TO 3:PRINT i:NEXT
40 GOTO 60
50 PRINT "skipped"
60 GOSUB 100:IF a THEN 20 ELSE 70
70 ON x GOTO 20,30,40
80 RESTORE 120:READ q$
90 END
100 RETURN
110 ' a comment with GOTO 50 in it
120 DATA "goto 10",30
130 x$="a:b":REM rem goto 999
140 ELSE IF THEN PRINT "odd"
