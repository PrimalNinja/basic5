# typing lines, LIST, RENUM, DELETE, AUTO, EDIT, errors, SAVE/LOAD/MERGE
wait 120
type mode 2|
type load"PROG|
until Ready 1000
type cls:list|
until Ready 1000
text2
type renum|
wait 30
type cls:list|
until Ready 1000
text2
type renum 1000,40,5|
wait 30
type cls:list|
until Ready 1000
text2
type delete 1015-1030|
wait 20
type 15 print "fifteen":rem typed|
type 1012 x=x+1:goto 1000|
type cls:list|
until Ready 1000
text2
type cls|
type auto 2000,7|
type print "auto one"|
type print "auto two"|
type ~
wait 20
type list 2000-|
until Ready 1000
type edit 15|
wait 20
type |
wait 20
type list 15|
wait 20
text2
type cls|
type print 1/0|
type goto 9999|
type foo bar|
type next|
wait 20
text2
type cls|
type return|
type resume|
type print "a"+1|
type dim z(2):z(5)=1|
type wend|
type cont|
type error 30|
type print chr$(300)|
wait 30
text2
type cls|
type save"T1|
until Ready 1000
type save"T2",a|
until Ready 1000
type new|
type load"T1|
until Ready 1000
type list 10-30|
wait 30
type new|
type 5 rem merged|
type merge"T2|
until Ready 1000
type list -30|
wait 40
text2
ram 0040 A600
