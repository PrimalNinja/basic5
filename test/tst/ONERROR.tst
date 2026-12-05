# ON ERROR GOTO 0 with more statements after it on the line (BASIC5 lost its place there), and
# in a handler (the error stops the program, as BASIC 1.1 does)
wait 200
type mode 2|
type 10 on error goto 0:print "a"|
type 20 on error goto 50:print "b":on error goto 0:print "c"|
type 30 on error goto 50:error 5:print "d":on error goto 0:print "e"|
type 40 on error goto 60:error 7|
type 50 print "err";err:resume next|
type 60 print "in";err:on error goto 0:print "not here"|
type run|
wait 60
text2
