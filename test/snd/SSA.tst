# An Amstrad SSA-1 speech synthesizer fitted (--snd=256) on a 4MB machine: it decodes only A10, A4
# and A0, so any byte written to a port with those three low is spoken. BASIC5 must send it none:
# at start-up, in a memory slot whose port is &7B to &78 (slots 5 to 8), using R: there, and
# saving and copying such slots.
wait 300
text2
note start-up
speech
type memory swap 6|
wait 300
type 10 print "six":a=6|
type data load "R:fw.bas","sndfw.bas":data copy "R:fw.bas","R:two.bas"|
wait 200
type data|
wait 50
type list|
wait 30
text2
note in slot 6 (port &7A): a program line, a file into R: and copied there, DATA
speech
type memory save 7|
wait 400
type memory copy 6,8|
wait 400
type memory swap 8|
wait 300
type list|
wait 30
text2
note MEMORY SAVE 7, MEMORY COPY 6,8, and slot 8
speech
type memory swap 1|
wait 300
type memory|
wait 50
text2
note back in slot 1
speech
