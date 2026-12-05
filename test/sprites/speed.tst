# ROM C's speed (SPEED.BAS): ms a pass of the example's manual loop, in parts: the bounce maths in
# BASIC, 6 SPRITE MOVEs, an ANIMATE of 6 sprites, an empty loop.
# Run from this folder: python3 ../../tools/b5run.py speed.tst out.txt --disc=speed.dsk --model=6128
#   --ram=576 --rom=0:../../build/basic5a.rom,1:../../build/basic5b.rom,2:../../build/basic5c.rom
# For where the time goes, add a "prof N" line (b5run.py: N instructions timed by routine) with
# B5SYM=../../build/v5.sym set.
until Ready 3000
type run"speed"|
until ms/pass 12000
text2
