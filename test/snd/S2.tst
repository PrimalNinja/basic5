# SOUND USING: programs (a PlayCity and a Speak&SID fitted)
wait 300
type NEW|
wait 20
sndlog
note ENV 1,5,-2,2 and ENT 1,4,10,1: volume 13 11 9 7 5 two ticks apart, tone +10 four times a tick apart
type RUN"SNDENV|
until Ready 600
wait 30
sndlog
note ON SQ(4): once at once (room), SOUND USING back to the list after it; then not until the full queue has room
type RUN"SNDSQ|
until Ready 2500
wait 20
text2
sndlog
note rendezvous on one chip: A waits for B
type SOUND USING 1:SOUND 17,100,10|
wait 30
sndlog
type SOUND 10,200,10|
wait 30
sndlog
note SOUND USING 0 again: nothing more goes to the boards; SQ(1) is the CPC's own
type SOUND USING 0:SOUND 1,239,10:PRINT SQ(1)|
wait 40
text2
sndlog
