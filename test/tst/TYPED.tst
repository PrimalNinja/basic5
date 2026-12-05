# a program typed in and run
wait 120
type mode 2|
type 10 FOR i=1 TO 5:PRINT i;"squared";i*i:NEXT|
type 20 a$="typed":PRINT a$;LEN(a$)|
type 30 IF i>5 THEN PRINT "i is";i ELSE PRINT "no"|
type run|
wait 60
type list|
wait 40
text2
type print hex$(peek(&170));hex$(peek(&171));hex$(peek(&172))|
wait 20
text2
ram 0040 A600
