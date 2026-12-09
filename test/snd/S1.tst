# SOUND USING on a PlayCity (chips 1, 2) and a Speak&SID (chip 3): what is written to the boards
wait 300
sndlog
type NEW|
wait 20
sndlog
type PRINT HIMEM;PEEK(&B095)|
wait 30
text2
note one chip, as BASIC 1.1: channel A, then B+C with a flush
type SOUND USING 1:SOUND 1,239,10,12|
wait 40
sndlog
type SOUND USING 2:SOUND 6+128,478,6,9,0,0,5|
wait 40
sndlog
note a list: plain numbers 1-9 over chips 1, 2, 3 (7 = the SID's first voice)
type SOUND USING 1,2,3:SOUND 2,100,4,15:SOUND 4,200,4,14:SOUND 7,239,4,13:SOUND 9,478,4,10|
wait 40
sndlog
note hold and RELEASE 0: three chips start in one tick
type SOUND 1+64,300,4,15:SOUND 5+64,400,4,14:SOUND 8+64,500,4,13|
wait 30
sndlog
type RELEASE 0|
wait 30
sndlog
note SQ: free, then 3 queued behind one playing; ?SQ(10) is Improper argument
type SOUND 1,300,50:SOUND 1,301,50:SOUND 1,302,50:SOUND 1,303,50:PRINT SQ(1);SQ(2);SQ(9)|
wait 30
type PRINT SQ(10)|
wait 30
text2
type SOUND 1+128,0,1,0|
wait 20
sndlog
