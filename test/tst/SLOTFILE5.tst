#slots 0,1
# BASIC5 only: files and the memory slots. A file being read stays open across a swap: slot 1
# reads a line of T1.TXT and leaves, slot 2 reads T2.TXT's first line, slot 1 reads its next
# line. A file being written keeps the slot where it is: MEMORY SWAP, RUN "file",n and MEMORY
# SAVE are File already open, and CONTROL+2 does nothing (the border red for a moment)
wait 200
type 10 OPENIN "T1.TXT":LINE INPUT #9,a$:PRINT a$:MEMORY SWAP 2:LINE INPUT #9,a$:PRINT a$:CLOSEIN|
type save "fr1"|
wait 250
type new|
type 10 OPENIN "T2.TXT":LINE INPUT #9,a$:PRINT a$:CLOSEIN:MEMORY SWAP 1|
type save "fr2"|
wait 250
type new|
type memory using 2|
wait 50
type run "fr2",2,1|
wait 300
type cls:run "fr1"|
wait 750
text2
type memory swap 2|
wait 200
text2
type memory swap 1|
wait 200
note a file being written: the slot isn't left
type cls:openout "w.txt":print #9,"one"|
wait 100
type memory swap 2|
wait 40
type run "fr2",2,1|
wait 40
type memory save 2|
wait 40
type memory save|
wait 40
keydown 306 50
wait 6
keyup
wait 120
type print "still slot one"|
wait 40
text2
note closed: the swap works again
type cls:closeout:memory swap 2|
wait 250
text2
