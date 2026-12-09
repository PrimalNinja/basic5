# the tables and the BASIC5X.FLOPPY ROM (tools/xtest.js)
wait 250
type run "roms"|
wait 300
type run "cat"|
wait 300
text2
type cls|
type run "track0"|
wait 500
type data fetch "cat:",2,f$,k:print f$;k|
type data fetch "cat:",4,f$|
type data find "cat:",0,r:data next "cat:",0,r,1:data next "cat:",0,r,-1:print r|
type data fetch "rom:",2,n,n$:print n;n$|
type data fetch "dog:",1,n|
type data fetch "cat:",1,a|
type frog 1|
type floppy 7|
text2
type cls|
type new|
type a=0:z=0:dim b%(4607):a=@b%(0):z=a+4608|
type floppy track read 0,a|
wait 200
type floppy track write 39,a|
wait 300
type floppy track read 39,z,&c1|
wait 200
type print peek(a+1)=peek(z+1);peek(a+4607)=peek(z+4607)|
type floppy track format 39|
wait 300
type floppy track read 39,z|
wait 200
type print peek(z);peek(z+4607)|
type floppy track read 41,a|
wait 600
type cat|
wait 250
text2
