;; floppy.asm - BASIC5X.FLOPPY: a BASIC5 extension ROM (docs/BASIC5X.md) with FLOPPY's commands.
;; © 2026 Cyborg Unicorn Pty Ltd
;;
;; A track at a time, whatever is on the disc: it knows nothing of files.
;;
;;   FLOPPY d                         the drive the commands below use:
;;                                      0  A   the Amstrad controller (&FB7E, &FB7F), unit 0
;;                                      1  B   the same controller, unit 1
;;                                      2  C   the Vortex interface's controller (&FBF6, &FBF7), unit 0
;;                                      3  D   the same, unit 1
;;   FLOPPY USING n[,size]          the shape of a track for the commands below: n sectors (1 to 26)
;;                                    of size bytes (256, 512 or 1024). 9 of 512 to start with. With
;;                                    the size left out: 1024 for 1 to 5 sectors, 512 for 6 to 10,
;;                                    256 for 11 and more. (READ and WRITE go by the size the disc's
;;                                    own sectors say; FORMAT makes them this size.)
;;   FLOPPY TRACK READ t,address[,s[,side]]   track t's sectors into memory from address, in the
;;                                    order of their numbers (9 of 512 bytes: 4608 bytes)
;;   FLOPPY TRACK WRITE t,address[,s[,side]]  the same bytes from memory onto track t
;;   FLOPPY TRACK FORMAT t[,s[,side]] track t made new: empty sectors numbered from s (&C1 if s
;;                                    is left out: a data disc's)
;; s is the first sector's number (&C1 a data disc, &41 a system disc, &01 an IBM one, a +3's,
;; a PCW's, an SC-3000's). Left out of READ and WRITE, or 0, it is the lowest number on the track.
;; side is 0 or 1 (0 when left out).
;;
;; The controller is driven by this ROM itself (src/x/inc/fdc.asm), not through the disc ROM:
;; so it does both controllers, both sides, 80 tracks and any sector count and size, with
;; AMSDOS or UniDOS fitted or neither. The motor is turned on for a command and off after it.
;; When a track can't be done it says so and the head is put back over track 0 (the disc
;; ROM tells a disc's format from the track under the head).
;;
;; Fits any ROM slot from 1 to 251. It takes no memory: its one byte is in BASIC5's BASIC5X
;; block. Bits 0-1 are the drive; bits 2-7 the track's shape: 0 is 9 sectors of 512, 1 to 26
;; that many of 256, 27 to 36 are 1 to 10 of 512, 37 to 41 are 1 to 5 of 1024.
		org #C000
		output "basic5x_floppy.rom"

KL_CURR_SELECTION equ #B912
TXT_OUTPUT	equ #BB5A
EXT_ROMS	equ #B07A		; BASIC5's BASIC5X block: the extension ROMs' numbers (8),
EXT_WS		equ #B085		;   and a byte each (8)
TK_READ		equ #C3
TK_WRITE	equ #D9
TK_USING	equ #ED

; the block on the stack while a command runs: the controller's (inc/fdc.asm), then
X_CNT		equ FD_SIZE		; sectors a track
X_FIRST		equ FD_SIZE + 1		; the first sector's number
X_ADDR		equ FD_SIZE + 2		; where in memory the next sector goes (2)
X_OP		equ FD_SIZE + 4		; 0 read, 1 write
X_LEFT		equ FD_SIZE + 5		; sectors still to do
X_TRY		equ FD_SIZE + 6		; goes left
X_N		equ FD_SIZE + 7		; the sectors' size as FLOPPY USING has it (1 256 bytes, 2 512, 3 1024)
X_SIDE		equ FD_SIZE + 8		; the side
X_TAB		equ FD_SIZE + 9		; FORMAT: each sector's header, 4 bytes (26 sectors at most)
FRAME		equ X_TAB + 4 * 26

		MACRO OPEN		; the block made, IY at it (BC, DE, HL kept)
		push hl
		ld hl, -FRAME
		add hl, sp
		ld sp, hl
		push hl
		pop iy
		ld hl, FRAME
		add hl, sp
		ld a, (hl)
		inc hl
		ld h, (hl)
		ld l, a
		ENDM

		db 2, 1, 1, 0		; an extension ROM (the firmware leaves it alone), version 1.1.0
		dw Name
		jp Nothing
		dw Commands
		jp TrackRead
		jp TrackWrite
		jp TrackFormat
		jp Using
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
		db "FLOPPY ", TK_USING
