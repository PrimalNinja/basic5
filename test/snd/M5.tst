# the Music Machine: a tune through its 6850 (Mc control, M data), a sample to its DAC (&F8F0)
wait 300
type DATA LOAD "R:TUNE","TUNE.B5M":DATA LOAD "R:DRUM","DRUM.B5S"|
wait 400
type MUSIC USING 5:MUSIC PLAY "R:TUNE":PRINT "done"|
wait 500
sndlog
type MUSIC PLAY "R:DRUM":PRINT "drum"|
wait 100
text2
sndsum
