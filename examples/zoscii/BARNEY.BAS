10 ' ZOSCII: BARNEY gets FRED's message (FRED.BAS is the other end). Each has a Pi and an M4.
20 f$="192.168.1.10": ' FRED's address
30 KEY SWAP f$,"FRED.DH": ' once: the same key at both ends (compare the digits it shows)
40 KEY READ f$,"BIG.KEY": ' once: FRED's key, restored under the swap key
50 DATA READ f$,"PI:IN.ZSC"
60 KEY RESTORE "HtT","IN.ZSC","IN.TXT","FRED.DH","BIG.KEY"
70 TYPE "PI:IN.TXT"
