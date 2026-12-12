# BASIC5X.FLOPPY on a disc of 80 tracks, 2 sides, 9 sectors of 512 numbered from 1, each sector
# marked with its cylinder, side and number (tools/mkimg.js): the Amstrad controller (tools/xtest.js)
wait 250
type a=0:z=0:dim b%(2815),c%(2815):a=@b%(0):z=@c%(0)|
type floppy 0|
type floppy track read 5,a|
wait 150
type print peek(a);peek(a+1);peek(a+2);peek(a+514);peek(a+4098);peek(a+4607)|
type floppy track read 70,a,0,1|
wait 200
type print peek(a);peek(a+1);peek(a+2);peek(a+514);peek(a+4098)|
type floppy track read 79,a,1,0|
wait 200
type poke a+10,123:floppy track write 60,a|
wait 200
type floppy track read 60,z|
wait 200
type print peek(z);peek(z+10);peek(z+4098)|
text2
type cls|
type floppy track format 61,&41,1|
wait 200
type floppy track read 61,z,0,1|
wait 200
type print peek(z);peek(z+4607)|
type floppy track read 61,z|
wait 200
type print peek(z);peek(z+1);peek(z+2)|
type floppy track read 61,z,3|
wait 400
type floppy 2|
type floppy track read 0,a|
wait 300
text2
type cls|
type floppy 0:floppy track read 5,a,0,2|
type floppy using 0|
type floppy using 11,512|
type floppy using 9,300|
type floppy 4|
type floppy 1|
type floppy track read 0,a|
wait 500
text2