C5		db C6 - C5 - 1
		db "FLOPPY"
C6		db 0

Nothing		ret

; ---- FLOPPY d
Drive		call One
		cp 4
		jr nc, Usage
		ld c, #FC
Keep		push af			; the byte's bits outside mask C kept, A's put in
		push bc
		call MyByte
		pop bc
		pop af
		ld b, a
		ld a, (hl)
		and c
		or b
		ld (hl), a
		ret
; ---- FLOPPY USING n[,size]
Using		cp 1
		jr z, us_rule
		cp 2
		jr nz, Usage
		ld a, (ix + 0)		; the size: 256, 512 or 1024
		or a
		jr nz, Usage
		ld a, (ix + 3)
		or a
		jr nz, Usage
		ld b, (ix + 2)		; n
		ld a, (ix + 1)
		cp 1
		jr z, us_256
		cp 2
		jr z, us_512
		cp 4
		jr nz, Usage
us_1024		ld c, 5			; B sectors of 1024: 5 at most, shapes 37 up
		ld e, 36
		jr us_set
us_rule		ld a, (ix + 1)
		or a
		jr nz, Usage
		ld b, (ix + 0)
		ld a, b
		cp 6
		jr c, us_1024
		cp 11
		jr nc, us_256
us_512		ld c, 10
		ld e, 26
		jr us_set
us_256		ld c, 26
		ld e, 0
us_set		ld a, b			; 1 to C sectors: shape E + n
		or a
		jr z, Usage
		dec a
		cp c
		jr nc, Usage
		ld a, b
		add a, e
		rlca
		rlca
		ld c, 3
		jr Keep
; one value, 0 to 255: A. Anything else: the usage, and back to BASIC
One		cp 1
		jr nz, on_no
		ld a, (ix + 1)
		or a
		ld a, (ix + 0)
		ret z
on_no		pop hl
Usage		ld hl, MsgUsage
Say		ld a, (hl)
		or a
		ret z
		call TXT_OUTPUT
		inc hl
		jr Say
MsgUsage	db "FLOPPY 0 to 3 / FLOPPY USING sectors[,size] /", 13, 10
		db "FLOPPY TRACK READ or WRITE t,address[,s[,side]] /", 13, 10
		db "FLOPPY TRACK FORMAT t[,s[,side]]", 13, 10, 0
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

; the block's drive and track shape from this ROM's byte, its side from X_SIDE
Setup		call MyByte
		ld b, (hl)
		ld a, b
		and 1
		bit 0, (iy + X_SIDE)
		jr z, su_1
		or 4
su_1		ld (iy + FD_UNIT), a
		ld a, FD_AMSTRAD
		bit 1, b
		jr z, su_2
		ld a, FD_VORTEX
su_2		ld (iy + FD_PORT), a
		ld a, b
		rrca
		rrca
		and #3F
		ld bc, #0209		; (size 2, 9 sectors)
		jr z, su_3
		ld b, 1
		ld c, a
		cp 27
		jr c, su_3
		inc b
		sub 26
		ld c, a
		cp 11
		jr c, su_3
		inc b
		sub 10
		ld c, a
su_3		ld (iy + X_CNT), c
		ld (iy + X_N), b
		ret

