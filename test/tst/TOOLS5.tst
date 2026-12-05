#slots 0,1
# BASIC5 only: its own commands (ROM C): abbreviations, RSX, FIND, REPLACE, XREF, LCOPY, LMOVE
wait 200
type 10 p."hello";:a=5:g.30|
type 20 if a=5 then goto 40|
type 30 gos.100:print a$|
type 40 for i=1 to 3:print i:next|
type 50 goto 20|
type 100 rem print here|
type 110 ret.|
type l.|
wait 50
text2
type cls:rsx|
wait 100
text2
type cls:find "print"|
wait 100
type find "a"|
wait 100
type \|find,"GOTO 40",1,25|
wait 100
text2
type cls:xref|
wait 200
text2
type cls:replace "print","?"|
wait 200
type list|
wait 100
text2
type cls:lcopy 20,50,200|
wait 200
type list|
wait 100
text2
type cls:lmove 100,110,500,5|
wait 200
type list|
wait 100
text2
note the errors
type cls:lcopy 20,50,30|
wait 50
type find ""|
wait 50
type find 5|
wait 50
type lcopy 10|
wait 50
type xref|
wait 100
text2
