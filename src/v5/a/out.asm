;; out.asm - output to the current stream: #0-#7 the screen's windows, #8 the printer, #9 the
;; file being written.

;;=out char
;A to the current stream (or into INBUF while out_inbuf is set). All registers kept.
out_char:
        push    af
        ld      a,(out_inbuf)
        or      a
        jr      nz,_out_char_inbuf
        ld      a,(out_stream)
        cp      8
        jr      c,_out_char_screen
        jr      z,_out_char_printer
        pop     af                      ;#9: the file
        push    af
        call    CAS_OUT_CHAR
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        jr      nc,_out_char_file_err
        pop     af
        push    hl
        ld      hl,pos9
        jr      _out_char_pos
_out_char_printer:
        pop     af
        push    af
_out_char_wait:
        call    MC_PRINT_CHAR           ;C = sent
        jr      c,_out_char_sent
        call    KM_TEST_BREAK_safe
        jr      _out_char_wait
_out_char_sent:
        pop     af
        push    hl
        ld      hl,pos8
_out_char_pos:                          ;the column of #8 or #9
        cp      13
        jr      z,_out_char_cr
        cp      ' '
        jr      c,_out_char_pos_done
        inc     (hl)
        jr      _out_char_pos_done
_out_char_cr:
        ld      (hl),0
_out_char_pos_done:
        pop     hl
        ret
_out_char_screen:
        pop     af
        call    sel_main                ;(the firmware draws with main RAM at &4000: the second
        call    TXT_OUTPUT              ;screen may be what it draws on, not the program's block)
        jp      sel_back
_out_char_file_err:
        pop     af
        jp      file_error              ;A = the firmware's error

_out_char_inbuf:                        ;(EDIT: a line's text into INBUF, 255 at most)
        pop     af
        push    hl
        push    de
        ld      hl,(inbuf_ptr)
        ld      de,INBUF+INBUF_LEN-1
        ex      de,hl
        or      a
        sbc     hl,de
        ex      de,hl
        jr      z,_out_char_inbuf_full
        ld      (hl),a
        inc     hl
        ld      (inbuf_ptr),hl
_out_char_inbuf_full:
        pop     de
        pop     hl
        ret

;;=KM TEST BREAK safe
;(Escape while waiting for the printer: a Break.)
KM_TEST_BREAK_safe:
        push    af
        push    bc
        ld      a,$42                   ;the Escape key
        call    KM_TEST_KEY
        pop     bc
        jp      nz,break_now
        pop     af
        ret

;;=out str
;The 0-terminated text at HL. HL moved past the 0.
out_str:
        ld      a,(hl)
        inc     hl
        or      a
        ret     z
        call    out_char
        jr      out_str

;;=out bytes
;B bytes from HL (B=0: none).
out_bytes:
        ld      a,b
        or      a
        ret     z
_out_bytes_loop:
        ld      a,(hl)
        inc     hl
        call    out_char
        djnz    _out_bytes_loop
        ret

;;=out newline
out_newline:
        ld      a,13
        call    out_char
        ld      a,10
        jp      out_char

;;=out space
out_space:
        ld      a,' '
        jp      out_char

;;=out spaces
;B spaces.
out_spaces:
        ld      a,b
        or      a
        ret     z
        call    out_space
        dec     b
        jr      out_spaces

;;=fresh line
;A new line, unless the current stream is at the start of one.
fresh_line:
        call    get_pos                 ;A = column (1 = first)
        dec     a
        ret     z
        jp      out_newline

;;=get pos
;A = the current stream's column (1 = the first). All other registers kept.
get_pos:
        ld      a,(out_stream)
        cp      8
        jr      c,_get_pos_screen
        push    hl
        ld      hl,pos8
        jr      z,_get_pos_mem
        ld      hl,pos9
_get_pos_mem:
        ld      a,(hl)
        inc     a
        pop     hl
        ret
_get_pos_screen:
        push    hl
        push    bc
        push    de
        call    TXT_GET_CURSOR          ;H = column, L = row (logical, from 1)
        call    TXT_VALIDATE            ;(past the edge: where the next character goes)
        pop     de
        pop     bc
        ld      a,h
        pop     hl
        ret

;;=get width
;A = the current stream's width (the window's width for #0-#7, WIDTH for #8, 255 for #9).
get_width:
        ld      a,(out_stream)
        cp      8
        jr      c,_get_width_screen
        ld      a,255
        ret     nz
        ld      a,(width8)
        ret
_get_width_screen:
        push    bc
        push    de
        push    hl
        call    TXT_GET_WINDOW          ;H,L = left,top; D,E = right,bottom
        ld      a,d
        sub     h
        inc     a
        pop     hl
        pop     de
        pop     bc
        ret

;;=set out stream
;A = stream (0-9): PRINT's output goes there.
set_out_stream:
        ld      (out_stream),a
        cp      8
        ret     nc
        push    hl
        push    bc
        push    de
        call    TXT_STR_SELECT
        pop     de
        pop     bc
        pop     hl
        ret

;;=select stream 0
select_stream_0:
        push    af
        xor     a
        call    set_out_stream
        pop     af
        ret

;;=out uint
;HL as an unsigned decimal number.
out_uint:
        push    bc
        push    de
        ld      de,num_buf
        call    uint_to_text
        xor     a
        ld      (de),a
        ld      hl,num_buf
        call    out_str
        pop     de
        pop     bc
        ret

;;=uint to text
;HL unsigned: its digits at DE (no 0 after them). DE moved past them. BC, HL corrupt.
uint_to_text:
        ld      b,0                     ;no digit written yet
        push    de
        ld      de,10000
        call    _uint_digit
        ld      de,1000
        call    _uint_digit
        ld      de,100
        call    _uint_digit
        ld      de,10
        call    _uint_digit
        pop     de
        ld      a,l
        add     a,'0'
        ld      (de),a
        inc     de
        ret
_uint_digit:                            ;HL, DE = power; the digit to (stack+2) unless a leading 0
        ld      a,'0'-1
        or      a
_uint_digit_sub:
        inc     a
        sbc     hl,de
        jr      nc,_uint_digit_sub
        add     hl,de
        ex      de,hl                   ;DE = rest
        pop     hl                      ;return
        ex      (sp),hl                 ;HL = out pointer; stack: return
        cp      '0'
        jr      nz,_uint_digit_put
        inc     b
        dec     b
        jr      z,_uint_digit_skip
_uint_digit_put:
        ld      (hl),a
        inc     hl
        ld      b,1
_uint_digit_skip:
        ex      (sp),hl                 ;stack: out pointer; HL = return
        push    hl
        ex      de,hl                   ;HL = rest
        ret
