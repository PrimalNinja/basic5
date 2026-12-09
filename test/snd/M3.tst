# MUSIC PLAY "R:name" with Willy's MIDI fitted: the tune's bytes to &FEAC (W), ESC stopping it, and the errors
wait 300
type DATA LOAD "R:TUNE","TUNE.B5M":DATA LOAD "R:DRUM","DRUM.B5S"|
wait 400
type MUSIC USING 3:MUSIC PLAY "R:TUNE":PRINT "done"|
wait 500
sndlog
type MUSIC PLAY "R:TUNE":PRINT "stopped"|
wait 150
keydown 27
wait 10
keyup
wait 150
sndlog
type MUSIC PLAY "R:DRUM"|
wait 40
type MUSIC PLAY "R:NONE"|
wait 40
type MUSIC PLAY "TUNE"|
wait 40
type MUSIC USING 6:MUSIC PLAY "R:TUNE"|
wait 40
type MUSIC USING 3:MUSIC PLAY 1:MUSIC STOP:MUSIC VOLUME 5:PRINT "quiet"|
wait 40
text2
sndlog
