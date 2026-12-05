#slots 10,11
# BASIC5 in ROM slots 10 and 11, started from BASIC 1.1 with |BASIC5, and back with |BASIC
wait 120
type \|basic5|
wait 150
text2
type mode 2:print "hi from five"|
type load"PROG|
until Ready 1000
type renum 100,10,10|
wait 30
type list -130|
until Ready 1000
type print 1/0|
wait 20
text2
type \|basic|
wait 150
text
