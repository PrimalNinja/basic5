wait 300
type run"t|
until Ready 3000
wait 50
text2
type data read "127.0.0.2","PI:G.BIN"|
wait 200
keydown 27
wait 10
keyup
wait 100
type key swap "127.0.0.2","Z.DH"|
wait 600
keydown 27
wait 10
keyup
wait 100
type openout "x"|
wait 50
type key list|
wait 100
type closeout|
wait 50
text2
