# BASIC5X.FLOPPY on a disc of 40 tracks, 1 side, 16 sectors of 256 numbered from 1 (an SC-3000's
# shape), marked as FLOP1's
wait 250
type a=0:z=0:dim b%(2815),c%(2815):a=@b%(0):z=@c%(0)|
type floppy using 16|
type floppy track read 3,a|
wait 200
type print peek(a);peek(a+2);peek(a+258);peek(a+3842);peek(a+4095)|
type poke a+100,77:floppy track write 30,a|
wait 300
type floppy track read 30,z,1|
wait 200
type print peek(z);peek(z+100);peek(z+3842)|
type floppy using 16,256:floppy track format 39,1|
wait 200
type floppy track read 39,z|
wait 200
type print peek(z);peek(z+4095)|
type floppy track read 38,z|
wait 200
type print peek(z);peek(z+2)|
text2
