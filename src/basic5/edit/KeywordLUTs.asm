;; KeywordLUTs.asm - in ROM B (editor and files) only
;;<< KEYWORD LOOK UP TABLES
;;< And associated functions
;;=======================================================================
;; get keyword table for letter
;; A = initial letter of BASIC keyword
get_keyword_table_for_letter:  ; 1.1: &E3A8
        push    hl
        sub     $41               ;initial letter - 'A'
                                  ; number in range 0->27
        add     a,a               ;x2 (two bytes per table entry)
                                  ; A = offset into table

        add     a,(keyword_table_per_letter) and $ff;$18  table starts at $e418 Low byte of keyword table address
        ld      l,a
        adc     a,(keyword_table_per_letter >> 8);$e4  high byte of keyword table address
        sub     l
        ld      h,a

        ld      e,(hl)            ;get address of keyword list from table
        inc     hl
        ld      d,(hl)
        pop     hl
        ret

;;========================================================================
;;convert token to keyword text ptr
convert_token_to_keyword_text_ptr:  ; 1.1: &E3B8
        push    bc
        ld      c,a
        ld      b,$1a             ;Table count
        ld      hl,keyword_table_Z

_convert_token_to_keyword_text_ptr_4:  ; 1.1: &E3BF
        call    search_within_a_single_table;Loop through each table
        jr      c,_convert_token_to_keyword_text_ptr_12;(+$0e)
        inc     hl
        djnz    _convert_token_to_keyword_text_ptr_4;(-$08)

        ld      hl,symbols_table  ;Also search symbols table
        call    search_within_a_single_table
        jp      nc,Error_Syntax_Error;Not found: Syntax Error
        ld      b,$c0             ;"'" comment

_convert_token_to_keyword_text_ptr_12:  ; 1.1: &E3D2
        ld      a,b
        add     a,$40
        pop     bc
        ret

;;=search within a single table
search_within_a_single_table:  ; 1.1: &E3D7
        ld      a,(hl)
        or      a
        ret     z                 ;Until trailing zero byte found

        push    hl
_search_within_a_single_table_4:  ; 1.1: &E3DB
        ld      a,(hl)
        inc     hl
        rla                       ;Find byte with bit 7 set
        jr      nc,_search_within_a_single_table_4;(-$05)

        ld      a,(hl)
        inc     hl
        cp      c                 ;Next byte is the token
        jr      z,_search_within_a_single_table_14;(+$03)
        pop     af
        jr      search_within_a_single_table;(-$11)

_search_within_a_single_table_14:  ; 1.1: &E3E8
        pop     hl                ;Entry found
        scf
        ret

;;==========================================
;;keyword to token within single table
;;DE=ptr in buffer
;;HL=ptr to table
keyword_to_token_within_single_table:  ; 1.1: &E3EB
        ld      a,(de)            ;End of buffer?
        or      a
        ret     z

        push    hl
_keyword_to_token_within_single_table_4:  ; 1.1: &E3EF
        ld      a,(de)            ;Get buffer char, skipping white space
        inc     de
        cp      $09
        jr      z,_keyword_to_token_within_single_table_10;(+$04)
        cp      $20
        jr      nz,test_letter_for_match;(+$05)
_keyword_to_token_within_single_table_10:  ; 1.1: &E3F9
        call    skip_space_tab_or_line_feed;skip space, lf or tab
        jr      _keyword_to_token_within_single_table_4;(-$0f)

;;-----------------------------------------------------
;;=test letter for match
test_letter_for_match:  ; 1.1: &E3FE
        ld      c,a
        ld      a,(hl)
        inc     hl
        call    convert_character_to_upper_case;; convert character to upper case
        xor     c                 ;; character the same?
        jr      z,_keyword_to_token_within_single_table_4;match but not end of keyword - next character

;; character not the same?
        and     $7f               ;mask out bit 7 - end of word
        jr      z,entry_found     ;(+$0a) if it wasn't zero but now is the we've found word
        dec     de                ;else skip to next entry
_test_letter_for_match_9:  ; 1.1: &E40C
        ld      a,(de)
        inc     de
        rla
        jr      nc,_test_letter_for_match_9;(-$05)
        inc     de
        pop     hl
        jr      keyword_to_token_within_single_table;(-$2a)

