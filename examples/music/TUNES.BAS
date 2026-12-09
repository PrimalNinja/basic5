10 REM TUNES: a sample and a MIDI tune played from the data memory
20 DATA LOAD "R:TUNE","TUNE.B5M":DATA LOAD "R:DRUM","DRUM.B5S"
30 REM the sample: 7 the CPC's own sound chip (5 the Music Machine's DAC, 6 an Amdrum)
40 MUSIC USING 7
50 FOR k=1 TO 4:MUSIC PLAY "R:DRUM":FOR w=1 TO 300:NEXT:NEXT
60 REM the tune: 3 Willy's MIDI (4 a LambdaSpeak's MIDI out, 5 the Music Machine). ESC stops it
70 MUSIC USING 3
80 PRINT "Playing the tune (ESC stops it)"
90 MUSIC PLAY "R:TUNE"
100 PRINT "Done"
