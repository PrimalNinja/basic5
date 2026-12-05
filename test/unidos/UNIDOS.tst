# UniDOS with BASIC5 in slots 0 and 1: run with tools/b5run.py and UniDOS.rom (without its
# 128-byte header) in slot 6, and a disc holding HELLO.BAS (an ASCII listing)
wait 200
type \|cat|
wait 150
type a$="hi":print himem;fre("")|
wait 20
type \|copy,"hello.bas","copy.bas"|
wait 300
type print himem;fre("");a$|
wait 20
text2
type load"copy.bas"|
wait 150
type list|
wait 30
wait 150
type \|era,"copy.bas"|
wait 150
type cat|
wait 150
text2
