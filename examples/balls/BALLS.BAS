10 ' BALLS - shoot the bouncing balls, on any of Streamer's screens: the Pi (any of its
20 ' display profiles), the 6128 Plus's ASIC sprites, or the CPC 6128's own screen
30 ' (compiled sprites). The same commands draw on all of them; only the setting up
40 ' differs. Q A O P move the cross-hair, Space shoots, Esc stops. Needs BASIC5, UniDOS
50 ' and Streamer. ¤ 2026 Cyborg Unicorn Pty Ltd
60 DEFINT a-z:MODE 1:INK 0,0:BORDER 0:INK 1,24:INK 2,20:INK 3,6:PAPER 0:PEN 1:CLS
70 DIM p$(7),w(7),h(7),z(7),e$(7),l(7),f(7),o$(7):n=6:DIM al(n),rt(n),x(n),y(n),vx(n),vy(n)
90 PRINT "BALLS - shoot the bouncing balls":PRINT:PRINT "Where are they shown?":PRINT
100 RESTORE 910:FOR i=1 TO 7:READ p$(i),w(i),h(i),z(i),e$(i),l(i),f(i),o$(i):PRINT " "+CHR$(48+i)+"  the Pi: "+p$(i):NEXT
110 PRINT " 8  the 6128 Plus's ASIC sprites":PRINT " 9  the CPC 6128's screen":PRINT:PRINT "1-9? ";
120 k$=INKEY$:IF k$<"1" OR k$>"9" THEN 120
130 k=VAL(k$):PRINT k$:PRINT
140 hm!=HIMEM:ON BREAK CONT:ty=16:sf=0:t=0
150 IF k<8 THEN pa!=hm!-8300:l=l(k):e$=e$(k):o$=o$(k) ELSE IF k=8 THEN t=2:l=256:e$="V99":o$="ASIC" ELSE t=1:l=1074:e$="CPC":o$="CPC"
160 IF t THEN sm!=hm!-1800:pa!=sm!-1200
170 MEMORY pa!-1:pl!=pa!+l+8:RESTORE 960:FOR i=0 TO 14:READ v:POKE pl!+i,v:NEXT
180 ' the target, and the memory Streamer keeps the CPC's or the ASIC's sprites in, set in
185 ' GRAPHICS:CONFIG (a game could copy a file of these lines there instead)
190 IF t=0 THEN c$="PI" ELSE IF t=1 THEN c$="CPC" ELSE c$="ASIC"
200 OPENOUT "graphics:config":PRINT #9,"TARGET="+c$:IF t THEN PRINT #9,"MEMORY=&"+HEX$(sm!)+",1800"
210 CLOSEOUT
220 ' the patterns (BALLS.ext, in the target's format) and the palette, SAVEd into the target's
225 ' folder: "pat" and "pal" are PATTERNS and PALETTE (BASIC5 keeps 20 characters of a name)
230 PRINT "Loading BALLS.";e$:LOAD "BALLS."+e$,pa!:SAVE "graphics:"+o$+"/pat",B,pa!,l
240 IF t<>1 AND o$<>"PINATIVE" THEN SAVE "graphics:"+o$+"/pal",B,pl!,15
250 IF t=0 THEN a$="vdp profile="+p$(k):OPENOUT "graphics:cmd":PRINT #9,CHR$(&80)+CHR$(LEN(a$))+a$;:CLOSEOUT
260 IF t=0 THEN w=w(k):h=h(k):s=z(k):sf=f(k):sw=s*2^(sf\16):sh=sw
270 IF t=2 THEN w=640:h=200:sw=32:sh=16
280 IF t=1 THEN w=160:h=200:sw=8:sh=16:GRAPHICS USING 1:MODE 0:INK 0,0:INK 1,6:INK 2,26:INK 3,3:INK 4,24:PEN 4:GRAPHICS START:CLS
290 IF t<>1 THEN CLS:PRINT "Q A O P move, Space shoots, Esc stops"
400 ' a frame is the cross-hair's and the balls' POS (7 bytes each) and a COMMIT, kept in f$:
405 ' the positions are POKEd into it (where f$ is can change, so it's looked up each time;
406 ' UNT makes it an integer, quicker to add to)
410 RANDOMIZE TIME:k!=256:xm=w-sw:ym=h-sh:f$=STRING$(7*(n+1)+1,0)
420 IF t=0 THEN su=MAX(1,w\256) ELSE IF t=1 THEN su=2 ELSE su=4
430 d=@f$:fa=UNT(PEEK(d+1)+PEEK(d+2)*k!):FOR i=0 TO n:o=fa+i*7:POKE o,2:POKE o+1,i:NEXT:POKE fa+7*(n+1),&7F
440 a$="":FOR i=1 TO n:GOSUB 700:a$=a$+b$:NEXT
450 cx=(w-sw)\2:cy=(h-sh)\2:IF t=1 THEN cx=cx AND -2
460 a$=a$+CHR$(1)+CHR$(0)+CHR$(0)+CHR$(1)+CHR$(0)+CHR$(cx AND 255)+CHR$(cx\256)+CHR$(cy AND 255)+CHR$(cy\256)+CHR$(1+sf)
470 OPENOUT "graphics:cmd":PRINT #9,a$;:CLOSEOUT
480 sp=MAX(2,w\40):sc=0:fo=0:sn=2:dn=0:IF t=1 THEN sp=MAX(4,sp AND -2)
500 ' a frame: the cross-hair and the balls moved, Space shoots, all of it sent at once
510 fi=INKEY(47)<>-1:IF INKEY(66)<>-1 THEN 800
520 IF INKEY(67)<>-1 THEN IF cy>ty THEN cy=cy-sp
530 IF INKEY(69)<>-1 THEN IF cy<ym THEN cy=cy+sp
540 IF INKEY(34)<>-1 THEN IF cx>0 THEN cx=cx-sp
550 IF INKEY(27)<>-1 THEN IF cx<xm THEN cx=cx+sp
560 d=@f$:fa=UNT(PEEK(d+1)+PEEK(d+2)*k!):POKE fa+3,cx AND 255:POKE fa+4,cx\256:POKE fa+5,cy AND 255:POKE fa+6,cy\256
570 FOR i=1 TO n:IF al(i)=0 THEN 610
580 x=x(i)+vx(i):IF x<0 OR x>xm THEN vx(i)=-vx(i):x=x(i)
590 y=y(i)+vy(i):IF y<ty OR y>ym THEN vy(i)=-vy(i):y=y(i)
600 x(i)=x:y(i)=y:o=fa+i*7:POKE o+3,x AND 255:POKE o+4,x\256:POKE o+5,y AND 255:POKE o+6,y\256
610 NEXT
620 a$="":IF fi AND NOT fo THEN GOSUB 750
630 fo=fi:IF dn THEN GOSUB 770
640 IF sn THEN sn=sn-1:s$="SCORE"+STR$(sc):IF t=0 THEN a$=a$+CHR$(&30)+CHR$(1)+CHR$(0)+CHR$(LEN(s$))+s$ ELSE IF t=1 THEN LOCATE 1,1:PRINT s$; ELSE LOCATE 1,25:PRINT s$;
650 OPENOUT "graphics:cmd":PRINT #9,a$+f$;:CLOSEOUT
660 IF t=1 THEN GRAPHICS SWAP ELSE FRAME
670 GOTO 500
700 ' ball i: somewhere new, moving some new way (b$ its SPR; its POS in f$ too)
710 x=INT(RND*xm):y=ty+INT(RND*(ym-ty)):IF t=1 THEN x=x AND -2
720 vx=(1+INT(RND*3))*su:vy=(1+INT(RND*3))*MAX(1,h\200):IF RND<0.5 THEN vx=-vx
730 IF RND<0.5 THEN vy=-vy
740 x(i)=x:y(i)=y:vx(i)=vx:vy(i)=vy:al(i)=1:d=@f$:fa=UNT(PEEK(d+1)+PEEK(d+2)*k!):o=fa+i*7:POKE o+3,x AND 255:POKE o+4,x\256:POKE o+5,y AND 255:POKE o+6,y\256
745 b$=CHR$(1)+CHR$(i)+CHR$(0)+CHR$(0)+CHR$(0)+CHR$(x AND 255)+CHR$(x\256)+CHR$(y AND 255)+CHR$(y\256)+CHR$(1+sf):RETURN
750 ' Space: a ball under the cross-hair's middle is shot (hidden for a while)
755 mx=cx+sw\2:my=cy+sh\2:FOR i=1 TO n:IF al(i) THEN IF mx>=x(i) AND mx<x(i)+sw AND my>=y(i) AND my<y(i)+sh THEN a$=a$+CHR$(4)+CHR$(i)+CHR$(0)+CHR$(0):al(i)=0:rt(i)=25:sc=sc+1:sn=2:dn=dn+1
760 NEXT:RETURN
770 ' the shot ones come back in time
780 FOR i=1 TO n:IF al(i)=0 THEN rt(i)=rt(i)-1:IF rt(i)=0 THEN GOSUB 700:a$=a$+b$:dn=dn-1
790 NEXT:RETURN
800 ' Esc (looked at each frame, so a file is never cut short): the sprites off, the Pi's
805 ' channel closed, the target back to the Pi, the screen back
810 CLOSEOUT:a$="":FOR i=0 TO n:a$=a$+CHR$(8)+CHR$(i)+CHR$(0):NEXT:a$=a$+CHR$(&7F):IF t=0 THEN a$=a$+CHR$(&81)
820 OPENOUT "graphics:cmd":PRINT #9,a$;:CLOSEOUT:OPENOUT "graphics:config":PRINT #9,"TARGET=PI":PRINT #9,"MEMORY=0,0":CLOSEOUT
830 IF t=1 THEN GRAPHICS STOP:GRAPHICS USING 0
840 MODE 1:INK 0,0:INK 1,24:PEN 1:PAPER 0:MEMORY hm!:PRINT "You shot";sc;"balls.":END
900 ' the Pi's profiles: name, width, height, a pattern's size, its patterns' file (BALLS.ext)
905 ' and its length, the sprites' scale flags, its folder in GRAPHICS:
910 DATA v9938,256,212,16,V38,64,0,V9938
920 DATA v9990,256,212,16,V99,256,0,V9990
930 DATA zxn,320,256,16,ZXN,512,0,ZXNEXT
940 DATA md,320,224,16,V99,256,0,MD
941 DATA pi720,1280,720,32,PI,8192,16,PINATIVE
942 DATA pi1080,1920,1080,32,PI,8192,16,PINATIVE
943 DATA pi2160,3840,2160,32,PI,8192,32,PINATIVE
950 ' the palette: pens 0-4 (red, green, blue): none, the ball, its shine, its rim, the cross-hair
960 DATA 0,0,0,230,40,40,255,255,255,120,0,0,255,230,0
