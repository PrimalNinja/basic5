# TIME$ and DATE$ with no clock fitted: the firmware's timer, and the date as given
wait 300
type PRINT LEN(DATE$);PEEK(&AC0B)|
wait 30
type TIME$="23:59:58":DATE$="2026-12-07":PRINT TIME$;" ";DATE$|
wait 150
type PRINT TIME$,TIME>25919000|
wait 30
text2
note what is refused
type TIME$="1:00:00"|
wait 20
type TIME$="24:00:00"|
wait 20
type TIME$="12:60:00"|
wait 20
type TIME$="12:3x:00"|
wait 20
type DATE$="2026-13-01"|
wait 20
type DATE$="2026-00-10"|
wait 20
type TIME USING 6|
wait 20
type TIME USING 3:PRINT "[";TIME$;"]":TIME$="01:02:03"|
wait 60
type TIME USING 0:a$=DATE$:b$=TIME$:PRINT a$;LEN(b$)|
wait 30
text2
