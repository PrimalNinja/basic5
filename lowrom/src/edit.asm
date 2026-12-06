;; edit.asm - the line editor (TEXT INPUT, &BD5E): a line of up to 255 characters edited on the
;; screen at the cursor, with insert and overwrite, the cursor keys, DEL and CLR, and the copy
;; cursor (Shift + the cursor keys move it, COPY copies the character under it).
;;
;; The line's characters are on the screen from its start (ed_scol, ed_srow), wrapping at the
;; window's right edge. When the window rolls (the line grew past the bottom) the start moves up.

ED_MAX          equ     255

;;=TEXT INPUT
;HL -> a buffer holding the line to edit (0 at its end; empty for a new line): edited (the
;cursor starts after any line number and spaces at its start). Exit: C
;if it ended with Return, NC with Escape ("*Break*" shown). The buffer holds the line; the cursor
;is after it.
text_input:                             ;(BC, DE kept; HL -> the buffer after as before)
        push    bc
        push    de
        call    _ti_main
        pop     de
        pop     bc
        ret
_ti_main:
        ld      (ed_buf),hl
        push    hl                      ;C = the cursor's start: after a line number and its
        ld      c,$ff                   ;spaces (as for EDIT and AUTO), else 0
_ti_skip:
        inc     c
        ld      a,(hl)
        inc     hl
        cp      ' '
        jr      z,_ti_skip
        sub     '0'
        cp      10
        jr      c,_ti_skip
        pop     hl
        ld      b,0                     ;its length
_ti_len:
        ld      a,(hl)
        or      a
        jr      z,_ti_lend
        inc     hl
        inc     b
        ld      a,b
        cp      ED_MAX
        jr      c,_ti_len
        ld      (hl),0
_ti_lend:
        ld      a,b
        ld      (ed_len),a
        ld      a,c
        ld      (ed_pos),a
        xor     a
        ld      (ed_ovr),a
        ld      (cp_on),a
        ld      a,(ts_flags)            ;the cursor on while editing (put back after)
        ld      (ed_flags),a
        call    cur_off_valid               ;the start
        ld      a,h
        ld      (ed_scol),a
        ld      a,l
        ld      (ed_srow),a
        ld      a,(ts_roll)
        ld      (ed_roll),a
        xor     a
        call    ed_show                 ;the line, the cursor at 0
_ti_key:
        call    km_wait_char
        cp      13
        jp      z,ed_return
        cp      $fc
        jp      z,ed_escape
        cp      $7f
        jp      z,ed_del
        cp      $10
        jp      z,ed_clr
        cp      $e0
        jp      z,ed_copy
        cp      $e1
        jp      z,ed_toggle
        cp      $f0
        jr      c,_ti_char
        sub     $f0
        cp      12
        jr      nc,_ti_key
        ld      e,a
        ld      d,0
        ld      hl,ed_moves
        add     hl,de
        add     hl,de
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ld      de,_ti_key
        push    de
        jp      (hl)
_ti_char:
        cp      32
        jr      c,_ti_key
        cp      $e0
        jr      nc,_ti_key
        call    ed_insert
        jr      _ti_key

ed_moves:
        defw    ed_up, ed_down, ed_left, ed_right
        defw    cp_up, cp_down, cp_left, cp_right
        defw    ed_home, ed_end, ed_home, ed_end

;;=ed insert: A = a character: put in at the cursor (or over the one there), the cursor after it.
ed_insert:
        ld      c,a
        ld      a,(ed_ovr)
        or      a
        jr      z,_ei_ins
        ld      a,(ed_pos)
        ld      hl,ed_len
        cp      (hl)
        jr      c,_ei_put               ;over one
_ei_ins:
        ld      a,(ed_len)
        cp      ED_MAX
        ret     nc                      ;full
        inc     a
        ld      (ed_len),a
        ;move pos..len-1 up one
        ld      hl,(ed_buf)
        ld      e,a
        ld      d,0
        add     hl,de                   ;-> the new end (its 0)
        ld      (hl),0
        dec     hl                      ;-> the old end
        ld      a,(ed_pos)
        ld      b,a
        ld      a,e
        sub     b
        dec     a                       ;how many to move
        jr      z,_ei_put
        ld      b,a
_ei_mv: dec     hl
        ld      a,(hl)
        inc     hl
        ld      (hl),a
        dec     hl
        djnz    _ei_mv
_ei_put:
        ld      hl,(ed_buf)
        ld      a,(ed_pos)
        call    add_hl_a
        ld      (hl),c
        ld      a,(ed_pos)
        push    af
        inc     a
        ld      (ed_pos),a
        pop     af
        ld      e,0
        jp      ed_show_e

