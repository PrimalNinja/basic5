#slots 0,1
# BASIC5 only: RUN "file" on a binary goes through MC BOOT PROGRAM as BASIC 1.1 does: the
# machine is reset (MODE 1, a clear screen) and the program starts with the ROMs off. The
# program reads &C000 (screen RAM, 0 after the reset: it would be &80, ROM A's first byte,
# with ROM A still in) into &9000, prints RUN OK with the firmware and stops.
wait 200
type 10 for i=0 to 27:read a:poke &8000+i,a:next:save"run.bin",b,&8000,28,&8000:poke &9000,99|
type 20 data 58,0,192,50,0,144,33,21,128,126,183,40,6,205,90,187,35,24,246,24,254,82,85,78,32,79,75,0|
type run|
wait 150
type run"run.bin"|
wait 250
dump 9000 9001
text
