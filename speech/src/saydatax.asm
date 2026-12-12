;; saydatax.asm - BASIC5X.SAYDATA: the voice's tables for BASIC5X.SPEECH (speech3x.asm), as a
;; BASIC5 extension ROM (docs/BASIC5X.md) with no commands. Fits any ROM slot from 1 to 251.
;; © 2026 Cyborg Unicorn Pty Ltd
;;
;; The tables are Cyborg Speech's (gen/v3data.bin, the same 16K its SAYDATA.ROM is), with the
;; first 11 bytes made an extension ROM's header so the firmware and BASIC 1.1 leave it alone.
;; Its name, its empty command table and its service's RET are in the tables' unused last 256
;; bytes. "S3DT" is still at &C013: that is how BASIC5X.SPEECH knows the ROM.
		org #C000
		db 2, 1, 0, 0		; an extension ROM, version 1.0.0
		dw Name
		jp Nothing
		dw Commands
		incbin "gen/v3data.bin", 11, #3F00 - 11
		assert $ == #FF00
Name		db "BASIC5X.SAYDAT", "A" + #80
		db 0
Commands	db 0
Nothing		ret
		ds #10000 - $
