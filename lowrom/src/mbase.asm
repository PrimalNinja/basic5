;; mbase.asm - the maths pack's basics, worked in the registers on the 5-byte reals themselves:
;; copy, compare, sign, negate, add, subtract, multiply, divide, and the whole-number
;; conversions. (The functions, powers of ten and number-to-text are in maths.asm.)
;;
;; A real: +0..+3 the mantissa, low byte first, its top bit taken as 1 and holding the sign
;; (set: negative); +4 the exponent, biased 128 (0: the number is zero).
;; The maths entries are reached by FIRM JUMP (the upper ROM as the caller has it: a real can
;; be in the caller's ROM). On exit HL is as it was (it points at the result); carry says it
;; went well; when it didn't, Z says division by zero and S says overflow.

;;=REAL copy: (HL) = (DE). C set; BC, DE, HL kept.
real_copy:
        push    hl
        push    de
        push    bc
        ex      de,hl
        ld      bc,5
        ldir
        pop     bc
        pop     de
        pop     hl
        scf
        ret

;;=REAL SIGNUM: A = the sign of (HL): 1 (NZ NC), 0 (Z NC), &FF (C, minus).
real_signum:
        push    hl
        inc     hl
        inc     hl
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      l,(hl)
        inc     l
        dec     l
        pop     hl
        jr      z,m_zero_a
m_sign_a:                               ;A bit 7 -> A = &FF (C, minus) or 1 (NC)
        rla
        sbc     a,a
        ret     c
        inc     a
        ret
m_zero_a:
        xor     a
        ret

;;=REAL UNARY MINUS: (HL) = -(HL). A = its top byte after.
real_unary_minus:
        push    hl
        inc     hl
        inc     hl
        inc     hl
        ld      a,(hl)
        xor     $80
        ld      (hl),a
        pop     hl
        ret

;;=REAL COMPARISON: A = the sign of (HL) - (DE): 1 (NZ NC), 0 (Z NC), &FF (C, minus).
;;BC, DE, HL kept; IX = HL, IY = DE.
real_comparison:
        push    hl
        pop     ix
        push    de
        pop     iy
        ld      a,(ix + 4)
        cp      (iy + 4)
        jr      c,_rc_mant              ;the exponent smaller: the other way from (DE)'s sign
        jr      nz,_rc_xsign            ;bigger: (HL)'s sign
        or      a
        ret     z                       ;both zero
        ld      a,(ix + 3)              ;the same exponent: the signs
        xor     (iy + 3)
        jp      m,_rc_xsign             ;they differ: (HL)'s sign
        ld      a,(ix + 3)              ;the same: the mantissas from the top
        cp      (iy + 3)
        jr      nz,_rc_mant
        ld      a,(ix + 2)
        cp      (iy + 2)
        jr      nz,_rc_mant
        ld      a,(ix + 1)
        cp      (iy + 1)
        jr      nz,_rc_mant
        ld      a,(ix + 0)
        cp      (iy + 0)
        jr      nz,_rc_mant
        xor     a                       ;equal
        ret
_rc_xsign:
        ld      a,(ix + 3)
        jr      _rc_s
_rc_mant:                               ;C: (HL) is the smaller in size: the other way from
        sbc     a,a                     ;(DE)'s sign; else as its sign
        xor     (iy + 3)
_rc_s:  rla
        sbc     a,a
        ret     c
        inc     a
        ret

;;---------------------------------------------------------------------- add, subtract
;;=real sub: (HL) = (HL) - (DE): the other way round, then its sign turned (the same bits).
real_sub:
        call    real_reverse_sub
        push    af
        call    real_unary_minus
        pop     af
        ret
;;=REAL REVERSE SUBTRACTION: (HL) = (DE) - (HL).   REAL ADDITION: (HL) = (HL) + (DE).
;;C; NC (and S) if it overflowed. BC, DE, IY corrupt.
;;The smaller one is brought down to the bigger's exponent in 40 bits (a guard byte under the
;;mantissa), added or taken away, the result brought up and rounded on the guard's top bit.
real_reverse_sub:
        inc     hl
        inc     hl
        inc     hl
        ld      a,(hl)
        xor     $80
        ld      (hl),a
        dec     hl
        dec     hl
        dec     hl
