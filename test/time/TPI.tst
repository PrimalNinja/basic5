# TIME$ and DATE$ from the Pi's clock service (cyborgpi.rom under UniDOS), found by itself
wait 400
type PRINT TIME$;" ";DATE$;PEEK(&AC0B)|
wait 300
type PRINT DATE$|
wait 200
text2
