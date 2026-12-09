;; keywords.asm - made by tools/mktokens.js from tools/keywords.txt (do not edit)

kw_by_letter:
        defw    kw_A
        defw    kw_B
        defw    kw_C
        defw    kw_D
        defw    kw_E
        defw    kw_F
        defw    kw_G
        defw    kw_H
        defw    kw_I
        defw    kw_J
        defw    kw_K
        defw    kw_L
        defw    kw_M
        defw    kw_N
        defw    kw_O
        defw    kw_P
        defw    kw_Q
        defw    kw_R
        defw    kw_S
        defw    kw_T
        defw    kw_U
        defw    kw_V
        defw    kw_W
        defw    kw_X
        defw    kw_Y
        defw    kw_Z
kw_A:
        defb    $46,$54,$45,$d2,$00,$80   ; AFTER
        defb    $55,$54,$cf,$00,$81   ; AUTO
        defb    $42,$d3,$01,$00   ; ABS
        defb    $53,$c3,$01,$01   ; ASC
        defb    $54,$ce,$01,$02   ; ATN
        defb    $4e,$c4,$00,$fa   ; AND
        defb    0
kw_B:
        defb    $4f,$52,$44,$45,$d2,$00,$82   ; BORDER
        defb    $41,$53,$49,$c3,$01,$4d   ; BASIC
        defb    $49,$4e,$a4,$01,$71   ; BIN$
        defb    0
kw_C:
        defb    $4f,$50,$59,$43,$48,$52,$a4,$01,$7e   ; COPYCHR$
        defb    $4c,$4f,$53,$45,$4f,$55,$d4,$00,$89   ; CLOSEOUT
        defb    $4f,$44,$45,$4d,$45,$cd,$01,$4a   ; CODEMEM
        defb    $4c,$4f,$53,$45,$49,$ce,$00,$88   ; CLOSEIN
        defb    $55,$52,$53,$4f,$d2,$00,$e1   ; CURSOR
        defb    $52,$45,$41,$cc,$01,$06   ; CREAL
        defb    $48,$41,$49,$ce,$00,$85   ; CHAIN
        defb    $4c,$45,$41,$d2,$00,$86   ; CLEAR
        defb    $48,$52,$a4,$01,$03   ; CHR$
        defb    $49,$4e,$d4,$01,$04   ; CINT
        defb    $41,$4c,$cc,$00,$83   ; CALL
        defb    $4f,$4e,$d4,$00,$8b   ; CONT
        defb    $4f,$d3,$01,$05   ; COS
        defb    $41,$d4,$00,$84   ; CAT
        defb    $4c,$c7,$00,$87   ; CLG
        defb    $4c,$d3,$00,$8a   ; CLS
        defb    0
kw_D:
        defb    $45,$46,$52,$45,$41,$cc,$00,$8f   ; DEFREAL
        defb    $45,$46,$49,$4e,$d4,$00,$8e   ; DEFINT
        defb    $45,$46,$53,$54,$d2,$00,$90   ; DEFSTR
        defb    $45,$4c,$45,$54,$c5,$00,$92   ; DELETE
        defb    $52,$41,$57,$d2,$00,$95   ; DRAWR
        defb    $41,$54,$45,$a4,$02,$81   ; DATE$
        defb    $45,$52,$d2,$01,$49   ; DERR
        defb    $45,$43,$a4,$01,$72   ; DEC$
        defb    $41,$54,$c1,$00,$8c   ; DATA
        defb    $52,$41,$d7,$00,$94   ; DRAW
        defb    $45,$c6,$00,$8d   ; DEF
        defb    $45,$c7,$00,$91   ; DEG
        defb    $49,$cd,$00,$93   ; DIM
        defb    $c9,$00,$db   ; DI
        defb    0
kw_E:
        defb    $52,$41,$53,$c5,$00,$9b   ; ERASE
        defb    $52,$52,$4f,$d2,$00,$9c   ; ERROR
        defb    $56,$45,$52,$d9,$00,$9d   ; EVERY
        defb    $44,$49,$d4,$00,$96   ; EDIT
        defb    $4c,$53,$c5,$00,$97   ; ELSE
        defb    $58,$d0,$01,$07   ; EXP
        defb    $4f,$c6,$01,$40   ; EOF
        defb    $52,$d2,$01,$41   ; ERR
        defb    $4e,$c4,$00,$98   ; END
        defb    $4e,$d4,$00,$99   ; ENT
        defb    $4e,$d6,$00,$9a   ; ENV
        defb    $52,$cc,$00,$e3   ; ERL
        defb    $c9,$00,$dc   ; EI
        defb    0