real_addition:
        push    hl                      ;the result's place
        inc     hl
        inc     hl
        inc     hl
        inc     hl
        inc     de
        inc     de
        inc     de
        inc     de
        ld      a,(de)
        or      a
        jp      z,_ra_keep              ;+ 0: as it is
        ld      b,a
        ld      a,(hl)
        or      a
        jp      z,_ra_other             ;0 +: the other one
        sub     b
        jr      nc,_ra_ord
        neg
        ex      de,hl                   ;HL -> the bigger's exponent, DE -> the smaller's
_ra_ord:
        cp      33
        jp      nc,_ra_bigger           ;too far below to count
        ld      c,a                     ;the shift
        push    hl
        pop     iy                      ;IY -> the bigger's exponent (its mantissa below)
        dec     de
        ld      a,(de)
        ld      b,a
        xor     (iy - 1)
        push    af                      ;S: the signs differ
        ld      a,b
        or      $80
        ld      b,a                     ;(the smaller's mantissa in B H L E for now)
        dec     de
        ld      a,(de)
        ld      h,a
        dec     de
        ld      a,(de)
        ld      l,a
        dec     de
        ld      a,(de)
        ld      e,a
        ld      d,b                     ;D E' ... : D H L E -> D E H L
        ld      a,e
        ld      e,h
        ld      h,l
        ld      l,a
        ld      b,0                     ;D E H L the mantissa, B the guard
        ld      a,c
_ra_by: sub     8                       ;whole bytes down
        jr      c,_ra_bi
        ld      b,l
        ld      l,h
        ld      h,e
        ld      e,d
        ld      d,0
        jr      _ra_by
_ra_bi: add     a,8
        jr      z,_ra_shd
        ld      c,a
        ld      a,b
_ra_bl: srl     d
        rr      e
        rr      h
        rr      l
        rra
        dec     c
        jr      nz,_ra_bl
        ld      b,a
_ra_shd:
        pop     af
        jp      m,_ra_sub
        ld      a,(iy - 4)              ;the same sign: added
        add     a,l
        ld      l,a
        ld      a,(iy - 3)
        adc     a,h
        ld      h,a
        ld      a,(iy - 2)
        adc     a,e
        ld      e,a
        ld      a,(iy - 1)
        set     7,a
        adc     a,d
        ld      d,a
        ld      c,(iy + 0)              ;the exponent
        ld      a,(iy - 1)              ;the sign
        jr      nc,m_round
        rr      d                       ;carried: down a bit, the exponent up
        rr      e
        rr      h
        rr      l
        rr      b
        inc     c
        jr      z,m_over
;;=m round
;D E H L a mantissa (its top bit set), B the guard under it, C the exponent, A bit 7 the sign;
;the result's address on the stack: rounded on the guard's top bit and put there. C set.
m_round:
        bit     7,b
        jr      z,m_put
        inc     l
        jr      nz,m_put
        inc     h
        jr      nz,m_put
        inc     e
        jr      nz,m_put
        inc     d
        jr      nz,m_put
        ld      d,$80
        inc     c
        jr      z,m_over
;;=m put: D E H L, C, A bit 7 as m round: put at the address on the stack (HL = it after).
m_put:
        xor     d                       ;D's top bit (1) becomes the sign
        and     $80
        xor     d
        ld      d,a
        ld      b,l
        ld      a,h
        pop     hl
        ld      (hl),b
        inc     hl
        ld      (hl),a
        inc     hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ld      (hl),c
        dec     hl
        dec     hl
        dec     hl
        dec     hl
        scf
        ret
;;=m over: too big (the result's address on the stack; A bit 7 the sign): the largest there
;;with that sign. NC, S.
m_over:
        pop     hl
m_over_hl:
        push    hl
        ld      (hl),$ff
        inc     hl
        ld      (hl),$ff
        inc     hl
        ld      (hl),$ff
        inc     hl
        or      $7f
        ld      (hl),a
        inc     hl
        ld      a,$ff
        ld      (hl),a
        pop     hl
        or      a
        ret
_ra_keep:
        pop     hl
        scf
        ret
_ra_other:                              ;(DE -> the other one's exponent)
        ex      de,hl
_ra_bigger:                             ;HL -> the exponent of the one that is the answer
        pop     de
        push    de
        dec     hl
        dec     hl
        dec     hl
        dec     hl
        ld      bc,5
        ldir
        pop     hl
        scf
        ret
_ra_sub:
        xor     a                       ;different signs: taken away
        sub     b
        ld      b,a
        ld      a,(iy - 4)
        sbc     a,l
        ld      l,a
        ld      a,(iy - 3)
        sbc     a,h
        ld      h,a
        ld      a,(iy - 2)
        sbc     a,e
        ld      e,a
        ld      a,(iy - 1)
        set     7,a
        sbc     a,d
        ld      d,a
        ld      c,(iy + 0)
        jr      nc,_rs_pos
        xor     a                       ;went below (the guard is 0): the other way round
        sub     l
        ld      l,a
        ld      a,0
        sbc     a,h
        ld      h,a
        ld      a,0
        sbc     a,e
        ld      e,a
        ld      a,0
        sbc     a,d
        ld      d,a
        ld      a,(iy - 1)
        cpl
        jr      m_norm
_rs_pos:
        ld      a,d
        or      e
        or      h
        or      l
        or      b
        jr      z,m_zero
        ld      a,(iy - 1)
;;=m norm
;D E H L B (not all zero), C, A bit 7 as m round, but the top bit maybe clear: brought up
;(the exponent down; below 1: zero), then m round.
m_norm:
        inc     d
        dec     d
        jp      m,m_round
        jr      nz,_mn_bits
        push    af
_mn_by: ld      a,c                     ;a byte up
        sub     8
        jr      c,_mn_under
        jr      z,_mn_under
        ld      c,a
        ld      d,e
        ld      e,h
        ld      h,l
        ld      l,b
        ld      b,0
        ld      a,d
        or      a
        jr      z,_mn_by
        pop     af
        bit     7,d
        jp      nz,m_round
_mn_bits:
        dec     c
        jr      z,m_zero
        sla     b
        adc     hl,hl
        rl      e
        rl      d
        jp      p,_mn_bits
        jp      m_round
_mn_under:
        pop     af
;;=m zero: the result (its address on the stack) is zero. C set, Z.
m_zero:
        pop     hl
m_zero_hl:                              ;(B corrupt)
        push    hl
        xor     a
        ld      b,5
_mz:    ld      (hl),a
        inc     hl
        djnz    _mz
        pop     hl
        scf
        ret


;;---------------------------------------------------------------------- multiply
;;=REAL MULTIPLICATION: (HL) = (HL) * (DE). C; NC (and S) if it overflowed.
;;(DE)'s mantissa is the multiplier, a byte at a time from the bottom (a zero byte: just the
;;product down 8 bits); (HL)'s mantissa (its bottom half in IX, its top half in m_y, the top
;;bit set) is added into the product H L D E for each 1. The bits that fall out of the
;;bottom go into C behind the multiplier's bits as they come out: C ends as the guard byte.
;;BC, DE, IX, IY corrupt.
real_multiplication:
        push    hl                      ;the result's place
        push    de
        pop     iy
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      ixl,e
        ld      ixh,d
        ld      d,a                     ;(its sign)
        or      $80
        ld      b,a
        ld      (m_y + 2),bc
        ld      a,(hl)
        or      a
        jp      z,m_zero
        ld      b,a
        ld      a,(iy + 4)
        or      a
        jp      z,m_zero
        add     a,b                     ;the exponents added, less the bias: BC (signed)
        ld      c,a
        ld      a,0
        adc     a,a
        ld      b,a
        ld      a,c
        sub     128
        ld      c,a
        jr      nc,_rm_e
        dec     b
_rm_e:  ld      a,(iy + 3)
        xor     d
        push    af                      ;the sign
        push    bc
        ld      hl,0
        ld      d,h
        ld      e,l
        ld      a,(iy + 0)
        call    m_mul_byte
        ld      a,(iy + 1)
        call    m_mul_byte
        ld      a,(iy + 2)
        call    m_mul_byte
        ld      a,(iy + 3)
        or      $80
        call    _mb_go
        ex      de,hl                   ;D E H L the mantissa
        ld      a,c                     ;the guard
;;=m fin
;D E H L a mantissa (its top bit set, or the next one), A the guard under it; on the stack:
;the exponent (16 bits, signed), the sign (AF), the result's address. Brought up a bit if it
;must be, rounded on the guard's top bit, and put (zero if the exponent is below 1; NC and S
;if above 255).
m_fin:
        pop     bc
        bit     7,d
        jr      nz,_mfin_n
        add     a,a
        adc     hl,hl
        rl      e
        rl      d
        dec     bc
