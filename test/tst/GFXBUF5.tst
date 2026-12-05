#slots 0,1
# BASIC5 only: the second screen - GRAPHICS USING 0/1, START, STOP, SWAP. gfx_draw (&AC84) is
# where it draws: &40 (64) or &C0 (192), 0 when stopped.
wait 200
type 10 graphics using 1:print codemem|
type 20 graphics start:a=peek(&ac84):graphics swap:b=peek(&ac84):graphics swap:c=peek(&ac84)|
type 30 graphics stop:d=peek(&ac84):print a;b;c;d|
type 40 graphics start:print "on 4000":graphics swap:print "on c000":graphics swap|
type 50 graphics stop:graphics using 0:print codemem|
type run|
wait 100
text2
note the errors: SWAP before START, START before USING 1, USING 2
type graphics swap|
type graphics start|
type graphics using 2|
note an error with START on: it's seen (a STOP first)
type new|
type 10 graphics using 1:graphics start:print "hidden":error 5|
type run|
wait 30
text2
note a CLS of the second screen leaves the program alone (it's not in block 1 any more)
type new|
type 10 graphics using 1:graphics start:cls:a=codemem:graphics stop:cls:print a;codemem|
type run|
wait 30
text2
