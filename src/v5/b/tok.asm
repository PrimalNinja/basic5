;; tok.asm - the tokeniser (a typed line to tokens) and its reverse (a line back to text).

;;=tokenise line
;INBUF (a typed line): into TOKBUF. C: it started with a line number (DE = it, 1-65535),
;BC = the tokens' length with their 0. NC: a direct command (in TOKBUF).
tokenise_line:
        ld      hl,INBUF
        call    skipsp
        ld      de,0
        call    is_digit
        jr      nc,_tok_direct
        ld      de,0                    ;the line number
_tok_linenum:
        ld      a,(hl)
        call    is_digit
        jr      nc,_tok_linenum_end
        push    hl
        ex      de,hl                   ;DE*10 + digit
        ld      b,h
        ld      c,l
        add     hl,hl
        jr      c,_tok_bad_line
        add     hl,hl
        jr      c,_tok_bad_line
        add     hl,bc
        jr      c,_tok_bad_line
        add     hl,hl
        jr      c,_tok_bad_line
        sub     '0'
        ld      c,a
        ld      b,0
        add     hl,bc
        jr      c,_tok_bad_line
        ex      de,hl
        pop     hl
        inc     hl
        jr      _tok_linenum
_tok_bad_line:
        ld      a,E_LINE
        jp      error
_tok_linenum_end:
        ld      a,d
        or      e
        jr      z,_tok_bad_line
        ld      a,(hl)
        cp      ' '
        jr      nz,_tok_numbered
        inc     hl                      ;(one space after the number: LIST puts it back)
_tok_numbered:
        push    de
        call    tokenise_text
        pop     de
        scf
        ret
_tok_direct:
        call    tokenise_text
        or      a
        ret

;;=tokenise text
;HL = text: its tokens into TOKBUF (with a 0 after). BC = their length with the 0.
tokenise_text:
        ld      de,TOKBUF
        xor     a
        ld      (tok_state),a           ;1: line numbers come next
        ld      a,1
        ld      (tok_stmt),a            ;1: a statement starts here
_tt_loop:
        push    hl                      ;(room left: at most TOKBUF_LEN-8)
        ld      hl,TOKBUF+TOKBUF_LEN-8
        or      a
        sbc     hl,de
        pop     hl
        ld      a,E_LINE_LONG
        jp      c,error
        ld      a,(hl)
        or      a
        jr      z,_tt_end
        cp      ' '
        jr      z,_tt_copy_keep         ;(spaces kept, the state kept)
        call    is_letter
        jp      c,_tt_word
        call    is_digit
        jp      c,_tt_number
        cp      '.'
        jr      nz,_tt_not_point
        inc     hl                      ;.5: a number if a digit follows
        ld      a,(hl)
        dec     hl
        call    is_digit
        jp      c,_tt_number
        ld      a,'.'
_tt_not_point:
        cp      '&'
        jp      z,_tt_amp
        cp      '"'
        jp      z,_tt_string
        cp      ':'
        jr      z,_tt_colon
        cp      '?'
        jr      z,_tt_print
        cp      $27                     ;' (a comment)
        jp      z,_tt_quote_rem
        cp      '|'
        jp      z,_tt_bar
        cp      '>'
        jr      z,_tt_gt
        cp      '<'
        jp      z,_tt_lt
        cp      '='
        jp      z,_tt_eq
        push    hl
        ld      hl,tt_ops               ;+ - * / ^ \
        ld      bc,6
        cpir
        pop     hl
        jr      nz,_tt_other
        ld      a,$f4                   ;the token: &F4 + the characters cpir had left
        add     a,c
        jr      _tt_put_tok
_tt_other:
        ld      c,a
        ld      a,(tok_state)           ;(',' and '-' keep a line number list going)
        or      a
        jr      z,_tt_copy
        ld      a,c
        cp      ','
        jr      z,_tt_copy_keep
        xor     a
        ld      (tok_state),a
_tt_copy:
        ld      a,(hl)
        cp      '('
        jr      z,_tt_copy_keep
        xor     a
        ld      (tok_stmt),a
_tt_copy_keep:
        ld      a,(hl)
        ld      (de),a
        inc     de
        inc     hl
        jp      _tt_loop
