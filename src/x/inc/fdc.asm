;; fdc.asm - the uPD765A disc controller, driven directly: the Amstrad one (status &FB7E, data
;; &FB7F) and the Vortex interface's (status &FBF6, data &FBF7). The motor latch is &FA7E for
;; both. Double density (MFM) only: that is all a CPC's data separator does.
;; © 2026 Cyborg Unicorn Pty Ltd
;;
;; Used by BASIC5X.FLOPPY (src/x/floppy.asm). It keeps nothing of its own: IY points at a
;; block of FD_SIZE bytes the caller owns (FLOPPY's is on the stack).
;;
;;   FD_PORT   the data port's low byte: FD_AMSTRAD or FD_VORTEX
;;   FD_UNIT   the unit (0 or 1) + 4 * the head (0 or 1)
;;   FD_TRK    the cylinder fd_seek goes to
;;   FD_C FD_H FD_R FD_N   the sector fd_read / fd_write is after: its header's four bytes
;;   FD_GPL    the gap length for the command (read / write, or format)
;;   FD_SC     fd_format: sectors on the track
;;   FD_FILL   fd_format: the byte the sectors are filled with
;;   FD_RES    the controller's answer, 7 bytes: ST0 ST1 ST2 C H R N
;;
;; Every routine comes back with carry set when it worked. No carry: it didn't (FD_RES has the
;; controller's answer when it gave one), or the controller isn't there (nothing answers at
;; the ports: every wait has an end).
;; Interrupts are off while a sector or a track goes through, and are put back on after.

FD_AMSTRAD	equ #7F
FD_VORTEX	equ #F7
FD_MOTOR	equ #FA7E

FD_PORT		equ 0
FD_UNIT		equ 1
FD_TRK		equ 2
FD_C		equ 3
FD_H		equ 4
FD_R		equ 5
FD_N		equ 6
FD_GPL		equ 7
FD_SC		equ 8
FD_FILL		equ 9
FD_RES		equ 10
FD_SIZE		equ 17

; ---- the motor (one latch for every drive)
fd_motor_on	push bc
		ld bc, FD_MOTOR
		ld a, 1
		out (c), a
		pop bc
		ret
fd_motor_off	push bc
		push af
		ld bc, FD_MOTOR
		xor a
		out (c), a
		pop af
		pop bc
		ret

; ---- BC milliseconds go by (near enough)
fd_wait		push af
fw_1		ld a, 250
fw_2		dec a
		jr nz, fw_2
		dec bc
		ld a, b
		or c
		jr nz, fw_1
		pop af
		ret

; ---- a command byte to the controller: A. Carry if it took it
fd_out		push bc
		push de
		ld e, a
		ld b, #FB
		ld c, (iy + FD_PORT)
		dec c			; the status port
		ld d, 0
fo_1		xor a
fo_2		push af
		in a, (c)
		and #C0
		cp #80			; ready, and wanting a byte
		jr z, fo_3
		pop af
		dec a
		jr nz, fo_2
		dec d
		jr nz, fo_1
		pop de
		pop bc
		or a
		ret
fo_3		pop af
		inc c
		out (c), e
		ld a, 8			; (the status port takes a moment to follow)
fo_4		dec a
		jr nz, fo_4
		pop de
		pop bc
		scf
		ret

; ---- a byte of the controller's answer: carry and A. No carry: it has no more
fd_in		push bc
		push de
		ld b, #FB
		ld c, (iy + FD_PORT)
		dec c
		ld de, 0
fi_1		in a, (c)
		cp #C0
		jr nc, fi_2		; ready, with a byte to give
		and #C0
		cp #80
		jr z, fi_no		; ready, and wanting a command: the answer is over
		dec de
		ld a, d
		or e
		jr nz, fi_1
fi_no		pop de
		pop bc
		or a
		ret
fi_2		inc c
		in a, (c)
		ld e, a
		ld a, 8
fi_3		dec a
		jr nz, fi_3
		ld a, e
		pop de
		pop bc
		scf
		ret

; ---- the whole answer into FD_RES. B = how many bytes came
fd_result	push hl
		push de
		push iy
		pop hl
		ld de, FD_RES
		add hl, de
		ld b, 0
fr_1		call fd_in
		jr nc, fr_2
		ld (hl), a
		inc hl
		inc b
		ld a, b
		cp 7
		jr c, fr_1
fr_2		pop de
		pop hl
		ret

; ---- "sense interrupt status": FD_RES = ST0 (and the cylinder). Carry if the controller answered
fd_sense	ld a, 8
		call fd_out
		ret nc
		call fd_result
		ld a, b
		or a
		ret z			; (no carry)
		scf
		ret

; ---- the controller told its timings (as AMSDOS has them: 12 ms a step), and anything it
; was waiting to say listened to
fd_init		ld a, 3
		call fd_out
		ret nc
		ld a, #A1
		call fd_out
		ret nc
		ld a, 3
		call fd_out
		ret nc
		ld b, 5
fn_1		push bc
		call fd_sense
		pop bc
		ret nc
		ld a, (iy + FD_RES)
		cp #80
		jr z, fn_2
		djnz fn_1
fn_2		scf
		ret

; ---- wait for the head to get there (4 seconds at most). Carry if it did
fd_seekend	push bc
		push de
		ld de, 4000
fe_1		call fd_sense
		jr nc, fe_no
		ld a, (iy + FD_RES)
		bit 5, a		; "seek end"
		jr nz, fe_2
		ld bc, 1
		call fd_wait
		dec de
		ld a, d
		or e
		jr nz, fe_1
fe_no		pop de
		pop bc
		or a
		ret
fe_2		pop de
		pop bc
		and #10			; the track 0 signal never came
		ret nz			; (no carry)
		push bc
		ld bc, 20		; the head settles
		call fd_wait
		pop bc
		scf
		ret

; ---- the head back over track 0 (twice if it has to: one go is 77 steps)
fd_recal	call fc_1
		ret c
fc_1		ld a, 7
		call fd_out
		ret nc
		ld a, (iy + FD_UNIT)
		and 3
		call fd_out
		ret nc
		jr fd_seekend

; ---- the head to cylinder FD_TRK
fd_seek		ld a, #0F
		call fd_out
		ret nc
		ld a, (iy + FD_UNIT)
		call fd_out
		ret nc
		ld a, (iy + FD_TRK)
		call fd_out
		ret nc
		jr fd_seekend

; ---- the answer in FD_RES: carry if it says the sector went through. ("End of cylinder" is
; how a CPC's sectors always end: the controller is never told to stop. A sector marked
; deleted is taken as it is.)
fd_ok		ld a, (iy + FD_RES)
		and #C0
		jr z, fk_yes
		cp #40
		jr nz, fk_no
		ld a, (iy + FD_RES + 1)
		cp #80
		jr nz, fk_no
		ld a, (iy + FD_RES + 2)
		and #BF
		jr nz, fk_no
fk_yes		scf
		ret
fk_no		or a
		ret

; ---- the next sector header to pass the head: FD_RES + 3 its C H R N. Carry if one was read
fd_readid	di
		ld a, #4A
		call fd_out
		jr nc, fx_no
		ld a, (iy + FD_UNIT)
		call fd_out
		jr nc, fx_no
		call fd_result
		ei
		ld a, b
		cp 7
		jr nz, fk_no
		ld a, (iy + FD_RES)
		and #C0
		jr nz, fk_no
		scf
		ret
fx_no		ei
		or a
		ret

; the command A, the unit, and the sector's C H R N, R again (the last sector), the gap, &FF
fd_rw		call fd_out
		ret nc
		ld a, (iy + FD_UNIT)
		call fd_out
		ret nc
		ld a, (iy + FD_C)
		call fd_out
		ret nc
		ld a, (iy + FD_H)
		call fd_out
		ret nc
		ld a, (iy + FD_R)
		call fd_out
		ret nc
		ld a, (iy + FD_N)
		call fd_out
		ret nc
		ld a, (iy + FD_R)
		call fd_out
		ret nc
		ld a, (iy + FD_GPL)
		call fd_out
		ret nc
		ld a, #FF
		jp fd_out

; ---- sector FD_C FD_H FD_R FD_N read into memory at HL. Carry if it was; HL after it
fd_read		di
		ld a, #46
		call fd_rw
		jr nc, fx_no
		ld b, #FB
		ld c, (iy + FD_PORT)
		dec c
		ld de, 0
fd_r1		in a, (c)
		jp m, fd_r2
		dec de
		ld a, d
		or e
		jr nz, fd_r1
		jr fd_r3		; (nothing came)
fd_r2		and #20
		jr z, fd_r3		; the bytes are over
		inc c
		in a, (c)
		ld (hl), a
		inc hl
		dec c
		jp fd_r1
fd_r3		push hl
		call fd_result
		pop hl
		ei
		jp fd_ok

; ---- sector FD_C FD_H FD_R FD_N written from memory at HL. Carry if it was; HL after it
fd_write	di
		ld a, #45
		call fd_rw
		jr nc, fx_no
fd_w0		ld b, #FB
		ld c, (iy + FD_PORT)
		dec c
		ld de, 0
fd_w1		in a, (c)
		jp m, fd_w2
		dec de
		ld a, d
		or e
		jr nz, fd_w1
		jr fd_r3
fd_w2		and #20
		jr z, fd_r3
		inc c
		ld a, (hl)
		out (c), a
		inc hl
		dec c
		jp fd_w1

; ---- the track under the head made new: FD_SC sectors of size FD_N, filled with FD_FILL, gap
; FD_GPL. HL = each sector's header in the order they go on the track: C H R N, 4 bytes each
fd_format	di
		ld a, #4D
		call fd_out
		jp nc, fx_no
		ld a, (iy + FD_UNIT)
		call fd_out
		jp nc, fx_no
		ld a, (iy + FD_N)
		call fd_out
		jp nc, fx_no
		ld a, (iy + FD_SC)
		call fd_out
		jp nc, fx_no
		ld a, (iy + FD_GPL)
		call fd_out
		jp nc, fx_no
		ld a, (iy + FD_FILL)
		call fd_out
		jp nc, fx_no
		jr fd_w0