_mfin_n:
        add     a,a
        jr      nc,_mfin_r
        inc     l
        jr      nz,_mfin_r
        inc     h
        jr      nz,_mfin_r
        inc     e
        jr      nz,_mfin_r
        inc     d
        jr      nz,_mfin_r
        ld      d,$80
        inc     bc
_mfin_r:
        ld      a,b
        or      a
        jr      nz,_mfin_range
        or      c
        jr      z,_mfin_zero
        pop     af
        jp      m_put
_mfin_range:
        pop     af
        bit     7,b
        jp      z,m_over
        jp      m_zero
_mfin_zero:
        pop     af
        jp      m_zero

;;=m mul byte: A = a byte of the multiplier: the product (H L D E) has the multiplicand
;;added for each of its 1s and goes down 8 bits (into C).
m_mul_byte:
        or      a
        jr      z,_mb_zero
_mb_go: ld      b,8
        rra
        ld      c,a
_mb_bit:
        jr      nc,_mb_sh
        ld      a,e
        add     a,ixl
        ld      e,a
        ld      a,d
        adc     a,ixh
        ld      d,a
        ld      a,(m_y + 2)
        adc     a,l
        ld      l,a
        ld      a,(m_y + 3)
        adc     a,h
        ld      h,a
_mb_sh: rr      h
        rr      l
        rr      d
        rr      e
        rr      c
        djnz    _mb_bit
        ret
