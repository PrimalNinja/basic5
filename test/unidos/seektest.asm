; ============================================================
; SEEKTEST - calls UniDOS's read / write / seek commands (the hidden
; Ctrl-J command, &8A, with the command number in C) on a file of the
; TST: test node and on a floppy, and keeps what each call gave back.
; Run by tools/unidostest.js (poked in at &8000, CALL &8000).
; © 2026 Cyborg Unicorn Pty Ltd
; ============================================================
; Each step leaves 4 bytes at RESULT: the flags, A, E, D as the call returned them
		org #8000
		output "seektest.bin"

RESULT		equ #8300
BUF		equ #8400		; 32 bytes a read
PAT		equ #8500		; the file's bytes: byte n is (3 + 7n) AND 255
INBUF		equ #8800
OUTBUF		equ #9A00

CAS_IN_OPEN	equ #BC77
CAS_IN_CLOSE	equ #BC7A
CAS_IN_ABANDON	equ #BC7D
CAS_IN_CHAR	equ #BC80
CAS_OUT_OPEN	equ #BC8C
CAS_OUT_CLOSE	equ #BC8F
KL_FIND_COMMAND	equ #BCD4

Start		ld hl, #9000		; the test node's memory: empty, its log on
		ld de, #9001
		ld bc, #FF
		ld (hl), 0
		ldir
		ld hl, #A200
		ld (#9050), hl
		ld a, #A5
		ld (#9052), a
		ld hl, RESULT
		ld de, RESULT + 1
		ld bc, #1FF
		ld (hl), #FF
		ldir
		ld hl, RESULT
		ld (resp), hl
		ld hl, PAT
		ld bc, 600
		ld e, 3
pat_1		ld (hl), e
		ld a, e
		add a, 7
		ld e, a
		inc hl
		dec bc
		ld a, b
		or c
		jr nz, pat_1

		; step 0: is the command there?
		ld hl, CmdName
		call KL_FIND_COMMAND
		jr c, Found
		or a
		call Rec
		ret
Found		ld (Far), hl
		ld a, c
		ld (Far + 2), a
		scf
		call Rec

		; steps 1-3: make TST:DATA.BIN, 600 bytes, with the write command
		call OutOpen
		ld hl, PAT
		ld de, 600
		ld c, 7
		call UCmd
		call Rec
		call CAS_OUT_CLOSE
		call Rec

		; steps 4-10: open it for input, read 20 bytes at 500, at 50, and at 590
		call InOpen
		ld hl, 500
		call InSeek
		ld hl, BUF
		call InRead
		ld hl, 50
		call InSeek
		ld hl, BUF + 32
		call InRead
		ld hl, 590
		call InSeek
		ld hl, BUF + 64
		call InRead

		; steps 11-14: with it still open for input, open the same file for output, seek to
		; 100, write 10 bytes of &EE, close
		call OutOpen
		ld de, 0
		ld hl, 100
		ld c, 8
		call UCmd
		call Rec
		ld hl, Ees
		ld de, 10
		ld c, 7
		call UCmd
		call Rec
		call CAS_OUT_CLOSE
		call Rec

		; steps 15-17: what the input side sees at 95 now; close it
		ld hl, 95
		call InSeek
		ld hl, BUF + 96
		call InRead
		call CAS_IN_CLOSE
		call Rec

		; steps 18-22: open again: its size (examine), 20 bytes at 95
		call InOpen
		ld hl, NData
		ld b, NDataLen
		ld ix, DateBuf
		ld c, 12
		call UCmd
		call Rec
		ld hl, 95
		call InSeek
		ld hl, BUF + 128
		call InRead
		call CAS_IN_CLOSE
		call Rec

		; steps 23-25: a floppy file: seek, read
		ld hl, NFlop
		ld b, NFlopLen
		ld de, INBUF
		call CAS_IN_OPEN
		call Rec
		ld hl, 0
		call InSeek
		ld hl, BUF + 160
		call InRead
		call CAS_IN_ABANDON

		; steps 26-29: the firmware's own read first, then a seek
		call InOpen
		call CAS_IN_CHAR
		call Rec
		ld hl, 10
		call InSeek
		call CAS_IN_CLOSE
		call Rec
		ret

InOpen		ld hl, NData
		ld b, NDataLen
		ld de, INBUF
		call CAS_IN_OPEN
		jp Rec
OutOpen		ld hl, NData
		ld b, NDataLen
		ld de, OUTBUF
		call CAS_OUT_OPEN
		jp Rec
InSeek		ld de, 0		; HL the position
		ld c, 6
		call UCmd
		jp Rec
InRead		ld de, 20		; HL where to
		ld c, 5
		call UCmd
		jp Rec
UCmd		rst #18
		dw Far
		ret
Rec		ld (r_de), de
		push af
		push hl
		push af
		pop de
		ld hl, (resp)
		ld (hl), e
		inc hl
		ld (hl), d
		inc hl
		ld de, (r_de)
		ld (hl), e
		inc hl
		ld (hl), d
		inc hl
		ld (resp), hl
		pop hl
		pop af
		ret

CmdName		db #8A
Far		dw 0
		db 0
resp		dw 0
r_de		dw 0
NData		db "TST:DATA.BIN"
NDataLen	equ $ - NData
NFlop		db "DFA:T.BAS"
NFlopLen	equ $ - NFlop
Ees		ds 10, #EE
DateBuf		ds 8
