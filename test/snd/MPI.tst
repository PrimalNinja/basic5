# BASIC5X.MUSIC with the Pi (cyborgpi.rom under UniDOS, a cosd on the link): each request's answer read back
wait 400
type MUSIC PLAY 3,2:OPENIN "MUS:A":LINE INPUT #9,a$:CLOSEIN:PRINT a$|
wait 300
type MUSIC LOOP 1:OPENIN "MUS:A":LINE INPUT #9,a$:CLOSEIN:PRINT a$|
wait 300
type MUSIC VOLUME 8:OPENIN "MUS:A":LINE INPUT #9,a$:CLOSEIN:PRINT a$|
wait 300
type MUSIC STOP:OPENIN "MUS:A":LINE INPUT #9,a$:CLOSEIN:PRINT a$|
wait 300
type MUSIC PAUSE:OPENIN "MUS:A":LINE INPUT #9,a$:CLOSEIN:PRINT a$|
wait 300
type MUSIC CONT:OPENIN "MUS:A":LINE INPUT #9,a$:CLOSEIN:PRINT a$|
wait 300
text2
sndlog
