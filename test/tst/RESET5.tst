#slots 0,1
# BASIC5 only: what a reset keeps - the program (unless Escape is held), the memory slots (the
# one running starts again), MEMORY SAVE's checkpoints, and a number held at a reset putting
# that slot back over the one running
wait 200
type 10 print "kept"|
type 20 a=1|
type call 0|
wait 250
type list|
wait 30
text2
note Escape held through the reset: nothing kept
type call 0
keydown 13
wait 3
keydown 13 27
wait 300
keyup 13 27
wait 30
type cls:list|
wait 30
text2
note MEMORY SAVE: v is 0 here, 1 in the copy
type cls:memory using 4|
wait 30
type 10 print "checkpoint";v|
type v=7:memory save 2,v:print "saved";v|
wait 300
type 10 print "changed";v|
type memory swap 2|
wait 200
text2
type list|
wait 30
text2
note a reset in slot 2: slot 2 starts again with its program, the slots are kept
type call 0|
wait 300
type list|
wait 30
type memory|
wait 100
text2
type memory swap 1|
wait 200
type cls:list|
wait 30
text2
note 2 held at a reset in slot 1: slot 2 is put back over it
type call 0
keydown 13
wait 3
keydown 13 50
wait 100
keyup 13 50
wait 400
type ~|
type cls:list|
wait 30
type memory|
wait 100
text2
