# BASIC5X.FLOPPY on a disc of 80 tracks, 2 sides, 10 sectors of 512 numbered from &11, marked as
# FLOP1's
wait 250
type a=0:z=0:dim b%(2815),c%(2815):a=@b%(0):z=@c%(0)|
type floppy using 10,512|
type floppy track read 44,a|
wait 200
type print peek(a);peek(a+1);peek(a+2);peek(a+514);peek(a+4610);peek(a+5119)|
type floppy track read 44,a,0,1|
wait 200
type print peek(a);peek(a+1);peek(a+2)|
type poke a+9,88:floppy track write 45,a,&11,1|
wait 300
type floppy track read 45,z,0,1|
wait 200
type print peek(z);peek(z+9);peek(z+4610)|
type floppy track format 46,&11,1|
wait 200
type floppy track read 46,z,0,1|
wait 200
type print peek(z);peek(z+5119)|
text2
