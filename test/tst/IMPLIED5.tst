#slots 0,1
# BASIC5 only: implied RSXs - a statement that's a plain name with no = or ( after it (BASIC
# 1.1's Syntax error) calls the RSX of that name if there is one: DIR is |DIR, REN "a","b" is
# |REN,"a","b" (no comma needed before the first), ERA,"x" is |ERA,"x". No such RSX: Syntax
# error, as before. LET and assignments are as they were.
wait 200
type ren "new.txt","t1.txt"|
wait 100
type dir "*.txt"|
wait 100
type era,"new.txt":dir "*.txt"|
wait 150
text2
type fred|
type x 5|
type fred=5:print fred|
type let fred "x"|
type a(3)|
type 10 a:dir "*.bas":print "done"|
type run|
wait 150
type list|
wait 20
text2
