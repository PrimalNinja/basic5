10 REM the disc's files, from DATA's CAT: table (nothing is shown until the program prints it)
20 t=0
30 DATA FIND "CAT:",0,r%
40 WHILE r%>0
50 DATA FETCH "CAT:",0,f$,k%
60 PRINT f$;TAB(14);k%;"K"
70 t=t+k%
80 DATA NEXT "CAT:",0,r%
90 WEND
100 PRINT "In all";t;"K"
