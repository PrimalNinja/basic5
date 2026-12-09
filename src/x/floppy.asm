;; floppy.asm - BASIC5X.FLOPPY: a BASIC5 extension ROM (docs/BASIC5X.md) with FLOPPY's commands.
;; © 2026 Cyborg Unicorn Pty Ltd
;;
;;   FLOPPY d                         the drive the commands below use: 0 (A) or 1 (B)
;;   FLOPPY TRACK READ t,address[,s]  track t's 9 sectors (4608 bytes) into memory from address
;;   FLOPPY TRACK WRITE t,address[,s] the same 4608 bytes from memory onto track t
;;   FLOPPY TRACK FORMAT t[,s]        track t made new: 9 empty sectors of 512 bytes numbered
;;                                    from s (&C1 if s is left out: a data disc's)
;; s is the first sector's number (&C1 a data disc, &41 a system disc, &01 an IBM one); left
;; out, each is tried in turn. The sectors are read and written by the disc ROM's own hidden
;; commands (&84 read sector, &85 write sector, &86 format track), so
;; AMSDOS or UniDOS does the work. When a track can't be done the head is put back over track 0.
;;
;; Fits any ROM slot from 1 to 251. It takes no memory: its one byte (the drive) is in
;; BASIC5's BASIC5X block.
		org #C000
		output "basic5x_floppy.rom"

KL_FIND_COMMAND	equ #BCD4
KL_CURR_SELECTION equ #B912
TXT_OUTPUT	equ #BB5A
EXT_N		equ #B079		; BASIC5's BASIC5X block: how many extension ROMs,
EXT_ROMS	equ #B07A		;   their numbers (8),
EXT_FAR		equ #B082		;   3 bytes for a far address,
EXT_WS		equ #B085		;   and a byte each (8)
TK_READ		equ #C3
TK_WRITE	equ #D9

		db 2, 1, 0, 0		; an extension ROM (the firmware leaves it alone), version 1.0.0
		dw Name
		jp Nothing
		dw Commands
		jp TrackRead
		jp TrackWrite
		jp TrackFormat
		jp Drive

Name		db "BASIC5X.FLOPP", "Y" + #80
		db 0
Commands	db C2 - C1
C1		db "FLOPPY TRACK ", TK_READ
C2		db C3 - C2 - 1
		db "FLOPPY TRACK ", TK_WRITE
C3		db C4 - C3 - 1
		db "FLOPPY TRACK FORMAT"
C4		db C5 - C4 - 1
		db "FLOPPY"
C5		db 0

Nothing		ret

; ---- FLOPPY d
Drive		cp 1
		jr nz, Usage
		ld a, (ix + 1)
		or a
		jr nz, Usage
		ld a, (ix + 0)
		cp 2
		jr nc, Usage
		push af
		call MyByte
		pop af
		ld (hl), a
		ret
Usage		ld hl, MsgUsage
Say		ld a, (hl)
		or a
		ret z
		call TXT_OUTPUT
		inc hl
		jr Say
MsgUsage	db "FLOPPY 0 or 1 / FLOPPY TRACK READ or WRITE t,address[,s] / FLOPPY TRACK FORMAT t[,s]", 13, 10, 0
MsgFail		db "FLOPPY: the track could not be done", 13, 10, 0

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

; A = a hidden command's character: carry if the disc ROM has it, EXT_FAR then its far address
Find		ld (EXT_FAR), a
		ld hl, EXT_FAR
		call KL_FIND_COMMAND
		ret nc
		ld (EXT_FAR), hl
		ld a, c
		ld (EXT_FAR + 2), a
		scf
		ret
Far		rst #18
		dw EXT_FAR
		ret

; ---- FLOPPY TRACK READ / WRITE t,address[,s]
TrackRead	ld b, #84
		jr Track
TrackWrite	ld b, #85
Track		cp 2
		jr z, tr_two
		cp 3
		jp nz, Usage
		ld e, (ix + 0)		; s
		ld d, (ix + 4)		; t
		ld l, (ix + 2)
		ld h, (ix + 3)
		jr tr_go
tr_two		ld e, 0
		ld d, (ix + 2)
		ld l, (ix + 0)
		ld h, (ix + 1)
tr_go		push bc			; +9 the command (+8 becomes the drive)
		push de			; +7 the track, +6 the first sector
		push hl			; +4 the address
		ld a, #81		; the disc ROM's messages off while this runs
		call Find
		jr nc, tr_nomsg
		ld a, #FF
		call Far
		scf
tr_nomsg	push af			; +3 how they were, +2 bit 0: they were turned off
		ld bc, 0
		push bc			; +1 1: the sectors' numbers are being tried, +0 which
		call Frame
		call MyByte
		ld a, (hl)
		ld (iy + 8), a
		ld a, (iy + 9)
		call Find
		jr nc, tr_fail
		ld a, (iy + 6)
		or a
		jr nz, tr_track
		ld (iy + 1), 1
		ld (iy + 6), #C1
tr_track	ld b, 9
		ld l, (iy + 4)
		ld h, (iy + 5)
		ld c, (iy + 6)
tr_sector	push bc
		push hl
		ld e, (iy + 8)
		ld d, (iy + 7)
		call Far		; HL the 512 bytes, E the drive, D the track, C the sector
		pop hl
		pop bc
		call Frame
		jr nc, tr_bad
		inc h
		inc h
		inc c
		djnz tr_sector
		xor a
		jr tr_end
tr_bad		ld a, b			; the first sector, and its number was a guess: the next guess
		cp 9
		jr nz, tr_fail
		ld a, (iy + 1)
		or a
		jr z, tr_fail
		inc (iy + 0)
		ld a, (iy + 0)
		cp 3
		jr nc, tr_fail
		dec a
		ld a, #41
		jr z, tr_next
		ld a, #01
tr_next		ld (iy + 6), a
		jr tr_track
tr_fail		ld a, #87		; the head back over track 0 (the disc ROM looks at the track
		call Find		; under the head to tell a disc's format: not one that failed)
		call Frame
		ld e, (iy + 8)
		ld d, 0
		call c, Far
		ld a, 1
tr_end		push af
		ld a, #81		; the messages as they were
		call Find
		call Frame2
		ld a, (iy + 3)
		bit 0, (iy + 2)
		call nz, Far
		pop af
		pop bc
		pop bc
		pop bc
		pop bc
		pop bc
		or a
		ret z
		ld hl, MsgFail
		jp Say
; ---- FLOPPY TRACK FORMAT t[,s]
TrackFormat	cp 1
		jr z, fm_one
		cp 2
		jp nz, Usage
		ld e, (ix + 0)		; s
		ld d, (ix + 2)		; t
		jr fm_go
fm_one		ld e, #C1
		ld d, (ix + 0)
fm_go		push de
		call MyByte
		ld a, (hl)
		ld iyh, a		; the drive
		pop de
		ld hl, Skew + 8		; the 9 sectors' track, side, number and size, on the stack
		ld iyl, 9
fm_1		ld a, (hl)
		dec hl
		add a, e
		ld c, a
		ld b, 2
		push bc			; the sector's number, its size (512)
		ld c, d
		ld b, 0
		push bc			; the track, the side
		dec iyl
		jr nz, fm_1
		ld a, iyh
		ld b, a
		ld c, e
		push bc			; the drive, the first sector's number
		push de			; the track
		ld a, #86		; format track: HL the 36 bytes, E the drive, D the track
		call Find
		jr nc, fm_fail
		pop de
		pop bc
		push bc
		push de
		ld e, b
		ld hl, 4
		add hl, sp
		call Far
		ld a, 0
		jr c, fm_end
fm_fail		ld a, 1
fm_end		ld hl, 40
		add hl, sp
		ld sp, hl
		or a
		ret z
		ld hl, MsgFail
		jp Say
Skew		db 0, 5, 1, 6, 2, 7, 3, 8, 4

Frame		push af			; IY at the values above (the flags kept)
		ld iy, 4
		add iy, sp
		pop af
		ret
Frame2		push af			; (and a word pushed since)
		ld iy, 6
		add iy, sp
		pop af
		ret

		ds #10000 - $, #FF
