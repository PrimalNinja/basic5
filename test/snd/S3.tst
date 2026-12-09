# SOUND USING and the memory slots: the chips silent at a swap, the sound written again on the way back
wait 300
type MEMORY USING 2|
wait 60
type NEW|
wait 20
sndlog
type SOUND USING 1,3:SOUND 1,200,2000,12:SOUND 4,239,2000,11|
wait 40
sndlog
type MEMORY SWAP 2|
wait 150
sndlog
type MEMORY SWAP 1|
wait 150
text2
sndlog
