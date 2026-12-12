# BASIC5X.SPEECH with no BASIC5X.SAYDATA ROM: it says so, and nothing is left in the data memory
wait 250
type mode 1|
type speech prepare "r:hello","Hello."|
wait 200
type data:print 6*7|
wait 60
text
