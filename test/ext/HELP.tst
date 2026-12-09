# The BASIC5X.DATA ROM: the errors' words and CAT HELP. Run with the English, the French and
# the Spanish ROM, and with none (the numbers: GURU MEDITATION ERROR #nnnn).
wait 200
type goto 99|
wait 40
type print 1/0:error 5|
wait 40
type error 200|
wait 40
type 10 goto 99|
type run|
wait 40
type new|
type key list|
wait 60
text2
type cls:cat help|
wait 250
text2
type cls:cat help after:cat help chr$:cat help music:cat help sound using|
wait 150
text2
type cls:cat help data|
wait 150
text2
type cls:cat help nothing|
wait 40
type mode 1:cat help window|
wait 150
text
