# MUSIC PLAY "R:name" through a LambdaSpeak's serial out: &F1, 31,250 baud (255 30 6), direct (255 16), the tune, 255 20
wait 300
type DATA LOAD "R:TUNE","TUNE.B5M"|
wait 300
type MUSIC USING 4:MUSIC PLAY "R:TUNE":PRINT "done"|
wait 520
text2
sndlog
