# BASIC5X.SPEECH with BASIC5X.SAYDATA: a voice made into the data memory, said, saved to the
# disc and loaded back (the same sound), played by MUSIC on one channel, and what it refuses
wait 250
type mode 1|
type speech prepare "r:hello","Hello. I am your Amstrad."|
wait 500
type data|
wait 60
text
sndsum
type say "r:hello"|
wait 300
sndsum
type data save "r:hello","hello.spk":data delete "r:hello":data load "r:hello","hello.spk"|
wait 3000
type say "r:hello":print 6*7|
wait 400
sndsum
type mode 1:speech pitch 140:speech prepare "r:hi","I can speak higher."|
wait 600
type speech pitch 0:speech prepare "r:ph","HH EH L OW , W ER L D .",1|
wait 600
type data|
wait 60
text
type mode 1:say "r:hi"|
wait 250
sndsum
type say "r:ph"|
wait 250
sndsum
type music using 7:music play "r:ph"|
wait 250
sndsum
type speech pitch 61|
type speech using 0:speech using 1|
wait 60
text
type mode 1:openout "x":speech prepare "r:a","no"|
wait 100
type say "r:hello"|
wait 100
type closeout:speech prepare "s:a","no"|
wait 100
type say "r:none"|
wait 100
type speech prepare "r:e","":say "r:e":data|
wait 100
text
