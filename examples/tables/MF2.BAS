10 REM what a Multiface II has recorded of the hardware's settings
20 DATA FIND "MF2:",0,r
30 IF r=0 THEN PRINT "No Multiface II":END
40 WHILE r
50 DATA FETCH "MF2:",0,n$,v
60 PRINT n$;TAB(14);v;TAB(20);HEX$(v,2)
70 DATA NEXT "MF2:",0,r
80 WEND