_mb_zero:
        ld      e,d
        ld      d,l
        ld      l,h
        ld      h,a
        ret

;;---------------------------------------------------------------------- divide
;;=REAL DIVISION: (HL) = (HL) / (DE). C; NC and Z: division by zero; NC and S: it overflowed.
;;The remainder is in D E H L and the divisor in B, IYL, IXH, IXL; the quotient's bits are made
;;from the top, a byte at a time in C, 32 of them and one more to round on. A bit: if the
;;remainder's top byte is below the divisor's it's 0 without more ado; else the divisor comes
;;off. A divisor with nothing in its bottom half (a whole number below 65536, say) has a
;;shorter loop of its own (the remainder in HL DE, the divisor's top half in BC).
;;BC, DE, IX, IY corrupt.
real_division:
        push    hl                      ;the result's place
        push    hl
        pop     ix
        push    de
        pop     iy
        ld      a,(iy + 4)
        or      a
        jp      z,_rd_by0
        ld      b,a
        ld      a,(ix + 4)
        or      a
        jp      z,m_zero
        sub     b                       ;the exponents' difference, with the bias: BC (signed)
        ld      c,a
        sbc     a,a
        ld      b,a
        ld      a,c
        add     a,128
        ld      c,a
        jr      nc,_rd_e
        inc     b
_rd_e:  ld      a,(ix + 3)
        xor     (iy + 3)
        push    af                      ;the sign
        push    bc                      ;the exponent
        ld      a,(iy + 0)
        or      (iy + 1)
        jp      z,_rd_16
        ld      l,(ix + 0)
        ld      h,(ix + 1)
        ld      e,(ix + 2)
        ld      a,(ix + 3)
        or      $80
        ld      d,a
        ld      a,(iy + 0)
        ld      ixl,a
        ld      a,(iy + 1)
        ld      ixh,a
        ld      a,(iy + 3)
        or      $80
        ld      b,a
        ld      a,(iy + 2)
        ld      iyl,a
        call    _rd_c32                 ;the dividend not below the divisor: the first bit is
        jr      c,_rd_lt                ;that (the exponent up one); else the next
        ex      (sp),hl
        inc     hl
        ex      (sp),hl
        jr      _rd_go
_rd_lt: add     hl,hl
        rl      e
        rl      d
_rd_go: call    _rd_byte
        ld      a,c
        ld      (m_q + 3),a
        call    _rd_byte
        ld      a,c
        ld      (m_q + 2),a
        call    _rd_byte
        ld      a,c
        ld      (m_q + 1),a
        call    _rd_byte
        ld      a,c
        ld      (m_q),a
        jr      c,_rd_rnd               ;one more bit, to round on: the same test
        call    _rd_c32
        ccf
_rd_rnd:
        sbc     a,a
        ld      hl,(m_q)
        ld      de,(m_q + 2)
        jp      m_fin
_rd_by0:
        pop     hl
        ld      a,(ix + 3)              ;the largest, with the dividend's sign
        call    m_over_hl
        xor     a                       ;NC, Z
        ret

;;=rd byte: the quotient's next 8 bits: C. Entry and exit: carry if the remainder's top bit
;;has gone out of D (the divisor must come off).
_rd_byte:
        ld      c,1                     ;(a marker: out after 8)
_rd_bit:
        jr      c,_rd_sub
        ld      a,b
        cp      d
        jr      z,_rd_cmp
        jr      nc,_rd_put              ;below it: a 0
_rd_sub:
        ld      a,l
        sub     ixl
        ld      l,a
        ld      a,h
        sbc     a,ixh
        ld      h,a
        ld      a,e
        sbc     a,iyl
        ld      e,a
        ld      a,d
        sbc     a,b
        ld      d,a
        scf
_rd_put:
        rl      c
        jr      c,_rd_last
        add     hl,hl
        rl      e
        rl      d
        jp      _rd_bit
_rd_last:
        add     hl,hl
        rl      e
        rl      d
        ret
_rd_cmp:                                ;the top bytes the same: the rest decide
        call    _rd_c32x
        jr      nc,_rd_sub
        or      a
        jp      _rd_put
;;=rd c32: C if the remainder is below the divisor.
_rd_c32:
        ld      a,d
        cp      b
        ret     nz
_rd_c32x:
        ld      a,e
        cp      iyl
        ret     nz
        ld      a,h
        cp      ixh
        ret     nz
        ld      a,l
        cp      ixl
        ret

;the divisor's bottom half zero: HL DE over BC, the quotient's bytes made in A
_rd_16: ld      e,(ix + 0)
        ld      d,(ix + 1)
        ld      l,(ix + 2)
        ld      a,(ix + 3)
        or      $80
        ld      h,a
        ld      c,(iy + 2)
        ld      a,(iy + 3)
        or      $80
        ld      b,a
        or      a
        sbc     hl,bc
        add     hl,bc
        ld      a,1
        jr      c,_rd_s16s
        ex      (sp),hl
        inc     hl
        ex      (sp),hl
        or      a                       ;(the first bit: no shift before it)
        call    _rd16_trial
        jr      _rd16_rest
_rd_s16s:
        call    _rd16_byte
_rd16_rest:
        ld      (m_q + 3),a
        ld      a,1
        call    _rd16_byte
        ld      (m_q + 2),a
        ld      a,1
        call    _rd16_byte
        ld      (m_q + 1),a
        ld      a,1
        call    _rd16_byte
        ld      (m_q),a
        ld      a,$80
        call    _rd16_byte
        rrca                            ;the bit to round on: the guard's top
        ld      hl,(m_q)
        ld      de,(m_q + 2)
        jp      m_fin
_rd16_byte:
        sla     e
        rl      d
        adc     hl,hl
        jr      c,_rd16_f
_rd16_trial:
        sbc     hl,bc
        jr      nc,_rd16_1
        add     hl,bc
        add     a,a                     ;a 0 (the marker out: the byte's done)
        jr      nc,_rd16_byte
        ret
_rd16_f:
        or      a
        sbc     hl,bc
_rd16_1:
        scf
        adc     a,a
        jr      nc,_rd16_byte
        ret

;;---------------------------------------------------------------------- whole numbers
;;=INTEGER TO REAL: HL = a size (0-65535), A bit 7 = its sign, DE -> where the real goes.
;;Exit: HL = that address; A = the real's top byte. BC kept; DE corrupt.
integer_to_real:
        push    de
        push    bc
        or      $7f
        ld      b,a                     ;the sign's bit, over all 1s
        xor     a
        ld      (de),a
        inc     de
        ld      (de),a
        inc     de
        ld      c,$90                   ;16 whole bits
        or      h
        jr      nz,_itr_n
        ld      c,a
        or      l
        jr      z,_itr_put              ;zero
        ld      l,h                     ;below 256: A the 8 bits
        ld      c,$88
        jr      _itr_n
_itr_l: dec     c                       ;brought up until the top bit's set
        sla     l
        adc     a,a
_itr_n: jp      p,_itr_l
        and     b
_itr_put:
        ex      de,hl
        ld      (hl),e
        inc     hl
        ld      (hl),a
        inc     hl
        ld      (hl),c
        pop     bc
        pop     hl
        ret

;;=BINARY TO REAL: HL -> a 4-byte size, A bit 7 = its sign: made a real there. C set.
;;BC, DE, HL kept.
binary_to_real:
        push    bc
        ld      bc,$a000
        call    _b2r_de
        pop     bc
        ret
;;=REAL 5-byte to real: HL -> a 4-byte size, C a byte below it (40 bits in all), A bit 7 the
;;sign: made a real there (rounded). C set. DE, HL kept; BC corrupt.
real_5byte:
        ld      b,$a8
_b2r_de:
        push    de
        call    m_b2r
        pop     de
        ret
;;=m b2r: HL -> a 4-byte size, B the exponent a whole 4 bytes has, C the guard byte under them,
;;A bit 7 the sign: made a real there. C set. BC, DE corrupt.
;;=b2r in: the size in D E H L, A the exponent, B the sign, C the guard; the real's address on
;;the stack.
m_b2r:  push    hl
        push    bc
        ld      b,a
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ex      de,hl
        pop     af                      ;A the exponent
_b2r_in:
        inc     d
        dec     d
        call    p,_b2r_norm             ;the top bit clear: brought up
        sla     c                       ;rounded on the guard's top bit
        jr      nc,_b2r_s
        inc     l
        jr      nz,_b2r_s
        inc     h
        jr      nz,_b2r_s
        inc     e
        jr      nz,_b2r_s
        inc     d
        jr      nz,_b2r_s
        ld      d,$80
        inc     a
_b2r_s: ld      c,a
        ld      a,b
        jp      m_put
_b2r_norm:                              ;(Z: the top byte is 0)
        jr      nz,_b2r_bits
        ld      d,a
        ld      a,e
        or      h
        or      l
        or      c
        jr      z,_b2r_zero
        ld      a,d
_b2r_by:
        sub     8                       ;a byte up
        jr      c,_b2r_zero
        jr      z,_b2r_zero
        ld      d,e
        ld      e,h
        ld      h,l
        ld      l,c
        ld      c,0
        inc     d
        dec     d
        jr      z,_b2r_by
        ret     m
_b2r_bits:
        dec     a
        jr      z,_b2r_zero
        sla     c
        adc     hl,hl
        rl      e
        rl      d
        jp      p,_b2r_bits
        ret
_b2r_zero:
        pop     af                      ;(the return)
        jp      m_zero

;;=REAL TO INTEGER: HL -> a real: HL = its size rounded (a half up), A = its top byte (bit 7
;;the sign; 0 if the size is 0), S and Z from A; C if it fits 16 bits, else NC, S, HL as it was.
;;BC, DE kept.
real_to_integer:
        push    de
        push    bc
        push    hl
        inc     hl
        ld      c,(hl)                  ;C: the byte under the 16 bits kept
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      a,(hl)
        ld      b,a                     ;(the top byte, for the sign)
        or      $80
        ld      d,a
        inc     hl
        ld      a,(hl)                  ;the exponent: 128+16 for 16 whole bits
        cp      128
        jr      c,_rti_zero             ;below a half
        ld      l,a
        ld      a,144
        sub     l
        jr      c,_rti_big
        jr      z,_rti_rnd
        cp      8
        jr      c,_rti_bits
        ld      c,e                     ;8 bits down at once
        ld      e,d
        ld      d,0
        sub     8
        jr      z,_rti_rnd
_rti_bits:
        srl     d
        rr      e
        rr      c
        dec     a
        jr      nz,_rti_bits
_rti_rnd:
        rl      c
        jr      nc,_rti_fit
        inc     de
        ld      a,d
        or      e
        jr      z,_rti_big              ;(65535 and a half: too big)
_rti_fit:
        ld      a,d
        or      e
        jr      z,_rti_zero
        pop     hl
        ex      de,hl
        ld      a,b
        pop     bc
        pop     de
        or      a
        scf
        ret
_rti_zero:
        pop     hl
        ld      hl,0
        pop     bc
        pop     de
        xor     a
        scf
        ret
_rti_big:
        pop     hl
        pop     bc
        pop     de
        ld      a,$ff
        or      a
        ret

;;=REAL TO BINARY / REAL INT
;HL -> a real: its mantissa's four bytes become its size as a whole number (TO BINARY: rounded,
;a half up; INT: down), the exponent byte left. B = its sign (bit 7), C = how many of the bytes
;are used (1-4). C set; NC and S if it's too big for 4 bytes (it's whole already: left as it
;is). DE, HL kept. (FIX, then one more on the size if it must be.)
real_to_binary:
        call    real_fix
        ret     nc
        ret     p                       ;below a half under the point: as it is
        jr      _mw_more
