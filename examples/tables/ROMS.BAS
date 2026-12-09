10 REM every ROM fitted, from DATA's ROM: table
20 PRINT "ROM  name              kind  version"
30 DATA FIND "ROM:",0,r%
40 WHILE r%>0
50 DATA FETCH "ROM:",0,n%,n$,k$,v$
60 PRINT USING "###";n%;:PRINT "  ";n$;TAB(24);k$;TAB(30);v$
70 DATA NEXT "ROM:",0,r%
80 WEND
