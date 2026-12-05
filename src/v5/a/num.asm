;; num.asm - numbers to text and text to numbers.
;; Shown as BASIC 1.1 shows them: up to 9 significant digits; the plain form when the whole part
;; has 9 digits or fewer (or, below 1, when the zeros after the point and the digits come to 9
;; or fewer); otherwise the E form with 6 significant digits (1.23457E+09).

;;=fac to text
;FAC (a number): its text at num_buf, 0-terminated, starting with ' ' or '-'.
;Exit: HL = num_buf, B = the text's length.
fac_to_text:
        ld      de,num_buf
        ld      a,(fac_t)
        cp      T_INT
        jr      nz,_fac_to_text_real
        ld      hl,(fac)
        ld      a,' '
        bit     7,h
        jr      z,_fac_to_text_int_pos
        xor     a                       ;HL = -HL
        sub     l
        ld      l,a
        sbc     a,a
        sub     h
        ld      h,a
        ld      a,'-'
_fac_to_text_int_pos:
        ld      (de),a
        inc     de
        call    uint_to_text
        jr      _fac_to_text_end

_fac_to_text_real:
        ld      a,(fac+4)
        or      a
        jr      nz,_fac_to_text_nonzero
        ld      a,' '                   ;0
        ld      (de),a
        inc     de
        ld      a,'0'
        ld      (de),a
        inc     de
        jr      _fac_to_text_end
_fac_to_text_nonzero:
        ld      a,(fac+3)
        and     $80
        ld      a,' '
        jr      z,_fac_to_text_sign
        ld      a,'-'
_fac_to_text_sign:
        ld      (de),a
        inc     de
        push    de
        call    real_digits             ;dig_buf = 9 digits, C = the point's place (P)
        pop     de
        call    format_digits
_fac_to_text_end:
        xor     a
        ld      (de),a
        ld      hl,num_buf
        ex      de,hl
        or      a
        sbc     hl,de
        ld      b,l
        ex      de,hl
        ret

;;=real digits
;FAC (a non-zero real): dig_buf = its 9 significant digits ('0'-'9'), C = how many digits
;come before the decimal point (can be 0 or less: 0.05 has the digits 500000000 and C = -1).
real_digits:
        ld      hl,fac
        ld      de,ftmp1
        ld      bc,5
        ldir
        ld      hl,ftmp1+3
        res     7,(hl)                  ;its size
        ld      hl,ftmp1
        call    REAL_prepare_for_decimal ;(ftmp1) = a 9-digit integer, E = the power of ten
        ld      a,e
        add     a,9
        push    af
        ld      hl,ftmp1
        ld      de,dig_buf
        call    long_to_9digits
        pop     af
        ld      c,a
        ret

;;=long to 9 digits
;The 32-bit number at HL (below 10^9): 9 digits at DE (leading zeros kept).
;(The top five digits by subtracting powers of ten in 32 bits; the last four in 16 bits.)
long_to_9digits:
        ld      (dig_out),de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      b,(hl)                  ;BCDE = the number
        ld      ix,pow10_table
        ld      l,5                     ;L = digits to go, H = this digit
_l9_digit:
        ld      h,'0'
_l9_sub:                                ;BCDE -= the power, while it goes
        ld      a,e
        sub     (ix+0)
        ld      e,a
        ld      a,d
        sbc     a,(ix+1)
        ld      d,a
        ld      a,c
        sbc     a,(ix+2)
        ld      c,a
        ld      a,b
        sbc     a,(ix+3)
        ld      b,a
        jr      c,_l9_back
        inc     h
        jr      _l9_sub
_l9_back:                               ;one too many: add it back
        ld      a,e
        add     a,(ix+0)
        ld      e,a
        ld      a,d
        adc     a,(ix+1)
        ld      d,a
        ld      a,c
        adc     a,(ix+2)
        ld      c,a
        ld      a,b
        adc     a,(ix+3)
        ld      b,a
        push    hl
        ld      a,h
        ld      hl,(dig_out)
        ld      (hl),a
        inc     hl
        ld      (dig_out),hl
        pop     hl
        inc     ix
        inc     ix
        inc     ix
        inc     ix
        dec     l
        jr      nz,_l9_digit
        ex      de,hl                   ;HL = the rest (below 10000)
        ld      de,(dig_out)
        ld      bc,1000
        call    _l9_16
        ld      bc,100
        call    _l9_16
        ld      bc,10
        call    _l9_16
        ld      a,l
        add     a,'0'
        ld      (de),a
        ret
_l9_16:                                 ;HL -= BC while it goes: the digit to (DE)
        ld      a,'0'-1
        or      a