kw_F:
        defb    $52,$41,$4d,$c5,$00,$e0   ; FRAME
        defb    $49,$4c,$cc,$00,$dd   ; FILL
        defb    $49,$d8,$01,$08   ; FIX
        defb    $52,$c5,$01,$09   ; FRE
        defb    $4f,$d2,$00,$9e   ; FOR
        defb    $ce,$00,$e4   ; FN
        defb    0
kw_G:
        defb    $52,$41,$50,$48,$49,$43,$d3,$00,$de   ; GRAPHICS
        defb    $4f,$53,$55,$c2,$00,$9f   ; GOSUB
        defb    $4f,$54,$cf,$00,$a0   ; GOTO
        defb    0
kw_H:
        defb    $49,$4d,$45,$cd,$01,$42   ; HIMEM
        defb    $45,$58,$a4,$01,$73   ; HEX$
        defb    $49,$d4,$01,$1e   ; HIT
        defb    0
kw_I:
        defb    $4e,$4b,$45,$59,$a4,$01,$43   ; INKEY$
        defb    $4e,$4b,$45,$d9,$01,$0a   ; INKEY
        defb    $4e,$53,$54,$d2,$01,$74   ; INSTR
        defb    $4e,$50,$55,$d4,$00,$a3   ; INPUT
        defb    $4e,$d0,$01,$0b   ; INP
        defb    $4e,$d4,$01,$0c   ; INT
        defb    $4e,$cb,$00,$a2   ; INK
        defb    $c6,$00,$a1   ; IF
        defb    0
kw_J:
        defb    $4f,$d9,$01,$0d   ; JOY
        defb    0
kw_K:
        defb    $45,$d9,$00,$a4   ; KEY
        defb    0
kw_L:
        defb    $4f,$57,$45,$52,$a4,$01,$11   ; LOWER$
        defb    $4f,$43,$41,$54,$c5,$00,$a9   ; LOCATE
        defb    $4f,$47,$31,$b0,$01,$10   ; LOG10
        defb    $45,$46,$54,$a4,$01,$75   ; LEFT$
        defb    $49,$4e,$c5,$00,$a6   ; LINE
        defb    $49,$53,$d4,$00,$a7   ; LIST
        defb    $4f,$41,$c4,$00,$a8   ; LOAD
        defb    $45,$ce,$01,$0e   ; LEN
        defb    $4f,$c7,$01,$0f   ; LOG
        defb    $45,$d4,$00,$a5   ; LET
        defb    0
kw_M:
        defb    $45,$4d,$4f,$52,$d9,$00,$aa   ; MEMORY
        defb    $45,$52,$47,$c5,$00,$ab   ; MERGE
        defb    $4f,$56,$45,$d2,$00,$af   ; MOVER
        defb    $49,$44,$a4,$00,$ac   ; MID$
        defb    $4f,$44,$c5,$00,$ad   ; MODE
        defb    $4f,$56,$c5,$00,$ae   ; MOVE
        defb    $41,$53,$cb,$00,$df   ; MASK
        defb    $41,$d8,$01,$76   ; MAX
        defb    $49,$ce,$01,$77   ; MIN
        defb    $4f,$c4,$00,$fb   ; MOD
        defb    0
kw_N:
        defb    $45,$58,$d4,$00,$b0   ; NEXT
        defb    $45,$d7,$00,$b1   ; NEW
        defb    $4f,$d4,$00,$fe   ; NOT
        defb    0
kw_O:
        defb    $4e,$20,$45,$52,$52,$4f,$52,$20,$47,$4f,$54,$4f,$20,$b0,$00,$b4   ; ON ERROR GOTO 0
        defb    $4e,$20,$42,$52,$45,$41,$cb,$00,$b3   ; ON BREAK
        defb    $50,$45,$4e,$4f,$55,$d4,$00,$b7   ; OPENOUT
        defb    $50,$45,$4e,$49,$ce,$00,$b6   ; OPENIN
        defb    $52,$49,$47,$49,$ce,$00,$b8   ; ORIGIN
        defb    $4e,$20,$53,$d1,$00,$b5   ; ON SQ
        defb    $55,$d4,$00,$b9   ; OUT
        defb    $ce,$00,$b2   ; ON
        defb    $d2,$00,$fc   ; OR
        defb    0
