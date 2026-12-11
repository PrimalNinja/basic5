# BASIC5X.FLOPPY with the controller at the Vortex interface's ports (b5run.py --vortex), the same
# disc as FLOP1: drive 2 is its unit 0. Nothing answers at the Amstrad controller's ports.
wait 250
type a=0:z=0:dim b%(2815),c%(2815):a=@b%(0):z=@c%(0)|
type floppy 2|
type floppy track read 5,a|
wait 150
type print peek(a);peek(a+1);peek(a+2);peek(a+514);peek(a+4098);peek(a+4607)|
type floppy side 1|
type floppy track read 70,a|
wait 200
type print peek(a);peek(a+1);peek(a+2)|
type poke a+10,45:floppy track write 71,a|
wait 200
type floppy track read 71,z|
wait 200
type print peek(z);peek(z+10)|
type floppy side 0:floppy track format 72|
wait 200
type floppy track read 72,z|
wait 200
type print peek(z);peek(z+4607)|
text2
type cls|
type floppy 0|
type floppy track read 5,a|
wait 300
type floppy 3|
type floppy track read 5,a|
wait 500
text2
