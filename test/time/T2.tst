# TIME$ and DATE$ from the M4's clock, found by itself, and a LambdaSpeak 3's by TIME USING 5
wait 400
type PRINT TIME$;" ";DATE$;PEEK(&AC0B)|
wait 60
type TIME$="01:02:03"|
wait 30
type TIME USING 5:PRINT TIME$;" ";DATE$|
wait 60
type DATE$="2026-01-01"|
wait 30
text2