;;=ed del: the character before the cursor taken out.
ed_del:
        ld      a,(ed_pos)
        or      a
        jp      z,_ti_key
        dec     a
        ld      (ed_pos),a
        call    ed_remove
        jp      _ti_key
;;=ed clr: the character at the cursor taken out.
ed_clr:
        ld      a,(ed_pos)
        ld      hl,ed_len
        cp      (hl)
        jp      nc,_ti_key
        call    ed_remove
        jp      _ti_key
;;=ed remove: the character at ed_pos taken out, the rest shown again.
ed_remove:
        ld      hl,(ed_buf)
        ld      a,(ed_pos)
        call    add_hl_a
        ld      d,h
        ld      e,l
        inc     hl
_er:    ld      a,(hl)
        ld      (de),a
        inc     hl
        inc     de
        or      a
        jr      nz,_er
        ld      hl,ed_len
        dec     (hl)
        ld      a,(ed_pos)
        ld      e,1
        jp      ed_show_e

;;=ed toggle: insert / overwrite.
ed_toggle:
        ld      a,(ed_ovr)
        cpl
        ld      (ed_ovr),a
        jp      _ti_key

;;=the cursor moves (in the line)
ed_left:
        ld      a,(ed_pos)
        or      a
        ret     z
        dec     a
        jr      ed_pos_set
ed_right:
        ld      a,(ed_pos)
        ld      hl,ed_len
        cp      (hl)
        ret     nc
        inc     a
        jr      ed_pos_set
ed_up:
        call    ed_width
        ld      b,a
        ld      a,(ed_pos)
        sub     b
        ret     c
        jr      ed_pos_set
ed_down:
        call    ed_width
        ld      b,a
        ld      a,(ed_pos)
        add     a,b
        jr      c,ed_end
        ld      hl,ed_len
        cp      (hl)
        jr      nc,ed_end
        jr      ed_pos_set
ed_home:
        xor     a
        jr      ed_pos_set
ed_end:
        ld      a,(ed_len)
ed_pos_set:
        ld      (ed_pos),a
        call    cur_off
        jp    ed_place

;;=ed width: A = the window's width.
ed_width:
        ld      a,(ts_left)
        ld      b,a
        ld      a,(ts_right)
        sub     b
        inc     a
        ret

;;=ed goto: A = a place in the line: the cursor (ts_col, ts_row) there (not made valid).
ed_goto:
        ld      c,a
        call    ed_width
        ld      d,a                     ;D = width
        ld      a,(ts_left)
        ld      b,a
        ld      a,(ed_scol)
        sub     b
        ld      l,a
        ld      h,0
        ld      b,0
        add     hl,bc                   ;HL = the offset from the window's left
        ld      a,(ed_srow)
        ld      e,a
_eg_r:  ld      a,h
        or      a
        jr      nz,_eg_sub
        ld      a,l
        cp      d
        jr      c,_eg_done
_eg_sub:
        ld      a,l
        sub     d
        ld      l,a
        jr      nc,_eg_s2
        dec     h
_eg_s2: inc     e
        jr      _eg_r
_eg_done:
        ld      a,(ts_left)
        add     a,l
        ld      (ts_col),a
        ld      a,e
        ld      (ts_row),a
        ret

;;=ed roll fix: the window rolled (ts_roll changed): the line's start (and the copy cursor) up.
ed_roll_fix:
        ld      a,(ts_roll)
        ld      b,a
        ld      a,(ed_roll)
        sub     b                       ;rolls up
        ret     z
        ld      c,a
        ld      a,b
        ld      (ed_roll),a
        ld      a,(ed_srow)
        sub     c
        ld      (ed_srow),a
        ld      a,(cp_row)
        sub     c
        ld      (cp_row),a
        ret

;;=ed show / ed show e
;A = a place in the line: the line shown again from there (E more spaces after its end, to wipe
;what was there), the cursor then put at ed_pos.
ed_show:
        ld      e,0
ed_show_e:
        push    de
        push    af
        call    cur_off
        call    cp_hide
        pop     af
        push    af
        call    ed_goto
        pop     af
        ld      hl,(ed_buf)
        call    add_hl_a
_es_ch: ld      a,(hl)
        or      a
        jr      z,_es_end
        push    hl
        call    _es_put
        pop     hl
        inc     hl
        jr      _es_ch
_es_end:
        pop     de
        ld      a,e
        or      a
        jr      z,_es_done
_es_sp: push    de
        ld      a,' '
        call    _es_put
        pop     de
        dec     e
        jr      nz,_es_sp
_es_done:
        call    cp_show
ed_place:
        ld      a,(ed_pos)
        call    ed_goto
        ld      a,(ts_flags)
        and     low ~(1 << F_CUROFF)
        ld      (ts_flags),a
        call    cur_on                  ;(made valid: it may roll)
        jr      ed_roll_fix
