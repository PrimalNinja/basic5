;; Lines.asm - the line buffers (see v5mem.asm). In both ROMs.
;; A line is run (and scanned) from a copy of it in RAM: LBUF for the line being run, SBUF for
;; scans that cross lines. A pointer into a buffer and a program address convert both ways.

;;=lb load
;DE = flat address of a line (its length bytes): the line into LBUF, unless it's there already.
;Exit: HL = LBUF, Z = the end of the program (length 0). BC, DE kept.
lb_load:
        push    bc
        ld      bc,lb_line
        ld      hl,LBUF
        call    buf_load
        pop     bc
        ret

;;=sb load
;The same, into SBUF. Exit: HL = SBUF.
sb_load:
        push    bc
        ld      bc,sb_line
        ld      hl,SBUF
        call    buf_load
        pop     bc
        ret

;;=buf load
;DE = flat line, BC -> the buffer's line and length words, HL = the buffer.
buf_load:
        push    de
        push    hl                      ;the buffer
        ld      h,b
        ld      l,c
        ld      a,(hl)
        inc     hl
        cp      e
        jr      nz,_buf_load_new
        ld      a,(hl)
        cp      d
        jr      nz,_buf_load_new
        inc     hl                      ;it's there already
        ld      a,(hl)
        inc     hl
        or      (hl)                    ;Z if it's the end marker
        pop     hl
        pop     de
        ret

_buf_load_new:                          ;HL -> line+1
        dec     hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        push    hl                      ;-> length; stack: len, buffer, line
        ex      de,hl
        call    bank_peekw              ;DE = the line's length
        ex      (sp),hl                 ;HL -> length; stack: flat, buffer, line
        ld      (hl),e
        inc     hl
        ld      (hl),d
        ld      a,d
        or      e
        jr      z,_buf_load_end
        push    hl
        ld      hl,LBMAX
        or      a
        sbc     hl,de
        pop     hl
        jr      c,_buf_load_too_long
        ld      b,d
        ld      c,e
        pop     hl                      ;flat
        pop     de                      ;the buffer
        push    de
        call    bank_get
        pop     hl
        pop     de
        or      1                       ;NZ
        ret

_buf_load_end:                          ;length 0: the end of the program
        pop     hl
        pop     hl
        ld      (hl),a
        inc     hl
        ld      (hl),a
        dec     hl
        pop     de
        ret                             ;Z

_buf_load_too_long:
        dec     hl
        dec     hl
        dec     hl
        xor     a
        ld      (hl),a                  ;the buffer holds no line now
        dec     hl
        ld      (hl),a
        ld      a,$07                   ;Memory full
        jp      raise_error

;;=buffers forget
;After the program changes: no buffer holds a line.
buffers_forget:
        push    hl
        ld      hl,$0000
        ld      (lb_line),hl
        ld      (sb_line),hl
        pop     hl
        ret

;;=to flat
;HL points into LBUF or SBUF (or at the 0 before either): HL = the same place as a program
;address. Any other HL is kept. All other registers and the flags kept.
to_flat:
        push    af
        push    de
        ld      de,LBUF-1
        call    _to_flat_in
        jr      c,_to_flat_lb
        ld      de,SBUF-1
        call    _to_flat_in
        jr      nc,_to_flat_done
        ld      de,(sb_line)
        jr      _to_flat_conv
_to_flat_lb:
        ld      de,(lb_line)
_to_flat_conv:                          ;HL = offset from the byte before the line
        dec     de
        add     hl,de
_to_flat_done:
        pop     de
        pop     af
        ret

_to_flat_in:                            ;C and HL = HL-DE if HL is in DE .. DE+LBMAX; else HL kept, NC
        or      a
        sbc     hl,de
        jr      c,_to_flat_out
        push    hl
        push    de
        ld      de,LBMAX+1
        or      a
        sbc     hl,de
        pop     de
        pop     hl
        ret     c
_to_flat_out:
        add     hl,de
        or      a
        ret

;;=prog fix
;HL a program address (PBASE or more): HL = the same place in LBUF, loading its line - the
;current line if HL is inside it, else the line after HL (HL is then the byte before a line,
;which is what GOTO and its kind give). HL below PBASE (a buffer, or the direct-mode line)
;is kept. All other registers and the flags kept.
prog_fix:
        push    af
        ld      a,h
        cp      HIGH PBASE
        call    nc,prog_fix_flat
        pop     af
        ret

