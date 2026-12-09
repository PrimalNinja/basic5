# The MF2: table with a Multiface II fitted
wait 300
type MODE 1:BORDER 6:INK 1,24:INK 3,6|
wait 30
type DATA FIND "MF2:",0,r:PRINT r|
wait 20
type FOR i=1 TO 5:DATA FETCH "MF2:",i,n$,v:PRINT n$;v;:NEXT|
wait 60
type DATA FETCH "MF2:",18,n$,v:PRINT n$;v;:DATA FETCH "MF2:",19,n$:PRINT n$;:DATA FETCH "MF2:",20,n$,v:PRINT " ";n$;v|
wait 60
type FOR i=22 TO 28:DATA FETCH "MF2:",i,n$,v:PRINT n$;v;:NEXT|
wait 60
type DATA FETCH "MF2:",39,n$,v:PRINT n$;v AND 3;:DATA FETCH "MF2:",40,n$,v:PRINT " ";n$;v AND 15|
wait 40
type DATA FETCH "MF2:",31,n$,v:PRINT n$;v:DATA FETCH "MF2:",43,n$|
wait 40
text
type MODE 2:DATA FETCH "MF2:",1,n$,v:PRINT n$;v:n=0:DATA FIND "MF2:",0,r:WHILE r:n=n+1:DATA NEXT "MF2:",0,r:WEND:PRINT n|
wait 150
text2