_es_put:                                ;a character at the cursor (the window may roll)
        push    af
        call    txt_valid
        pop     af
        push    hl
        call    TXT_WRITE_CHAR
        pop     hl
        inc     h
        ld      a,h
        ld      (ts_col),a
        jr      ed_roll_fix

;;---------------------------------------------------------------------- the copy cursor
;;=cp_up / down / left / right: the copy cursor moved (shown first at the cursor's place).
cp_up:
        ld      bc,$ff00
        jr      cp_move
cp_down:
        ld      bc,$0100
        jr      cp_move
cp_left:
        ld      bc,$00ff
        jr      cp_move
cp_right:
        ld      bc,$0001
cp_move:                                ;B = rows, C = columns to move
        push    bc
        call    cur_off
        call    cp_hide
        pop     bc
        ld      a,(cp_on)
        or      a
        jr      nz,_cpm_have
        ld      a,(ed_pos)              ;it starts where the cursor is
        call    ed_goto
        call    txt_valid
        ld      a,h
        ld      (cp_col),a
        ld      a,l
        ld      (cp_row),a
        ld      a,1
        ld      (cp_on),a
_cpm_have:
        ld      a,(cp_col)
        add     a,c
        ld      c,a
        ld      a,(cp_row)
        add     a,b
        ld      b,a
        ld      a,c                     ;within the window (else no move)
        bit     7,a
        jr      nz,_cpm_show
        ld      hl,ts_left
        cp      (hl)
        jr      c,_cpm_show
        ld      a,(ts_right)
        cp      c
        jr      c,_cpm_show
        ld      a,b
        bit     7,a
        jr      nz,_cpm_show
        ld      hl,ts_top
        cp      (hl)
        jr      c,_cpm_show
        ld      a,(ts_bottom)
        cp      b
        jr      c,_cpm_show
        ld      a,c
        ld      (cp_col),a
        ld      a,b
        ld      (cp_row),a
_cpm_show:
        call    cp_show
        jp      ed_place

;;=cp show / cp hide: the copy cursor's blob drawn / taken away (if it's on).
cp_show:
        ld      a,(cp_on)
        or      a
        ret     z
        ld      a,(cp_drawn)
        or      a
        ret     nz
        inc     a
        ld      (cp_drawn),a
        jr      _cp_draw
cp_hide:
        ld      a,(cp_drawn)
        or      a
        ret     z
        xor     a
        ld      (cp_drawn),a
_cp_draw:
        ld      a,(cp_row)
        ld      l,a
        ld      a,(cp_col)
        ld      h,a
        bit     7,l
        ret     nz                      ;(rolled off the top)
        ld      a,l
        push    hl
        ld      hl,ts_top
        cp      (hl)
        pop     hl
        ret     c
        jp      cur_inv_at

;;=ed copy: the character under the copy cursor put in, the copy cursor moved on.
ed_copy:
        ld      a,(cp_on)
        or      a
        jp      z,_ti_key
        call    cur_off
        call    cp_hide
        ld      a,(cp_row)
        ld      l,a
        ld      a,(cp_col)
        ld      h,a
        call    TXT_UNWRITE
        push    af
        ld      a,(cp_col)              ;on to the next (the next line at the edge)
        ld      hl,ts_right
        cp      (hl)
        jr      c,_ec_col
        ld      a,(ts_bottom)
        ld      hl,cp_row
        cp      (hl)
        jr      z,_ec_same
        inc     (hl)
        ld      a,(ts_left)
        jr      _ec_set
_ec_col:
        inc     a
_ec_set:
        ld      (cp_col),a
_ec_same:
        pop     af
        jr      nc,_ec_none
        call    ed_insert
        jp      _ti_key
_ec_none:
        call    cp_show
        call    ed_place
        jp      _ti_key

;;---------------------------------------------------------------------- the end
;;=ed return / ed escape: the copy cursor away, the cursor after the line, put back as it was.
ed_return:
        call    ed_finish
        ld      a,13
        scf
        ret
ed_escape:
        call    ed_finish
        ld      hl,msg_break
        call    txt_out_str
        ld      hl,(ed_buf)
        ld      a,$fc                   ;(NC, A = Escape)
        or      a
        ret
msg_break:
        defb    "*Break*",13,10,0
ed_finish:
        call    cur_off
        call    cp_hide
        xor     a
        ld      (cp_on),a
        ld      a,(ed_len)
        ld      (ed_pos),a
        call    ed_goto
        ld      a,(ed_flags)
        and     1 << F_CUROFF
        ld      b,a
        ld      a,(ts_flags)
        and     low ~(1 << F_CUROFF)
        or      b
        ld      (ts_flags),a
        ld      hl,(ed_buf)             ;(HL -> the buffer on exit, as the firmware gives it)
        jp      cur_on
