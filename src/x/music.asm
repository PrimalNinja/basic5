;; music.asm - BASIC5X.MUSIC: a BASIC5 extension ROM (docs/BASIC5X.md) with MUSIC's commands.
;; © 2026 Cyborg Unicorn Pty Ltd
;;
;; MP3 tracks played by a player that already holds the files: the Catalex MP3 module on a
;; LambdaSpeak 3 (its own microSD card), or a Pi (cyborgpi.rom's MUSIC: device under UniDOS).
;; The CPC only says which track. Tracks are numbered files in numbered folders, the same on
;; both: folder 01 to 99, file 001.MP3 to 255.MP3 (on the Pi under its store's MUSIC/MP3/).
;; And tunes (MIDI) and samples from the data memory, sent by the CPC to a MIDI board, a DAC
;; or its own sound chip (BASIC5's ROM D plays them: src/v5/d/music.asm).
;;
;;   MUSIC PLAY n[,folder]   track n (1-255) of the folder (1-99; 1 if left out), once
;;   MUSIC LOOP n[,folder]   the same, over and over
;;   MUSIC PLAY "R:name"     a tune or a sample in the data memory (tools/mkmusic.js makes them),
;;                           on devices 3 to 7; on the Pi (2), "name" is a file in its store
;;   MUSIC LOOP "R:name"     the same; a tune over and over until ESC
;;   MUSIC STOP              no music
;;   MUSIC PAUSE             the track held where it is
;;   MUSIC CONT              on from there
;;   MUSIC VOLUME v          0 (silent) to 15
;;   MUSIC USING d           the player: 1 the LambdaSpeak's module, 2 the Pi, 3 Willy's MIDI, 4 a
;;                           LambdaSpeak's MIDI out, 5 the Music Machine (MIDI out, and its DAC for
;;                           samples), 6 an Amdrum, 7 the CPC's own sound chip, 0 look again
;;
;; The first command looks for a player: the Pi if cyborgpi.rom is fitted, else a LambdaSpeak
;; (it answers 16 at &FBEE once &F1 puts it in its serial mode). With neither the commands do
;; nothing, so a program runs the same with or without music.
;;
;; Fits any ROM slot from 1 to 251. It takes no memory: its one byte is in BASIC5's BASIC5X
;; block (bit 7 a player was looked for, bits 0-2 which, bit 3 the Pi's channel is open).
		org #C000
		output "basic5x_music.rom"

KL_FIND_COMMAND	equ #BCD4
KL_CURR_SELECTION equ #B912
TXT_OUTPUT	equ #BB5A
CAS_OUT_OPEN	equ #BC8C
CAS_OUT_CLOSE	equ #BC8F
CAS_OUT_CHAR	equ #BC95
EXT_ROMS	equ #B07A		; BASIC5's BASIC5X block: the ROMs' numbers (8),
EXT_WS		equ #B085		;   and a byte each (8)
EXT_FAR		equ #B082		; a far address (3), for rst #18
ZROM_A		equ #AE5D		; BASIC5: ROM A's number, set as a command is called
X_MUSIC		equ #C01F		; ROM D's player (src/v5/d/music.asm)
FILE_OUT_OPEN	equ #AC69		; BASIC5: its output file is open
FILE_OUT_BUF	equ #0F60		; BASIC5's output buffer (2K)
TK_STOP		equ #CE
TK_CONT		equ #8B
TK_USING	equ #ED
LS		equ #FBEE		; the LambdaSpeak's port

		db 2, 1, 0, 0		; an extension ROM (the firmware leaves it alone), version 1.0.0
		dw Name
		jp Nothing
		dw Commands
		jp Play
		jp Loop
		jp Pause
		jp Volume
		jp Stop
		jp Cont
		jp Using

Name		db "BASIC5X.MUSI", "C" + #80
		db 0
Commands	db C2 - C1
C1		db "MUSIC PLAY"
C2		db C3 - C2 - 1
		db "MUSIC LOOP"
C3		db C4 - C3 - 1
		db "MUSIC PAUSE"
C4		db C5 - C4 - 1
		db "MUSIC VOLUME"
C5		db C6 - C5 - 1
		db "MUSIC ", TK_STOP
C6		db C7 - C6 - 1
		db "MUSIC ", TK_CONT
C7		db C8 - C7 - 1
		db "MUSIC ", TK_USING
C8		db 0

Nothing		ret

Usage		ld hl, MsgUsage
Say		ld a, (hl)
		or a
		ret z
		call TXT_OUTPUT
		inc hl
		jr Say
MsgUsage	db "MUSIC PLAY or LOOP n[,folder] / MUSIC STOP, PAUSE or CONT / MUSIC VOLUME 0-15 / MUSIC USING 0-7", 13, 10, 0
MsgFile		db "MUSIC: close the output file first", 13, 10, 0
MsgOpen		db "MUSIC: the Pi's MUSIC: device did not open", 13, 10, 0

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

; A = the player (0 none, 1 the LambdaSpeak's module, 2 the Pi): looked for the first time
Player		call MyByte
		ld a, (hl)
		bit 7, a
		jr nz, pl_have
		push hl
		call FindPi
		ld a, #82
		jr c, pl_set
		call LsStart
		ld a, #81
		jr c, pl_set
		ld a, #80
pl_set		pop hl
		ld (hl), a
pl_have		and 7
		ret
; the same for the MP3 commands: 0 (nothing to do) with devices 3 to 7
Player12	call Player
		cp 3
		ret c
		xor a
		ret

; carry: cyborgpi.rom is fitted (its name, STREAMER, is found)
FindPi		ld hl, #D245		; "ER" (the R with bit 7)
		push hl
		ld hl, #4D41		; "AM"
		push hl
		ld hl, #4552		; "RE"
		push hl
		ld hl, #5453		; "ST"
		push hl
		ld hl, 0
		add hl, sp
		call KL_FIND_COMMAND
		pop hl
		pop hl
		pop hl
		pop hl
		ret

; ---- MUSIC USING d
Using		cp 1
		jp nz, Usage
		ld a, (ix + 1)
		or a
		jp nz, Usage
		ld a, (ix + 0)
		cp 8
		jp nc, Usage
		push af
		call MyByte
		pop af
		ld (hl), 0
		or a
		ret z			; 0: looked for again at the next command
		or #80
		ld (hl), a
		cp #81
		ret nz
		jp LsStart		; the module told to use its card

; ---- MUSIC PLAY / LOOP n[,folder]
Play		ld c, 0
		jr pl_go
Loop		ld c, 1
pl_go		ld e, 1			; E = the folder, D = the track
		cp 1
		jr nz, pl_num
		ld a, (ix + 1)		; one value with a high byte: a string (its descriptor's address)
		or a
		jp nz, PlayName
		ld a, 1
pl_num		cp 1
		jr z, pl_one
		cp 2
		jp nz, Usage
		ld a, (ix + 1)
		or a
		jp nz, Usage
		ld e, (ix + 0)
		inc ix
		inc ix
pl_one		ld a, (ix + 1)
		or a
		jp nz, Usage
		ld d, (ix + 0)
		ld a, d
		or a
		jp z, Usage
		ld a, e
		or a
		jp z, Usage
		cp 100
		jp nc, Usage
		push bc
		push de
		call Player12
		pop de
		pop bc
		or a
		ret z
		dec a
		jr nz, pl_pi
		call LsEnter		; the module: play the folder's file...
		ret nc
		ld a, d			; (its command has the folder first)
		ld d, e
		ld e, a
		push bc
		ld a, #0F
		call LsCmd
		pop bc
		dec c
		jr nz, pl_ls_x
		ld b, 20		; ...and, a moment later, "this one again and again"
		call Delay
		ld de, 0
		ld a, #19
		call LsCmd
pl_ls_x		jp LsLeave
pl_pi		push bc
		push de
		call PiOpen
		pop de
		pop bc
		ret nc
		ld hl, TxtPlay
		dec c
		jr nz, pl_pi_1
		ld hl, TxtLoop
pl_pi_1		call PiText
		ld hl, TxtPath
		call PiText
		ld a, e
		call Dec2
		ld a, '/'
		call CAS_OUT_CHAR
		ld a, d
		call Dec3
		ld hl, TxtMp3
		call PiText
		jp PiClose
; ---- MUSIC PLAY / LOOP "name": C = 1 for LOOP, IX at the descriptor's address
PlayName	push bc
		call Player
		pop bc
		or a
		ret z
		cp 2
		jr z, pn_pi
		jp c, Usage		; (the MP3 module: tracks have numbers)
		dec c
		jr nz, pn_dev
		or #80
pn_dev		push af			; devices 3 to 7: BASIC5's ROM D plays it (ROM A's number + 3)
		ld a, (ZROM_A)
		add a, 3
		ld (EXT_FAR + 2), a
		ld hl, X_MUSIC
		ld (EXT_FAR), hl
		pop af
		ld l, (ix + 0)
		ld h, (ix + 1)
		rst #18
		dw EXT_FAR
		ret
pn_pi		push bc			; the Pi: PLAY or LOOP and the name (a "PI:" in front left off)
		call PiOpen
		pop bc
		ret nc
		ld hl, TxtPlay
		dec c
		jr nz, pn_1
		ld hl, TxtLoop
pn_1		call PiText
		ld l, (ix + 0)
		ld h, (ix + 1)
		ld b, (hl)
		inc hl
		ld a, (hl)
		inc hl
		ld h, (hl)
		ld l, a
		ld a, b
		cp 4
		jr c, pn_2
		inc hl
		inc hl
		ld a, (hl)
		dec hl
		dec hl
		cp ':'
		jr nz, pn_2
		inc hl
		inc hl
		inc hl
		dec b
		dec b
		dec b
pn_2		ld a, b
		or a
		jr z, pn_3
		ld a, (hl)
		call CAS_OUT_CHAR
		inc hl
		djnz pn_2
pn_3		jp PiClose
TxtPlay		db "PLAY ", 0
TxtLoop		db "LOOP ", 0
TxtPath		db "MUSIC/MP3/", 0
TxtMp3		db ".MP3", 0
TxtStop		db "STOP", 0
TxtPause	db "PAUSE", 0
TxtCont		db "RESUME", 0
TxtVol		db "VOL ", 0

; ---- MUSIC STOP / PAUSE / CONT
Stop		ld hl, TxtStop
		ld b, #16
		jr Simple
Pause		ld hl, TxtPause
		ld b, #0E
		jr Simple
Cont		ld hl, TxtCont
		ld b, #0D
Simple		or a
		jp nz, Usage
		ld de, 0
sm_go		push hl
		push bc
		push de
		call Player12
		pop de
		pop bc
		pop hl
		or a
		ret z
		dec a
		jr nz, sm_pi
		call LsEnter
		ret nc
		ld a, b
		call LsCmd
		jp LsLeave
sm_pi		push hl
		push de
		call PiOpen
		pop de
		pop hl
		ret nc
		call PiText
		ld a, d			; (VOLUME's number)
		or a
		call nz, Dec3
		jp PiClose

; ---- MUSIC VOLUME v
Volume		cp 1
		jp nz, Usage
		ld a, (ix + 1)
		or a
		jp nz, Usage
		ld a, (ix + 0)
		cp 16
		jp nc, Usage
		ld b, a
		add a, a
		ld e, a			; E = the module's: 0 to 30
		add a, a
		add a, a
		sub b
		ld d, a			; D = the Pi's: 0 to 105 (it stops at 100)
		push de
		call Player12
		pop de
		or a
		ret z
		dec a
		jr nz, vo_pi
		ld d, 0
		call LsEnter
		ret nc
		ld a, #06
		call LsCmd
		jp LsLeave
vo_pi		push de
		call PiOpen
		pop de
		ret nc
		ld hl, TxtVol
		call PiText
		ld a, d
		call Dec3
		jp PiClose

; ---- the Pi: its MUSIC: device, written to as a file
; PiOpen: carry if MUSIC: is open for a line (the first time, its channel to "audio" opened too)
PiOpen		ld a, (FILE_OUT_OPEN)
		or a
		jr z, po_1
		ld hl, MsgFile
		call Say
		or a
		ret
po_1		ld hl, #0041		; "A" (MUSIC: wants a name after it: any will do)
		push hl
		ld hl, #3A43		; "C:"
		push hl
		ld hl, #4953		; "SI"
		push hl
		ld hl, #554D		; "MU"
		push hl
		ld hl, 0
		add hl, sp
		ld b, 7
		ld de, FILE_OUT_BUF
		call CAS_OUT_OPEN
		pop hl
		pop hl
		pop hl
		pop hl
		jr c, po_2
		ld hl, MsgOpen
		call Say
		or a
		ret
po_2		call MyByte
		bit 3, (hl)
		scf
		ret nz
		set 3, (hl)
		ld a, #80		; the node's OPEN: its length, the service
		call CAS_OUT_CHAR
		ld a, 5
		call CAS_OUT_CHAR
		ld hl, TxtAudio
		call PiText
		scf
		ret
TxtAudio	db "audio", 0
PiText		ld a, (hl)
		or a
		ret z
		call CAS_OUT_CHAR
		inc hl
		jr PiText
PiClose		ld a, 13
		call CAS_OUT_CHAR
		ld a, 10
		call CAS_OUT_CHAR
		jp CAS_OUT_CLOSE
; A as 3 digits (Dec2: as 2) to the file
Dec3		ld b, 100
		call dc_digit
Dec2		ld b, 10
		call dc_digit
		add a, '0'
		jp CAS_OUT_CHAR
dc_digit	ld c, '0' - 1
dc_1		inc c
		sub b
		jr nc, dc_1
		add a, b
		push af
		ld a, c
		call CAS_OUT_CHAR
		pop af
		ret

; ---- the LambdaSpeak: its serial mode, and the module's 8-byte commands
; LsEnter: carry if the board is in its serial mode, sending straight through (BC, DE kept)
LsEnter		push bc
		push de
		ld bc, LS
		ld a, #F1
		out (c), a
		ld de, 0		; (up to most of a second)
		call LsWait
		jr nc, le_x
		ld a, #FF		; "send each byte as it comes"
		call LsByte
		ld a, 16
		call LsByte
		scf
le_x		pop de
		pop bc
		ret
; the board's "ready" (16) waited for: DE = how long (0: 65536 looks). Carry: it came
LsWait		ld bc, LS
lw_1		in a, (c)
		cp 16
		scf
		ret z
		dec de
		ld a, d
		or e
		jr nz, lw_1
		ret
; A to the board, then its ready waited for a short while
LsByte		push de
		ld bc, LS
		out (c), a
		ld de, 2000
		call LsWait
		pop de
		ret
; A to the module (a 255 goes as two, the board's rule)
LsData		cp #FF
		jr nz, LsByte
		call LsByte
		ld a, #FF
		jr LsByte
; the module's command A with D (high) and E (low): 7E FF 06 A 00 D E EF
LsCmd		push af
		ld a, #7E
		call LsData
		ld a, #FF
		call LsData
		ld a, #06
		call LsData
		pop af
		call LsData
		xor a
		call LsData
		ld a, d
		call LsData
		ld a, e
		call LsData
		ld a, #EF
		jp LsData
; out of the serial mode (the board starts again; the module plays on)
LsLeave		ld b, 5
		call Delay
		ld a, #FF
		call LsByte
		ld a, 20
		jp LsByte
; LsStart: carry if a LambdaSpeak answers; its module told to use its card
LsStart		call LsEnter
		ret nc
		ld de, #0002
		ld a, #09
		call LsCmd
		ld b, 20
		call Delay
		call LsLeave
		scf
		ret
; about B hundredths of a second
Delay		push de
dl_1		ld de, 1540
dl_2		dec de
		ld a, d
		or e
		jr nz, dl_2
		djnz dl_1
		pop de
		ret

		ds #10000 - $, #FF