; the gaps for a track of X_CNT sectors of size X_N: E the one FORMAT leaves between
; sectors, C the one for reading and writing
Layout		ld a, (iy + X_N)
		ld e, #74
		ld c, #35
		cp 3
		ret z
		cp 2
		ld a, (iy + X_CNT)
		jr nz, la_1
		ld e, #52
		ld c, #2A
		cp 10
		ret c
		ld e, #14
		ld c, #0C
		ret
la_1		ld e, #32
		ld c, #20
		cp 17
		ret c
		ld e, #0C
		ld c, #0A
		ret

; the controller woken, the motor on, the head over FD_TRK and a sector header read there
; (FD_C, FD_H, FD_N from it). Carry if so. If no header comes, or it is another track's, the
; head goes back to track 0 and out again; the second time any header will do (a disc can
; number its tracks its own way).
Start		call fd_init
		ret nc
		call fd_motor_on
		ld (iy + X_TRY), 2
st_1		call fd_seek
		jr nc, st_2
		call IdWait
		jr nc, st_2
		ld a, (iy + FD_RES + 3)
		cp (iy + FD_TRK)
		jr z, st_ok
		ld a, (iy + X_TRY)
		dec a
		jr z, st_ok
st_2		dec (iy + X_TRY)
		jr z, st_no
		call fd_recal
		ret nc
		jr st_1
st_no		or a
		ret
st_ok		ld a, (iy + FD_RES + 3)
		ld (iy + FD_C), a
		ld a, (iy + FD_RES + 4)
		ld (iy + FD_H), a
		ld a, (iy + FD_RES + 6)
		ld (iy + FD_N), a
		scf
		ret
; a sector header, waiting for the disc to come up to speed (12 goes)
IdWait		ld b, 12
iw_1		push bc
		call fd_readid
		pop bc
		ret c
		push bc
		ld bc, 60
		call fd_wait
		pop bc
		djnz iw_1
		or a
		ret
; X_FIRST = the lowest sector number on the track (&FF if none is read). Headers are read
; as they pass, twice round and a bit, with a pause that changes so the same ones aren't
; missed every time.
Lowest		ld a, (iy + X_CNT)
		add a, a
		add a, 3
		ld b, a
		ld (iy + X_FIRST), #FF
lw_1		push bc
		ld a, b
		and 3
		jr z, lw_2
		add a, a
		add a, a
		ld c, a
		ld b, 0
		call fd_wait
lw_2		call fd_readid
		pop bc
		jr nc, lw_3
		ld a, (iy + FD_RES + 5)
		cp (iy + X_FIRST)
		jr nc, lw_3
		ld (iy + X_FIRST), a
lw_3		djnz lw_1
		ret

; ---- FLOPPY TRACK READ / WRITE t,address[,s]
TrackRead	ld b, 0
		jr Track
TrackWrite	ld b, 1
Track		ld c, 0			; C the side
		cp 2
		jr z, tr_two
		cp 3
		jr z, tr_three
		cp 4
		jp nz, Usage
		ld a, (ix + 1)		; t,address,s,side
		or a
		jp nz, Usage
		ld c, (ix + 0)
		ld a, c
		cp 2
		jp nc, Usage
		ld e, (ix + 2)
		ld d, (ix + 6)
		ld l, (ix + 4)
		ld h, (ix + 5)
		jr tr_go
tr_three	ld e, (ix + 0)		; t,address,s
		ld d, (ix + 4)
		ld l, (ix + 2)
		ld h, (ix + 3)
		jr tr_go
tr_two		ld e, 0			; t,address
		ld d, (ix + 2)
		ld l, (ix + 0)
		ld h, (ix + 1)
tr_go		OPEN
		ld (iy + X_OP), b
		ld (iy + X_SIDE), c
		ld (iy + FD_TRK), d
		ld (iy + X_FIRST), e
		ld (iy + X_ADDR), l
		ld (iy + X_ADDR + 1), h
		call Setup
		call Start
		jr nc, tr_fail
		ld a, (iy + X_FIRST)
		or a
		call z, Lowest
		call Layout
		ld (iy + FD_GPL), c
		ld a, (iy + X_CNT)
		ld (iy + X_LEFT), a
		ld a, (iy + X_FIRST)
		ld (iy + FD_R), a
