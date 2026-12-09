;; datacode.asm - the BASIC5X.DATA ROMs' code (data.asm, data_fr.asm, data_es.asm include it,
;; then their own text: help/gen_en.asm, gen_fr.asm, gen_es.asm, made by tools/mkhelp.js).
;; © 2026 Cyborg Unicorn Pty Ltd
;;
;; BASIC5's words, kept out of its own ROMs: the error messages and the online help (CAT HELP).
;; One of these ROMs in any slot from 1 to 251 gives BASIC5 its words in that language; with
;; none, an error shows as GURU MEDITATION ERROR #nnnn and CAT HELP is Improper argument.
;; BASIC5 never changes: another language is another ROM.
;;
;; The ROM has no commands. BASIC5 (ROM D, data_call) far-calls its service entry at &C006:
;;   A = 0: E = an error's number, HL = a buffer: its words there, a 0 after them; C
;;   A = 1: BC = n (0 up), HL = a buffer: the help's nth word there; C, or NC past the last
;;   A = 2: DE = a word (capitals, a 0 after it), BC = n, HL = a buffer: that word's nth line
;;          there; C, or NC past its last line (or if the help hasn't the word)
;; The text is packed (tools/mkhelp.js): a byte from &80 up is a piece from Dict.
		org #C000

		db 2, 1, 0, 0		; an extension ROM (the firmware leaves it alone), version 1.0.0
		dw Name
		jp Service
		dw Commands

Name		db "BASIC5X.DAT", "A" + #80
		db 0
Commands	db 0			; (none)

Service		or a
		jr z, ErrText
		dec a
		jr z, IdxWord
		dec a
		jr z, HelpLine
		or a			; (not known: NC)
		ret

;; E = an error's number: its words to HL. A number past the last has message 0's; 254 is
;; the word that goes before a line number (" in "), kept after the last message.
ErrText		ld a, e
		cp 254
		jr nz, ErrNum
		ld a, ERR_MAX + 1
		jr ErrOk
ErrNum		cp ERR_MAX + 1
		jr c, ErrOk
		xor a
ErrOk		ex de, hl		; DE = the buffer
		ld hl, Errors
		or a
		jr z, ErrCopy
		ld b, a
ErrSkip		ld a, (hl)
		inc hl
		or a
		jr nz, ErrSkip
		djnz ErrSkip
ErrCopy		call Unpack
		scf
		ret

;; BC = n: the index's nth name to HL
IdxWord		ex de, hl		; DE = the buffer
		ld hl, Index
IdxNext		ld a, (hl)
		or a
		ret z			; (the end: NC)
		ld a, b
		or c
		jr z, IdxCopy
		dec bc
IdxSkip		bit 7, (hl)
		inc hl
		jr z, IdxSkip
		inc hl
		inc hl
		jr IdxNext
IdxCopy		ld a, (hl)
		inc hl
		ld c, a
		and #7F
		ld (de), a
		inc de
		bit 7, c
		jr z, IdxCopy
		xor a
		ld (de), a
		scf
		ret

;; DE = a word, BC = n: its nth line to HL
HelpLine	push hl			; (the buffer)
		ld hl, Index
HlNext		ld a, (hl)
		or a
		jr z, HlNone
		push de
HlCmp		ld a, (de)
		xor (hl)
		and #7F
		jr nz, HlDiff
		bit 7, (hl)
		inc hl
		inc de
		jr z, HlCmp
		ld a, (de)		; (the name ended: the word too?)
		or a
		jr nz, HlDiff2
		pop de
		ld a, (hl)		; its lines
		inc hl
		ld h, (hl)
		ld l, a
HlLine		ld a, b
		or c
		jr z, HlCopy
		dec bc
HlSkip		ld a, (hl)
		inc hl
		or a
		jr z, HlNone		; (no nth line)
		cp 13
		jr nz, HlSkip
		jr HlLine
HlCopy		pop de
		call Unpack
		scf
		ret
HlDiff		bit 7, (hl)		; on past this name and its address
		inc hl
		jr z, HlDiff
HlDiff2		inc hl
		inc hl
		pop de
		jr HlNext
HlNone		pop hl
		or a
		ret

;; HL = packed text (to a 0 or a 13), DE = a buffer: unpacked there, a 0 after it
Unpack		ld a, (hl)
		inc hl
		or a
		jr z, UnEnd
		cp 13
		jr z, UnEnd
		cp #80
		jr nc, UnPiece
		ld (de), a
		inc de
		jr Unpack
UnEnd		xor a
		ld (de), a
		ret
UnPiece		push hl
		and #7F
		ld b, a
		ld hl, Dict
		inc b
		jr UnFind
UnWalk		bit 7, (hl)
		inc hl
		jr z, UnWalk
UnFind		djnz UnWalk
UnChar		ld a, (hl)
		inc hl
		ld c, a
		and #7F
		ld (de), a
		inc de
		bit 7, c
		jr z, UnChar
		pop hl
		jr Unpack
