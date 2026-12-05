#slots 0,1
#ram 128
# BASIC5 only: GRAPHICS USING d,s,r on a 128K machine (no expansion). The program's blocks are
# 1, 4, 5, 6, 7 in that order. d = 1 takes block 1 (the blocks in use move up one); S: is
# block 7 (s: 0 or 16), R: the blocks below it (r: 0-64 in 16s), taken from the end, and what
# the store had is lost when they change. The store's system area is block 7's first 1K, so
# the drive there has 15K. Start-up is GRAPHICS USING 0,0,0.
wait 200
type print codemem;storemem;spritemem|
type graphics using 0,16:print codemem;storemem;spritemem|
type graphics using 0,0,16:print codemem;storemem;spritemem|
type graphics using 0,16,16:print codemem;storemem;spritemem|
type graphics using 0,16,48:print codemem;storemem;spritemem|
type graphics using 0,0,64:print codemem;storemem;spritemem|
wait 40
text2
note double buffered: block 1 is the second screen; with no block of the second 64K left it's Memory full
type cls:graphics using 1,0,0:print codemem;storemem;spritemem|
type graphics using 1,16,32:print codemem;storemem;spritemem|
type graphics using 1,16,48|
type graphics using 1,0,64|
type print codemem;storemem;spritemem|
type graphics using 0,0,0:print codemem;storemem;spritemem|
wait 40
text2
note the errors: s not 0 or 16, r not a multiple of 16, more than 64K
type cls:graphics using 0,8|
type graphics using 0,0,20|
type graphics using 0,16,64|
type graphics using 0,32|
wait 30
text2
note changing s or r makes the store again: what it had is lost
type cls:graphics using 0,16,16:for i=0 to 99:poke &9000+i,i:next:save"t.bin",b,&9000,100|
wait 100
type data load "R:t","t.bin":data load "S:s","t.bin":data:print storemem;spritemem|
wait 200
type graphics using 0,16,32:data|
wait 30
type graphics using 0,0,0:print codemem;storemem;spritemem|
wait 60
text2
note no R: drive: R: is Data memory full; no S: drive: S: is too
type cls:graphics using 0,16,0:data load "R:t","t.bin"|
type graphics using 0,0,16:data load "S:t","t.bin"|
type graphics using 0,0,0:data|
wait 60
text2
note all four of blocks 4-7 taken: the program is in block 1, the first
type cls|
type 10 print "in block 1"|
type graphics using 0,0,64:print codemem;storemem:run|
type graphics using 0,16,48:print codemem;storemem;spritemem:list|
type graphics using 0,0,0:print codemem;storemem:list|
wait 60
text2
note a program of 54K with R: in block 7 (it's in blocks 1, 4, 5 and 6): R: can't take block 6 as well
type cls:new:graphics using 0,0,16:load"big55"|
until Ready 3000
type print codemem|
type graphics using 0,0,32|
wait 60
text2
note giving block 7 back, adding lines, then taking it again: the program fits in 1, 4, 5 and 6
type cls:graphics using 0,0,0:print codemem|
wait 30
type 2205 rem new line|
type 15 rem another|
type graphics using 0,0,16:print codemem|
wait 30
type cls:list 2190-:list -20|
wait 150
text2
note the second screen: the blocks in use move up one (through the 4K file buffers), and back down
type cls:graphics using 1,0,0:print codemem|
wait 30
type list 2200-|
wait 60
type graphics using 0:print codemem|
wait 100
text2
note a 41K program in blocks 1, 4 and 5: R: takes 6 and 7, and it runs; 5 as well is too much
type cls:new:graphics using 0,0,0:load"big"|
until Ready 3000
type print codemem:graphics using 0,0,32:print codemem;storemem|
type graphics using 0,0,48:print codemem;storemem|
wait 60
type run|
wait 200
text2
note the second screen and R: in block 7: the program moves up to blocks 4, 5 and 6, and runs
type cls:graphics using 0,0,0:graphics using 1,0,16:print codemem;storemem|
wait 60
type run|
wait 200
text2
note a running program: line 10 is in block 1, which GRAPHICS USING 1 takes; with a file open the move goes 256 bytes at a time
type cls:new|
type 10 openout "q.txt":graphics using 1,16,32:print codemem;storemem;spritemem:print #9,"x":closeout|
type 20 graphics using 0,0,0:print codemem:print "still running"|
type run|
wait 200
text2
note NEW, and a running program
type cls:new:print codemem|
type 10 graphics using 0,16,32:print codemem;storemem;spritemem:graphics using 0,0,0:print codemem|
type run|
wait 60
text2
note a reset: back to GRAPHICS USING 0,0,0 with nothing kept
type cls:graphics using 1,16,16:data load "R:t","t.bin"|
wait 60
type call 0|
wait 250
type print codemem;storemem;spritemem:data|
wait 30
text2
