#slots 0,1
#absent E
# BASIC5 only: a 6128 with a 256K silicon disc (banks 4-7, no banks 1-3). The store is banks
# 4-7: 240K free (less the system page), S: is page 3 of each (64K), and data lands in them.
wait 200
type 10 rem the program is kept|
type print storemem|
wait 30
type for i=0 to 2999:poke &9000+i,i and 255:next:save"test.bin",b,&9000,3000,&9010|
until Ready 2000
type data load "R:test.bin","test.bin":graphics using 0,64:data load "S:x","test.bin":data|
wait 400
note copied S: to R: and back out: every byte as it was
type data copy "S:x","R:y":for i=0 to 2999:poke &9000+i,0:next:data save "R:y","back.bin"|
wait 1500
type load"back.bin":e=0:for i=0 to 2999:e=e-(peek(&9000+i)<>(i and 255)):next:print chr$(66)+"AD BYTES";e|
wait 4000
type graphics using 0,0|
type data clear "S:":data clear "R:":graphics using 0,0:print storemem:list|
wait 50
text2
