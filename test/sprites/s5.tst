# BASIC5 + UniDOS + Streamer + cosd: the SPRITE keywords, HIT(), ANIMATE and BASIC end to end.
# Run from this folder: python3 ../../tools/b5run.py s5.tst out.txt --disc=s5.dsk --model=6128
#   --rom=0:../../build/basic5a.rom,1:../../build/basic5b.rom,6:unidos.rom,5:<cyborg-pi>/clients/unidos/build/cyborgpi.rom
#   --cosd=<cyborg-pi> --png=s5     (<cyborg-pi>: the Cyborg Pi folder, e.g. ../../../cyborg-pi)
wait 250
type |copy,"ball.spr","pi:balls/r/ball.spr"|
wait 200
type |copy,"man.spr","pi:balls/r/man.spr"|
wait 200
type run"s5"|
wait 900
text2
pistate
