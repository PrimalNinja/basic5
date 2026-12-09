# TIME$ and DATE$ with a SYMBiFACE II's clock and a Nova's (each starts at 12:34:56 on 2026-12-07)
wait 300
type PRINT TIME$;" ";DATE$;PEEK(&AC0B)|
wait 30
type TIME$="07:08:09":DATE$="2031-02-28":PRINT TIME$;" ";DATE$|
wait 30
note the Nova's: read, set, read; then the first clock's again, untouched by it
type TIME USING 2:PRINT TIME$;" ";DATE$|
wait 30
type TIME$="21:43:05":DATE$="2099-11-30":PRINT TIME$;" ";DATE$|
wait 30
type TIME USING 1:PRINT TIME$;" ";DATE$|
wait 30
note one clock set from another, and the memory under the Nova's page as it was
type t$=TIME$:d$=DATE$:TIME USING 2:TIME$=t$:DATE$=d$:PRINT TIME$;" ";DATE$;PEEK(&7FF8);PEEK(&7FFF)|
wait 40
text2
