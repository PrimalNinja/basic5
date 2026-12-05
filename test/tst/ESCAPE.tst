# ESC during a running program and during LIST, CONT, ON BREAK, EDIT keys
wait 120
type mode 2|
type 10 FOR i=1 TO 30000:a=a+1:NEXT:PRINT "done"|
type 20 GOTO 10|
type run|
wait 100
type ~
wait 20
type ~
wait 30
type print i>0|
type cont|
wait 50
type ~
wait 10
type ~
wait 20
type load"TOKENS|
until Ready 1000
type list|
wait 8
type ~
wait 10
type ~
wait 30
text2