_l9_16_sub:
        inc     a
        sbc     hl,bc
        jr      nc,_l9_16_sub
        add     hl,bc
        ld      (de),a
        inc     de
        ret

pow10_table:
        defd    100000000, 10000000, 1000000, 100000, 10000

;;=format digits
;dig_buf's 9 digits with the point's place C, as text at DE (DE moved on).
format_digits:
        call    sig_digits              ;B = significant digits (trailing zeros dropped)
        ld      a,c
        bit     7,a
        jr      nz,_fd_small
        or      a
        jr      z,_fd_small
        cp      10
        jr      nc,_fd_eform            ;10 or more digits before the point
        ;plain, with C (1-9) digits before the point
        ld      hl,dig_buf
_fd_whole:
        ld      a,(hl)
        inc     hl
        ld      (de),a
        inc     de
        dec     b
        jr      z,_fd_whole_zeros
        dec     c
        jr      nz,_fd_whole
        ld      a,'.'                   ;then the fraction
        ld      (de),a
        inc     de
_fd_frac:
        ld      a,(hl)
        inc     hl
        ld      (de),a
        inc     de
        djnz    _fd_frac
        ret
_fd_whole_zeros:                        ;the digits ran out before the point: zeros to it
        dec     c
        ret     z
        ld      a,'0'
        ld      (de),a
        inc     de
        jr      _fd_whole_zeros

_fd_small:                              ;below 1: C = -(zeros after the point)
        ld      a,c
        neg
        add     a,b                     ;the zeros and the digits
        cp      10
        jr      nc,_fd_eform
        ld      a,'0'
        ld      (de),a
        inc     de
        ld      a,'.'
        ld      (de),a
        inc     de
        ld      a,c
        neg
        jr      z,_fd_small_digits
_fd_small_zeros:
        push    af
        ld      a,'0'
        ld      (de),a
        inc     de
        pop     af
        dec     a
        jr      nz,_fd_small_zeros
_fd_small_digits:
        ld      hl,dig_buf
        jr      _fd_frac

_fd_eform:                              ;d.ddddd E+xx with 6 significant digits
        ld      a,(dig_buf+6)
        cp      '5'
        jr      c,_fd_e_rounded
        ld      hl,dig_buf+5
        ld      b,6
_fd_e_round:
        inc     (hl)
        ld      a,(hl)
        cp      '9'+1
        jr      c,_fd_e_rounded
        ld      (hl),'0'
        dec     hl
        djnz    _fd_e_round
        ld      a,'1'                   ;999999.5 -> 100000
        ld      (dig_buf),a
        inc     c
_fd_e_rounded:
        ld      a,'0'
        ld      (dig_buf+6),a
        ld      (dig_buf+7),a
        ld      (dig_buf+8),a
        call    sig_digits
        ld      hl,dig_buf
        ld      a,(hl)
        inc     hl
        ld      (de),a
        inc     de
        dec     b
        jr      z,_fd_e_exp
        ld      a,'.'
        ld      (de),a
        inc     de
_fd_e_frac:
        ld      a,(hl)
        inc     hl
        ld      (de),a
        inc     de
        djnz    _fd_e_frac
_fd_e_exp:
        ld      a,'E'
        ld      (de),a
        inc     de
        ld      a,c
        dec     a                       ;the power of ten
        ld      c,'+'
        bit     7,a
        jr      z,_fd_e_sign
        neg
        ld      c,'-'
_fd_e_sign:
        ex      de,hl
        ld      (hl),c
        inc     hl
        ld      c,'0'-1
_fd_e_tens:
        inc     c
        sub     10
        jr      nc,_fd_e_tens
        add     a,'0'+10
        ld      (hl),c
        inc     hl
        ld      (hl),a
        inc     hl
        ex      de,hl
        ret

;;=sig digits
;B = how many of dig_buf's 9 digits are significant (at least 1).
sig_digits:
        ld      hl,dig_buf+8
        ld      b,9
_sig_digits_loop:
        ld      a,(hl)
        cp      '0'
        ret     nz
        dec     hl
        dec     b
        jr      nz,_sig_digits_loop
        inc     b
        ret

;;========================================================================== text to number
;;=parse number
;HL = text of a number (digits, '.', E, or &, &H, &X): FAC = its value. Spaces inside are
;skipped as BASIC 1.1 does. Exit: HL after the number; fac_t = T_INT if it had no '.' or E
;and fits (or was &...), else T_REAL. NC if there was no number there (FAC = 0).
;(The tokeniser stops at spaces itself.)
parse_number:
        ld      a,(hl)
        cp      '&'
        jp      z,parse_amp
        xor     a
        ld      (num_parse_flags),a     ;bit 0: a point or E seen; bit 1: a digit seen
        ld      (num_parse_dig),a
        ld      (num_parse_e),a
        ld      ix,num_parse_val
        ld      (ix+0),a
        ld      (ix+1),a
        ld      (ix+2),a
        ld      (ix+3),a