_tt_end:
        ld      (de),a
        inc     de
        ex      de,hl
        ld      de,TOKBUF
        or      a
        sbc     hl,de
        ld      b,h
        ld      c,l
        ret
_tt_colon:
        ld      a,1
        ld      (tok_stmt),a
        xor     a
        ld      (tok_state),a
        ld      a,$01
        ld      (de),a
        inc     de
        inc     hl
        jp      _tt_loop
_tt_print:                              ;? is PRINT (and a space after it, so it lists as PRINT x)
        ld      a,$bf
        ld      (de),a
        inc     de
        inc     hl
        ld      a,(hl)
        cp      ' '
        jp      z,_tt_loop
        ld      a,' '
        ld      (de),a
        inc     de
        jp      _tt_loop
_tt_put_tok:                            ;A = an operator's token (HL on the operator)
        inc     hl
_tt_put_op:
        ld      (de),a
        inc     de
        ld      c,a
        xor     a
        ld      (tok_stmt),a
        ld      a,c
        cp      $f5                     ;'-' keeps a line number range going
        jp      z,_tt_loop
        xor     a
        ld      (tok_state),a
        jp      _tt_loop
_tt_gt:                                 ;> >= >
        inc     hl
        ld      a,(hl)
        cp      '='
        ld      a,$ee
        jr      nz,_tt_put_op
        inc     hl
        ld      a,$f0
        jr      _tt_put_op
_tt_lt:                                 ;< <= <>
        inc     hl
        ld      a,(hl)
        cp      '='
        jr      z,_tt_le
        cp      '>'
        ld      a,$f1
        jr      nz,_tt_put_op
        inc     hl
        ld      a,$f2
        jr      _tt_put_op
_tt_le:
        inc     hl
        ld      a,$f3
        jr      _tt_put_op
_tt_eq:                                 ;= => =<
        inc     hl
        ld      a,(hl)
        cp      '>'
        jr      z,_tt_ge2
        cp      '<'
        ld      a,$ef
        jr      nz,_tt_put_op
        inc     hl
        ld      a,$f3
        jr      _tt_put_op
_tt_ge2:
        inc     hl
        ld      a,$f0
        jr      _tt_put_op

tt_ops: defb    $5c,"^/*-+"             ;(\ ^ / * - +: the count cpir leaves gives the token)

;;--------------------------------------------------------------------- keywords and names
_tt_word:
        call    match_keyword           ;C: A = the token, B = 1 for &FF, HL past it
        call    nc,tt_abbrev            ;(or an abbreviation: P. for PRINT)
        jp      nc,_tt_name
_tt_keyword_tok:
        ld      c,a
        ld      a,b
        or      a
        jr      z,_tt_kw_plain
        dec     a                       ;its prefix: &FF a function, &E9 the second set of statements
        ld      a,$ff
        jr      z,_tt_kw_pre
        ld      a,$e9
_tt_kw_pre:
        ld      (de),a
        inc     de
        ld      a,c
        ld      (de),a
        inc     de
        xor     a
        ld      (tok_stmt),a
        ld      (tok_state),a
        jp      _tt_loop
_tt_kw_plain:
        ld      a,c
        cp      $97                     ;ELSE: always after a ':'
        jr      z,_tt_kw_colon
        cp      $c5                     ;REM
        jr      z,_tt_rem
        ld      (de),a
        inc     de
        cp      $8c                     ;DATA
        jr      z,_tt_data
        ld      b,a                     ;line numbers follow these
        xor     a
        ld      (tok_stmt),a
        push    hl
        ld      hl,tt_line_kws
        ld      a,b
        ld      bc,tt_line_kws_end-tt_line_kws
        cpir
        pop     hl
        ld      a,0
        jr      nz,_tt_kw_state
        inc     a
_tt_kw_state:
        ld      (tok_state),a
        jp      _tt_loop
_tt_kw_colon:
        call    _tt_put_colon
        ld      a,$97
        ld      (de),a
        inc     de
        ld      a,1
        ld      (tok_state),a
        ld      (tok_stmt),a            ;(a statement can follow ELSE)
        jp      _tt_loop
