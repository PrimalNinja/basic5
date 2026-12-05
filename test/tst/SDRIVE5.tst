#slots 0,1
# BASIC5 only: the data memory's two drives (576K). GRAPHICS USING d,s makes an S: drive of s K
# (the compiled sprites': page 3 of the first s/16 of banks 1-7, 112K at most), taken from R:.
# An S: entry is in one piece in one page (16K at most). R: is always there. SPRITEMEM is S:'s
# K free. A reset makes the store empty, with R: and no S:.
wait 200
type for i=0 to 2999:poke &9000+i,i and 255:next:save"test.bin",b,&9000,3000,&9010|
until Ready 2000
type save"big.bin",b,&4000,17000|
wait 300
type data load "R:test.bin","test.bin":data load "S:x","test.bin"|
wait 300
type graphics using 0,112:print spritemem:data|
wait 50
type data copy "R:test.bin","S:spr1":data copy "S:spr1","S:spr2":data load "S:spr3","test.bin":data|
wait 300
text2
note copied back out of S: and saved: every byte as it was
type data copy "S:spr3","R:back":data save "R:back","back.bin"|
wait 1500
type for i=0 to 2999:poke &9000+i,0:next:load"back.bin":e=0:for i=0 to 2999:e=e-(peek(&9000+i)<>(i and 255)):next:print chr$(66)+"AD BYTES";e|
wait 4000
wait 10
type data load "S:big","big.bin"|
wait 900
type graphics using 0,0|
type data clear "S:":data|
wait 50
text2
note S:'s size: a multiple of 16, not past banks 1-7 (Memory full), changed only while empty
type graphics using 0,24|
type graphics using 0,128|
wait 20
type graphics using 0,32:print storemem;spritemem|
wait 50
type data load "S:q","test.bin":graphics using 0,48|
wait 200
type data clear "S:":graphics using 0,48:print storemem;spritemem|
type graphics using 0,0:print storemem;spritemem|
wait 50
text2
note a reset empties the store: R: on, no S:
type data load "R:test.bin","test.bin":data copy "R:test.bin","S:kept"|
wait 200
type call 0|
wait 250
type print spritemem:data|
wait 30
text2
note the errors: no prefix, RENAME across drives, S: with no S: drive
type data load "x","test.bin"|
type data rename "R:test.bin","S:q"|
type data copy "R:test.bin","S:q"|
wait 30
text2
