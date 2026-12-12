;; speech3x.asm - BASIC5X.SPEECH: a BASIC5 extension ROM (docs/BASIC5X.md) with Cyborg Speech's
;; voice (the voice made from tables, no recordings: any English text).
;; © 2026 Cyborg Unicorn Pty Ltd
;;
;;   SPEECH PREPARE "R:name","text"[,1]   the text's voice made into the data memory as "name"
;;                                        (with ,1 the text is phoneme names: "HH EH L OW")
;;   SAY "R:name"                         it is said (the CPC's sound chip, three channels)
;;   SPEECH PITCH n                       the voice's pitch for SPEECH PREPARE: 62 to 250 Hz;
;;                                        0 the usual (108)
;;   SPEECH USING d                       the player: 0 the CPC's sound chip (the only one yet)
;;
;; BASIC5 uses all the memory, so the voice is not made into the second 64K as Cyborg Speech's
;; CPC ROM does. SPEECH PREPARE makes it into an entry in the data memory (R:), and SAY plays
;; an entry. An entry is a sample as tools/mkmusic.js makes them ("B5S", 1, the period 128, 0,
;; then 8-bit samples at 7812.5 a second), so DATA SAVE, DATA LOAD, DATA COPY and the rest work
;; on it, MUSIC PLAY plays it on a DAC, and a program can load phrases made earlier and say
;; them with only this ROM fitted.
;;
;; SPEECH PREPARE needs the BASIC5X.SAYDATA ROM (saydatax.asm) in any slot. While it works:
;;   - it uses BASIC5's two file buffers (&0760-&175F): File already open if a file is open
;;   - interrupts are off, but for the moments it hands samples to BASIC5 (ROM D's x_speech
;;     at &C022, which writes the entry)
;;   - it takes about as long as the text takes to say
;; SAY copies its three volume tables into the input file's buffer and has BASIC5's ROM D play
;; the entry (x_music at &C01F, device 7 with bit 6 set). Interrupts are off while it speaks.
;; So this ROM goes with a BASIC5 that has &C022: build 20261212 or later.
;;
;; It takes no memory: its one byte in BASIC5's BASIC5X block is the pitch (0, or 62-250).

		org #C000

KL_CURR_SELECTION equ #B912
KL_FAR_ICALL	equ #0023		; HL: a far address (3 bytes)
TXT_OUTPUT	equ #BB5A
EXT_N		equ #B079		; BASIC5's BASIC5X block: how many ROMs,
EXT_ROMS	equ #B07A		;   their numbers (8),
EXT_FAR		equ #B082		;   a far address (3), for rst #18
EXT_WS		equ #B085		;   and a byte each (8)
ZROM_A		equ #AE5D		; BASIC5: ROM A's number, set as a command is called
X_MUSIC		equ #C01F		; ROM D's player (src/v5/d/music.asm)
X_SPEECH	equ #C022		; ROM D's entry writer (src/v5/d/speech.asm)
FILE_IN_OPEN	equ #AC68		; BASIC5: its input file is open; the byte after: its output file
TK_USING	equ #ED

; BASIC5's two file buffers, &0760-&175F, while SPEECH PREPARE works. Page P is &08:
PB		equ #08
BUF		equ PB * 256		; samples on their way to the entry (512: P+0, P+1)
BUFMAX		equ 5			;   handed over every 5 frames (80 samples each)
					; P+3 the text made ready, P+4 and P+5 the codes, P+6 the echo
RAMAT		equ (PB + 7) * 256	; the part that runs in RAM (the voice changes itself)
VARS		equ (PB + 13) * 256 + #80	; the text end's variables (IY)
TAB3		equ PB * 256		; SAY: the three volume tables (C's, A's, B's: a page each)

		include "v3vars.inc"
V3D		equ #C0			; the tables, in the BASIC5X.SAYDATA ROM
V3RING		equ PB + 6
		include "gen/v3tab.inc"

; a sample (A, signed) into the buffer, unsigned
		macro V3_OUT
		xor #80
		ld hl, (rp_ptr)
		ld (hl), a
		inc hl
		ld (rp_ptr), hl
		endm

		db 2, 1, 0, 0		; an extension ROM (the firmware leaves it alone), version 1.0.0
		dw Name
		jp Nothing
		dw Commands
		jp Prepare
		jp Pitch
		jp Using
		jp Speak

Name		db "BASIC5X.SPEEC", "H" + #80
		db 0
Commands	db C2 - C1
C1		db "SPEECH PREPARE"
C2		db C3 - C2 - 1
		db "SPEECH PITCH"
C3		db C4 - C3 - 1
		db "SPEECH ", TK_USING
C4		db C5 - C4 - 1
		db "SAY"
C5		db 0

Nothing		ret

Usage		ld hl, MsgUsage
Print		ld a, (hl)
		or a
		ret z
		call TXT_OUTPUT
		inc hl
		jr Print
MsgUsage	db "SPEECH PREPARE ", 34, "R:name", 34, ",", 34, "text", 34, "[,1 for phonemes]", 13, 10
		db "SAY ", 34, "R:name", 34, 13, 10
		db "SPEECH PITCH 62 to 250 (0 the usual) / SPEECH USING 0", 13, 10, 0
MsgData		db "SPEECH: the BASIC5X.SAYDATA ROM is not fitted", 13, 10, 0
MsgFile		db "SPEECH: close the files first", 13, 10, 0

; HL = this ROM's byte in BASIC5's block
MyByte		call KL_CURR_SELECTION
		ld hl, EXT_ROMS
		ld de, EXT_WS
		ld b, 8
mb_1		cp (hl)
		jr z, mb_2
		inc hl
		inc de
		djnz mb_1
		ld de, EXT_WS
mb_2		ex de, hl
		ret

; the far address: HL in BASIC5's ROM D (ROM A's number + 3)
FarD		ld (EXT_FAR), hl
		ld a, (ZROM_A)
		add a, 3
		ld (EXT_FAR + 2), a
		ret

; ---- SPEECH USING d ----
Using		dec a
		jp nz, Usage
		ld a, (ix + 0)
		or (ix + 1)
		ret z
		jp Usage

; ---- SPEECH PITCH n ----
Pitch		dec a
		jp nz, Usage
		ld e, (ix + 0)
		ld d, (ix + 1)
		ld a, d
		or e
		jr z, pi_set
		push de
		call v3_pitch		; (carry: a pitch it can do)
		pop de
		jp nc, Usage
pi_set		push de
		call MyByte
		pop de
		ld (hl), e
		ret

; ---- SAY "R:name" ----
Speak		dec a
		jp nz, Usage
		ld hl, (FILE_IN_OPEN)
		ld a, h
		or l
		ld hl, MsgFile
		jp nz, Print
		ld hl, Tab3		; the volumes for each sample, where ROM D's player reads them
		ld de, TAB3
		ld bc, 768
		ldir
		ld hl, X_MUSIC
		call FarD
		ld l, (ix + 0)
		ld h, (ix + 1)
		ld a, #47		; the sound chip, three channels
		rst #18
		dw EXT_FAR
		ret

; ---- SPEECH PREPARE "R:name","text"[,1] ----
Prepare		cp 2
		jr z, pr_text
		cp 3
		jp nz, Usage
		ld a, (ix + 0)		; phonemes?
		or (ix + 1)
		inc ix
		inc ix
		jr z, pr_text
		ld a, 1
		db #FE			; (cp n: the xor a passed over)
pr_text		xor a
		push iy
		push af			; the mode
		push ix			; where the text's descriptor's address is
		ld hl, X_SPEECH		; the entry begun (and the files seen to be closed): HL the entry
		call FarD
		ld l, (ix + 2)
		ld h, (ix + 3)
		xor a
		rst #18
		dw EXT_FAR
		pop ix
		pop bc			; B: the mode
		push hl
		push bc
		call KL_CURR_SELECTION
		ld c, a			; C: this ROM
		push bc
		call MyByte
		pop bc
		ld e, (hl)		; E: the pitch
		di
		exx			; the gate array as the firmware has it, then with the lower ROM out
		ld a, c			; (the buffers are under it) and the upper in
		exx
		ld d, a
		or 4
		and #F7
		ld b, #7F
		out (c), a
		push de
		push bc
		push af
		ld hl, RamPart
		ld de, RAMAT
		ld bc, RamEnd - RamPart
		ldir
		pop af
		pop bc
		pop de
		ld (rp_gate), a
		ld a, d
		ld (rp_gate0), a
		ld iy, VARS
		ld (iy + V_P), PB
		ld (iy + V_OWN), c
		ld a, e
		or a
		jr z, pr_usual
		ld d, 0
		call v3_pitch		; A the beat, B how much longer by the end
		ld (rp_p0), a
		ld a, b
		ld (rp_span), a
pr_usual	pop af			; the mode
		or a
		jr nz, pr_ph
		call v3_text
		jr pr_coded
pr_ph		call v3_phon
pr_coded	call rp_base		; the voice made and handed over. A: 0 made, 1 no tables
		ld c, a
		ld a, (rp_gate0)
		ld b, #7F
		out (c), a
		ei
		ld a, c
		pop hl			; the entry
		pop iy
		or a
		jr nz, pr_none
		push hl
		ld hl, X_SPEECH
		call FarD
		pop hl
		ld a, 2			; made
		rst #18
		dw EXT_FAR
		ret
pr_none		ld hl, X_SPEECH
		call FarD
		ld a, 3			; given up
		rst #18
		dw EXT_FAR
		ld hl, MsgData
		jp Print

		include "v3front.asm"
		include "gen/rules.inc"

Tab3		include "../build/gen/tab3.inc"

; ---- the part that runs in RAM, in the file buffers ----
RamPart
		disp RAMAT
rp_base		jp rp_speak
rp_p0		db 72			; the pitch: the beat at the start, and how much longer by the end
rp_span		db 9
rp_gate		db 0			; the gate array while it works,
rp_gate0	db 0			;   and as it was
rp_ptr		dw 0			; where the next sample goes
rp_n		db 0			; frames in the buffer

; A back: 0 the voice made and handed over, 1 no BASIC5X.SAYDATA ROM
rp_speak	ld a, (EXT_N)		; the tables' ROM: the BASIC5X ROM with "S3DT" at &C013
		or a
		jr z, rp_none
		ld b, a
		ld hl, EXT_ROMS
rp_find		ld a, (hl)
		push bc
		ld b, #DF
		out (c), a
		pop bc
		ld de, (#C000 + V3_SIG)
		ld a, e
		cp "S"
		jr nz, rp_next
		ld a, d
		cp "3"
		jr nz, rp_next
		ld de, (#C000 + V3_SIG + 2)
		ld a, e
		cp "D"
		jr nz, rp_next
		ld a, d
		cp "T"
		jr z, rp_found
rp_next		inc hl
		djnz rp_find
rp_none		ld a, 1
		jr rp_back
rp_found	ld a, (hl)
		ld (rp_drom + 1), a
		ld a, (rp_p0)
		ld (v3_p0), a
		ld a, (rp_span)
		ld (v3_span), a
		ld hl, (PB + 4) * 256
		call v3_start
		ld hl, BUF		; a sample's header: "B5S", 1, 128 microseconds a sample
		ld (hl), "B"
		inc hl
		ld (hl), "5"
		inc hl
		ld (hl), "S"
		inc hl
		ld (hl), 1
		inc hl
		ld (hl), 128
		inc hl
		ld (hl), 0
		inc hl
		ld (rp_ptr), hl
		xor a
		ld (rp_n), a
rp_frame	call v3_frame
		jr c, rp_done		; no more
		ld hl, rp_n
		inc (hl)
		ld a, (hl)
		cp BUFMAX
		call nc, rp_flush
		jr rp_frame
rp_done		call rp_flush
		xor a
rp_back		push af			; this ROM back
		ld a, (iy + V_OWN)
		ld b, #DF
		out (c), a
		pop af
		ret

; the buffer's samples to BASIC5 (ROM D's x_speech, A = 1), and the buffer empty again
rp_flush	ld hl, (rp_ptr)
		ld de, BUF
		or a
		sbc hl, de
		ret z
		ld b, h
		ld c, l
		push iy
		ld hl, X_SPEECH
		ld (EXT_FAR), hl
		ld a, (ZROM_A)
		add a, 3
		ld (EXT_FAR + 2), a
		ld hl, EXT_FAR
		ld a, 1
		call KL_FAR_ICALL
		di
		pop iy
		ld a, (rp_gate)
		ld b, #7F
		out (c), a
rp_drom		ld a, 0			; the tables' ROM in again
		ld b, #DF
		out (c), a
		ld hl, BUF
		ld (rp_ptr), hl
		xor a
		ld (rp_n), a
		ret

		include "v3core.asm"
rp_end
		ent
RamEnd
		assert rp_end <= VARS
		assert VARS + V_SIZE <= #1760
		assert BUF + 6 + BUFMAX * 80 <= BUF + 512
		assert RamEnd <= #10000
		ds #10000 - $
