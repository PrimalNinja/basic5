#slots 0,1
# BASIC5 only: DATA's own commands for the data memory (576K: 432K), on drive R:. Files are made on the
# disc first: a binary (3000 bytes, 0-255 over and over) and an ASCII listing.
wait 200
type for i=0 to 2999:poke &9000+i,i and 255:next:save"test.bin",b,&9000,3000,&9010|
until Ready 2000
type 10 print "hello"|
type save"hello.bas",a:new|
wait 150
type data:data load "R:Test.Bin","test.bin":data load "R:hi","hello.bas":data|
wait 500
text2
type data copy "R:test.bin","R:t2.dat":data rename "R:hi","R:hello.txt":data delete "R:test.bin":data|
wait 150
type data save "R:t2.dat","out.bin":data save "R:hello.txt","h2.bas":cat|
wait 500
text2
type for i=0 to 2999:poke &9000+i,0:next:load"out.bin":e=0:for i=0 to 2999:e=e-(peek(&9000+i)<>(i and 255)):next:print chr$(66)+"AD BYTES";e|
until Ready 12000
wait 10
type load"h2.bas"|
wait 100
type list|
wait 20
text2
note DATA's commands in a program: READ passes over them (DATA on its own is still an empty
note item to READ, as in BASIC 1.1); the list from a program
type new|
type 10 data clear "R:":data load "R:a","test.bin":data copy "R:a","R:b":data rename "R:b","R:c":data delete "R:a"|
type 20 restore:read x$,y:print x$;y:goto 40|
type 30 data abc,5|
type 40 data|
type list|
wait 30
type run|
until Ready 2500
text2
note the errors
type data delete "R:zz"|
type data rename "R:c","R:c"|
type data copy "R:c","R:c"|
type data load "R:x.y.z","h2.bas"|
type data load "R:toolongname","h2.bas"|
type data load "R:a.bcde","h2.bas"|
wait 30
text2
note a reset empties it
type call 0|
wait 250
type data|
wait 30
text2
