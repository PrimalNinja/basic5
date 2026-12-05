#slots 0,1
# BASIC5 only: MEMORY's map, the memory slots (MEMORY USING / SWAP) and their hot keys (CONTROL + 1-4)
wait 200
type memory|
wait 100
text2
type 10 print "slot one";:goto 10|
type memory using 3|
wait 30
type data load "R:x","ARRAYS.BAS"|
wait 100
type memory using 2|
wait 30
type data clear "R:"|
wait 30
type memory using 2|
wait 30
type memory|
wait 100
text2
type memory swap 2|
wait 200
type 10 print "slot two"|
type memory|
wait 100
text2
type memory swap 1|
wait 200
type list|
wait 30
text2
type memory using 1|
wait 30
type memory swap 3|
wait 30
type memory swap 2,1|
wait 200
text2
note the hot keys: CONTROL+1 at Ready in slot 2 goes back to slot 1 (at Ready after its MEMORY SWAP), then Escape there
keydown 306 49
wait 10
keyup 306 49
wait 100
keydown 27
wait 10
keyup 27
wait 50
text2
