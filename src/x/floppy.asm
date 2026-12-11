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
;;   FLOPPY SIDE n                    the side they use: 0 or 1
;;   FLOPPY SECTORS n                 how many sectors a track has: 1 to 26 (9 to start with).
;;                                    FORMAT makes them 1024 bytes each for 1 to 5, 512 for 6 to 10,
;;                                    256 for 11 and more; READ and WRITE take the size from the disc
;;   FLOPPY TRACK READ t,address[,s]  track t's sectors into memory from address, in the order
;;                                    of their numbers (9 of 512 bytes: 4608 bytes)
;;   FLOPPY TRACK WRITE t,address[,s] the same bytes from memory onto track t
;;   FLOPPY TRACK FORMAT t[,s]        track t made new: empty sectors numbered from s (&C1 if s
;;                                    is left out: a data disc's)
;; s is the first sector's number (&C1 a data disc, &41 a system disc, &01 an IBM one, a +3's,
;; a PCW's, an SC-3000's). Left out of READ and WRITE, it is the lowest number on the track.
;;
;; The controller is driven by this ROM itself (src/x/inc/fdc.asm), not through the disc ROM:
;; so it does both controllers, both sides, 80 tracks and any sector count and size, with
;; AMSDOS or UniDOS fitted or neither. The motor is turned on for a command and off after it.
;; When a track can't be done it says so and the head is put back over track 0 (the disc
;; ROM tells a disc's format from the track under the head).
;;
;; Fits any ROM slot from 1 to 251. It takes no memory: its one byte is in BASIC5's BASIC5X
;; block (bits 0-1 the drive, bit 2 the side, bits 3-7 the sectors a track, 0 for 9).
		org #C000
		output "basic5x_floppy.rom"

KL_CURR_SELECTION equ #B912
TXT_OUTPUT	equ #BB5A
EXT_ROMS	equ #B07A		; BASIC5's BASIC5X block: the extension ROMs' numbers (8),
EXT_WS		equ #B085		;   and a byte each (8)
TK_READ		equ #C3
TK_WRITE	equ #D9

; the block on the stack while a command runs: the controller's (inc/fdc.asm), then
X_CNT		equ FD_SIZE		; sectors a track
X_FIRST		equ FD_SIZE + 1		; the first sector's number
X_ADDR		equ FD_SIZE + 2		; where in memory the next sector goes (2)
X_OP		equ FD_SIZE + 4		; 0 read, 1 write
X_LEFT		equ FD_SIZE + 5		; sectors still to do
X_TRY		equ FD_SIZE + 6		; goes left
X_TAB		equ FD_SIZE + 7		; FORMAT: each sector's header, 4 bytes (26 sectors at most)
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
		jp Sectors
		jp Side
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
		db "FLOPPY SECTORS"
C5		db C6 - C5 - 1
		db "FLOPPY SIDE"
C6		db C7 - C6 - 1
		db "FLOPPY"
C7		db 0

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
; ---- FLOPPY SIDE n
Side		call One
		cp 2
		jr nc, Usage
		rlca
		rlca
		ld c, #FB
		jr Keep
; ---- FLOPPY SECTORS n
Sectors		call One
		or a
		jr z, Usage
		cp 27
		jr nc, Usage
		rlca
		rlca
		rlca
		ld c, 7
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
MsgUsage	db "FLOPPY 0 to 3 / FLOPPY SIDE 0 or 1 / FLOPPY SECTORS 1 to 26 /", 13, 10
		db "FLOPPY TRACK READ or WRITE t,address[,s] / FLOPPY TRACK FORMAT t[,s]", 13, 10, 0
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

; the block's drive, side and sectors a track, from this ROM's byte
Setup		call MyByte
		ld b, (hl)
		ld a, b
		and 1
		bit 2, b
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
		rrca
		and #1F
		jr nz, su_3
		ld a, 9
su_3		ld (iy + X_CNT), a
		ret

; what a track of X_CNT sectors is made of: D the size (1 256 bytes, 2 512, 3 1024),
; E the gap FORMAT leaves between sectors, C the gap for reading and writing
Layout		ld a, (iy + X_CNT)
		ld de, #0374
		ld c, #35
		cp 6
		ret c
		ld de, #0252
		ld c, #2A
		cp 10
		ret c
		ld de, #0214
		ld c, #0C
		ret z
		ld de, #0132
		ld c, #20
		cp 17
		ret c
		ld de, #010C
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
tr_go		OPEN
		ld (iy + X_OP), b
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
TrackFormat	cp 1
		jr z, fm_one
		cp 2
		jp nz, Usage
		ld e, (ix + 0)		; s
		ld d, (ix + 2)		; t
		jr fm_go
fm_one		ld e, #C1
		ld d, (ix + 0)
fm_go		OPEN
		ld (iy + FD_TRK), d
		ld (iy + X_FIRST), e
		call Setup
		call Layout
		ld (iy + FD_N), d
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