_tt_put_colon:                          ;a ':' unless one is just before
        ld      a,(tok_stmt)
        or      a
        ret     nz
        dec     de                      ;(a space before it may separate it: still needs one)
        ld      a,(de)
        inc     de
        cp      $01
        ret     z
        ld      a,$01
        ld      (de),a
        inc     de
        ret

tt_line_kws:
        defb    $a0,$9f,$eb,$c7,$ca,$c8,$a7,$92,$81,$96,$c6
tt_line_kws_end:                        ;GOTO GOSUB THEN RESTORE RUN RESUME LIST DELETE AUTO EDIT RENUM

_tt_quote_rem:                          ;' : the rest of the line as it is
        call    _tt_put_colon
        ld      a,$c0
        inc     hl
        jr      _tt_rem_text
_tt_rem:
        ld      a,$c5
_tt_rem_text:
        ld      (de),a
        inc     de
_tt_rem_copy:
        ld      a,(hl)
        or      a
        jp      z,_tt_end
        ld      (de),a
        inc     de
        inc     hl
        jr      _tt_rem_copy

_tt_data:                               ;DATA: as it is up to a ':' outside quotes...
        call    tt_data_word            ;...unless one of DATA's own commands follows
        jr      nz,_tt_data_items
        xor     a                       ;(then the rest is a statement: tokenised)
        ld      (tok_stmt),a
        ld      (tok_state),a
        jp      _tt_loop
_tt_data_items:
        ld      c,0                     ;in quotes
_tt_data_copy:
        ld      a,(hl)
        or      a
        jp      z,_tt_end
        cp      '"'
        jr      nz,_tt_data_nq
        ld      a,c
        xor     1
        ld      c,a
        ld      a,'"'
        jr      _tt_data_put
_tt_data_nq:
        cp      ':'
        jr      nz,_tt_data_put
        bit     0,c
        jp      z,_tt_loop              ;(the ':' is tokenised as usual)
_tt_data_put:
        ld      (de),a
        inc     de
        inc     hl
        jr      _tt_data_copy

;;=tt data word
;HL at the text after DATA: Z if (spaces passed) it starts with one of DATA's own commands
;(CLEAR LOAD SAVE DELETE COPY RENAME READ WRITE FETCH FIND NEXT, any case, a whole word). HL kept.
tt_data_word:
        push    de
        push    hl
        ld      de,tt_data_words
_tdw_word:
        pop     hl
        push    hl
_tdw_sp:
        ld      a,(hl)
        cp      ' '
        jr      nz,_tdw_cmp
        inc     hl
        jr      _tdw_sp
