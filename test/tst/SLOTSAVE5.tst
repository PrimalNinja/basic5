#slots 0,1
# BASIC5 only: a slot saved to itself (CONTROL+9, MEMORY SAVE with no slot number), and a reset:
# it comes up in slot 1, clean, and every other slot is as it was last saved
wait 200
note with one slot there's nowhere to save to
type memory save|
wait 40
text2
type memory using 4|
wait 50
note to slot 3; a program and a variable there; CONTROL+9; then a changes
keydown 306 51
wait 6
keyup
wait 150
type 10 rem three|
type a=5:cls:print "the save point"|
wait 40
keydown 306 57
wait 6
keyup
wait 120
type a=6:print "after";a|
wait 40
text2
note a reset: slot 1, clean (no program, no a)
reset
wait 400
type print a:list|
wait 40
text2
type 10 rem one|
note CONTROL+3: slot 3 as it was at CONTROL+9 (a is 5, its program)
keydown 306 51
wait 6
keyup
wait 150
type print a:list|
wait 40
text2
note CONTROL+1: slot 1 again, as it was left
keydown 306 49
wait 6
keyup
wait 150
type cls:list|
wait 40
text2
note slot 2 come to for the first time, never saved; a reset; CONTROL+2: it starts afresh (c is 0)
keydown 306 50
wait 6
keyup
wait 150
type c=3|
reset
wait 400
keydown 306 50
wait 6
keyup
wait 150
type print c|
wait 40
text2
note the dummy swap still does it: d=8 in slot 2, CONTROL+1, a reset, CONTROL+2: d is 8
type d=8:cls|
keydown 306 49
wait 6
keyup
wait 150
reset
wait 400
keydown 306 50
wait 6
keyup
wait 150
type print d|
wait 40
text2
note MEMORY SAVE ,v in a program (slot 2): v is 0 as it goes on; after a reset and CONTROL+2 it goes on from the save, v 1
type 10 v=7:memory save ,v:print "v is";v:if v=1 then end|
type 20 b=99:print "going on"|
type cls:run|
wait 150
text2
reset
wait 400
keydown 306 50
wait 6
keyup
wait 200
type print b|
wait 40
text2
note CONTROL+2 in slot 2 itself: back to its save (the MEMORY SAVE in line 10)
type b=4:cls|
keydown 306 50
wait 6
keyup
wait 100
type print b|
wait 40
text2
note MEMORY CLEAR: not this slot, not a slot there isn't; slot 3 cleared, then gone to: it starts afresh
type cls:memory clear 2|
type memory clear 5|
type memory clear 3|
wait 40
text2
keydown 306 51
wait 6
keyup
wait 150
type print a:list|
wait 40
text2
