# The MF2: table with no Multiface fitted: no records
wait 300
type DATA FIND "MF2:",0,r:PRINT r|
wait 20
type DATA FETCH "MF2:",1,n$,v|
wait 30
text2
