10 ' ZOSCII: FRED sends BARNEY a message (BARNEY.BAS is the other end). Each has a Pi and an M4.
20 b$="192.168.1.20": ' BARNEY's address
30 KEY SWAP b$,"BARNEY.DH": ' once: the same key at both ends (compare the digits it shows)
40 KEY WRITE b$,"BIG.KEY": ' once: a key of your own on the Pi (KEY SAVE puts one there), sent under the swap key
50 LINE INPUT "Message: ",m$
60 OPENOUT "PI:MSG.TXT": PRINT #9,m$: CLOSEOUT
70 KEY CHAIN "HtT","MSG.TXT","MSG.ZSC","BARNEY.DH","BIG.KEY"
80 DATA WRITE b$,"PI:MSG.ZSC"
90 PRINT "Sent."
