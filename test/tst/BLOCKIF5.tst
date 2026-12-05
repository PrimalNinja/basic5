#slots 0,1
# BASIC5 only: block IF - IF ... THEN (nothing after THEN), ELSE IF ... THEN, ELSE, END IF,
# each on a line of its own; nested; a GOTO out of a block; a one-line IF with ELSE as before;
# END IF missing.
wait 200
type 10 for a=1 to 4:for b=1 to 2|
type 20 if a=1 then|
type 30   print "one";|
type 40   if b=1 then|
type 50     print "-b1";|
type 60   else|
type 70     print "-b2";|
type 80   end if|
type 90 else if a=2 then|
type 100   print "two";|
type 110   if b=2 then print "*"; else print "+";|
type 120 else if a=3 then|
type 130   print "three";|
type 140 else|
type 150   print "other";|
type 160   if b=1 then|
type 170   else if b=2 then|
type 180     print "!";|
type 190   end if|
type 200 end if|
type 210 print " ";:next:next:print|
type 220 for i=1 to 3|
type 230 if i=2 then|
type 240   goto 270|
type 250 end if|
type 260 print i;|
type 270 next:print "out"|
type run|
wait 100
text2
type new|
type 10 if 0 then|
type 20 print "no"|
type 30 else|
type 40 print "yes"|
type run|
wait 30
type if 1 then|
type end if|
wait 20
text2