real_int:
        call    real_fix
        ret     nc
        ret     z                       ;whole
        bit     7,b
        ret     z                       ;above 0: as it is
_mw_more:
        push    hl
        ld      a,c
_mw_ml: inc     (hl)
        jr      nz,_mw_md
        inc     hl
        dec     a
        jr      nz,_mw_ml
        inc     (hl)                    ;(a byte more)
        inc     c
_mw_md: pop     hl
        scf
        ret
;;=REAL FIX
;HL -> a real: its mantissa's four bytes become its size as a whole number (towards 0), the
;exponent byte left. B = its sign (bit 7), C = how many of the bytes are used (1-4). C set, and
;A = what was below the point (its top byte, bit 0 set too if any byte under that wasn't 0; Z:
;nothing, S: a half or more). NC and S if it's too big for 4 bytes (it's whole already: left
;as it is, BC too). DE, HL kept.
real_fix:
        push    de
        push    hl
        inc     hl
        inc     hl
        inc     hl
        inc     hl
        ld      a,(hl)                  ;the exponent
        or      a
        jr      z,_mw_zero
        ld      e,a
        ld      a,160
        sub     e                       ;how far down the point is
        jr      c,_mw_big
        dec     hl
        ld      b,(hl)
        set     7,b
        dec     hl
        ld      c,(hl)
        dec     hl
        ld      d,(hl)
        dec     hl
        ld      e,(hl)                  ;B C D E the mantissa
        ld      hl,0                    ;H the last byte gone below the point, L any before it
        cp      33
        jr      c,_mw_by
        ld      h,b                     ;below a half: nothing whole; what 33 bits down leaves
        srl     h
        inc     l
        xor     a
        jr      _mw_nil
