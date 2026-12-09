#slots 0,1
# BASIC5 only: RUN "file",n,1 and ,2 - a file loaded into another memory slot while this one
# stays (its picture too); the other slot runs it when it's first come to
wait 200
type 10 MODE 1:PRINT "TAB A":n=0|
type 20 n=n+1:PRINT n;:IF n<3 THEN 20|
type 30 PRINT:PRINT "A done"|
type save "hla"|
wait 250
type new|
type 10 PRINT "B runs"|
type save "hlb"|
wait 250
type new|
type memory using 4|
wait 50
type cls:print "slot one"|
wait 30
note RUN "HLA",2,1 and RUN "HLB",3,1: still here
type run "hla",2,1|
wait 300
type run "hlb",3,1|
wait 300
text2
note a file that isn't there: the error is this statement's
type cls:run "nofile",4,1|
wait 300
type print err|
wait 30
text2
type cls:memory|
wait 80
text2
note CONTROL+2: slot 2 runs HLA
keydown 306 50
wait 6
keyup
wait 300
text
note CONTROL+3: slot 3 runs HLB
keydown 306 51
wait 6
keyup
wait 300
text2
note back in slot 1, as it was
keydown 306 49
wait 6
keyup
wait 200
text2
note RUN "HLB",2,2: slot 2 has run, so nothing; RUN "HLB",2,1 loads it again
type cls:run "hlb",2,2:memory swap 2|
wait 250
text
type memory swap 1|
wait 200
type run "hlb",2,1:memory swap 2|
wait 450
text
type list|
wait 40
text
note this slot itself, and a third value past 2: Improper argument
type memory swap 1|
wait 200
type cls:run "hlb",1,1|
wait 40
type run "hlb",2,3|
wait 40
text2
