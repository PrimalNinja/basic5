#slots 0,1
# BASIC5 only: MEMORY COPY source,destination: between two other slots, from this slot, over
# this slot, and what it refuses
wait 200
type memory using 4|
wait 50
type a=1|
wait 20
keydown 306 50
wait 20
keyup
wait 300
type 10 rem two|
type a=22|
keydown 306 49
wait 20
keyup
wait 300
note in slot 1: slot 2 copied over slot 3; slot 1 is as it was
type cls:memory copy 2,3|
wait 200
type print "IN1 A";a|
wait 200
text2
keydown 306 51
wait 20
keyup
wait 300
note slot 3 is slot 2 as it was left
type cls:print "IN3 A";a|
type list|
type memory|
wait 100
text2
keydown 306 50
wait 20
keyup
wait 300
note slot 2 itself is unchanged
type cls:print "IN2 A";a|
type list|
wait 30
text2
keydown 306 49
wait 20
keyup
wait 300
note from this slot (as MEMORY SAVE 4), then slot 2 over this slot: it goes on as slot 2 was left
type cls:memory copy 1,4|
wait 300
type print "IN1 A";a|
type memory copy 2,1|
wait 400
type print "NOW A";a|
type list|
type memory|
wait 100
text2
keydown 306 52
wait 20
keyup
wait 300
note slot 4 is slot 1 as it was when copied
type cls:print "IN4 A";a|
wait 30
text2
note refused: a slot onto itself, a slot there isn't, a slot that has not run, one number
type cls:memory copy 1,1|
type memory copy 5,1|
type memory copy 3,2,1|
type memory copy 2|
wait 30
text2