kw_P:
        defb    $41,$50,$45,$d2,$00,$ba   ; PAPER
        defb    $4c,$4f,$54,$d2,$00,$bd   ; PLOTR
        defb    $52,$49,$4e,$d4,$00,$bf   ; PRINT
        defb    $45,$45,$cb,$01,$12   ; PEEK
        defb    $4c,$4f,$d4,$00,$bc   ; PLOT
        defb    $4f,$4b,$c5,$00,$be   ; POKE
        defb    $4f,$d3,$01,$78   ; POS
        defb    $45,$ce,$00,$bb   ; PEN
        defb    $c9,$01,$44   ; PI
        defb    0
kw_Q:
        defb    0
kw_R:
        defb    $41,$4e,$44,$4f,$4d,$49,$5a,$c5,$00,$c2   ; RANDOMIZE
        defb    $45,$4c,$45,$41,$53,$c5,$00,$c4   ; RELEASE
        defb    $45,$53,$54,$4f,$52,$c5,$00,$c7   ; RESTORE
        defb    $45,$4d,$41,$49,$ce,$01,$13   ; REMAIN
        defb    $49,$47,$48,$54,$a4,$01,$79   ; RIGHT$
        defb    $45,$53,$55,$4d,$c5,$00,$c8   ; RESUME
        defb    $45,$54,$55,$52,$ce,$00,$c9   ; RETURN
        defb    $4f,$55,$4e,$c4,$01,$7a   ; ROUND
        defb    $45,$4e,$55,$cd,$00,$c6   ; RENUM
        defb    $45,$41,$c4,$00,$c3   ; READ
        defb    $4e,$c4,$01,$45   ; RND
        defb    $41,$c4,$00,$c1   ; RAD
        defb    $45,$cd,$00,$c5   ; REM
        defb    $55,$ce,$00,$ca   ; RUN
        defb    0
kw_S:
        defb    $50,$52,$49,$54,$45,$4d,$45,$cd,$01,$4c   ; SPRITEMEM
        defb    $54,$4f,$52,$45,$4d,$45,$cd,$01,$4b   ; STOREMEM
        defb    $54,$52,$49,$4e,$47,$a4,$01,$7b   ; STRING$
        defb    $50,$41,$43,$45,$a4,$01,$16   ; SPACE$
        defb    $59,$4d,$42,$4f,$cc,$00,$cf   ; SYMBOL
        defb    $50,$52,$49,$54,$c5,$00,$e8   ; SPRITE
        defb    $4f,$55,$4e,$c4,$00,$cc   ; SOUND
        defb    $50,$45,$45,$c4,$00,$cd   ; SPEED
        defb    $54,$52,$a4,$01,$19   ; STR$
        defb    $41,$56,$c5,$00,$cb   ; SAVE
        defb    $54,$4f,$d0,$00,$ce   ; STOP
        defb    $54,$45,$d0,$00,$e6   ; STEP
        defb    $57,$41,$d0,$00,$e7   ; SWAP
        defb    $47,$ce,$01,$14   ; SGN
        defb    $49,$ce,$01,$15   ; SIN
        defb    $51,$d2,$01,$18   ; SQR
        defb    $50,$c3,$00,$e5   ; SPC
        defb    $d1,$01,$17   ; SQ
        defb    0
kw_T:
        defb    $41,$47,$4f,$46,$c6,$00,$d1   ; TAGOFF
        defb    $45,$53,$54,$d2,$01,$7d   ; TESTR
        defb    $52,$4f,$46,$c6,$00,$d2   ; TROFF
        defb    $49,$4d,$45,$a4,$02,$80   ; TIME$
        defb    $49,$4d,$c5,$01,$46   ; TIME
        defb    $45,$53,$d4,$01,$7c   ; TEST
        defb    $52,$4f,$ce,$00,$d3   ; TRON
        defb    $59,$50,$c5,$00,$e2   ; TYPE
        defb    $48,$45,$ce,$00,$eb   ; THEN
        defb    $41,$ce,$01,$1a   ; TAN
        defb    $41,$c7,$00,$d0   ; TAG
        defb    $41,$c2,$00,$ea   ; TAB
        defb    $cf,$00,$ec   ; TO
        defb    0