;;=entry found
entry_found:  ; 1.1: &E415
        pop     af
        scf
        ret

;;===================
;; keyword table per letter
;; list of keywords sorted into alphabetical order
keyword_table_per_letter:  ; 1.1: &E418

        defw keyword_table_A      ; AUTO, ATN, ASC, AND, AFTER, ABS
        defw keyword_table_B      ; BORDER, BIN$
        defw keyword_table_C      ; CURSOR, CREAL, COS, COPYCHR$, CONT, CLS, CLOSEOUT, CLOSEIN, CLG, CLEAR, CINT, CHR$, CHAIN, CAT, CALL
        defw keyword_table_D      ; DRAWR, DRAW, DIM, DI, DERR, DELETE, DEG, DEFSTR, DEFREAL, DEFINT, DEF, DEC$, DATA
        defw keyword_table_E      ; EXP, EVERY, ERROR, ERR, ERL, ERASE, EOF, ENV, ENT, END, ELSE, EI, EDIT
        defw keyword_table_F      ; FRE, FRAME, FOR, FN, FIX, FILL
        defw keyword_table_G      ; GRAPHICS, GOTO, GOSUB
        defw keyword_table_H      ; HIMEM, HEX$
        defw keyword_table_I      ; INT,INSTR, INPUT, INP, INKEY$, INKEY, INK, IF
        defw keyword_table_J      ; JOY
        defw keyword_table_K      ; KEY
        defw keyword_table_L      ; LOWER$, LOG10, LOG, LOCATE, LOAD, LIST, LINE, LET, LEN, LEFT$
        defw keyword_table_M      ; MOVER, MOVE, MODE, MOD, MIN, MID$, MERGE, MEMORY, MAX, MASK
        defw keyword_table_N      ; NOT, NEW, NEXT
        defw keyword_table_O      ; OUT, ORIGIN, OR, OPENOUT, OPENIN, ON SQ, ON ERROR GOTO, ON BREAK, ON
        defw keyword_table_P      ; PRINT, POS, POKE PLOTR, PLOT, PI, PEN, PEEK, PAPER
        defw keyword_table_Q      ; (no keywords defined)
        defw keyword_table_R      ; RUN, ROUND, RND, RIGHT$, RETURN, RESUME, RESTORE, RENUM, REMAIN, REM, RELEASE, READ, RANDOMIZE, RAD
        defw keyword_table_S      ; SYMBOL, SWAP, STRING$, STR$, STOP, STEP, SQR, SQ, SPEED, SPC, SPACE$, SOUND, SIN, SGN, SAVE
        defw keyword_table_T      ; TRON, TROFF, TO, TIME, THEN, TESTR, TEST, TAN, TAGOFF, TAG, TAB
        defw keyword_table_U      ; USING, UPPER$, UNT
        defw keyword_table_V      ; VPOS, VAL
        defw keyword_table_W      ; WRITE, WINDOW, WIDTH, WHILE, WEND, WAIT
        defw keyword_table_X      ; XPOS, XOR
        defw keyword_table_Y      ; YPOS
        defw keyword_table_Z      ; ZONE

;;======================================================================
;; Keyword table
;; list of keyword as text followed by keyword byte (token?)
;; end of list signalled with a 0 byte
;
;; - BASIC keyword stored excluding initial letter
;; e.g. "ZONE" is stored as "ONE"
;; - BASIC keyword stored with bit 7 of last letter of keyword set.
;; e.g. "ON","E"+$80 for ZONE
;; - keyword followed by keyword byte (token?)

;;=keyword table Z
keyword_table_Z:  ; 1.1: &E44C

        defb "ON","E"+$80,$da     ; ZONE
        defb 0

;;=keyword table Y
keyword_table_Y:  ; 1.1: &E451

        defb "PO","S"+$80,$48     ; YPOS
        defb 0

;;=keyword table X
keyword_table_X:  ; 1.1: &E456

        defb "PO","S"+$80,$47     ; XPOS
        defb "O","R"+$80,$fd      ; XOR
        defb 0

