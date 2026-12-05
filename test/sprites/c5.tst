# BASIC5's own VDP (ROM C): the S5 test's keywords (USE, SHOW, HIT, HITS, HIT(), MOVE, NEXT, FREEZE,
# HIDE, ANIMATE, UNHIT) on the CPC's screen; the answers as the Pi gives them (s5.tst).
# Run from this folder: python3 ../../tools/b5run.py c5.tst out.txt --disc=c5.dsk --model=6128
#   --ram=576 --rom=0:../../build/basic5a.rom,1:../../build/basic5b.rom,2:../../build/basic5c.rom
# It should show: hits 4 : 3 1 5 3 1 6 3 1 7 3 1 8 / HIT(1,5)-1 HIT(1,20) 0 / after UNHIT 0
until Ready 3000
type run"c5"|
wait 1200
text
