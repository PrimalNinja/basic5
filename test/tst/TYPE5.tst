#slots 0,1
# BASIC5 only: TYPE "file"[, range][, #stream] - an ASCII file's text, by the file's own line
# numbers (from 1), without touching the program. T1.TXT: 5 lines, CR LF, a TAB in line 3,
# no end to its last line. T2.TXT: 3 lines, LF only.
wait 200
type 10 print "mine"|
type type "t1.txt"|
type type "t1.txt",2-3|
type type "t1.txt",-2|
type type "t1.txt",4-|
type type "t1.txt",3|
wait 100
text2
type cls:type "t2.txt":type "t2.txt",2|
wait 100
type save"tok":type "tok"|
wait 200
type window#1,41,80,10,20:type "t1.txt",2-4,#1|
wait 60
type list|
wait 20
text2