_pn_whole:
        ld      a,(hl)
        call    is_digit
        jr      nc,_pn_whole_end
        call    _pn_add_digit
        jr      nc,_pn_whole_next
        ld      a,(num_parse_e)         ;a digit past the 9th, before the point: one more ten
        inc     a
        ld      (num_parse_e),a
_pn_whole_next:
        inc     hl
        jr      _pn_whole
_pn_whole_end:
        cp      '.'
        jr      nz,_pn_exp
        ld      a,(num_parse_flags)
        or      1
        ld      (num_parse_flags),a
        inc     hl
_pn_frac:
        ld      a,(hl)
        call    is_digit
        jr      nc,_pn_exp
        call    _pn_add_digit
        jr      c,_pn_frac_next
        ld      a,(num_parse_e)         ;a digit after the point: one less ten
        dec     a
        ld      (num_parse_e),a
_pn_frac_next:
        inc     hl
        jr      _pn_frac
_pn_exp:
        ld      a,(num_parse_flags)
        bit     1,a
        jr      nz,_pn_have_digits
        or      a                       ;no digits at all
        jp      parse_fail
_pn_have_digits:
        ld      a,(hl)
        and     $df
        cp      'E'
        jr      nz,_pn_make
        push    hl                      ;E: a sign and digits must follow, else the E isn't ours
        inc     hl
        ld      a,(hl)
        ld      c,0                     ;the sign: 0 +, 1 -
        cp      '+'
        jr      z,_pn_exp_sign
        cp      '-'
        jr      nz,_pn_exp_digits0
        inc     c
_pn_exp_sign:
        inc     hl
_pn_exp_digits0:
        ld      a,(hl)
        call    is_digit
        jr      nc,_pn_exp_none
        pop     af                      ;(drop the saved HL)
        ld      a,(num_parse_flags)
        or      1
        ld      (num_parse_flags),a
        ld      b,0                     ;the exponent
_pn_exp_digits:
        ld      a,(hl)
        call    is_digit
        jr      nc,_pn_exp_end
        sub     '0'
        ld      e,a
        ld      a,b
        cp      100
        jr      nc,_pn_exp_skip         ;(stays large)
        add     a,a
        add     a,a
        add     a,b
        add     a,a
        add     a,e
        ld      b,a
_pn_exp_skip:
        inc     hl
        jr      _pn_exp_digits
_pn_exp_end:
        ld      a,b
        cp      100
        jr      c,_pn_exp_ok
        ld      b,99
_pn_exp_ok:
        ld      a,c
        or      a
        ld      a,b
        jr      z,_pn_exp_pos
        neg
_pn_exp_pos:
        ld      b,a
        ld      a,(num_parse_e)
        add     a,b
        ld      (num_parse_e),a
        jr      _pn_make
_pn_exp_none:
        pop     hl                      ;back to the E: it isn't part of the number

_pn_make:                               ;num_parse_val * 10^num_parse_e
        push    hl
        ld      a,(num_parse_flags)
        and     1
        jr      nz,_pn_real
        ld      a,(num_parse_e)
        or      a
        jr      nz,_pn_real
        ld      a,(num_parse_val+2)     ;an integer: does it fit in 0..32767?
        ld      hl,num_parse_val+3
        or      (hl)
        jr      nz,_pn_real
        ld      a,(num_parse_val+1)
        bit     7,a
        jr      nz,_pn_real
        ld      hl,(num_parse_val)
        ld      (fac),hl
        ld      a,T_INT
        ld      (fac_t),a
        pop     hl
        scf
        ret
_pn_real:
        ld      hl,num_parse_val
        ld      de,fac
        ld      bc,4
        ldir
        ld      hl,fac
        xor     a                       ;positive
        call    BINARY_TO_REAL
        ld      a,(num_parse_e)
        or      a
        jr      z,_pn_real_done
        ld      hl,fac
        call    REAL_10A
        call    nc,_pn_overflow
_pn_real_done:
        ld      a,T_REAL
        ld      (fac_t),a
        pop     hl
        scf
        ret
_pn_overflow:
        ld      a,(num_parse_e)
        bit     7,a
        jr      z,_pn_overflow_big
        ld      hl,fac                  ;too small: 0
        xor     a
        ld      (hl),a
        inc     hl
        ld      (hl),a
        inc     hl
        ld      (hl),a
        inc     hl
        ld      (hl),a
        inc     hl
        ld      (hl),a
        ret
