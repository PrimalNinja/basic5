; ============================================================
; TSTNODE - a UniDOS DOS node for testing only: one device, TST:, whose
; files are kept in main RAM (3 files of up to 768 bytes), and which
; logs every call UniDOS makes to it. Used by tools/unidostest.js to see
; what UniDOS asks of a node when a program seeks, reads and writes.
; © 2026 Cyborg Unicorn Pty Ltd
; ============================================================
;   &9000  3 entries of 16: used, name (11), length (2), 2 spare
;   &9040  the input file: entry number, position (2)
;   &9043  the output file: entry number, position (2)
;   &9050  where the next log byte goes (2); &9052 = &A5: logging on
;   &9100  the files' bytes, &300 each
; The log: a letter, then its details
;   I name   in open        R count(2) pos(2)  in read      i  in close
;   S pos(2) in seek        O name   out open (the file emptied, or made)
;   W count(2) pos(2) out write   o  out close  s pos(2) out seek
;   E name   examine        N old new  rename   D name  delete
		org #C000
		output "tstnode.rom"

FS		equ #9000
ST_IN		equ #9040
ST_OUT		equ #9043
LOGP		equ #9050
LOGEN		equ #9052
RETDE		equ #9054
RETBC		equ #9056
TMPH		equ #9058
TMPC		equ #905A
FDATA		equ #9100
NFILES		equ 3

		db 1, 1, 0, 1
		dw RSXTable
		jp InitROM
		jp N_Init
		jp N_CheckDrive
		jp N_GetStatus
		jp N_GetName
		jp N_GetDesc
		jp N_GetFreeSpace
		jp N_InOpen
		jp N_InRead
		jp N_InClose
		jp N_InSeek
		jp N_OutOpen
		jp N_OutWrite
		jp N_OutClose
		jp N_OutSeek
		jp N_Examine
		jp N_ExamineNext
		jp N_Rename
		jp N_Delete
		jp N_Fail		; CreateDir
		jp N_Fail		; SetProtection
		jp N_Fail		; Format
		jp N_Fail		; SetFileDate
		jp N_Void
		jp N_Void
		jp N_Void
		jp N_Fail		; ReadRTC
		jp N_Fail		; WriteRTC
		jp N_Fail		; OpenNVRAM
		jp N_Fail		; CloseNVRAM
		jp N_Fail		; ReadNVRAM
		jp N_Fail		; WriteNVRAM
		jp N_Fail		; SeekNVRAM

RSXTable	db "TSTNOD", "E" + #80
		db "DOS Nod", "e" + #80
		db 0

InitROM		scf
		ret
N_Fail		and a
		ret
N_Void		ret
N_Init		xor a
		scf
		ret

N_CheckDrive	push af
		ld a, c
		cp 3
		jr nz, cd_no
		push hl
		ld a, (hl)
		and #5F
		cp 'T'
		jr nz, cd_no1
		inc hl
		ld a, (hl)
		and #5F
		cp 'S'
		jr nz, cd_no1
		inc hl
		ld a, (hl)
		and #5F
		cp 'T'
		jr nz, cd_no1
		pop hl
		pop af
		xor a
		scf
		ret
cd_no1		pop hl
cd_no		pop af
		and a
		ret

N_GetStatus	or a
		jr nz, N_Fail
		ld a, #21		; a media, the new API (not a stream: $$$ and BAK are used)
		scf
		ret
N_GetName	or a
		jr nz, N_Fail
		push hl
		ld hl, Name
		jr gn_copy
N_GetDesc	or a
		jr nz, N_Fail
		push hl
		ld hl, Desc
gn_copy		ld a, (hl)
		ld (de), a
		inc hl
		inc de
		rla
		jr nc, gn_copy
		pop hl
		scf
		ret
Name		db "TS", "T" + #80
Desc		db "RAM test nod", "e" + #80
N_GetFreeSpace	or a
		jr nz, N_Fail
		ld bc, 0
		ld de, 2
		xor a
		scf
		ret