;;=keyword table W
keyword_table_W:  ; 1.1: &E45E

        defb "RIT","E"+$80,$d9    ; WRITE
        defb "INDO","W"+$80,$d8   ; WINDOW
        defb "IDT","H"+$80,$d7    ; WIDTH
        defb "HIL","E"+$80,$d6    ; WHILE
        defb "EN","D"+$80,$d5     ; WEND
        defb "AI","T"+$80,$d4     ; WAIT
        defb 0

;;=keyword table V
keyword_table_V:  ; 1.1: &E47C

        defb "PO","S"+$80,$7f     ; VPOS
        defb "A","L"+$80,$1d      ; VAL
        defb 0

;;=keyword table U
keyword_table_U:  ; 1.1: &E484

        defb "SIN","G"+$80,$ed    ; USING
        defb "PPER","$"+$80,$1c   ; UPPER$
        defb "N","T"+$80,$1b      ; UNT
        defb 0

;;=keyword table T
keyword_table_T:  ; 1.1: &E493

        defb "RO","N"+$80,$d3     ; TRON
        defb "ROF","F"+$80,$d2    ; TROFF
        defb "O"+$80,$ec          ; TO
        defb "IM","E"+$80,$46     ; TIME
        defb "HE","N"+$80,$eb     ; THEN
        defb "EST","R"+$80,$7d    ; TESTR
        defb "ES","T"+$80,$7c     ; TEST
        defb "A","N"+$80,$1a      ; TAN
        defb "AGOF","F"+$80,$d1   ; TAFOFF
        defb "A","G"+$80,$d0      ; TAG
        defb "A","B"+$80,$ea      ; TAB
        defb 0

;;=keyword table S
keyword_table_S:  ; 1.1: &E4BF

        defb "YMBO","L"+$80,$cf   ; SYMBOL
        defb "WA","P"+$80,$e7     ; SWAP
        defb "TRING","$"+$80,$7b  ; STRING$
        defb "TR","$"+$80,$19     ; STR$
        defb "TO","P"+$80,$ce     ; STOP
        defb "TE","P"+$80,$e6     ; STEP
        defb "Q","R"+$80,$18      ; SQR
        defb "Q"+$80,$17          ; SQ
        defb "PEE","D"+$80,$cd    ; SPEED
        defb "P","C"+$80,$e5      ; SPC
        defb "PACE","$"+$80,$16   ; SPACE$
        defb "OUN","D"+$80,$cc    ; SOUND
        defb "I","N"+$80,$15      ; SIN
        defb "G","N"+$80,$14      ; SGN
        defb "AV","E"+$80,$cb     ; SAVE
        defb 0

;;=keyword table R
keyword_table_R:  ; 1.1: &E4FF

        defb "U","N"+$80,$ca      ; RUN
        defb "OUN","D"+$80,$7a    ; ROUND
        defb "N","D"+$80,$45      ; RND
        defb "IGHT","$"+$80,$79   ; RIGHT$
        defb "ETUR","N"+$80,$c9   ; RETURN
        defb "ESUM","E"+$80,$c8   ; RESUME
        defb "ESTOR","E"+$80,$c7  ; RESTORE
        defb "ENU","M"+$80,$c6    ; RENUM
        defb "EMAI","N"+$80,$13   ; REMAIN
        defb "E","M"+$80,$c5      ; REM
        defb "ELEAS","E"+$80,$c4  ; RELEASE
        defb "EA","D"+$80,$c3     ; READ
        defb "ANDOMIZ","E"+$80,$c2; RANDOMIZE
        defb "A","D"+$80,$c1      ; RAD
        defb 0

;;=keyword table Q
keyword_table_Q:  ; 1.1: &E549

        defb 0

;;=keyword table P
keyword_table_P:  ; 1.1: &E54A

        defb "RIN","T"+$80,$bf    ; PRINT
        defb "O","S"+$80,$78      ; POS
        defb "OK","E"+$80,$be     ; POKE
        defb "LOT","R"+$80,$bd    ; PLOTR
        defb "LO","T"+$80,$bc     ; PLOT
        defb "I"+$80,$44          ; PI
        defb "E","N"+$80,$bb      ; PEN
        defb "EE","K"+$80,$12     ; PEEK
        defb "APE","R"+$80,$ba    ; PAPER
        defb 0