kw_U:
        defb    $50,$50,$45,$52,$a4,$01,$1c   ; UPPER$
        defb    $53,$49,$4e,$c7,$00,$ed   ; USING
        defb    $4e,$d4,$01,$1b   ; UNT
        defb    0
kw_V:
        defb    $50,$4f,$d3,$01,$7f   ; VPOS
        defb    $41,$cc,$01,$1d   ; VAL
        defb    0
kw_W:
        defb    $49,$4e,$44,$4f,$d7,$00,$d8   ; WINDOW
        defb    $48,$49,$4c,$c5,$00,$d6   ; WHILE
        defb    $49,$44,$54,$c8,$00,$d7   ; WIDTH
        defb    $52,$49,$54,$c5,$00,$d9   ; WRITE
        defb    $41,$49,$d4,$00,$d4   ; WAIT
        defb    $45,$4e,$c4,$00,$d5   ; WEND
        defb    0
kw_X:
        defb    $50,$4f,$d3,$01,$47   ; XPOS
        defb    $4f,$d2,$00,$fd   ; XOR
        defb    0
kw_Y:
        defb    $50,$4f,$d3,$01,$48   ; YPOS
        defb    0
kw_Z:
        defb    $4f,$4e,$c5,$00,$da   ; ZONE
        defb    0

