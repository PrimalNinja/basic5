#slots 0,1
# BALLS on the Pi's V9990 profile (--cosd=DIR: a cosd on the emulated CPC-CPLink) (UniDOS in slot 6)
wait 220
type run"balls"|
wait 150
type 2
wait 900
pistate
pipng start
keydown 112
wait 30
keyup
wait 20
pistate
pipng moved
