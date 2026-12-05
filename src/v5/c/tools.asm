;; tools.asm - BASIC5's own commands (ROM C): FIND, REPLACE, XREF, LMOVE, LCOPY, RSX. Typed as an
;; implied RSX (FIND "x") or with | (ROM B's own_cmd finds the name first); their parameters
;; come as an RSX's do: IX at the last, bar_count of them, a string as its descriptor's address.
;; The program changers (REPLACE, LMOVE, LCOPY) clear the variables, as RENUM does, and all of
;; them end at Ready (as RENUM: they use TOKBUF, which a direct command runs from).

;;=tool cmd
;A = which (own_names' order).
tool_cmd:
        add     a,a
        ld      e,a
        ld      d,0
        ld      hl,_tc_jump
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ex      de,hl
        jp      (hl)
_tc_jump:
        defw    t_find, t_replace, t_xref, t_lmove, t_lcopy, t_rsx

;;=t param
;B = a parameter's number (0 the first): HL = its value (a number, or a string's descriptor's
;address). NC if there's no such parameter.
t_param:
        ld      a,(bar_count)
        dec     a
        sub     b                       ;(the last is at IX+0, the first at IX+2(n-1))
        ret     c
        add     a,a
        push    ix
        pop     hl
        add     a,l
        ld      l,a
        jr      nc,_tp_hl
        inc     h
_tp_hl:
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        scf
        ret

;;=========================================================================== RSX
;;=RSX
;Every ROM fitted (0-15): its number, kind (F foreground, B background, X extension), name,
;version, then its |commands.
t_rsx:
        ld      hl,_tr_stub             ;the reader goes in MOVEBUF (it runs with another ROM in)
        ld      de,TR_STUB
        ld      bc,_tr_stub_end-_tr_stub
        ldir
        call    KL_CURR_SELECTION
        ld      (TR_STUB+_tr_mine-_tr_stub+1),a
        xor     a                       ;ROM 0's header: a slot that shows it again is empty
        ld      hl,$c000
        ld      de,TR_HDR0
        ld      bc,16
        call    TR_STUB
        ld      c,0
_tr_rom:
        push    bc
        ld      a,c
        ld      hl,$c000
        ld      de,TR_HDR
        ld      bc,16
        call    TR_STUB
        pop     bc
        ld      a,c
        or      a
        jr      z,_tr_show
        ld      hl,TR_HDR               ;the same as ROM 0's: nothing there
        ld      de,TR_HDR0
        ld      b,16
_tr_same:
        ld      a,(de)
        cp      (hl)
        jr      nz,_tr_show
        inc     hl
        inc     de
        djnz    _tr_same
        jr      _tr_next
_tr_show:
        ld      a,(TR_HDR)
        and     $7f
        cp      3
        jr      nc,_tr_next             ;(not a ROM)
        push    bc
        call    _tr_one
        pop     bc
_tr_next:
        inc     c
        ld      a,c
        cp      16
        jr      c,_tr_rom
        jp      repl
_tr_one:                                ;C = the ROM: its line, and its names
        push    bc
        ld      h,0
        ld      l,c
        ld      a,c
        cp      10
        call    c,out_space
        call    out_uint
        call    out_space
        ld      a,(TR_HDR)
        and     $7f
        ld      e,a
        ld      d,0
        ld      hl,_tr_kinds
        add     hl,de
        ld      a,(hl)
        call    out_char
        call    out_space
        pop     bc
        ld      a,c                     ;its names (256 bytes of them)
        ld      hl,(TR_HDR+4)
        ld      de,TR_NAMES
        ld      bc,256
        call    TR_STUB
        ld      hl,TR_NAMES
        call    _tr_name                ;the first is the ROM's own name
        ld      a,13                    ;(the version at column 18)
        sub     b
        jr      c,_tr_nopad
        ld      b,a
        call    out_spaces
_tr_nopad:
        ld      a,(TR_HDR+1)
        call    _tr_digit
        ld      a,'.'
        call    out_char
        ld      a,(TR_HDR+2)
        call    _tr_digit
        ld      a,'.'
        call    out_char
        ld      a,(TR_HDR+3)
        call    _tr_digit
        call    out_newline
        ld      c,0                     ;the rest: its |commands, as many as fit a line
_tr_names:
        ld      a,(hl)
        or      a
        jr      z,_tr_end
        and     $7f                     ;(a name that starts with a control character: hidden)
        cp      ' '
        jr      nc,_tr_vis
_tr_skip:
        ld      a,(hl)
        inc     hl
        bit     7,a
        jr      z,_tr_skip
        jr      _tr_names
_tr_vis:
        push    hl
        ld      b,0                     ;its length
_tr_len:
        ld      a,(hl)
        inc     hl
        inc     b
        bit     7,a
        jr      z,_tr_len
        pop     hl
        ld      a,c                     ;a new line if it won't fit (5 in, 39 across)
        add     a,b
        inc     a
        cp      34
        jr      c,_tr_fits
        call    out_newline
        ld      c,0
_tr_fits:
        ld      a,c
        or      a
        jr      nz,_tr_sp
        push    bc
        ld      b,5
        call    out_spaces
        pop     bc
        jr      _tr_put
_tr_sp:
        call    out_space
        inc     c
_tr_put:
        ld      a,c
        add     a,b
        ld      c,a
        call    _tr_name
        jr      _tr_names
_tr_end:
        ld      a,c
        or      a
        ret     z
        jp      out_newline
_tr_name:                               ;HL at a name: it, out (HL past it; B = its length)
        ld      b,0
_tn_char:
        ld      a,(hl)
        inc     hl
        inc     b
        push    af
        and     $7f
        cp      ' '
        jr      nc,_tn_put
        ld      a,'?'
_tn_put:
        call    out_char
        pop     af
        bit     7,a
        jr      z,_tn_char
        ret
_tr_digit:                              ;A: in decimal
        push    hl
        ld      l,a
        ld      h,0
        call    out_uint
        pop     hl
        ret
_tr_kinds:
        defb    "FBX"
;(in RAM: A = a ROM, HL = an address in it, DE = RAM, BC = how many: copied)
_tr_stub:
        di
        push    bc
        ld      b,$df
        ld      c,a
        out     (c),c
        pop     bc
        ldir
_tr_mine:
        ld      bc,$df00                ;(this ROM's number goes in the low byte)
        out     (c),c
        ei
        ret
_tr_stub_end:
TR_STUB         equ     MOVEBUF
TR_HDR0         equ     MOVEBUF + 24
TR_HDR          equ     TR_HDR0 + 16
TR_NAMES        equ     TR_HDR + 16
        assert  TR_NAMES + 256 <= MOVEBUF + MOVEBUF_LEN

;;=========================================================================== the tools' work
T_PARAMS        equ     MOVEBUF+64      ;(ROM B's PARAMS_END: a string's descriptor copy is at +3n)
TV              equ     us_digits       ;the tools' variables (PRINT USING's buffers: 44 bytes)
tv_from         equ     TV + 0          ;the lines asked for: from, to
tv_to           equ     TV + 2
tv_cur          equ     TV + 4          ;the line at work (its number)
tv_raw          equ     TV + 6          ;the text as typed
tv_norm         equ     TV + 8          ;  as LIST shows it (0: the same)
tv_new          equ     TV + 10         ;REPLACE's new text
tv_out          equ     TV + 12         ;  the line being made
tv_dst          equ     TV + 14
tv_flag         equ     TV + 16
tv_scr          equ     TV + 17         ;the free space used: its start and size
tv_scrn         equ     TV + 19
tv_kend         equ     TV + 21         ;XREF: the keys' end, the entries' low end and end
tv_elo          equ     TV + 23
tv_eend         equ     TV + 25
tv_nkeys        equ     TV + 27
tv_list         equ     TV + 29         ;LMOVE, LCOPY: the lines (old, new), how many
tv_n            equ     TV + 31
tv_new1         equ     TV + 33         ;  the first new number, the step
tv_step         equ     TV + 35
tv_kp           equ     TV + 37         ;(the sort's work)
tv_kq           equ     TV + 39
        assert  tv_kq + 2 <= us_digits + 44

;;=t scratch
;The free space (between the variables and the strings: the larger of the gap below &4000
;and the one above &8000): tv_scr = its start, tv_scrn = its size.
t_scratch:
        ld      de,(free_start)
        ld      hl,VAREND
        call    _tsc_size
        ld      (tv_scr),de
        ld      (tv_scrn),hl
        ld      de,(hi_arr_end)
        ld      hl,(free_end)
        call    _tsc_size
        ld      bc,(tv_scrn)
        push    hl
        or      a
        sbc     hl,bc
        pop     hl
        ret     c
        ld      (tv_scr),de
        ld      (tv_scrn),hl
        ret
_tsc_size:
        or      a
        sbc     hl,de
        ret     nc
        ld      hl,0
        ret

;;=t need
;HL = bytes: Memory full unless the free space has them.
t_need:
        ld      de,(tv_scrn)
        ex      de,hl
        or      a
        sbc     hl,de
        ret     nc
        jp      mem_full

;;=t str
;B = a parameter (0 the first), DE = where: its string there, with a 0 after (Type mismatch if
;it's not a string, Operand missing if there's no such parameter).
t_str:
        push    de
        push    bc
        call    t_param                 ;HL = its value
        pop     bc
        ld      a,E_OPERAND
        jp      nc,error
        ld      a,b                     ;a string's is its descriptor's copy: T_PARAMS + 3n
        add     a,a
        add     a,b
        ld      e,a
        ld      d,0
        push    hl
        ld      hl,T_PARAMS
        add     hl,de
        pop     de
        or      a
        sbc     hl,de
        ld      a,E_TYPE
        jp      nz,error
        ex      de,hl
        ld      c,(hl)                  ;its length, address
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ld      b,0
        pop     de
        ld      a,c
        or      a
        jr      z,_tstr_end
        ldir
_tstr_end:
        xor     a
        ld      (de),a
        ret

;;=t int
;B = a parameter, HL = its value if it's left out: HL = it.
t_int:
        push    hl
        call    t_param
        pop     de
        ret     c
        ex      de,hl
        ret

;;=t range
;B = the first of two parameters, from and to (0 and 65535 if left out): tv_from, tv_cur, tv_to.
t_range:
        push    bc
        ld      hl,0
        call    t_int
        ld      (tv_from),hl
        ld      (tv_cur),hl
        pop     bc
        inc     b
        ld      hl,$ffff
        call    t_int
        ld      (tv_to),hl
        ret

;;=t line
;C and DE = the number of the first line from tv_cur (tv_cur = it), if there's one up to
;tv_to; NC if not. Its block is in the window, HL at it.
t_line:
        ld      de,(tv_cur)
        call    find_line               ;Z: it's DE; NZ and C: the end
        jr      z,_tl_have
        ccf
        ret     nc
_tl_have:
        call    line_number_at
        push    hl
        ld      hl,(tv_to)
        or      a
        sbc     hl,de
        pop     hl
        jr      c,_tl_none
        ld      (tv_cur),de
        scf
        ret
_tl_none:
        or      a
        ret

;;=t advance
;tv_cur one on: Z if it went past 65535 (no more).
t_advance:
        ld      hl,(tv_cur)
        inc     hl
        ld      (tv_cur),hl
        ld      a,h
        or      l
        ret

;;=t norm
;HL = text: DE = it as LIST would show it (tokenised, then back to text).
t_norm:
        push    de
        call    tokenise_text           ;TOKBUF
        ld      hl,INBUF
        ld      (inbuf_ptr),hl
        ld      a,1
        ld      (out_inbuf),a
        ld      hl,TOKBUF
        call    detok_text
        xor     a
        ld      (out_inbuf),a
        ld      hl,(inbuf_ptr)
        ld      (hl),a
        pop     de
        ld      hl,INBUF
;;=t strcpy
;HL's text (to its 0) to DE, with the 0. HL, DE past it.
t_strcpy:
        ld      a,(hl)
        ld      (de),a
        inc     hl
        inc     de
        or      a
        jr      nz,t_strcpy
        ret

;;=t mk norm
;tv_raw (Improper argument if it's empty): tv_norm = it as LIST shows it, or 0 if that's the
;same.
t_mk_norm:
        ld      hl,(tv_raw)
        ld      a,(hl)
        or      a
        jp      z,improper
        ld      de,(tv_norm)
        call    t_norm
        ld      hl,(tv_raw)
        ld      de,(tv_norm)
_tmn_cmp:
        ld      a,(de)
        cp      (hl)
        ret     nz
        inc     hl
        inc     de
        or      a
        jr      nz,_tmn_cmp
        ld      hl,0
        ld      (tv_norm),hl
        ret

;;=t at
;C if DE's text is at HL (HL past it); NC if not (HL as it was).
t_at:
        push    hl
_tat_loop:
        ld      a,(de)
        or      a
        jr      z,_tat_yes
        cp      (hl)
        jr      nz,_tat_no
        inc     hl
        inc     de
        jr      _tat_loop
_tat_yes:
        pop     af
        scf
        ret
_tat_no:
        pop     hl
        or      a
        ret

;;=t text
;HL = INBUF's text after its line number and space.
t_text:
        ld      hl,INBUF
_tt_sp:
        ld      a,(hl)
        inc     hl
        cp      ' '
        jr      nz,_tt_sp
        ret

;;=t match
;C if INBUF's line (its text: not its number) has tv_raw or tv_norm in it.
t_match:
        call    t_text
_tm_pos:
        ld      a,(hl)
        or      a
        ret     z
        push    hl
        ld      de,(tv_raw)
        call    t_at
        pop     hl
        ret     c
        ld      de,(tv_norm)
        ld      a,d
        or      e
        jr      z,_tm_next
        push    hl
        call    t_at
        pop     hl
        ret     c
_tm_next:
        inc     hl
        jr      _tm_pos

;;=t in line
;tv_cur: its line as LIST shows it into INBUF (as for EDIT). NZ if it's too long to fit (255).
t_in_line:
        call    list_escape
        ld      de,(tv_cur)
        call    detokenise_line_number
        ld      hl,(inbuf_ptr)
        ld      de,INBUF+INBUF_LEN-1
        or      a
        sbc     hl,de
        ld      a,h
        or      l
        cpl                             ;(0 there: NZ)
        or      a
        ret     nz
        inc     a                       ;(not there: Z)
        dec     a
        ret

;;=========================================================================== FIND
;;=FIND "text"[, from[, to]]
;Lists the lines whose text (as LIST shows it) has the text in it: as typed, or as LIST would
;show it typed in a line (FIND "print" finds PRINT, and print in a string).
t_find:
        call    t_scratch
        ld      hl,512
        call    t_need
        ld      hl,(tv_scr)
        ld      (tv_raw),hl
        inc     h
        ld      (tv_norm),hl
        ld      b,0
        ld      de,(tv_raw)
        call    t_str
        ld      b,1
        call    t_range
        call    t_mk_norm
_tf_line:
        call    t_line
        jp      nc,repl
        call    t_in_line
        call    t_match
        jr      nc,_tf_next
        ld      hl,INBUF
        call    out_str
        call    out_newline
_tf_next:
        call    t_advance
        jr      nz,_tf_line
        jp      repl

;;=========================================================================== REPLACE
;;=REPLACE "old", "new"[, from[, to]]
;In each line (as LIST shows it), old (as typed, or as LIST shows it) becomes new; each line
;changed is typed in again as it is now, and listed. The variables are cleared.
t_replace:
        call    run_reset               ;(the variables' space is the work's)
        call    t_scratch
        ld      hl,1024
        call    t_need
        ld      hl,(tv_scr)
        ld      (tv_raw),hl
        inc     h
        ld      (tv_norm),hl
        inc     h
        ld      (tv_new),hl
        inc     h
        ld      (tv_out),hl
        ld      b,0
        ld      de,(tv_raw)
        call    t_str
        ld      b,1
        ld      de,(tv_new)
        call    t_str
        ld      b,2
        call    t_range
        call    t_mk_norm
_rpl_line:
        call    t_line
        jp      nc,repl
        call    t_in_line
        jr      nz,_rpl_next            ;(too long to edit: as it is)
        call    t_subst
        jr      z,_rpl_next
        ld      hl,(tv_out)
        ld      de,INBUF
        call    t_strcpy
        call    tokenise_line           ;DE = its number, BC = its tokens' length
        call    program_line
        ld      de,(tv_cur)             ;the line as it is now
        call    find_line
        jr      nz,_rpl_next            ;(none left of it)
        call    detok_line
        call    out_newline
_rpl_next:
        call    t_advance
        jr      nz,_rpl_line
        jp      repl

;;=t subst
;tv_out = INBUF's line with old (tv_norm, then tv_raw) made new (tv_new). NZ if it changed.
;Line too long past 255 characters.
t_subst:
        xor     a
        ld      (tv_flag),a
        ld      hl,INBUF
        ld      de,(tv_out)
_tsb_pre:                               ;its number and space, as they are
        ld      a,(hl)
        ld      (de),a
        inc     hl
        inc     de
        cp      ' '
        jr      nz,_tsb_pre
_tsb_char:
        ld      a,(hl)
        or      a
        jr      z,_tsb_end
        ld      (tv_dst),de
        ld      de,(tv_norm)
        ld      a,d
        or      e
        jr      z,_tsb_raw
        call    t_at
        jr      c,_tsb_put
_tsb_raw:
        ld      de,(tv_raw)
        call    t_at
        jr      c,_tsb_put
        ld      de,(tv_dst)
        ld      a,(hl)
        inc     hl
        call    _tsb_byte
        jr      _tsb_char
_tsb_put:
        ld      a,1
        ld      (tv_flag),a
        push    hl
        ld      hl,(tv_new)
        ld      de,(tv_dst)
_tsb_new:
        ld      a,(hl)
        or      a
        jr      z,_tsb_new_end
        inc     hl
        call    _tsb_byte
        jr      _tsb_new
_tsb_new_end:
        pop     hl
        jr      _tsb_char
_tsb_end:
        ld      (de),a
        ld      a,(tv_flag)
        or      a
        ret
_tsb_byte:                              ;A into DE (255 at most)
        ld      (de),a
        inc     de
        push    hl
        ld      hl,(tv_out)
        inc     h
        dec     hl
        or      a
        sbc     hl,de
        pop     hl
        ret     nc
        ld      a,E_LINE_LONG
        jp      error

;;=========================================================================== XREF
;;=XREF
;Every line number the program names (GOTO, GOSUB, THEN, RESTORE...) with the lines that name
;it (? after one that isn't there), then every variable with the lines it's in. In the free
;space: Memory full if there isn't room.
;  keys:    up from tv_scr: a length, the key (a line number: 0, its high, low byte; a variable:
;           its name in capitals, then its type's % $ ! if it has one), the last line it was in
;  entries: down from tv_eend: 4 bytes each, the key's address and the line
t_xref:
        call    t_scratch
        ld      hl,(tv_scr)
        ld      (tv_kend),hl
        ld      de,(tv_scrn)
        add     hl,de
        ld      (tv_eend),hl
        ld      (tv_elo),hl
        ld      hl,0
        ld      (tv_nkeys),hl
        call    prog_first
_tx_line:
        jp      z,_tx_sort
        push    hl
        call    line_number_at
        ld      (tv_cur),de
        ld      de,4
        add     hl,de
_tx_item:
        ld      a,(hl)
        or      a
        jr      z,_tx_end
        cp      $1e
        jr      z,_tx_ref
        cp      $02
        jr      c,_tx_skip
        cp      $0e
        jr      c,_tx_var
_tx_skip:
        call    skip_item
        jr      _tx_item
_tx_end:
        pop     hl
        call    line_next
        jr      _tx_line
_tx_ref:                                ;a line number: 3, 0, high, low
        push    hl
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      hl,INBUF
        ld      (hl),3
        inc     hl
        ld      (hl),0
        inc     hl
        ld      (hl),d
        inc     hl
        ld      (hl),e
        call    t_addkey
        pop     hl
        jr      _tx_skip
_tx_var:                                ;a variable: its name, then % $ ! (by its type)
        push    hl
        ld      c,0
        cp      $02
        jr      nz,_txv_3
        ld      c,'%'
_txv_3:
        cp      $03
        jr      nz,_txv_4
        ld      c,'$'
_txv_4:
        cp      $04
        jr      nz,_txv_name
        ld      c,'!'
_txv_name:
        inc     hl
        inc     hl
        ld      de,INBUF+1
        ld      b,0
_txv_char:
        inc     hl
        ld      a,(hl)
        and     $7f
        call    upper_case
        ld      (de),a
        inc     de
        inc     b
        bit     7,(hl)
        jr      z,_txv_char
        ld      a,c
        or      a
        jr      z,_txv_len
        ld      (de),a
        inc     b
_txv_len:
        ld      a,b
        ld      (INBUF),a
        call    t_addkey
        pop     hl
        jr      _tx_skip

;;=t addkey
;INBUF = a key: line tv_cur goes in its entries (once a line); the key is made if it's new.
t_addkey:
        ld      hl,(tv_scr)
_tak_rec:
        ld      de,(tv_kend)
        or      a
        sbc     hl,de
        add     hl,de
        jr      z,_tak_new
        push    hl
        ld      de,INBUF
        ld      a,(de)
        ld      b,a
        inc     b                       ;(its length too)
_tak_cmp:
        ld      a,(de)
        cp      (hl)
        jr      nz,_tak_diff
        inc     hl
        inc     de
        djnz    _tak_cmp
        pop     bc                      ;BC = the key, HL at its last line
        ld      de,(tv_cur)
        ld      a,(hl)
        cp      e
        jr      nz,_tak_add
        inc     hl
        ld      a,(hl)
        dec     hl
        cp      d
        ret     z                       ;(this line already)
        jr      _tak_add
_tak_diff:
        pop     hl
        ld      e,(hl)                  ;the next key: length + 3 on
        ld      d,0
        inc     de
        inc     de
        inc     de
        add     hl,de
        jr      _tak_rec
_tak_new:                               ;HL = tv_kend: room for it, and an entry?
        ld      a,(INBUF)
        add     a,3+4
        ld      e,a
        ld      d,0
        add     hl,de
        ld      de,(tv_elo)
        or      a
        sbc     hl,de
        jp      nc,mem_full
        ld      hl,INBUF
        ld      de,(tv_kend)
        push    de
        ld      a,(hl)
        inc     a
        ld      c,a
        ld      b,0
        ldir
        ex      de,hl                   ;HL at its last line
        push    hl
        inc     hl
        inc     hl
        ld      (tv_kend),hl
        pop     hl
        ld      de,(tv_nkeys)
        inc     de
        ld      (tv_nkeys),de
        pop     bc                      ;BC = the key
_tak_add:                               ;BC = the key, HL at its last line: tv_cur
        ld      de,(tv_cur)
        ld      (hl),e
        inc     hl
        ld      (hl),d
        ld      hl,(tv_elo)             ;an entry (room: checked for a new key; else 4 more)
        ld      de,-4
        add     hl,de
        push    hl
        ld      de,(tv_kend)
        or      a
        sbc     hl,de
        pop     hl
        jp      c,mem_full
        ld      (tv_elo),hl
        ld      (hl),c
        inc     hl
        ld      (hl),b
        inc     hl
        ld      de,(tv_cur)
        ld      (hl),e
        inc     hl
        ld      (hl),d
        ret

_tx_sort:                               ;the keys' addresses, at tv_kend, sorted
        ld      hl,(tv_nkeys)
        add     hl,hl
        ld      de,(tv_kend)
        add     hl,de
        ld      de,(tv_elo)
        or      a
        sbc     hl,de
        jp      nc,mem_full
        ld      hl,(tv_scr)             ;their addresses
        ld      de,(tv_kend)
        ld      bc,(tv_nkeys)
_txs_addr:
        ld      a,b
        or      c
        jr      z,_txs_sort
        ex      de,hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ex      de,hl
        push    de
        ld      e,(hl)
        ld      d,0
        inc     de
        inc     de
        inc     de
        add     hl,de
        pop     de
        dec     bc
        jr      _txs_addr
_txs_sort:                              ;an insertion sort: tv_kp = the next to place
        ld      hl,(tv_kend)
        inc     hl
        inc     hl
        ld      (tv_kp),hl
_txs_next:
        ld      hl,(tv_nkeys)
        add     hl,hl
        ld      de,(tv_kend)
        add     hl,de                   ;the end
        ld      de,(tv_kp)
        or      a
        sbc     hl,de
        jr      z,_tx_out
        jr      c,_tx_out
        ex      de,hl                   ;HL = the slot being placed
_txs_down:
        ld      de,(tv_kend)
        or      a
        sbc     hl,de
        add     hl,de
        jr      z,_txs_placed
        push    hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)                  ;DE = this key
        dec     hl
        dec     hl
        ld      b,(hl)
        dec     hl
        ld      c,(hl)                  ;BC = the one before
        call    t_kcmp                  ;C if DE's key is below BC's
        pop     hl
        jr      nc,_txs_placed
        ld      (hl),c                  ;swap them
        inc     hl
        ld      (hl),b
        dec     hl
        dec     hl
        ld      (hl),d
        dec     hl
        ld      (hl),e
        jr      _txs_down
_txs_placed:
        ld      hl,(tv_kp)
        inc     hl
        inc     hl
        ld      (tv_kp),hl
        jr      _txs_next

;;=t kcmp
;DE, BC = keys: C if DE's is below BC's (byte by byte; a shorter one first). DE, BC kept.
t_kcmp:
        push    bc
        push    de
        ld      a,(de)
        ld      h,a                     ;H = DE's length, L = BC's
        ld      a,(bc)
        ld      l,a
_tkc_loop:
        inc     de
        inc     bc
        ld      a,h
        or      a
        jr      z,_tkc_short            ;(DE's ended)
        ld      a,l
        or      a
        jr      z,_tkc_no               ;(BC's ended first)
        ld      a,(bc)
        push    hl
        ld      h,a
        ld      a,(de)
        cp      h
        pop     hl
        jr      nz,_tkc_end             ;(C if DE's is below)
        dec     h
        dec     l
        jr      _tkc_loop
_tkc_short:
        ld      a,l
        or      a
        jr      z,_tkc_no               ;(the same)
        scf
        jr      _tkc_end
_tkc_no:
        or      a
_tkc_end:
        pop     de
        pop     bc
        ret

_tx_out:                                ;each key in order, with its lines
        ld      hl,(tv_kend)
        ld      (tv_kp),hl
_txo_key:
        ld      hl,(tv_nkeys)
        ld      a,h
        or      l
        jp      z,repl
        dec     hl
        ld      (tv_nkeys),hl
        call    list_escape
        ld      hl,(tv_kp)
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      (tv_kp),hl
        ld      (tv_kq),de
        call    t_key_out
        ld      a,':'
        call    out_char
        ld      hl,(tv_eend)            ;its entries, oldest (the lowest line) first
_txo_ent:
        ld      de,(tv_elo)
        or      a
        sbc     hl,de
        add     hl,de
        jr      z,_txo_end
        dec     hl
        ld      d,(hl)
        dec     hl
        ld      e,(hl)                  ;DE = the line
        dec     hl
        ld      b,(hl)
        dec     hl
        ld      c,(hl)                  ;BC = the key
        push    hl
        ld      hl,(tv_kq)
        or      a
        sbc     hl,bc
        jr      nz,_txo_skip
        call    out_space
        ex      de,hl
        call    out_uint
_txo_skip:
        pop     hl
        jr      _txo_ent
_txo_end:
        call    out_newline
        jr      _txo_key

;;=t key out
;DE = a key: it out (a line number, with ? if there's no such line).
t_key_out:
        ex      de,hl
        ld      b,(hl)
        inc     hl
        ld      a,(hl)
        or      a
        jr      nz,_tko_name
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      e,(hl)
        ex      de,hl
        push    hl
        call    out_uint
        pop     de
        call    find_line
        ld      a,'?'
        jp      nz,out_char
        ret
_tko_name:
        ld      a,(hl)
        inc     hl
        call    out_char
        djnz    _tko_name
        ret

;;=========================================================================== LMOVE, LCOPY
;;=LCOPY from, to, new[, step] / LMOVE from, to, new[, step]
;The lines from to to, copied (or moved) to new, new + step... (step 10 if left out). The new
;numbers' range must have no lines in it (Improper argument). LCOPY: the copies' line numbers
;that name lines copied name the copies. LMOVE: every line number in the program that names a
;line moved names it where it went. The variables are cleared.
t_lcopy:
        xor     a
        jr      _tlc
t_lmove:
        ld      a,1
_tlc:
        ld      (tv_flag),a
        ld      a,(bar_count)
        cp      3
        ld      a,E_OPERAND
        jp      c,error
        ld      b,0
        call    t_range
        ld      b,2
        call    t_int
        ld      (tv_new1),hl
        ld      b,3
        ld      hl,10
        call    t_int
        ld      (tv_step),hl
        ld      a,h
        or      l
        jp      z,improper
        ld      hl,(tv_new1)
        ld      a,h
        or      l
        jp      z,improper
        call    run_reset
        call    t_scratch
        ld      hl,(tv_scr)             ;the lines: old and new numbers, 4 bytes each
        ld      (tv_list),hl
        ld      hl,0
        ld      (tv_n),hl
        ld      hl,(tv_new1)
        ld      (tv_dst),hl
_tlc_list:
        call    t_line
        jr      nc,_tlc_listed
        ld      hl,(tv_n)               ;room?
        inc     hl
        add     hl,hl
        add     hl,hl
        call    t_need
        ld      hl,(tv_n)
        add     hl,hl
        add     hl,hl
        ld      bc,(tv_list)
        add     hl,bc
        ld      de,(tv_cur)
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ld      de,(tv_dst)
        ld      (hl),e
        inc     hl
        ld      (hl),d
        ld      hl,(tv_n)
        inc     hl
        ld      (tv_n),hl
        ld      bc,(tv_step)            ;the next new number (Improper argument past 65535)
        ex      de,hl
        add     hl,bc
        ld      (tv_dst),hl
        jr      nc,_tlc_adv
        call    t_advance               ;(more lines: there's no number for them)
        jp      z,_tlc_listed
        call    t_line
        jp      c,improper
        jr      _tlc_listed
_tlc_adv:
        call    t_advance
        jr      nz,_tlc_list
_tlc_listed:
        ld      hl,(tv_n)
        ld      a,h
        or      l
        jp      z,repl                  ;(no lines there)
        ld      hl,(tv_n)               ;the new numbers' range must be empty
        dec     hl
        add     hl,hl
        add     hl,hl
        ld      de,(tv_list)
        add     hl,de
        inc     hl
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ld      (tv_to),hl              ;the last new number
        ld      hl,(tv_new1)
        ld      (tv_cur),hl
        call    t_line
        jp      c,improper
        ld      hl,(tv_list)            ;each line
        ld      (tv_kp),hl
        ld      hl,(tv_n)
        ld      (tv_nkeys),hl
_tlc_each:
        ld      hl,(tv_nkeys)
        ld      a,h
        or      l
        jr      z,_tlc_refs
        dec     hl
        ld      (tv_nkeys),hl
        ld      hl,(tv_kp)
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      b,(hl)
        inc     hl
        ld      (tv_kp),hl
        push    bc
        push    de
        call    find_line               ;(it's there)
        ld      c,(hl)                  ;its tokens (and the 0) into TOKBUF
        inc     hl
        ld      b,(hl)
        inc     hl
        inc     hl
        inc     hl
        dec     bc
        dec     bc
        dec     bc
        dec     bc
        push    bc
        ld      de,TOKBUF
        ldir
        ld      a,(tv_flag)
        or      a
        jr      nz,_tlc_put
        ld      hl,TOKBUF               ;a copy: its line numbers that name lines copied
        call    t_map_refs
_tlc_put:
        pop     bc
        pop     de                      ;(the old number)
        pop     hl                      ;(the new)
        push    de
        push    bc
        ex      de,hl
        call    program_line            ;the new line
        pop     bc
        pop     de
        ld      a,(tv_flag)
        or      a
        jr      z,_tlc_each
        xor     a                       ;a move: the old line goes
        ld      (TOKBUF),a
        ld      bc,1
        call    program_line
        jr      _tlc_each
_tlc_refs:
        ld      a,(tv_flag)
        or      a
        jp      z,repl
        call    prog_first              ;a move: every line number in the program
_tlr_line:
        jp      z,repl
        push    hl
        ld      de,4
        add     hl,de
        call    t_map_refs
        pop     hl
        call    line_next
        jr      _tlr_line

;;=t map refs
;HL at a line's tokens: each line number in them that's an old number in the list becomes its
;new one.
t_map_refs:
        ld      a,(hl)
        or      a
        ret     z
        cp      $1e
        jr      nz,_tmr_skip
        push    hl
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        push    hl
        ld      hl,(tv_list)
        ld      bc,(tv_n)
_tmr_find:
        ld      a,b
        or      c
        jr      z,_tmr_none
        ld      a,(hl)
        inc     hl
        cp      e
        jr      nz,_tmr_no
        ld      a,(hl)
        cp      d
        jr      nz,_tmr_no
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        pop     hl
        ld      (hl),d
        dec     hl
        ld      (hl),e
        jr      _tmr_done
_tmr_no:
        inc     hl
        inc     hl
        inc     hl
        dec     bc
        jr      _tmr_find
_tmr_none:
        pop     hl
_tmr_done:
        pop     hl
_tmr_skip:
        call    skip_item
        jr      t_map_refs