kw_by_token:
        defb    $00,$01,$41,$42,$d3
        defb    $01,$01,$41,$53,$c3
        defb    $02,$01,$41,$54,$ce
        defb    $03,$01,$43,$48,$52,$a4
        defb    $04,$01,$43,$49,$4e,$d4
        defb    $05,$01,$43,$4f,$d3
        defb    $06,$01,$43,$52,$45,$41,$cc
        defb    $07,$01,$45,$58,$d0
        defb    $08,$01,$46,$49,$d8
        defb    $09,$01,$46,$52,$c5
        defb    $0a,$01,$49,$4e,$4b,$45,$d9
        defb    $0b,$01,$49,$4e,$d0
        defb    $0c,$01,$49,$4e,$d4
        defb    $0d,$01,$4a,$4f,$d9
        defb    $0e,$01,$4c,$45,$ce
        defb    $0f,$01,$4c,$4f,$c7
        defb    $10,$01,$4c,$4f,$47,$31,$b0
        defb    $11,$01,$4c,$4f,$57,$45,$52,$a4
        defb    $12,$01,$50,$45,$45,$cb
        defb    $13,$01,$52,$45,$4d,$41,$49,$ce
        defb    $14,$01,$53,$47,$ce
        defb    $15,$01,$53,$49,$ce
        defb    $16,$01,$53,$50,$41,$43,$45,$a4
        defb    $17,$01,$53,$d1
        defb    $18,$01,$53,$51,$d2
        defb    $19,$01,$53,$54,$52,$a4
        defb    $1a,$01,$54,$41,$ce
        defb    $1b,$01,$55,$4e,$d4
        defb    $1c,$01,$55,$50,$50,$45,$52,$a4
        defb    $1d,$01,$56,$41,$cc
        defb    $1e,$01,$48,$49,$d4
        defb    $40,$01,$45,$4f,$c6
        defb    $41,$01,$45,$52,$d2
        defb    $42,$01,$48,$49,$4d,$45,$cd
        defb    $43,$01,$49,$4e,$4b,$45,$59,$a4
        defb    $44,$01,$50,$c9
        defb    $45,$01,$52,$4e,$c4
        defb    $46,$01,$54,$49,$4d,$c5
        defb    $47,$01,$58,$50,$4f,$d3
        defb    $48,$01,$59,$50,$4f,$d3
        defb    $49,$01,$44,$45,$52,$d2
        defb    $4a,$01,$43,$4f,$44,$45,$4d,$45,$cd
        defb    $4b,$01,$53,$54,$4f,$52,$45,$4d,$45,$cd
        defb    $4c,$01,$53,$50,$52,$49,$54,$45,$4d,$45,$cd
        defb    $4d,$01,$42,$41,$53,$49,$c3
        defb    $71,$01,$42,$49,$4e,$a4
        defb    $72,$01,$44,$45,$43,$a4
        defb    $73,$01,$48,$45,$58,$a4
        defb    $74,$01,$49,$4e,$53,$54,$d2
        defb    $75,$01,$4c,$45,$46,$54,$a4
        defb    $76,$01,$4d,$41,$d8
        defb    $77,$01,$4d,$49,$ce
        defb    $78,$01,$50,$4f,$d3
        defb    $79,$01,$52,$49,$47,$48,$54,$a4
        defb    $7a,$01,$52,$4f,$55,$4e,$c4
        defb    $7b,$01,$53,$54,$52,$49,$4e,$47,$a4
        defb    $7c,$01,$54,$45,$53,$d4
        defb    $7d,$01,$54,$45,$53,$54,$d2
        defb    $7e,$01,$43,$4f,$50,$59,$43,$48,$52,$a4
        defb    $7f,$01,$56,$50,$4f,$d3
        defb    $80,$00,$41,$46,$54,$45,$d2
        defb    $81,$00,$41,$55,$54,$cf
        defb    $82,$00,$42,$4f,$52,$44,$45,$d2
        defb    $83,$00,$43,$41,$4c,$cc
        defb    $84,$00,$43,$41,$d4
        defb    $85,$00,$43,$48,$41,$49,$ce
        defb    $86,$00,$43,$4c,$45,$41,$d2
        defb    $87,$00,$43,$4c,$c7
        defb    $88,$00,$43,$4c,$4f,$53,$45,$49,$ce
        defb    $89,$00,$43,$4c,$4f,$53,$45,$4f,$55,$d4
        defb    $8a,$00,$43,$4c,$d3
        defb    $8b,$00,$43,$4f,$4e,$d4
        defb    $8c,$00,$44,$41,$54,$c1
        defb    $8d,$00,$44,$45,$c6
        defb    $8e,$00,$44,$45,$46,$49,$4e,$d4
        defb    $8f,$00,$44,$45,$46,$52,$45,$41,$cc
        defb    $90,$00,$44,$45,$46,$53,$54,$d2
        defb    $91,$00,$44,$45,$c7
        defb    $92,$00,$44,$45,$4c,$45,$54,$c5
        defb    $93,$00,$44,$49,$cd
        defb    $94,$00,$44,$52,$41,$d7
        defb    $95,$00,$44,$52,$41,$57,$d2
        defb    $96,$00,$45,$44,$49,$d4
        defb    $97,$00,$45,$4c,$53,$c5
        defb    $98,$00,$45,$4e,$c4
        defb    $99,$00,$45,$4e,$d4
        defb    $9a,$00,$45,$4e,$d6
        defb    $9b,$00,$45,$52,$41,$53,$c5
        defb    $9c,$00,$45,$52,$52,$4f,$d2
        defb    $9d,$00,$45,$56,$45,$52,$d9
        defb    $9e,$00,$46,$4f,$d2
        defb    $9f,$00,$47,$4f,$53,$55,$c2
        defb    $a0,$00,$47,$4f,$54,$cf
        defb    $a1,$00,$49,$c6
        defb    $a2,$00,$49,$4e,$cb
        defb    $a3,$00,$49,$4e,$50,$55,$d4
        defb    $a4,$00,$4b,$45,$d9
        defb    $a5,$00,$4c,$45,$d4
        defb    $a6,$00,$4c,$49,$4e,$c5
        defb    $a7,$00,$4c,$49,$53,$d4
        defb    $a8,$00,$4c,$4f,$41,$c4
        defb    $a9,$00,$4c,$4f,$43,$41,$54,$c5
        defb    $aa,$00,$4d,$45,$4d,$4f,$52,$d9
        defb    $ab,$00,$4d,$45,$52,$47,$c5
        defb    $ac,$00,$4d,$49,$44,$a4
        defb    $ad,$00,$4d,$4f,$44,$c5
        defb    $ae,$00,$4d,$4f,$56,$c5
        defb    $af,$00,$4d,$4f,$56,$45,$d2
        defb    $b0,$00,$4e,$45,$58,$d4
        defb    $b1,$00,$4e,$45,$d7
        defb    $b2,$00,$4f,$ce
        defb    $b3,$00,$4f,$4e,$20,$42,$52,$45,$41,$cb
        defb    $b4,$00,$4f,$4e,$20,$45,$52,$52,$4f,$52,$20,$47,$4f,$54,$4f,$20,$b0
        defb    $b5,$00,$4f,$4e,$20,$53,$d1
        defb    $b6,$00,$4f,$50,$45,$4e,$49,$ce
        defb    $b7,$00,$4f,$50,$45,$4e,$4f,$55,$d4
        defb    $b8,$00,$4f,$52,$49,$47,$49,$ce
        defb    $b9,$00,$4f,$55,$d4
        defb    $ba,$00,$50,$41,$50,$45,$d2
        defb    $bb,$00,$50,$45,$ce
        defb    $bc,$00,$50,$4c,$4f,$d4
        defb    $bd,$00,$50,$4c,$4f,$54,$d2
        defb    $be,$00,$50,$4f,$4b,$c5
        defb    $bf,$00,$50,$52,$49,$4e,$d4
        defb    $c1,$00,$52,$41,$c4
        defb    $c2,$00,$52,$41,$4e,$44,$4f,$4d,$49,$5a,$c5
        defb    $c3,$00,$52,$45,$41,$c4
        defb    $c4,$00,$52,$45,$4c,$45,$41,$53,$c5
        defb    $c5,$00,$52,$45,$cd
        defb    $c6,$00,$52,$45,$4e,$55,$cd
        defb    $c7,$00,$52,$45,$53,$54,$4f,$52,$c5
        defb    $c8,$00,$52,$45,$53,$55,$4d,$c5
        defb    $c9,$00,$52,$45,$54,$55,$52,$ce
        defb    $ca,$00,$52,$55,$ce
        defb    $cb,$00,$53,$41,$56,$c5
        defb    $cc,$00,$53,$4f,$55,$4e,$c4
        defb    $cd,$00,$53,$50,$45,$45,$c4
        defb    $ce,$00,$53,$54,$4f,$d0
        defb    $cf,$00,$53,$59,$4d,$42,$4f,$cc
        defb    $d0,$00,$54,$41,$c7
        defb    $d1,$00,$54,$41,$47,$4f,$46,$c6
        defb    $d2,$00,$54,$52,$4f,$46,$c6
        defb    $d3,$00,$54,$52,$4f,$ce
        defb    $d4,$00,$57,$41,$49,$d4
        defb    $d5,$00,$57,$45,$4e,$c4
        defb    $d6,$00,$57,$48,$49,$4c,$c5
        defb    $d7,$00,$57,$49,$44,$54,$c8
        defb    $d8,$00,$57,$49,$4e,$44,$4f,$d7
        defb    $d9,$00,$57,$52,$49,$54,$c5
        defb    $da,$00,$5a,$4f,$4e,$c5
        defb    $db,$00,$44,$c9
        defb    $dc,$00,$45,$c9
        defb    $dd,$00,$46,$49,$4c,$cc
        defb    $de,$00,$47,$52,$41,$50,$48,$49,$43,$d3
        defb    $df,$00,$4d,$41,$53,$cb
        defb    $e0,$00,$46,$52,$41,$4d,$c5
        defb    $e1,$00,$43,$55,$52,$53,$4f,$d2
        defb    $e2,$00,$54,$59,$50,$c5
        defb    $e3,$00,$45,$52,$cc
        defb    $e4,$00,$46,$ce
        defb    $e5,$00,$53,$50,$c3
        defb    $e6,$00,$53,$54,$45,$d0
        defb    $e7,$00,$53,$57,$41,$d0
        defb    $e8,$00,$53,$50,$52,$49,$54,$c5
        defb    $80,$02,$54,$49,$4d,$45,$a4
        defb    $81,$02,$44,$41,$54,$45,$a4
        defb    $ea,$00,$54,$41,$c2
        defb    $eb,$00,$54,$48,$45,$ce
        defb    $ec,$00,$54,$cf
        defb    $ed,$00,$55,$53,$49,$4e,$c7
        defb    $fa,$00,$41,$4e,$c4
        defb    $fb,$00,$4d,$4f,$c4
        defb    $fc,$00,$4f,$d2
        defb    $fd,$00,$58,$4f,$d2
        defb    $fe,$00,$4e,$4f,$d4
        defb    0,$ff
