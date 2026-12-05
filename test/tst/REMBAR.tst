# a comment (' or REM) with a | in it: its text isn't tokens, so the next line still runs
wait 200
type mode 2|
type 10 a=1:' a |bar in a comment|
type 20 b=2|
type 30 REM |more "text" and 'quotes|
type 40 c=3|
type 50 print a;b;c|
type run|
wait 30
text2