;;=keyword table O
keyword_table_O:  ; 1.1: &E56E

        defb "U","T"+$80,$b9      ; OUT
        defb "RIGI","N"+$80,$b8   ; ORIGIN
        defb "R"+$80,$fc          ; OR
        defb "PENOU","T"+$80,$b7  ; OPENOUT
        defb "PENI","N"+$80,$b6   ; OPENIN
        defb "N S","Q"+$80,$b5    ; ON SQ
        defb "N ERROR GO",$09,"TO ","0"+$80,$b4; ON ERROR GOTO 0, ON ERROR GO TO 0 (but not ON ERROR GOTO/GO TO [n])
        defb "N BREA","K"+$80,$b3 ; ON BREAK
        defb "N"+$80,$b2          ; ON (and ON ERROR GOTO, ON ERROR GO TO)
        defb 0

;;=keyword table N
keyword_table_N:  ; 1.1: &E5A6

        defb "O","T"+$80,$fe      ; NOT
        defb "E","W"+$80,$b1      ; NEW
        defb "EX","T"+$80,$b0     ; NEXT
        defb 0

;;=keyword table M
keyword_table_M:  ; 1.1: &E5B1

        defb "OVE","R"+$80,$af    ; MOVER
        defb "OV","E"+$80,$ae     ; MOVE
        defb "OD","E"+$80,$ad     ; MODE
        defb "O","D"+$80,$fb      ; MOD
        defb "I","N"+$80,$77      ; MIN
        defb "ID","$"+$80,$ac     ; MID$
        defb "ERG","E"+$80,$ab    ; MERGE
        defb "EMOR","Y"+$80,$aa   ; MEMORY
        defb "A","X"+$80,$76      ; MAX
        defb "AS","K"+$80,$df     ; MASK
        defb 0

;;=keyword table L
keyword_table_L:  ; 1.1: &E5DB

        defb "OWER","$"+$80,$11   ; LOWER$
        defb "OG1","0"+$80,$10    ; LOG10
        defb "O","G"+$80,$0f      ; LOG
        defb "OCAT","E"+$80,$a9   ; LOCATE
        defb "OA","D"+$80,$a8     ; LOAD
        defb "IS","T"+$80,$a7     ; LIST
        defb "IN","E"+$80,$a6     ; LINE
        defb "E","T"+$80,$a5      ; LET
        defb "E","N"+$80,$0e      ; LEN
        defb "EFT","$"+$80,$75    ; LEFT$
        defb 0

;;=keyword table K
keyword_table_K:  ; 1.1: &E607

        defb "E","Y"+$80,$a4      ; KEY
        defb 0

;;=keyword table J
keyword_table_J:  ; 1.1: &E60B

        defb "O","Y"+$80,$0d      ; JOY
        defb 0

;;=keyword table I
keyword_table_I:  ; 1.1: &E60F

        defb "N","T"+$80,$0c      ; INT
        defb "NST","R"+$80,$74    ; INSTR
        defb "NPU","T"+$80,$a3    ; INPUT
        defb "N","P"+$80,$0b      ; INP
        defb "NKEY","$"+$80,$43   ; INKEY$
        defb "NKE","Y"+$80,$0a    ; INKEY
        defb "N","K"+$80,$a2      ; INK
        defb "F"+$80,$a1          ; IF
        defb 0

;;=keyword table H
keyword_table_H:  ; 1.1: &E630

        defb "IME","M"+$80,$42    ; HIMEM
        defb "EX","$"+$80,$73     ; HEX$
        defb 0

;;=keyword table G
keyword_table_G:  ; 1.1: &E63A

        defb "RAPHIC","S"+$80,$de ; GRAPHICS
        defb "O",$09,"T","O"+$80,$a0;GO TO, GOTO
        defb "O",$09,"SU","B"+$80,$9f;GO SUB, GOSUB
        defb 0

;;=keyword table F
keyword_table_F:  ; 1.1: &E64E

        defb "R","E"+$80,$09      ; FRE
        defb "RAM","E"+$80,$e0    ; FRAME
        defb "O","R"+$80,$9e      ; FOR
        defb "N"+$80,$e4          ; FN
        defb "I","X"+$80,$08      ; FIX
        defb "IL","L"+$80,$dd     ; FILL
        defb 0

