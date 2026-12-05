#slots 0,1
# BASIC5 only: the memory slots' hot keys at Ready with a half-typed line (no *Break*, the line kept) and from a running program
wait 200
type memory using 2|
wait 50
type memory swap 2|
wait 200
type mode 1:ink 1,6:border 3|
wait 60
type print 12
wait 20
note CONTROL+1 with a half-typed line in slot 2: to slot 1
keydown 306 49
wait 10
keyup 306 49
wait 120
text2
note CONTROL+2: back in slot 2, the line as it was; 3 and Return finish it
keydown 306 50
wait 10
keyup 306 50
wait 120
text
type 3|
wait 50
text
type 10 print "run";:goto 10|
type run|
wait 50
note CONTROL+1 from the running program, then back
keydown 306 49
wait 10
keyup 306 49
wait 120
text2
keydown 306 50
wait 10
keyup 306 50
wait 120
text