_mw_zero:
        ld      h,a
        ld      l,a
_mw_nil:
        ld      b,a
        ld      c,a
        ld      d,a
        ld      e,a
        jr      _mw_done
_mw_by: cp      8
        jr      c,_mw_bi
        sub     8
        inc     e
        dec     e
        jr      z,_mw_b1
        ld      l,e                     ;(L: not 0 once a byte that isn't has gone below)
_mw_b1: ld      h,e
        ld      e,d
        ld      d,c
        ld      c,b
        ld      b,0
        jr      _mw_by
_mw_bi: or      a
        jr      z,_mw_done
_mw_bl: srl     b
        rr      c
        rr      d
        rr      e
        rr      h
        dec     a
        jr      nz,_mw_bl
_mw_done:
        ld      a,l
        or      a
        jr      z,_mw_fr
        ld      a,1
_mw_fr: or      h                       ;what's below the point, for the exit
        pop     hl
        push    hl
        ld      (hl),e
        ld      e,a
        inc     hl
        ld      (hl),d
        inc     hl
        ld      (hl),c
        inc     hl
        ld      a,(hl)                  ;the top byte: the sign
        ld      (hl),b
        and     $80
        ld      b,a
        ld      c,4                     ;how many bytes are used
        xor     a
_mw_cn: or      (hl)
        jr      nz,_mw_ce
        dec     hl
        dec     c
        jr      nz,_mw_cn
        inc     c
_mw_ce: ld      a,e
        pop     hl
        pop     de
        or      a
        scf
        ret
_mw_big:                                ;(A = 160 - the exponent: S, NC)
        pop     hl
        pop     de
        or      a
        ret