;;=keyword table E
keyword_table_E:  ; 1.1: &E663

        defb "X","P"+$80,$07      ; EXP
        defb "VER","Y"+$80,$9d    ; EVERY
        defb "RRO","R"+$80,$9c    ; ERROR
        defb "R","R"+$80,$41      ; ERR
        defb "R","L"+$80,$e3      ; ERL
        defb "RAS","E"+$80,$9b    ; ERASE
        defb "O","F"+$80,$40      ; EOF
        defb "N","V"+$80,$9a      ; ENV
        defb "N","T"+$80,$99      ; ENT
        defb "N","D"+$80,$98      ; END
        defb "LS","E"+$80,$97     ; ELSE
        defb "I"+$80,$dc          ; EI
        defb "DI","T"+$80,$96     ; EDIT
        defb 0

;;=keyword table D
keyword_table_D:  ; 1.1: &E692

        defb "RAW","R"+$80,$95    ; DRAWR
        defb "RA","W"+$80,$94     ; DRAW
        defb "I","M"+$80,$93      ; DIM
        defb "I"+$80,$db          ; DI
        defb "ER","R"+$80,$49     ; DERR
        defb "ELET","E"+$80,$92   ; DELETE
        defb "E","G"+$80,$91      ; DEG
        defb "EFST","R"+$80,$90   ; DEFSTR
        defb "EFREA","L"+$80,$8f  ; DEFREAL
        defb "EFIN","T"+$80,$8e   ; DEFINT
        defb "E","F"+$80,$8d      ; DEF
        defb "EC","$"+$80,$72     ; DEC$
        defb "AT","A"+$80,$8c     ; DATA
        defb 0

;;=keyword table C
keyword_table_C:  ; 1.1: &E6CC

        defb "URSO","R"+$80,$e1   ; CURSOR
        defb "REA","L"+$80,$06    ; CREAL
        defb "O","S"+$80,$05      ; COS
        defb "OPYCHR","$"+$80,$7e ; COPYCHR$
        defb "ON","T"+$80,$8b     ; CONT
        defb "L","S"+$80,$8a      ; CLS
        defb "LOSEOU","T"+$80,$89 ; CLOSEOUT
        defb "LOSEI","N"+$80,$88  ; CLOSEIN
        defb "L","G"+$80,$87      ; CLG
        defb "LEA","R"+$80,$86    ; CLEAR
        defb "IN","T"+$80,$04     ; CINT
        defb "HR","$"+$80,$03     ; CHR$
        defb "HAI","N"+$80,$85    ; CHAIN
        defb "A","T"+$80,$84      ; CAT
        defb "AL","L"+$80,$83     ; CALL
        defb 0

;;=keyword table B
keyword_table_B:  ; 1.1: &E715

        defb "ORDE","R"+$80,$82   ; BORDER
        defb "IN","$"+$80,$71     ; BIN$
        defb 0

;;=keyword table A
keyword_table_A:  ; 1.1: &E720

        defb "UT","O"+$80,$81     ; AUTO
        defb "T","N"+$80,$02      ; ATN
        defb "S","C"+$80,$01      ; ASC
        defb "N","D"+$80,$fa      ; AND
        defb "FTE","R"+$80,$80    ; AFTER
        defb "B","S"+$80,$00      ; ABS
        defb 0

;;=symbols table
symbols_table:  ; 1.1: &E736

        defb "^"+$80,$f8
        defb $5c+$80,$f9          ; "\"
        defb ">",$09,"="+$80,$f0
        defb "= ",">"+$80,$f0
        defb ">"+$80,$ee
        defb "<",$09,">"+$80,$f2
        defb "<",$09,"="+$80,$f3
        defb "= ","<"+$80,$f3
        defb "="+$80,$ef
        defb "<"+$80,$f1
        defb "/"+$80,$f7
        defb ":"+$80,$01
        defb "*"+$80,$f6
        defb "-"+$80,$f5
        defb "+"+$80,$f4
        defb "'"+$80,$c0
        defb 0
