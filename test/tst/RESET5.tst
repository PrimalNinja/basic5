#slots 0,1
# BASIC5 only: what a reset keeps - the program with one slot (unless Escape is held), the memory
# slots (slot 1 comes up, clean), MEMORY SAVE's checkpoints, and a number held at a reset putting
# that slot over slot 1
# The resets are the reset button (b5run's reset), not CALL 0: the firmware's code at &0000 turns the
# lower ROM on and jumps to it, and an interrupt between those two instructions turns it off again
# (the Amstrad firmware's own; about 1 CALL 0 in 3000), so a CALL 0 here made the result depend on timing.
wait 200
type 10 print "kept"|
type 20 a=1|
reset
wait 250
type list|
wait 30
text2
note Escape held through the reset: nothing kept
reset
keydown 27
wait 300
keyup 27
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
note a reset in slot 2: slot 1 comes up, clean; the slots are kept
reset
wait 300
type list|
wait 30
type memory|
wait 100
text2
note slot 2 is as it was last saved (its checkpoint)
type memory swap 2|
wait 200
type cls:list|
wait 30
text2
note 2 held at a reset: slot 2 is put over slot 1
reset
keydown 50
wait 100
keyup 50
wait 400
type ~|
type cls:list|
wait 30
type memory|
wait 100
text2
