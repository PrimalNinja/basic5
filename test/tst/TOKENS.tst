# the tokeniser (LOAD of an ASCII listing) and LIST
wait 120
type mode 2|
type load"TOKENS|
until Ready 1000
type cls:list 10-80|
until Ready 1000
text2
type cls:list 90-140|
until Ready 1000
text2
type cls:list 150-|
until Ready 1000
text2
ram 0040 A600
