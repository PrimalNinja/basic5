# BASIC5X.MUSIC with no player fitted: the commands do nothing
wait 300
type MUSIC PLAY 1:MUSIC LOOP 2,3:MUSIC VOLUME 8:MUSIC PAUSE:MUSIC CONT:MUSIC STOP|
wait 200
type MUSIC USING 2:MUSIC PLAY 1|
wait 100
type PRINT "done"|
wait 30
text2
sndlog
