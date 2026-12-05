#slots 0,1
# BASIC5 only: the typed-line history - CONTROL+< an older line, CONTROL+> a newer one (past the
# newest: an empty line); only direct commands go in (not numbered lines, not a repeat of the
# newest); the cursor at the end of a recalled line; INPUT doesn't see it; a reset keeps it
wait 200
type print "one"|
type print "two"|
type 10 rem a line|
type print "three"|
type print "three"|
wait 20
keydown 306 44
wait 3
keyup 306 44
wait 30
text2
note older twice more: print "one" (10 rem and the repeat aren't in it); older again stays there
keydown 306 44
wait 3
keyup 306 44
wait 30
keydown 306 44
wait 3
keyup 306 44
wait 30
keydown 306 44
wait 3
keyup 306 44
wait 30
text2
note newer: print "two", run
keydown 306 46
wait 3
keyup 306 46
wait 30
type |
wait 30
text2
note older then newer: an empty line
keydown 306 44
wait 3
keyup 306 44
wait 30
keydown 306 46
wait 3
keyup 306 46
wait 30
type print "empty"|
wait 30
text2
note typing on the end of a recalled line
type print "ab";|
wait 20
keydown 306 44
wait 3
keyup 306 44
wait 30
type "cd"|
wait 30
text2
note INPUT doesn't see it
type 10 input a$:print a$|
type run|
wait 30
keydown 306 44
wait 3
keyup 306 44
wait 30
type zz|
wait 30
text2
note at the bottom of the screen: a long line (3 rows, the screen rolls up) recalled, then the
note newer one over it, run
type print "a long line to recall, a long line to recall, a long line to recall, a long line"|
type print "x"|
wait 30
keydown 306 44
wait 3
keyup 306 44
wait 30
keydown 306 44
wait 3
keyup 306 44
wait 30
text2
keydown 306 46
wait 3
keyup 306 46
wait 30
type |
wait 30
text2
note a reset keeps it (the newest is the call 0 itself, then print "x", then the long line)
type call 0|
wait 250
keydown 306 44
wait 3
keyup 306 44
wait 30
keydown 306 44
wait 3
keyup 306 44
wait 30
keydown 306 44
wait 3
keyup 306 44
wait 30
type |
wait 60
text2
note Escape on a recalled line: nothing run
keydown 306 44
wait 3
keyup 306 44
wait 30
keydown 27
wait 3
keyup 27
wait 30
text2
