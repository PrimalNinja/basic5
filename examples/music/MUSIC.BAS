10 REM MUSIC: an MP3 track for the level, effects on the sound chip over it
20 MUSIC VOLUME 10
30 MUSIC LOOP 1,1
40 FOR k=1 TO 5:SOUND 1,100+k*40,10,12:FOR w=1 TO 800:NEXT:NEXT
50 MUSIC STOP
