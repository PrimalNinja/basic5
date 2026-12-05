#slots 0,1
# BASIC5 only: the store (the expansion RAM above the program's 64K) on a 576K machine,
# STOREMEM, GRAPHICS USING 1/0, and a reset making it empty again
wait 200
text2
type print storemem;codemem|
wait 30
type graphics using 1:print codemem:graphics using 0:print codemem|
wait 30
type 10 graphics using 1:print codemem;storemem|
type run|
wait 30
type list|
wait 30
text2
note nothing is kept over a reset: the store is made empty again
type data load "R:t","t1.txt"|
wait 100
type call 0|
wait 250
type print storemem:data|
wait 20
text2
