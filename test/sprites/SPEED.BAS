5 ' SPEED.BAS - ROM C's speed: ms a pass of the example's manual loop (6 sprites), in parts
10 DEFINT a-z:DIM x(8),y(8),dx(8),dy(8),wd(8):sw=160:sh=200:n=50
20 GRAPHICS USING 1,112:DATA CLEAR "S:":DATA LOAD "S:MAN","MAN.SC0":DATA LOAD "S:ROCK","ROCK.SC0"
30 MODE 0:GRAPHICS "cpc":SPRITE USE 1 TO 4,"man":SPRITE USE 5 TO 6,"rock"
40 FOR i=1 TO 6:wd(i)=16-8*(i>4):x(i)=i*20:y(i)=32+i*20:dx(i)=1+i MOD 3:dy(i)=1-2*(i MOD 2):SPRITE SHOW i,x(i),y(i):NEXT:SPRITE ANIMATE
50 t!=TIME:FOR k=1 TO n:FOR i=1 TO 6
60 IF x(i)+dx(i)<0 OR x(i)+dx(i)>sw-wd(i) THEN dx(i)=-dx(i)
70 IF y(i)+dy(i)<24 OR y(i)+dy(i)>sh-8-wd(i) THEN dy(i)=-dy(i)
80 x(i)=x(i)+dx(i):y(i)=y(i)+dy(i)
90 NEXT:NEXT:a!=TIME-t!
100 t!=TIME:FOR k=1 TO n:FOR i=1 TO 6:SPRITE MOVE i,1,0:NEXT:NEXT:b!=TIME-t!
110 t!=TIME:FOR k=1 TO n:SPRITE ANIMATE:NEXT:c!=TIME-t!
115 t!=TIME:FOR k=1 TO n:FOR i=1 TO 6:NEXT:NEXT:e!=TIME-t!
120 GRAPHICS STOP:MODE 2:PRINT "ms/pass  basic";a!/n/0.3;"  6xMOVE";b!/n/0.3;"  SPRITE ANIMATE";c!/n/0.3;" emptyloop";e!/n/0.3