tr_sector	ld (iy + X_TRY), 3
tr_again	ld l, (iy + X_ADDR)
		ld h, (iy + X_ADDR + 1)
		ld a, (iy + X_OP)
		or a
		jr nz, tr_w
		call fd_read
		jr tr_did
tr_w		call fd_write
tr_did		jr c, tr_next
		dec (iy + X_TRY)
		jr nz, tr_again
tr_fail		call fd_recal		; the head back over track 0
		ld a, 1
		jr Close
tr_next		ld (iy + X_ADDR), l
		ld (iy + X_ADDR + 1), h
		inc (iy + FD_R)
		dec (iy + X_LEFT)
		jr nz, tr_sector
		xor a
Close		call fd_motor_off	; A = 0 done, 1 not: the block given back
		ld hl, FRAME + 2
		add hl, sp
		ld sp, hl
		or a
		ret z
		ld hl, MsgFail
		jp Say

; ---- FLOPPY TRACK FORMAT t[,s]
TrackFormat	ld c, 0			; C the side
		cp 1
		jr z, fm_one
		cp 2
		jr z, fm_two
		cp 3
		jp nz, Usage
		ld a, (ix + 1)		; t,s,side
		or a
		jp nz, Usage
		ld c, (ix + 0)
		ld a, c
		cp 2
		jp nc, Usage
		ld e, (ix + 2)
		ld d, (ix + 4)
		jr fm_go
fm_two		ld e, (ix + 0)		; t,s
		ld d, (ix + 2)
		jr fm_go
fm_one		ld e, #C1		; t
		ld d, (ix + 0)
fm_go		OPEN
		ld (iy + X_SIDE), c
		ld (iy + FD_TRK), d
		ld (iy + X_FIRST), e
		call Setup
		call Layout
		ld a, (iy + X_N)
		ld (iy + FD_N), a
		ld (iy + FD_GPL), e
		ld a, (iy + X_CNT)
		ld (iy + FD_SC), a
		ld (iy + FD_FILL), #E5
		call Table		; the sectors' headers: every second place round the track, then
		ld b, (iy + X_CNT)	; the places between (9 sectors: 0 5 1 6 2 7 3 8 4, as AMSDOS has them)
		ld c, 0
fm_1		ld a, (iy + FD_TRK)
		ld (hl), a
		inc hl
		ld a, (iy + FD_UNIT)
		rrca
		rrca
		and 1
		ld (hl), a		; the side
		inc hl
		ld a, c
		srl a
		bit 0, c
		jr z, fm_2
		ld e, a
		ld a, (iy + X_CNT)
		inc a
		srl a
		add a, e
fm_2		add a, (iy + X_FIRST)
		ld (hl), a
		inc hl
		ld a, (iy + FD_N)
		ld (hl), a
		inc hl
		inc c
		djnz fm_1
		call fd_init
		jp nc, tr_fail
		call fd_motor_on
		call fd_seek
		jr nc, fm_3
		call fd_readid		; a header of this track there already: the head is in place
		jr nc, fm_3		; and the disc is up to speed
		ld a, (iy + FD_RES + 3)
		cp (iy + FD_TRK)
		jr z, fm_4
fm_3		call fd_recal		; else (a blank disc, or the head somewhere else) from track 0
		jp nc, tr_fail
		call fd_seek
		jp nc, tr_fail
		ld bc, 700
		call fd_wait
fm_4		call Table
		call fd_format
		jp nc, tr_fail
		xor a
		jp Close
Table		push iy
		pop hl
		ld bc, X_TAB
		add hl, bc
		ret

		include "inc/fdc.asm"

		ds #10000 - $, #FF