; ---- the entries with a body: everything kept but AF (and what the routine gives back)
		macro ENTRY body
		or a
		jp nz, N_Fail
		push ix
		push hl
		push de
		push bc
		call body
		pop bc
		pop de
		pop hl
		pop ix
		endm

N_InOpen	ENTRY B_InOpen
		scf
		ret
N_InRead	ENTRY B_InRead
		ld de, (RETDE)
		scf
		ret
N_InClose	ENTRY B_InClose
		scf
		ret
N_InSeek	ENTRY B_InSeek
		scf
		ret
N_OutOpen	ENTRY B_OutOpen
		scf
		ret
N_OutWrite	ENTRY B_OutWrite
		scf
		ret
N_OutClose	ENTRY B_OutClose
		scf
		ret
N_OutSeek	ENTRY B_OutSeek
		scf
		ret
N_Examine	ENTRY B_Examine
		scf
		ret nz
		ld bc, (RETBC)
		ld de, (RETDE)
		ret
N_ExamineNext	or a
		jp nz, N_Fail
		ld a, #12
		or a
		scf
		ret
N_Rename	ENTRY B_Rename
		scf
		ret
N_Delete	ENTRY B_Delete
		scf
		ret

; ---- the log
LogA		push hl
		push af
		ld a, (LOGEN)
		cp #A5
		jr nz, la_x
		pop af
		push af
		ld hl, (LOGP)
		ld (hl), a
		inc hl
		ld (LOGP), hl
la_x		pop af
		pop hl
		ret
LogName		push hl
		push bc
		push af
		ld b, 11
ln_1		ld a, (hl)
		and #7F
		call LogA
		inc hl
		djnz ln_1
		pop af
		pop bc
		pop hl
		ret
LogHL		push af
		ld a, l
		call LogA
		ld a, h
		call LogA
		pop af
		ret

; ---- the files
; FindName: HL an 11-character name -> carry: found, B its number, IX its entry
FindName	ld ix, FS
		ld b, 0
fn_l		ld a, (ix + 0)
		or a
		jr z, fn_n
		push hl
		push ix
		push bc
		ld b, 11
fn_c		ld a, (ix + 1)
		xor (hl)
		and #7F
		jr nz, fn_x
		inc hl
		inc ix
		djnz fn_c
fn_x		pop bc
		pop ix
		pop hl
		jr nz, fn_n
		scf
		ret
fn_n		push de
		ld de, 16
		add ix, de
		pop de
		inc b
		ld a, b
		cp NFILES
		jr c, fn_l
		or a
		ret
; Slot: A a file's number -> IX its entry, HL its bytes
Slot		push de
		ld l, a
		ld h, 0
		add hl, hl
		add hl, hl
		add hl, hl
		add hl, hl
		ld de, FS
		add hl, de
		push hl
		pop ix
		ld h, a
		add a, a
		add a, h
		ld h, a
		ld l, 0
		ld de, FDATA
		add hl, de
		pop de
		ret

B_InOpen	ld a, 'I'
		call LogA
		call LogName
		call FindName
		jr nc, NotFound
		ld a, b
		ld (ST_IN), a
		ld hl, 0
		ld (ST_IN + 1), hl
		xor a
		ret
NotFound	ld a, #12
		or a
		ret
B_InRead	ld (TMPH), hl
		ld (TMPC), de
		ld a, 'R'
		call LogA
		ex de, hl
		call LogHL
		ld hl, (ST_IN + 1)
		call LogHL
		ld a, (ST_IN)
		call Slot		; IX the entry, HL the bytes
		ld de, (ST_IN + 1)
		add hl, de		; HL = where to read from
		push hl
		ld l, (ix + 12)
		ld h, (ix + 13)
		or a
		sbc hl, de		; HL = what is left (carry: past the end)
		jr nc, ir_1
		ld hl, 0