_pn_overflow_big:
        ld      a,E_OVERFLOW
        call    math_warning
        jp      fac_max

;Add digit A ('0'-'9') to num_parse_val unless it holds 9 digits already (then C).
_pn_add_digit:
        push    hl
        sub     '0'
        ld      c,a
        ld      a,(num_parse_flags)
        or      2
        ld      (num_parse_flags),a
        ld      a,(num_parse_dig)
        cp      9
        jr      nc,_pn_add_full
        ld      b,a
        or      c
        jr      z,_pn_add_lead0         ;leading zeros don't count as digits
        inc     b
_pn_add_lead0:
        ld      a,b
        ld      (num_parse_dig),a
        ld      hl,num_parse_val        ;val = val*10 + c
        call    long_x10
        ld      a,(hl)
        add     a,c
        ld      (hl),a
        inc     hl
        ld      a,(hl)
        adc     a,0
        ld      (hl),a
        inc     hl
        ld      a,(hl)
        adc     a,0
        ld      (hl),a
        inc     hl
        ld      a,(hl)
        adc     a,0
        ld      (hl),a
        pop     hl
        or      a
        ret
_pn_add_full:
        pop     hl
        scf
        ret

;;=long x10
;The 32-bit number at HL times 10 (HL kept).
long_x10:
        push    bc
        push    de
        push    hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      b,(hl)                  ;BCDE
        push    bc
        push    de
        call    _long_x2                ;x2
        call    _long_x2                ;x4
        pop     hl                      ;+x1
        add     hl,de
        ex      de,hl
        pop     hl
        adc     hl,bc
        ld      b,h
        ld      c,l
        call    _long_x2                ;x10
        pop     hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ld      (hl),c
        inc     hl
        ld      (hl),b
        dec     hl
        dec     hl
        dec     hl
        pop     de
        pop     bc
        ret
_long_x2:
        sla     e
        rl      d
        rl      c
        rl      b
        ret

;;=parse amp
;&hex, &Hhex or &Xbinary: FAC = the 16-bit value as an integer (so &FFFF is -1).
parse_amp:
        inc     hl
        ld      a,(hl)
        and     $df
        ld      b,4                     ;bits per digit
        ld      c,0
        cp      'X'
        jr      nz,_pa_not_x
        ld      b,1
        inc     c
        inc     hl
        jr      _pa_go
_pa_not_x:
        cp      'H'
        jr      nz,_pa_go
        inc     hl
_pa_go:
        ld      a,c
        ld      (amp_kind),a            ;(the tokeniser wants to know: 1 = &X)
        ld      de,0
        ld      c,0                     ;digits seen
_pa_digit:
        ld      a,(hl)
        call    hex_value               ;A = its value, NC if not a hex digit
        jr      nc,_pa_end
        cp      2
        jr      c,_pa_ok
        bit     0,b                     ;binary: only 0 and 1
        jr      nz,_pa_end
_pa_ok:
        push    bc
_pa_shift:
        sla     e
        rl      d
        jr      c,_pa_overflow
        djnz    _pa_shift
        pop     bc
        or      e
        ld      e,a
        inc     c
        inc     hl
        jr      _pa_digit
_pa_overflow:
        pop     bc
        jp      overflow
_pa_end:
        ld      (fac),de
        ld      a,T_INT
        ld      (fac_t),a
        ld      a,c
        or      a
        scf
        ret     nz
parse_fail:
        ld      de,0
        ld      (fac),de
        ld      a,T_INT
        ld      (fac_t),a
        or      a                       ;NC: no number
        ret

;;=fac whole
;HL = REAL_FIX or REAL_INT: FAC (a real) made a whole number by it. (The firmware leaves the
;result as a 4-byte binary number, its sign apart: it's made a real again here.)
fac_whole:
        ld      a,(fac+4)
        or      a
        ret     z                       ;0
        ld      a,(fac+3)
        and     $80
        push    af
        ld      de,_fac_whole_back
        push    de
        push    hl
        ld      hl,fac
        ret                             ;(to the routine)
_fac_whole_back:
        pop     af
        ld      hl,fac
        jp      BINARY_TO_REAL

;;=fac max
;FAC = the largest real, with the sign it had (after an Overflow).
fac_max:
        ld      a,(fac+3)
        and     $80
        or      $7f
        ld      hl,fac
        ld      (hl),$ff
        inc     hl
        ld      (hl),$ff
        inc     hl
        ld      (hl),$ff
        inc     hl
        ld      (hl),a
        inc     hl
        ld      (hl),$ff
        ld      a,T_REAL
        ld      (fac_t),a
        ret