;;=prog fix flat
;The same for an HL known to be a program address; AF corrupt.
prog_fix_flat:
        push    bc
        push    de
        ld      de,(address_of_line_number_LB_of_line_of_cur)
        ld      b,$00                   ;into LBUF
        call    fix_into
        pop     de
        pop     bc
        ret

;;=sb fix
;HL a program address, DE the address of the line it's in (its line number), or 0 or
;another line if HL is the byte before a line: HL = the same place in SBUF. A corrupt.
sb_fix:
        ld      a,h
        cp      HIGH PBASE
        ret     c
        push    bc
        push    de
        ld      b,$01                   ;into SBUF
        call    fix_into
        pop     de
        pop     bc
        ret

;;=fix into
;HL program address, DE = line number address of the line to try first (or 0),
;B = 0: LBUF, 1: SBUF. BC, DE corrupt.
fix_into:
        ld      a,d
        or      e
        jr      z,_fix_into_before
        dec     de
        dec     de                      ;DE = the line's start
        push    hl
        or      a
        sbc     hl,de
        jr      c,_fix_into_before_pop  ;before the line
        push    hl                      ;the offset
        call    _fix_into_len           ;HL = the line's length
        pop     bc                      ;BC = the offset
        push    bc
        or      a
        sbc     hl,bc
        pop     bc
        jr      c,_fix_into_before_pop  ;after the line
        jr      z,_fix_into_before_pop
        pop     hl
        call    _fix_into_load
        add     hl,bc
        ret

_fix_into_before_pop:
        pop     hl
_fix_into_before:                       ;HL = the byte before a line
        inc     hl
        ex      de,hl
        call    _fix_into_load
        dec     hl
        ret

_fix_into_load:                         ;the line at flat DE into the buffer B says (B kept)
        ld      a,b
        or      a
        jp      z,lb_load
        jp      sb_load

_fix_into_len:                          ;HL = the length of the line at flat DE (DE kept)
        push    de
        ex      de,hl
        call    bank_peekw
        ex      de,hl
        pop     de
        ret

;;=next line
;HL points at the 0 that ends the line in LBUF or SBUF: the next line goes into that buffer.
;Exit: HL = the buffer (its length bytes), DE = the line's flat start, Z = end of program.
;NC if HL wasn't in a buffer (HL then kept).
next_line:
        push    hl
        ld      de,LBUF-1
        call    _to_flat_in
        jr      c,_next_line_lb
        ld      de,SBUF-1
        call    _to_flat_in
        jr      c,_next_line_sb
        pop     hl
        or      a                       ;NC: not in a buffer
        ret
_next_line_lb:
        pop     hl
        ld      hl,(lb_line)
        ld      de,(lb_len)
        add     hl,de
        ex      de,hl
        call    lb_load
        scf
        ret
_next_line_sb:
        pop     hl
        ld      hl,(sb_line)
        ld      de,(sb_len)
        add     hl,de
        ex      de,hl
        call    sb_load
        scf
        ret

;;=prog wt
;Write-through: the byte at HL (just written) is copied to the program if HL is in a buffer
;that holds a program line. All registers and flags kept.
prog_wt:
        push    af
        push    hl
        push    de
        ld      a,(hl)
        push    af
        ld      de,LBUF-1
        call    _to_flat_in
        jr      c,_prog_wt_lb
        ld      de,SBUF-1
        call    _to_flat_in
        jr      nc,_prog_wt_no
        ld      de,(sb_line)
        jr      _prog_wt_go
_prog_wt_lb:
        ld      de,(lb_line)
_prog_wt_go:
        ld      a,d
        or      e
        jr      z,_prog_wt_no           ;the buffer holds no program line
        dec     de
        add     hl,de
        pop     af
        call    bank_poke
        jr      _prog_wt_end
_prog_wt_no:
        pop     af
_prog_wt_end:
        pop     de
        pop     hl
        pop     af
        ret

;;=prog line number
;HL = the address of a line number (a program address or in RAM): HL = the line number.
prog_line_number:
        ld      a,h
        cp      HIGH PBASE
        jr      c,_prog_line_number_ram
        push    de
        call    bank_peekw
        ex      de,hl
        pop     de
        ret
_prog_line_number_ram:
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ret

;;=v5 init buffers
;At start: no line in either buffer, and the 0 before each buffer in place.
v5_init_buffers:
        xor     a
        ld      (LBUF-1),a
        ld      (SBUF-1),a
        jp      buffers_forget