ir_1		ld de, (TMPC)
		push hl
		or a
		sbc hl, de
		pop hl
		jr c, ir_2		; less left than asked for: that many
		ex de, hl		; else what was asked for
ir_2		ld (RETDE), hl
		ld b, h
		ld c, l
		pop hl
		ld a, b
		or c
		jr z, ir_x
		ld de, (TMPH)
		ldir
		ld hl, (ST_IN + 1)
		ld de, (RETDE)
		add hl, de
		ld (ST_IN + 1), hl
ir_x		xor a
		ret
B_InClose	ld a, 'i'
		call LogA
		xor a
		ret
B_InSeek	ld a, 'S'
		call LogA
		call LogHL
		ld (ST_IN + 1), hl
		xor a
		ret

B_OutOpen	ld a, 'O'
		call LogA
		call LogName
		call FindName
		jr c, oo_have
		ld ix, FS		; a free entry
		ld b, 0
oo_l		ld a, (ix + 0)
		or a
		jr z, oo_new
		ld de, 16
		add ix, de
		inc b
		ld a, b
		cp NFILES
		jr c, oo_l
		ld a, #13
		or a
		ret
oo_new		ld (ix + 0), 1
		push ix
		push bc
		ld b, 11
oo_n		ld a, (hl)
		and #7F
		ld (ix + 1), a
		inc hl
		inc ix
		djnz oo_n
		pop bc
		pop ix
oo_have		ld (ix + 12), 0		; (an existing file is emptied, as the M4, Albireo and FatFs nodes do)
		ld (ix + 13), 0
		ld a, b
		ld (ST_OUT), a
		ld hl, 0
		ld (ST_OUT + 1), hl
		xor a
		ret
B_OutWrite	ld (TMPH), hl
		ld (TMPC), de
		ld a, 'W'
		call LogA
		ex de, hl
		call LogHL
		ld hl, (ST_OUT + 1)
		call LogHL
		ld a, (ST_OUT)
		call Slot
		ld de, (ST_OUT + 1)
		add hl, de
		ex de, hl		; DE = where to write
		ld bc, (TMPC)
		ld a, b
		or c
		jr z, ow_x
		ld hl, (TMPH)
		ldir
		ld hl, (ST_OUT + 1)
		ld de, (TMPC)
		add hl, de
		ld (ST_OUT + 1), hl
		ld e, (ix + 12)		; the length: the furthest written
		ld d, (ix + 13)
		or a
		sbc hl, de
		jr c, ow_x
		add hl, de
		ld (ix + 12), l
		ld (ix + 13), h
ow_x		xor a
		ret
B_OutClose	ld a, 'o'
		call LogA
		xor a
		ret
B_OutSeek	ld a, 's'
		call LogA
		call LogHL
		ld (ST_OUT + 1), hl
		xor a
		ret

B_Examine	ld a, h
		or l
		jr nz, ex_file
		ld a, 'e'
		call LogA
		xor a
		ret
ex_file		ld a, 'E'
		call LogA
		call LogName
		call FindName
		jp nc, NotFound
		ld l, (ix + 12)
		ld h, (ix + 13)
		ld (RETDE), hl
		ld hl, 0
		ld (RETBC), hl
		xor a
		ret
B_Rename	ld (TMPH), ix
		ld a, 'N'
		call LogA
		call LogName
		push hl
		ld hl, (TMPH)
		call LogName
		pop hl
		call FindName
		jp nc, NotFound
		ld hl, (TMPH)
		ld b, 11
rn_1		ld a, (hl)
		and #7F
		ld (ix + 1), a
		inc hl
		inc ix
		djnz rn_1
		xor a
		ret
B_Delete	ld a, 'D'
		call LogA
		call LogName
		call FindName
		jp nc, NotFound
		ld (ix + 0), 0
		xor a
		ret

		ds #10000 - $, #FF
