; ============================================================
; FLEXDOS - a UniDOS driver ROM for floppy discs: one disc controller (uPD765), any of the
; disc formats below, the format found from the disc itself.
; © 2026 Cyborg Unicorn Pty Ltd - MIT License
; ============================================================
; One source, a ROM for each drive (UniDOS allows a driver ROM 8 devices; a drive's are 7):
;   DRIVE 0  flexdosa.rom  DFA  the Amstrad controller (&FB7E status, &FB7F data), unit 0
;   DRIVE 1  flexdosb.rom  DFB  the same controller, unit 1
;   DRIVE 2  flexdosc.rom  DFC  the Vortex interface's controller (&FBF6, &FBF7), unit 0
;   DRIVE 3  flexdosd.rom  DFD  the same, unit 1
; The motor latch is &FA7E for both controllers. The code is the same for all four: only the
; two port numbers and the unit differ.
; UniDOS asks the driver ROMs for a drive name before its own, so with flexdosa.rom fitted
; DFA: is FLEXDOS's and AMSDOS is no longer used for it (the same for DFB:).
;
; A drive's devices (x = A, B, C or D). A name is 8 characters at most (UniDOS's limit):
;   0  DFx        the format found from the disc in the drive
;   1  DFx.178    CPC Data: 40 tracks, 1 side, 9 sectors of 512 from &C1, 178K
;   2  DFx.CPM    CPC CP/M (System / Vendor): the same from &41, 2 reserved tracks, 169K
;   3  DFx.CPMV   CP/M Vendor, 80 tracks, 2 sides, 9 sectors of 512 from 1, 704K
;   4  DFx.ZX     ZX Spectrum +3: the disc's own specification (its first sector), 173K
;   5  DFx.PCW    Amstrad PCW: the disc's own specification, 173K or 706K
;   6  DFx.SC3K   Sega SC-3000 (SF-7000): 40 tracks, 1 side, 16 sectors of 256 from 1
; This is the skeleton: the ROM, UniDOS's driver table and the devices (|DRIVE lists them).
; Nothing is read yet: the controller and the filing code come next.
; ============================================================
		DEVICE AMSTRADCPC6128
	IFNDEF DRIVE
		DEFINE DRIVE 0
	ENDIF
LETTER		equ "A" + DRIVE
	IF DRIVE < 2
FDC_STAT	equ #FB7E		; the Amstrad controller
FDC_DATA	equ #FB7F
	ELSE
FDC_STAT	equ #FBF6		; the Vortex interface's
FDC_DATA	equ #FBF7
	ENDIF
FDC_MOTOR	equ #FA7E
FDC_UNIT	equ DRIVE & 1
NDEV		equ 7

		org #C000
; ---- the ROM header and UniDOS's driver table (32 entries after the ROM's own)
		db 1			; a background ROM
		db 1, 0, 1		; mark, version, revision
		dw RSXTable
		jp InitROM
		jp Node_Init
		jp Node_CheckDrive
		jp Node_GetStatus
		jp Node_GetName
		jp Node_GetDesc
		jp Node_Fail		; GetFreeSpace
		jp Node_Fail		; InOpenStream
		jp Node_Fail		; InReadStream
		jp Node_Fail		; InCloseStream
		jp Node_Fail		; InSeekStream
		jp Node_Fail		; OutOpenStream
		jp Node_Fail		; OutWriteStream
		jp Node_Fail		; OutCloseStream
		jp Node_Fail		; OutSeekStream
		jp Node_Fail		; Examine
		jp Node_Fail		; ExamineNext
		jp Node_Fail		; Rename
		jp Node_Fail		; Delete
		jp Node_Fail		; CreateDir
		jp Node_Fail		; SetProtection
		jp Node_Fail		; Format
		jp Node_Fail		; SetFileDate
		jp Node_Void
		jp Node_Void
		jp Node_Void
		jp Node_Fail		; ReadRTC
		jp Node_Fail		; WriteRTC
		jp Node_Fail		; OpenNVRAM
		jp Node_Fail		; CloseNVRAM
		jp Node_Fail		; ReadNVRAM
		jp Node_Fail		; WriteNVRAM
		jp Node_Fail		; SeekNVRAM

