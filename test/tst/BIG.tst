#slots 0,1
# BASIC5 only: a program over several blocks; run, edit in the middle, save, load, run again
wait 120
type mode 2:load"BIG|
until Ready 6000
type print codemem|
type run|
until Ready 6000
text2
type 107 a=a+100:REM put in the middle of block 0|
type 2000 a=a+1000|
type delete 2003-2017|
type 6999 a=a+10000|
type list 99-115|
until Ready 1000
type run|
until Ready 6000
text2
type save"BIG2|
until Ready 3000
type new:load"BIG2|
until Ready 6000
type list 6990-|
until Ready 1000
type run|
until Ready 6000
type print codemem|
wait 20
text2
