10 REM the date and time from whichever clock is fitted, five seconds of it
20 FOR i=1 TO 5
30 t$=TIME$:PRINT DATE$;" ";t$
40 WHILE TIME$=t$:WEND
50 NEXT
