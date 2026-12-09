# SOUND USING with no sound board fitted: no RAM taken, the chips ignored
wait 300
type PRINT HIMEM;PEEK(&B095)|
wait 20
type SOUND USING 1:SOUND 1,239,10:PRINT SQ(1)|
wait 30
type SOUND USING 0,1,3:SOUND 5,239,10:SOUND 7,239,10:RELEASE 0:PRINT SQ(4);SQ(2)|
wait 40
note the CPC's own chip: ON SQ twice, and EVERY's count
type RUN"SNDFW|
until Ready 1500
wait 20
type SOUND USING 4|
wait 20
type SOUND USING 0,1,2,3,0|
wait 20
text2
