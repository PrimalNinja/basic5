;; V5Run.asm - BASIC5 phase 2: running a program kept in the second 64K. In ROM A.

;;=eol next line
;For execute end of line: HL is where the next line's length should be. It is either a
;program address (a jump: that line goes into LBUF), LBUF itself (a jump already put the line
;there), the end of the line in LBUF (the next line goes in), or the direct-mode line in RAM.
;Exit: HL = where to read the line's length.
eol_next_line:
        ld      a,h
        cp      HIGH PBASE
        jr      nc,_eol_flat
        push    de
        ld      de,LBUF
        or      a
        sbc     hl,de
        jr      z,_eol_at_lbuf    ;LBUF: the line is there
        add     hl,de
        push    hl
        ld      hl,(lb_len)
        add     hl,de
        pop     de                ;DE = HL as it came
        or      a
        sbc     hl,de
        ex      de,hl
        pop     de
        ret     nz                ;not the end of LBUF's line: the direct-mode line
        ld      hl,(lb_line)      ;the line after the one in LBUF
        push    de
        ld      de,(lb_len)
        add     hl,de
        pop     de
_eol_flat:
        push    de
        ex      de,hl
        call    lb_load
        pop     de
        ret
_eol_at_lbuf:
        add     hl,de
        pop     de
        ret

;;=eol set current line
;HL = the address of the line number of the line about to run: its program address is the
;current line (in LBUF: LBUF+2 is lb_line+2).
eol_set_current_line:
        push    hl
        push    de
        ld      de,LBUF+2
        or      a
        sbc     hl,de
        jr      nz,_eol_scl_ram
        ld      hl,(lb_line)
        inc     hl
        inc     hl
        jr      _eol_scl_set
_eol_scl_ram:
        add     hl,de
_eol_scl_set:
        ld      (address_of_line_number_LB_of_line_of_cur),hl
        pop     de
        pop     hl
        ret

;;=scan to sb
;HL in LBUF: the line into SBUF too, and HL the same place there (a scan across lines works
;in SBUF, so the line being run stays in LBUF). Any other HL is kept. All else kept.
scan_to_sb:
        push    af
        push    de
        ld      de,LBUF-1
        call    _to_flat_in
        jr      nc,_scan_to_sb_done
        push    hl                ;the offset
        ld      de,(lb_line)
        call    sb_load
        pop     de
        dec     hl
        add     hl,de
_scan_to_sb_done:
        pop     de
        pop     af
        ret

;;=sb fix cur
;sb fix with the current line: HL a program address in the current line -> SBUF.
;All else kept.
sb_fix_cur:
        push    af
        push    de
        ld      de,(address_of_line_number_LB_of_line_of_cur)
        call    sb_fix
        pop     de
        pop     af
        ret

;;=fn body copy
;HL = program address of a DEF FN's text (after its name): a copy of it, to the end of its
;statement, on the execution stack (it goes with the FN's data). HL = the copy.
fn_body_copy:
        push    bc
        push    de
        ld      de,(sb_line)
        push    de                ;SBUF's line, to put back after
        ld      de,SBUF
        ld      bc,$00ff
        call    bank_get
        ld      hl,$0000
        ld      (sb_line),hl      ;SBUF holds no line now
        ld      hl,SBUF
        call    skip_to_end_of_statement;HL -> the 0 or 1 at its end
        ld      de,SBUF-1
        or      a
        sbc     hl,de             ;the length, with that end byte
        ld      a,h
        or      a
        ld      a,$07             ;Memory full (too long)
        jp      nz,raise_error
        ld      a,l
        push    af
        call    possibly_alloc_A_bytes_on_execution_stack
        pop     af
        push    hl
        ld      c,a
        ld      b,$00
        ex      de,hl
        ld      hl,SBUF
        ldir
        pop     hl                ;the copy
        pop     de
        push    hl
        ld      a,d
        or      e
        call    nz,sb_load        ;SBUF's line back
        pop     hl
        pop     de
        pop     bc
        ret
