;; input.asm - INPUT, LINE INPUT, READ, RESTORE.

;;========================================================================== READ RESTORE
;;=READ var[, var...]
cmd_read:
        cp      $02
        jp      c,syntax_error
        cp      $0e
        jp      nc,syntax_error
        call    get_var_ref
        push    hl
        push    af
        call    ref_save
        push    de
        push    bc
        ld      (in_type),a
        call    data_item               ;FAC = the next DATA item, as type in_type
        pop     bc
        pop     de
        call    ref_restore
        pop     af
        call    assign
        pop     hl
        call    skipsp
        cp      ','
        ret     nz
        call    nextc
        jr      cmd_read

;;=data item
;The next DATA item into FAC (as in_type). The window's block is kept.
data_item:
        ld      a,(win_blk)
        push    af
        ld      a,(data_pos+1)
        ld      hl,data_pos+2
        or      (hl)
        jr      nz,_di_have
        call    prog_first              ;from the start
        jr      z,_di_out
        inc     hl
        inc     hl
        inc     hl
        inc     hl
        jr      _di_find
_di_have:
        ld      de,data_pos
        call    pos_get
        ld      a,(data_mode)
        or      a
        jr      nz,_di_at               ;in a DATA statement
        call    line_norm               ;(RESTORE n: from a line's start)
        jr      z,_di_out
        inc     hl
        inc     hl
        inc     hl
        inc     hl
_di_find:                               ;on to the next DATA (crossing lines)
        ld      a,(hl)
        or      a
        jr      nz,_di_find_item
        inc     hl
        call    line_norm
        jr      z,_di_out
        inc     hl
        inc     hl
        inc     hl
        inc     hl
        jr      _di_find
_di_find_item:
        call    skip_item
        cp      $8c                     ;DATA
        jr      nz,_di_find
        push    hl                      ;(not one of DATA's commands)
        call    skipsp
        call    data_is_cmd
        pop     hl
        jr      z,_di_find
        jr      _di_item
_di_at:
        call    skipsp
        cp      ','
        jr      nz,_di_find             ;(the DATA statement has ended)
        inc     hl
_di_item:
        ld      a,(in_type)
        call    data_field              ;FAC; HL after it
        ld      a,1
        ld      (data_mode),a
        ld      de,data_pos
        call    pos_put
        pop     af
        jp      sel_blk
_di_out:
        pop     af
        call    sel_blk
        ld      a,E_DATA
        jp      error

;;=data field
;HL at a DATA item (raw text up to ',' or the statement's end): FAC = it as type A.
data_field:
        cp      T_STR
        jr      z,_dfld_str
        call    skipsp
        ld      c,0
        cp      '-'
        jr      nz,_dfld_plus
        inc     c
        jr      _dfld_sign
_dfld_plus:
        cp      '+'
        jr      nz,_dfld_num
_dfld_sign:
        inc     hl
_dfld_num:
        push    bc
        call    parse_number
        pop     bc
        jp      nc,syntax_error
        dec     c
        call    z,fac_negate
        call    skipsp
        cp      ','
        ret     z
        cp      $02
        ret     c
        jp      syntax_error
_dfld_str:
        call    skipsp
        cp      '"'
        jr      nz,_dfld_plain
        call    string_literal
        jp      skipsp
_dfld_plain:
        push    hl
        ld      c,0
        ld      b,0
_dfld_len:
        ld      a,(hl)
        cp      $02
        jr      c,_dfld_end
        cp      ','
        jr      z,_dfld_end
        inc     hl
        inc     c
        cp      ' '
        jr      z,_dfld_len
        ld      b,c
        jr      _dfld_len
_dfld_end:
        ex      (sp),hl
        push    hl
        ld      c,b
        call    new_str
        pop     hl
        ld      a,c
        or      a
        jr      z,_dfld_done
        ld      b,0
        ldir
_dfld_done:
        pop     hl
        ret

;;=RESTORE [line]
cmd_restore:
        call    at_end
        jr      nc,_restore_line
        ld      de,0                    ;(HL is the text: RESTORE:READ goes on)
        ld      (data_pos+1),de
        ret
_restore_line:
        xor     a
        ld      (data_mode),a
        ld      de,data_pos
        jp      line_ref_to_pos

;;========================================================================== DATA's commands
;;=data is cmd
;HL at the first character after DATA (spaces passed), A = it: Z if it's one of DATA's own
;commands (CLEAR LOAD SAVE DELETE COPY RENAME, tokenised: see b/datamem.asm), NZ if it's
;DATA's items. HL kept.
data_is_cmd:
        cp      $86                     ;CLEAR
        ret     z
        cp      $a8                     ;LOAD
        ret     z
        cp      $cb                     ;SAVE
        ret     z
        cp      $92                     ;DELETE
        ret     z
        cp      $c3                     ;READ
        ret     z
        cp      $d9                     ;WRITE
        ret     z
        cp      $b0                     ;NEXT (DATA NEXT / FETCH / FIND: the tables, d/ext.asm)
        ret     z
        push    hl
        ld      de,word_fetch_a
        call    match_word
        pop     hl
        ret     z
        push    hl
        ld      de,word_find_a
        call    match_word
        pop     hl
        ret     z
        push    hl
        ld      de,word_copy_a
        call    match_word
        pop     hl
        ret     z
        push    hl
        ld      de,word_rename_a
        call    match_word
        pop     hl
        ret
word_copy_a:
        defb    "COP","Y"+$80
word_rename_a:
        defb    "RENAM","E"+$80
word_fetch_a:
        defb    "FETC","H"+$80
word_find_a:
        defb    "FIN","D"+$80
word_start:                             ;(GRAPHICS START, in ROM B)
        defb    "STAR","T"+$80
word_help:                              ;(CAT HELP, in ROM B)
        defb    "HEL","P"+$80

;;=match word
;HL at a token, DE = a word in capitals (its last letter with bit 7 set): Z if the token is
;a plain variable name that is that word (any case), HL then after it, skipsp, A = the next
;character. NZ (HL kept) if not.
match_word:
        ld      a,(hl)
        cp      $02
        jr      c,_mw_no
        cp      $0e
        jr      nc,_mw_no
        push    hl
        inc     hl
        inc     hl
        inc     hl                      ;the name
_mw_loop:
        ld      a,(hl)
        and     $7f
        cp      'a'
        jr      c,_mw_upper
        cp      'z'+1
        jr      nc,_mw_upper
        sub     $20
_mw_upper:
        ld      c,a
        ld      a,(de)
        and     $7f
        cp      c
        jr      nz,_mw_pop
        ld      a,(de)
        xor     (hl)
        and     $80                     ;both end here, or neither
        jr      nz,_mw_pop
        bit     7,(hl)
        inc     hl
        inc     de
        jr      z,_mw_loop
        pop     af                      ;(the old HL)
        call    skipsp
        cp      a                       ;Z
        ld      a,(hl)
        ret
_mw_pop:
        pop     hl
_mw_no:
        or      1                       ;NZ
        ret