_tdw_cmp:
        ld      a,(de)
        or      a
        jr      z,_tdw_no               ;(the list's end)
_tdw_char:
        ld      a,(hl)
        cp      'a'
        jr      c,_tdw_up
        cp      'z'+1
        jr      nc,_tdw_up
        sub     $20
_tdw_up:
        ld      c,a
        ld      a,(de)
        and     $7f
        cp      c
        jr      nz,_tdw_skip
        ld      a,(de)
        inc     de
        inc     hl
        rla
        jr      nc,_tdw_char
        ld      a,(hl)                  ;the word's end: a whole word?
        call    tt_alnum
        jr      nc,_tdw_yes
        jr      _tdw_word
_tdw_skip:                              ;on to the next word in the list
        ld      a,(de)
        inc     de
        rla
        jr      nc,_tdw_skip
        jr      _tdw_word
_tdw_yes:
        xor     a                       ;Z
        jr      _tdw_end
_tdw_no:
        or      1                       ;NZ
_tdw_end:
        pop     hl
        pop     de
        ret
tt_data_words:
        defb    "CLEA","R"+$80,"LOA","D"+$80,"SAV","E"+$80,"DELET","E"+$80
        defb    "COP","Y"+$80,"RENAM","E"+$80,"REA","D"+$80,"WRIT","E"+$80
        defb    "FETC","H"+$80,"FIN","D"+$80,"NEX","T"+$80,0

;;=tt alnum
;C if A is a letter or a digit.
tt_alnum:
        cp      '0'
        ccf
        ret     nc
        cp      '9'+1
        ret     c
        and     $df
        cp      'A'
        ccf
        ret     nc
        cp      'Z'+1
        ret

_tt_name:                               ;a variable: type, 2 bytes of cache, name
        push    de
        inc     de
        xor     a
        ld      (de),a
        inc     de
        ld      (de),a
        inc     de
_tt_name_copy:
        ld      a,(hl)
        call    is_letter
        jr      c,_tt_name_char
        call    is_digit
        jr      c,_tt_name_char
        cp      '.'                     ;(BASIC 1.1 allows . in a name)
        jr      nz,_tt_name_end
_tt_name_char:
        ld      (de),a
        inc     de
        inc     hl
        jr      _tt_name_copy
_tt_name_end:
        dec     de                      ;the last character gets bit 7
        ex      de,hl
        set     7,(hl)
        ex      de,hl
        inc     de
        ld      c,$0d                   ;the type from its suffix
        cp      '%'
        jr      nz,_tt_name_s
        ld      c,$02
        jr      _tt_name_suffix
_tt_name_s:
        cp      '$'
        jr      nz,_tt_name_r
        ld      c,$03
        jr      _tt_name_suffix
_tt_name_r:
        cp      '!'
        jr      nz,_tt_name_type
        ld      c,$04
_tt_name_suffix:
        inc     hl
_tt_name_type:
        ex      (sp),hl
        ld      (hl),c
        pop     hl
        xor     a
        ld      (tok_stmt),a
        ld      (tok_state),a
        jp      _tt_loop

;;=match keyword
;HL at a letter: C if a keyword starts here (A = its token, B = 1 if it's an &FF one, 2 an &E9 one), HL
;after it. Not if a letter or digit follows a keyword that ends in one (except FN).
match_keyword:
        ld      a,(hl)
        and     $df
        sub     'A'
        add     a,a
        push    de
        ld      e,a
        ld      d,0
        push    hl
        ld      hl,kw_by_letter
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)                  ;DE = the letter's list
        pop     hl
_mk_entry:
        ld      a,(de)
        or      a
        jr      z,_mk_none
        push    hl
        inc     hl                      ;(the first letter matched)
        cp      $80
        jr      z,_mk_matched           ;a one-letter keyword
_mk_char:
        ld      a,(hl)
        call    upper_case
        ld      c,a
        ld      a,(de)
        and     $7f
        cp      c
        jr      nz,_mk_no
        ld      a,(de)
        inc     de
        inc     hl
        bit     7,a
        jr      z,_mk_char
        dec     de
_mk_matched:                            ;DE at the name's last byte; HL after the keyword
        ld      a,(de)
        and     $7f
        ld      c,a                     ;its last character
        inc     de
        ld      a,(de)
        ld      b,a                     ;flags
        inc     de
        ld      a,(de)                  ;token
        push    af
        ld      a,c
        call    is_letter
        jr      c,_mk_check
        call    is_digit
        jr      nc,_mk_yes
_mk_check:                              ;a letter or digit may not follow
        pop     af
        push    af
        cp      $e4                     ;(FN may)
        jr      z,_mk_yes
        ld      a,(hl)
        call    is_letter
        jr      c,_mk_reject
        call    is_digit
        jr      c,_mk_reject
_mk_yes:
        pop     af
        pop     de                      ;(the start)
        pop     de
        scf
        ret
_mk_reject:
        pop     af
        pop     hl
        inc     de                      ;the next entry
        jr      _mk_entry
_mk_no:                                 ;on to the next entry: past this one's name, flags, token
        ld      a,(de)
        inc     de
        bit     7,a
        jr      z,_mk_no
        inc     de
        inc     de
        pop     hl
        jr      _mk_entry
_mk_none:
        pop     de
        or      a
        ret

;;=tt abbrev
;HL at a word that isn't a keyword: C if it's a keyword's abbreviation (A = the token, B = 1 for
;&FF, HL on the '.', made a space): its first letters and a '.', with no letter after it (P. "hi" is
;PRINT "hi", L. is LIST, G.30 is GOTO 30; A.B stays a name, as BASIC 1.1 has it). The keyword: the first in
;tt_abbr that starts with the letters, else the first statement that does, else the first
;function (in token order). NC (HL as it was) if it isn't one.
tt_abbrev:
        push    de                      ;(the tokeniser's output: kept)
        call    _ta_go
        pop     de
        ret     nc
        dec     hl                      ;the '.' becomes a space, read next: the keyword is listed
        ld      (hl),' '                ;with a space after it (G.30 is GOTO 30, not GOTO30, which
        ret                             ;would be a variable if it were typed in again)
_ta_go:
        push    hl
        ld      c,0
_ta_len:
        ld      a,(hl)
        call    is_letter
        jr      nc,_ta_lend
        inc     hl
        inc     c
        jr      _ta_len
_ta_lend:
        cp      '.'
        jr      nz,_ta_no
        inc     hl
        ld      a,(hl)
        call    is_letter
        jr      c,_ta_no
        ex      (sp),hl                 ;HL = the word; stack: past the '.'
        push    hl                      ;the common ones first
        ld      hl,tt_abbr
_ta_pri:
        ld      a,(hl)
        or      a
        jr      z,_ta_pri_none
        inc     hl
        push    hl
        ld      b,0
        call    _ta_entry               ;DE = its entry's name
        pop     hl
        ex      (sp),hl
        call    _ta_cmp
        ex      (sp),hl
        jr      nc,_ta_pri
        dec     hl                      ;(HL in tt_abbr: its token)
        ld      a,(hl)
        pop     hl                      ;(the word)
        ld      b,0
        jr      _ta_yes
_ta_pri_none:
        pop     hl                      ;the word
        ld      b,0                     ;any statement, then any function
        call    _ta_scan
        jr      c,_ta_yes
        ld      b,1
        call    _ta_scan
        jr      c,_ta_yes
        ld      b,2                     ;(then the second set's)
        call    _ta_scan
        jr      c,_ta_yes
_ta_no:
        pop     hl
        or      a
        ret
_ta_yes:                                ;A = the token, B its flags
        pop     hl                      ;(past the '.')
        scf
        ret
;(A = a token, B its flags: DE = its name in kw_by_token)
_ta_entry:
        ld      c,a
        ld      de,kw_by_token
_tae_next:
        ld      a,(de)
        inc     de
        cp      c
        jr      nz,_tae_skip
        ld      a,(de)
        cp      b
        jr      nz,_tae_skip
        inc     de
        ret
_tae_skip:
        inc     de
_tae_name:
        ld      a,(de)
        inc     de
        bit     7,a
        jr      z,_tae_name
        jr      _tae_next
;(HL at the word, B the flags wanted: C if a keyword of those starts with it: A = its token)
_ta_scan:
        ld      de,kw_by_token
_tas_next:
        ld      a,(de)                  ;token
        inc     de
        ld      c,a
        ld      a,(de)                  ;flags
        inc     de
        cp      $ff
        ret     z                       ;(the end: NC)
        cp      b
        jr      nz,_tas_skip
        push    bc
        push    de
        call    _ta_cmp
        pop     de
        pop     bc
        ld      a,c
        ret     c
_tas_skip:
        ld      a,(de)
        inc     de
        bit     7,a
        jr      z,_tas_skip
        jr      _tas_next
;(HL at the word, DE at a keyword's name: C if the word's letters start the name. HL, BC kept)
_ta_cmp:
        push    hl
        push    bc
_tac_char:
        ld      a,(hl)
        call    upper_case
        ld      c,a
        ld      a,(de)
        and     $7f
        cp      c
        jr      nz,_tac_no
        inc     hl
        ld      a,(hl)
        call    is_letter
        jr      nc,_tac_yes             ;(the word's letters all matched)
        ld      a,(de)
        inc     de
        bit     7,a
        jr      z,_tac_char             ;(the name's still going)
_tac_no:
        pop     bc
        pop     hl
        or      a
        ret
_tac_yes:
        pop     bc
        pop     hl
        scf
        ret

tt_abbr:                                ;the common ones first (their tokens)
        defb    $bf,$a7,$a0,$9f,$ca,$a3,$a8,$cb ;PRINT LIST GOTO GOSUB RUN INPUT LOAD SAVE
        defb    $b0,$c9,$c6,$92,$98,$96,$8a,$ad ;NEXT RETURN RENUM DELETE END EDIT CLS MODE
        defb    $a9,$a2,$ba,$bb,$82,$84,$8c,$c3 ;LOCATE INK PAPER PEN BORDER CAT DATA READ
        defb    $c7,$9e,$eb,$97,$ce,$8b,$93,$be ;RESTORE FOR THEN ELSE STOP CONT DIM POKE
        defb    $83,$81,$b1,$cc,$94,$ae,$bc,$d8 ;CALL AUTO NEW SOUND DRAW MOVE PLOT WINDOW
        defb    $d6,$d5,$ab,$85,$e8,$de,$aa,0   ;WHILE WEND MERGE CHAIN SPRITE GRAPHICS MEMORY

;;--------------------------------------------------------------------- numbers and strings
_tt_number:
        ld      a,(tok_state)
        or      a
        jr      nz,_tt_linenum_ref
_tt_number_plain:
        push    de
        call    parse_number            ;FAC (a number)
        pop     de
        xor     a
        ld      (tok_stmt),a
        ld      a,(fac_t)
        cp      T_INT
        jr      nz,_tt_real
        push    hl
        ld      hl,(fac)
        ld      a,h
        or      a
        jr      nz,_tt_word_int
        ld      a,l
        cp      10
        jr      nc,_tt_byte_int
        add     a,$0e
        ld      (de),a
        inc     de
        pop     hl
        jp      _tt_loop
_tt_byte_int:
        ld      a,$19
        ld      (de),a
        inc     de
        ld      a,l
        ld      (de),a
        inc     de
        pop     hl
        jp      _tt_loop
_tt_word_int:
        ld      a,$1a
_tt_word_out:                           ;A = the token, HL = the value (on the stack: text)
        ld      (de),a
        inc     de
        ld      a,l
        ld      (de),a
        inc     de
        ld      a,h
        ld      (de),a
        inc     de
        pop     hl
        jp      _tt_loop
_tt_real:
        ld      a,$1f
        ld      (de),a
        inc     de
        push    hl
        ld      hl,fac
        ld      bc,5
        ldir
        pop     hl
        jp      _tt_loop
_tt_linenum_ref:                        ;a line number (GOTO 100...)
        ld      a,(hl)
        cp      '.'
        jr      z,_tt_number_plain
        push    de
        ld      de,0
_tt_lr_digit:
        ld      a,(hl)
        call    is_digit
        jr      nc,_tt_lr_end
        push    hl
        ex      de,hl
        ld      b,h
        ld      c,l
        add     hl,hl
        add     hl,hl
        add     hl,bc
        add     hl,hl
        sub     '0'
        ld      c,a
        ld      b,0
        add     hl,bc
        ex      de,hl
        pop     hl
        inc     hl
        jr      _tt_lr_digit
_tt_lr_end:
        ex      de,hl                   ;HL = the number
        ex      (sp),hl                 ;HL = out; stack: number... (swap them)
        ex      de,hl                   ;DE = out, HL = text
        ex      (sp),hl                 ;HL = number, stack: text
        ld      a,$1e
        jr      _tt_word_out

_tt_amp:                                ;&hex &Hhex &Xbinary
        push    de
        call    parse_amp
        pop     de
        jr      nc,_tt_amp_none
        push    hl
        ld      hl,(fac)
        ld      a,(amp_kind)            ;&X: &1B, else &1C
        or      a
        ld      a,$1c
        jr      z,_tt_word_out
        ld      a,$1b
        jr      _tt_word_out
_tt_amp_none:                           ;just a '&'
        ld      a,'&'
        ld      (de),a
        inc     de
        jp      _tt_loop

_tt_string:                             ;"...": as it is
        ld      (de),a
        inc     de
        inc     hl
_tt_string_copy:
        ld      a,(hl)
        or      a
        jp      z,_tt_end
        ld      (de),a
        inc     de
        inc     hl
        cp      '"'
        jr      nz,_tt_string_copy
        xor     a
        ld      (tok_stmt),a
        ld      (tok_state),a           ;(a number after a string isn't a line number: RUN "file",2)
        jp      _tt_loop

_tt_bar:                                ;|name: &7C, 0, the name in upper case (bit 7 on its last)
        ld      (de),a
        inc     de
        xor     a
        ld      (de),a
        inc     de
        inc     hl
        ld      b,0
_tt_bar_copy:
        ld      a,(hl)
        call    is_letter
        jr      c,_tt_bar_char
        call    is_digit
        jr      c,_tt_bar_char
        cp      '.'
        jr      nz,_tt_bar_end
_tt_bar_char:
        call    upper_case
        ld      (de),a
        inc     de
        inc     hl
        inc     b
        jr      _tt_bar_copy
_tt_bar_end:
        ld      a,b
        or      a
        jp      z,syntax_error
        dec     de
        ex      de,hl
        set     7,(hl)
        ex      de,hl
        inc     de
        xor     a
        ld      (tok_stmt),a
        jp      _tt_loop

;;========================================================================== tokens to text
;;=detok line
;HL at a line's start (its length): its text ("n " and the statement text) out to the
;current output (out_char). HL kept.
detok_line:
        push    hl
        call    line_number_at
        ex      de,hl
        call    out_uint
        call    out_space
        pop     hl
        push    hl
        inc     hl
        inc     hl
        inc     hl
        inc     hl
        call    detok_text
        pop     hl
        ret

;;=detok text
;HL at tokens: their text out, up to the 0 that ends them.
detok_text:
        ld      a,(hl)
        or      a
        ret     z
        inc     hl
        cp      $01
        jp      z,_dt_colon
        cp      $02
        jp      c,_dt_raw
        cp      $0e
        jp      c,_dt_var
        cp      $18
        jp      c,_dt_digit
        cp      $19
        jp      z,_dt_byte
        cp      $1a
        jp      z,_dt_word
        cp      $1b
        jp      z,_dt_bin
        cp      $1c
        jp      z,_dt_hex
        cp      $1e
        jp      z,_dt_word
        cp      $1f
        jp      z,_dt_real
        cp      '"'
        jp      z,_dt_string
        cp      '|'
        jp      z,_dt_bar
        cp      $80
        jr      c,_dt_raw
        cp      $ff
        jp      z,_dt_func
        cp      $c0
        jp      z,_dt_quote
        cp      $e9
        jr      z,_dt_ext
        cp      $ee
        jr      c,_dt_kw
        cp      $fa
        jr      nc,_dt_kw
        push    hl                      ;an operator: > = >= < <> <= + - * / ^ \
        sub     $ee
        add     a,a
        ld      e,a
        ld      d,0
        ld      hl,dt_ops
        add     hl,de
        ld      a,(hl)
        call    out_char
        inc     hl
        ld      a,(hl)
        or      a
        call    nz,out_char
        pop     hl
        jp      detok_text
_dt_kw:
        push    af
        call    out_keyword
        pop     af
        cp      $c5                     ;REM and DATA: their text as it is
        jp      z,_dt_rest
        cp      $8c
        jp      z,_dt_data
        jp      detok_text
_dt_ext:                                ;&E9 nn: the second set (nn from &80). A bare &E9 is the
        ld      a,(hl)                  ;old ANIMATE token: SPRITE ANIMATE now
        cp      $80
        jr      c,_dt_old
        inc     hl
        ld      b,2
        call    out_keyword_b
        jp      detok_text
_dt_old:
        ld      a,$e8
        call    out_keyword
        ld      de,_dt_animate
_dt_olds:
        ld      a,(de)
        or      a
        jp      z,detok_text
        inc     de
        push    de
        call    out_char
        pop     de
        jr      _dt_olds
_dt_animate:
        defb    " ANIMATE",0
_dt_raw:
        call    out_char
        jp      detok_text
_dt_colon:
        ld      a,(hl)                  ;(none before ELSE or ')
        cp      $97
        jp      z,detok_text
        cp      $c0
        jp      z,detok_text
        ld      a,':'
        jr      _dt_raw
_dt_var:
        push    af
        inc     hl
        inc     hl
_dt_var_name:
        ld      a,(hl)
        inc     hl
        push    af
        and     $7f
        call    out_char
        pop     af
        bit     7,a
        jr      z,_dt_var_name
        pop     af
        ld      c,'%'
        cp      $02
        jr      z,_dt_var_suffix
        ld      c,'$'
        cp      $03
        jr      z,_dt_var_suffix
        ld      c,'!'
        cp      $04
        jp      nz,detok_text
_dt_var_suffix:
        ld      a,c
        jr      _dt_raw
_dt_digit:
        sub     $0e-'0'
        jr      _dt_raw
_dt_byte:
        ld      e,(hl)
        ld      d,0
        inc     hl
        jr      _dt_uint
_dt_word:
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
_dt_uint:
        push    hl
        ex      de,hl
        call    out_uint
        pop     hl
        jp      detok_text
_dt_bin:
        ld      a,'&'
        call    out_char
        ld      a,'X'
        call    out_char
        ld      c,1
        jr      _dt_radix
_dt_hex:
        ld      a,'&'
        call    out_char
        ld      c,4
_dt_radix:
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        push    hl
        call    out_radix               ;DE in base 2^C
        pop     hl
        jp      detok_text
_dt_real:
        push    hl
        ld      de,fac
        ld      bc,5
        ldir
        ld      a,T_REAL
        ld      (fac_t),a
        call    fac_to_text             ;HL = text, B = length (with a leading space)
        inc     hl
        dec     b
        call    out_bytes
        pop     hl
        ld      bc,5
        add     hl,bc
        jp      detok_text
_dt_string:
        call    out_char
_dt_string_loop:
        ld      a,(hl)
        or      a
        ret     z
        inc     hl
        call    out_char
        cp      '"'
        jr      nz,_dt_string_loop
        jp      detok_text
_dt_bar:
        call    out_char
        inc     hl                      ;(the 0)
_dt_bar_name:
        ld      a,(hl)
        inc     hl
        push    af
        and     $7f
        call    out_char
        pop     af
        bit     7,a
        jr      z,_dt_bar_name
        jp      detok_text
_dt_func:
        ld      a,(hl)
        inc     hl
        ld      b,1
        call    out_keyword_b
        jp      detok_text
_dt_quote:
        ld      a,$27
        call    out_char
_dt_rest:                               ;the rest of the line as it is
        ld      a,(hl)
        or      a
        ret     z
        inc     hl
        call    out_char
        jr      _dt_rest
_dt_data:                               ;DATA's own commands: tokenised
        push    hl
        call    skipsp
        call    data_is_cmd
        pop     hl
        jp      z,detok_text
_dt_data_raw:                           ;up to the statement's end (a ':' is &01 there)
        ld      a,(hl)
        cp      $02
        jp      c,detok_text
        inc     hl
        call    out_char
        jr      _dt_data_raw

dt_ops: defb    ">",0,"=",0,">=","<",0,"<>","<=","+",0,"-",0,"*",0,"/",0,"^",0,$5c,0

;;=out keyword
;A = a token (B = 1: an &FF one): its name out.
out_keyword:
        ld      b,0
out_keyword_b:
        ld      c,a
        push    hl
        ld      hl,kw_by_token
_ok_find:
        ld      a,(hl)
        inc     hl
        ld      d,a                     ;its token
        ld      a,(hl)
        inc     hl
        cp      $ff
        jr      z,_ok_none
        cp      b
        jr      nz,_ok_skip
        ld      a,d
        cp      c
        jr      z,_ok_found
_ok_skip:
        bit     7,(hl)
        inc     hl
        jr      z,_ok_skip
        jr      _ok_find
_ok_found:
        ld      a,(hl)
        inc     hl
        push    af
        and     $7f
        call    out_char
        pop     af
        bit     7,a
        jr      z,_ok_found
        pop     hl
        ret
_ok_none:
        pop     hl
        ld      a,'?'
        jp      out_char

;;=out radix
;DE in base 2^C (C = 1 or 4), upper case, no leading zeros.
out_radix:
        ld      b,0                     ;digits on the stack
        ld      a,c
        cp      1
        ld      c,1
        jr      z,_or_loop
        ld      c,$0f
_or_loop:
        ld      a,e
        and     c
        add     a,'0'
        cp      '9'+1
        jr      c,_or_push
        add     a,'A'-'9'-1
_or_push:
        push    af
        inc     b
        ld      a,c
_or_shift:
        srl     d
        rr      e
        srl     a
        jr      nz,_or_shift
        ld      a,d
        or      e
        jr      nz,_or_loop
_or_out:
        pop     af
        call    out_char
        djnz    _or_out
        ret