RSXTable	db "FLEXDOS", LETTER + #80
		db "DOS Nod", "e" + #80
		db 0

; InitROM (the firmware, at start-up): no memory taken yet
InitROM		scf
		ret

Node_Fail	and a			; carry clear: not done by this driver (A kept)
		ret
Node_Void	ret

; Init: A the options in. Carry, and A = what the driver has besides drives (no NVRAM, no clock): 0
Node_Init	xor a
		scf
		ret

; CheckDrive: HL a drive name (bit 7 may be set on a character), C its length.
; Carry and A = the device (0-6) if it's one of ours; else carry clear and A as it was.
Node_CheckDrive	push bc
		push de
		push hl
		push af
		ld de, Devices
		ld b, 0			; the device being tried
cd_dev		push hl
		push bc
cd_cmp		ld a, (de)
		xor (hl)
		and #5F			; (any case; bit 7 ignored)
		jr nz, cd_next
		ld a, (de)
		inc hl
		inc de
		dec c
		jr z, cd_end
		rla
		jr nc, cd_cmp
		jr cd_tried		; ours ended, the name asked for goes on
cd_end		rla			; the name asked for ended: ours must have too
		jr nc, cd_next
		pop bc
		pop hl
		pop hl			; (the saved AF: dropped)
		ld a, b
		pop hl
		pop de
		pop bc
		scf
		ret
cd_next		ld a, (de)		; past this entry's last character
		inc de
		rla
		jr nc, cd_next
cd_tried	pop bc
		pop hl
		inc b
		ld a, b
		cp NDEV
		jr c, cd_dev
		pop af
		pop hl
		pop de
		pop bc
		jr Node_Fail

; GetStatus: A the device. Carry and A = its status: bit 0 a disc is there, 1 it has folders,
; 2 write protected, 3 the disc can be taken out, 4 a stream, 5 UniDOS's new entries.
; The skeleton: a disc is said to be there, so |DRIVE lists every device.
Node_GetStatus	cp NDEV
		jr nc, Node_Fail
		ld a, %00101001
		scf
		ret

; GetName: A the device, DE a buffer of 8: its name there, bit 7 on the last character; DE past it
Node_GetName	cp NDEV
		jr nc, Node_Fail
		push hl
		push bc
		ld hl, Devices
		call Entry
		pop bc
		pop hl
		scf
		ret
; GetDesc: A the device, DE a buffer of 32: its description, the same way
Node_GetDesc	cp NDEV
		jr nc, Node_Fail
		push hl
		push bc
		ld hl, Descs
		call Entry
		pop bc
		pop hl
		scf
		ret
; Entry: the A'th text of the list at HL (each ends with bit 7 set) copied to DE; DE past it
Entry		ld b, a
		inc b
en_skip		dec b
		jr z, en_copy
en_past		bit 7, (hl)
		inc hl
		jr z, en_past
		jr en_skip
en_copy		ld a, (hl)
		ld (de), a
		inc hl
		inc de
		rla
		jr nc, en_copy
		ret

; ---- the devices, in device order: the names (8 at most), then the descriptions (32 at most)
Devices		db "DF", LETTER + #80
		db "DF", LETTER, ".17", "8" + #80
		db "DF", LETTER, ".CP", "M" + #80
		db "DF", LETTER, ".CPM", "V" + #80
		db "DF", LETTER, ".Z", "X" + #80
		db "DF", LETTER, ".PC", "W" + #80
		db "DF", LETTER, ".SC3", "K" + #80
Descs		db "Floppy ", LETTER, ": format from the dis", "c" + #80
		db "Floppy ", LETTER, ": CPC Data 178", "K" + #80
		db "Floppy ", LETTER, ": CPC CP/M 169", "K" + #80
		db "Floppy ", LETTER, ": CP/M Vendor 704", "K" + #80
		db "Floppy ", LETTER, ": ZX Spectrum +", "3" + #80
		db "Floppy ", LETTER, ": Amstrad PC", "W" + #80
		db "Floppy ", LETTER, ": Sega SC-300", "0" + #80
		ds #10000 - $, #FF
