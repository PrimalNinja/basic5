# a sample on the CPC's own sound chip: channel B's volume (&F4xx, between the firmware's own writes), and SOUND after it
wait 300
type DATA LOAD "R:DRUM","DRUM.B5S"|
wait 300
sndsum
type MUSIC USING 7:MUSIC PLAY "R:DRUM":PRINT "drum"|
wait 100
text2
sndsum
type SOUND 1,200,20,12:PRINT "sound"|
wait 60
text2
