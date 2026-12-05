;; print.asm - PRINT, PRINT USING, WRITE and DEC$.

;;=PRINT [#n,] [items]
cmd_print:
        call    print_stream            ;#n, (the stream selected)
        call    at_end
        jp      c,_print_end_newline
_print_item:
        call    at_end
        jp      c,_print_done_restore   ;(after ; or , at the end: no new line)
        cp      $ed                     ;USING
        jp      z,print_using
        cp      ';'
        jr      z,_print_semi
        cp      ','
        jr      z,_print_comma
        cp      $e5                     ;SPC(
        jr      z,_print_spc
        cp      $ea                     ;TAB(
        jp      z,_print_tab
        call    eval
        push    hl
        ld      a,(fac_t)
        cp      T_STR
        jr      z,_print_string
        call    fac_to_text             ;HL = text, B = length
        inc     b                       ;(and the space after it)
        call    fit_or_newline
        dec     b
        call    out_bytes
        call    out_space
        jr      _print_next
_print_string:
        ld      a,(fac)
        ld      b,a
        call    fit_or_newline
        ld      hl,(fac+1)
        call    out_bytes
_print_next:
        pop     hl
        call    at_end
        jp      c,_print_end_newline
        cp      ';'
        jr      z,_print_semi
        cp      ','
        jr      z,_print_comma
        jr      _print_item             ;(items side by side)
_print_semi:
        call    nextc
        jr      _print_item
_print_comma:                           ;to the next zone
        push    hl
        call    get_pos
        dec     a                       ;the column from 0
        ld      c,a
        ld      a,(zone)
        ld      b,a
        or      a
        jr      z,_print_comma_done
        ld      a,c
_print_comma_zone:                      ;A = the next zone's column
        sub     b
        jr      nc,_print_comma_zone
        neg                             ;the spaces to it
        ld      b,a
        add     a,c                     ;its column
        push    bc
        ld      c,a
        call    get_width
        dec     a
        cp      c
        pop     bc
        jr      nc,_print_comma_spaces
        call    out_newline
        jr      _print_comma_done
_print_comma_spaces:
        call    out_spaces
_print_comma_done:
        pop     hl
        call    nextc
        jp      _print_item
_print_spc:
        call    nextc
        call    open_bracket
        call    eval_int
        call    close_bracket
        push    hl
        ld      a,d                     ;(negative: none)
        bit     7,a
        jr      nz,_print_spc_done
        ex      de,hl
        call    get_width
        ld      c,a
        ld      b,0
        call    int_mod_bc              ;HL = HL MOD width
        ld      b,l
        call    out_spaces
_print_spc_done:
        pop     hl
        jr      _print_after_fn
_print_tab:
        call    nextc
        call    open_bracket
        call    eval_int
        call    close_bracket
        push    hl
        ex      de,hl
        dec     hl                      ;the column from 0
        bit     7,h
        jr      z,_print_tab_pos
        ld      hl,0
_print_tab_pos:
        call    get_width
        ld      c,a
        ld      b,0
        call    int_mod_bc              ;HL = the column (0..width-1)
        call    get_pos
        dec     a
        cp      l
        jr      z,_print_tab_done
        jr      c,_print_tab_spaces
        call    out_newline             ;past it: on the next line
        xor     a
_print_tab_spaces:
        ld      b,a
        ld      a,l
        sub     b
        ld      b,a
        call    out_spaces
_print_tab_done:
        pop     hl
_print_after_fn:
        call    at_end
        jr      c,_print_done_restore   ;(SPC and TAB leave the line open)
        cp      ';'
        jp      z,_print_semi
        cp      ','
        jp      z,_print_comma
        jp      _print_item

_print_end_newline:
        call    out_newline
_print_done_restore:
        jp      select_stream_0

;;=int mod bc
;HL = HL MOD BC (unsigned, BC not 0).
int_mod_bc:
        ld      d,b
        ld      e,c
        call    udivmod
        ex      de,hl
        ret

;;=fit or newline
;B = the length of what's to be printed: a new line first if it doesn't fit on this one
;(and could fit on a line of its own). HL, B kept.
fit_or_newline:
        push    hl
        push    bc
        call    get_width
        ld      c,a                     ;C = width
        inc     a
        jr      z,_fit_done             ;(255: a file, or WIDTH 255: no line is ever too long)
        ld      a,b
        cp      c
        jr      z,_fit_ok_check
        jr      nc,_fit_done            ;longer than a line: as it comes
_fit_ok_check:
        call    get_pos                 ;A = column (1..)
        dec     a
        jr      z,_fit_done             ;at the start
        add     a,b
        jr      c,_fit_new
        cp      c
        jr      c,_fit_done
        jr      z,_fit_done
_fit_new:
        call    out_newline
_fit_done:
        pop     bc
        pop     hl
        ret

;;=print stream
;An optional "#n," at HL: that stream selected for PRINT (and WRITE...).
print_stream:
        call    opt_stream
        call    set_out_stream
        jp      skipsp
