;; maths.asm - the maths pack's functions: powers of ten, number-to-text, square root, log, exp,
;; sine, cosine, tangent, arctangent, power, random numbers. (The basics are in mbase.asm.)
;;
;; The functions give the 6128 firmware's results bit for bit: each works on the real itself
;; with mbase.asm's add, subtract, multiply and divide, in the same steps with the same
;; constants (three temporaries: m_ta, m_tb, m_tc).
;; An entry that can't give an answer returns NC: with Z for a division by zero, S for an
;; overflow, neither for an argument it can't take.

X_SIZE          equ     5

;;---------------------------------------------------------------------- moving
;;=x to tc: m_tc = (HL). Exit: HL = m_tc, DE = the real.   x de tc: m_tc = (DE). HL = m_tc.
x_to_tc:
        ex      de,hl
x_de_tc:
        ld      hl,m_tc
        jp      real_copy
;;=x to ta: m_ta = (HL). Exit: HL = m_ta, DE = the real.
;;=x put: (DE) = (HL). Exit: HL = where it went, DE = where it came from.
x_to_ta:
        ld      de,m_ta
x_put:  ex      de,hl
        jp      real_copy
;;=REAL PI: (HL) = pi.   x set one: (HL) = 1.   C set; DE -> the constant.
real_pi:
        ld      de,x_pi
        jp      real_copy
x_set_one:
        ld      de,x_one
        jp      real_copy
;;=f expo: IX = HL -> a real: A = its exponent less 128, C set; a zero: A = 0, Z, NC.
f_expo: push    hl
        pop     ix
        ld      a,(ix + 4)
        or      a
        ret     z
        sub     128
        scf
        ret
;;=f big: HL -> a real, B = an exponent (less 128, below 0): NC if the real is 0 or its
;;exponent isn't above B (too small to count); else C. A as f expo's; IX = HL.
f_big:  call    f_expo
        ret     p
        cp      b
        ret     z
        ccf
        ret
;;=f square: m_tb = (HL), then (HL) = (HL) squared. (Multiply's C / NC.)
f_square:
        ld      de,m_tb
        call    x_put
        ex      de,hl
        jp      real_multiplication
;;=f recip: (HL) = 1 / (HL). (Divide's C / NC.)
f_recip:
        call    x_to_tc
        ex      de,hl
        push    de
        call    x_set_one
        pop     de
        jp      real_division
;;=f odd: HL -> x, DE -> a series: m_tb = x, then f poly on x squared: (HL) = P(x^2).
;;=f poly: HL -> u, DE -> a series (a count, then that many coefficients, the top term's
;;first): (HL) = the series in u: the first, then for each of the rest: times u, plus it.
;;Exit: HL as it was, DE = m_tb. (m_tc used.)
f_odd:  push    de
        call    f_square
        pop     de
f_poly: push    de
        call    x_to_tc                 ;u
        ex      de,hl
        pop     de
        ld      a,(de)
        ld      b,a
        inc     de
        call    real_copy               ;the first
_fpo:   dec     b
        jr      z,_fpo_e
        push    bc
        push    de
        ld      de,m_tc
        call    real_multiplication
        pop     de
        inc     de
        inc     de
        inc     de
        inc     de
        inc     de
        push    de
        call    real_addition
        pop     de
        pop     bc
        jr      _fpo
_fpo_e: ld      de,m_tb
        ret
;;=f frac: HL -> x, DE -> a constant c, A: Z = plain, NZ = half added: x = x * c (+ 1/2), then
;;n = it rounded to a whole number and x = x - n. Exit: C; DE = n's size, S if n is below 0,
;;IX = HL. NC (and neither Z nor S) if n is too big (65536 or more).
f_frac0:
        xor     a
f_frac: push    af
        call    real_multiplication
        pop     af
        ld      de,x_half
        call    nz,real_addition
        push    hl
        call    real_to_integer
        jr      nc,_ffr_big
        pop     de
        push    hl                      ;n's size
        push    af                      ;its sign
        push    de
        ld      de,m_tb
        call    integer_to_real         ;n
        pop     hl
        ld      de,m_tb
        call    real_sub
        push    hl
        pop     ix
        pop     af
        pop     de
        scf
        ret
_ffr_big:
        pop     hl
        xor     a
        inc     a
        ret

;;---------------------------------------------------------------------- powers of ten
;;=REAL 10A: (HL) = (HL) * 10^A (A signed). C, or NC and S if it overflowed.
;;=m ten: (HL) = (HL) / 10^A (below 0: times 10^-A): by 10^13 for each 13 in it, then once
;;by the rest's (each of 10^1 to 10^13 is exact).
real_10a:
        neg
m_ten:  or      a
        scf
        ret     z
        ld      c,a
        jp      p,_mt_l
        neg
_mt_l:  ld      de,x_pow10 + 12 * X_SIZE
        sub     13
        jr      z,_mt_op
        jr      c,_mt_ix
        push    bc
        push    af
        call    _mt_op
        pop     af
        pop     bc
        jr      _mt_l
_mt_ix: ld      b,a                     ;(below 13: back down the table)
        add     a,a
        add     a,a
        add     a,b
        add     a,e
        ld      e,a
        ld      a,$ff
        adc     a,d
        ld      d,a
_mt_op: ld      a,c
        or      a
        jp      p,real_division
        jp      real_multiplication

;;=REAL prepare for decimal
;HL -> a real: its size becomes a 4-byte whole number n of up to 9 digits there, the real
;being n * 10^E (rounded). Exit: HL -> n's top byte in use, C = how many bytes, B and D the
;sign (1, &FF), E the power. (0: n is 0, HL as it was, C = 1, B and E = 0, Z.)
real_prepare_decimal:
        call    real_signum
        ld      b,a
        jr      z,_pd_zero
        call    m,real_unary_minus
        push    hl
        pop     ix
        ld      a,(ix + 4)
        sub     128
        ld      e,a
        sbc     a,a
        ld      d,a                     ;DE = the exponent (signed): the power is about 77/256 of it
        push    hl
        ld      l,e
        ld      h,d
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,de
        add     hl,hl
        add     hl,de
        add     hl,hl
        add     hl,hl
        add     hl,de
        ld      a,h
        sub     9
        ld      c,a
        pop     hl
        push    bc                      ;the sign, the power
        call    nz,m_ten
_pd_lo: ld      de,x_d8
        call    real_comparison
        jr      nc,_pd_hi
        ld      de,x_pow10
        call    real_multiplication
        pop     de
        dec     e
        push    de
        jr      _pd_lo
_pd_hi: ld      de,x_d9
        call    real_comparison
        jr      c,_pd_ok
        ld      de,x_pow10
        call    real_division
        pop     de
        inc     e
        push    de
        jr      _pd_hi
_pd_ok: call    real_to_binary
        ld      a,c
        pop     de
        ld      b,d
        dec     a
        add     a,l
        ld      l,a
        ret     nc
        inc     h
        ret
_pd_zero:
        ld      e,a
        ld      (hl),a
        ld      c,1
        ret

;;---------------------------------------------------------------------- functions
;;=SET ANGLE MODE: A = 0 radians, else degrees.
set_angle_mode:
        ld      (m_deg),a
        ret

;;=REAL LOG / REAL LOG10: (HL) = ln (HL) / log10 (HL). NC (and S) if it's 0 or below.
;x = f * 2^n with f from sqrt(1/2) to sqrt 2: t = (f - 1) / (f + 1), log2 f = t P(t^2);
;then (that + n) * ln 2 (or log10 2).
real_log10:
        ld      de,x_log2
        jr      _lg
real_log:
        ld      de,x_ln2
_lg:    call    real_signum
        dec     a
        cp      1
        ret     nc
        push    de                      ;the constant
        call    f_expo
        push    af                      ;n
        ld      (ix + 4),128            ;f
        ld      de,x_sqrth
        call    real_comparison
        jr      nc,_lg_f
        inc     (ix + 4)                ;below sqrt(1/2): twice it, n one less
        pop     af
        dec     a
        push    af
_lg_f:  call    x_to_tc
        push    de
        ld      de,x_one
        call    real_addition           ;f + 1
        ex      (sp),hl
        ld      de,x_one
        call    real_sub                ;f - 1
        pop     de
        call    real_division           ;t
        ld      de,x_logser
        call    f_odd
        call    real_multiplication     ;t P(t^2)
        pop     bc                      ;B = n
        push    hl
        ld      a,b
        or      a
        jp      p,_lg_n
        neg
_lg_n:  ld      l,a
        ld      h,0
        ld      a,b
        ld      de,m_tb
        call    integer_to_real         ;n
        pop     hl
        ld      de,m_tb
        call    real_addition
        pop     de
        jp      real_multiplication

;;=REAL EXP: (HL) = e^(HL). NC (and S) if it's too big.
;x / ln 2 = n + f (n the nearest whole number): 2^f = 1/2 + f Q(f^2) / (P(f^2) - f Q(f^2)),
;doubled, times 2^n: the exponent.
real_exp:
        ld      b,$e1
        call    f_big
        jp      nc,x_set_one            ;next to nothing: 1
        ld      de,x_exp_hi
        call    real_comparison
        jp      p,_ex_over
        ld      de,x_exp_lo
        call    real_comparison
        jp      m,m_zero_hl
        ld      de,x_rln2
        call    f_frac0                 ;f; DE = n's size, S its sign
        ld      a,e
        jp      p,_ex_n
        neg
_ex_n:  push    af                      ;n
        call    f_square                ;m_tb = f, x = f^2
        call    x_to_ta
        push    de
        ld      de,x_expp
        call    f_poly                  ;m_ta = P
        ex      (sp),hl
        ld      de,x_expq
        call    f_poly                  ;x = Q
        call    real_multiplication     ;f Q
        pop     de
        push    hl
        ex      de,hl
        call    real_sub                ;P - f Q
        ex      de,hl
        pop     hl
        call    real_division
        ld      de,x_half
        call    real_addition
        pop     af
        push    hl
        pop     ix
        scf
        adc     a,(ix + 4)
        ld      (ix + 4),a
        scf
        ret
_ex_over:
        xor     a
        jp      m_over_hl

;;=REAL SQR: (HL) = its square root: (HL) to the power 1/2.
;;=REAL POWER: (HL) = (HL) ^ (DE). C; NC if it can't be done (Z: 0 to a power below 0; S: it
;;overflowed; neither: a number below 0 to a power that isn't whole).
;A whole power below 39: multiplied up (squared for each of the power's bits from the top
;down, times x for each 1), 1 / that for a power below 0; else e^(y ln |x|), minus for a
;number below 0 to an odd power.
real_sqr:
        ld      de,x_half
real_power:
        ex      de,hl
        call    real_signum
        ex      de,hl
        jp      z,x_set_one             ;to the power 0: 1
        push    af                      ;y's sign
        call    real_signum
        jr      z,_pw_zero
        ld      b,a                     ;x's sign
        call    m,real_unary_minus
        push    hl
        call    _pw_kind
        pop     hl
        jr      c,_pw_int
        ex      (sp),hl
        pop     hl
        jp      m,_pw_bad
        push    bc
        push    de
        call    real_log
        pop     de
        call    c,real_multiplication
        call    c,real_exp
_pw_sign:
        pop     bc
        ret     nc
        ld      a,b
        or      a
        call    m,real_unary_minus
        scf
        ret
_pw_zero:
        pop     af
        scf
        ret     p                       ;0 to a power above 0: 0
        xor     a
        call    m_over_hl
        xor     a                       ;below 0: a division by zero (NC, Z)
        ret
_pw_bad:
        xor     a
        inc     a
        ret
;the power by multiplying: A = it (1-38); on the stack y's sign
_pw_int:
        ld      c,a
        pop     af
        push    bc                      ;(B the result's sign)
        push    af
        ld      a,c
        scf
_pwi_t: adc     a,a                     ;its top bit out, a marker bit behind the rest
        jr      nc,_pwi_t
        ld      b,a
        call    x_to_ta                 ;x kept
        ex      de,hl
        ld      a,b
_pwi_l: add     a,a
        jr      z,_pwi_e
        push    af
        call    f_square
        jr      nc,_pwi_o
        pop     af
        jr      nc,_pwi_l
        push    af
        ld      de,m_ta
        call    real_multiplication
        jr      nc,_pwi_o
        pop     af
        jr      _pwi_l
_pwi_e: pop     af
        scf
        call    m,f_recip
        jr      _pw_sign
_pwi_o: pop     af                      ;too big: 0 for a power below 0, else an overflow
        pop     af
        pop     bc
        jp      m,m_zero_hl
        ld      a,b
        jp      m_over_hl
;what kind of power: HL -> x, DE -> y, B = x's sign. C: y is whole and below 39: A = its size;
;B the result's sign (x's for an odd y, else 0). NC: not; S if x is below 0 and y isn't whole.
_pw_kind:
        push    bc
        call    x_de_tc
        call    real_fix
        ld      a,c
        pop     bc
        jr      nc,_pwk_n
        jr      z,_pwk_w
_pwk_n: ld      a,b
        or      a
        ret
_pwk_w: ld      c,a
        ld      a,(hl)
        rra
        sbc     a,a
        and     b
        ld      b,a
        ld      a,c
        cp      2
        sbc     a,a
        ret     nc                      ;256 or more: by log and exp
        ld      a,(hl)
        cp      39
        ret     c
        xor     a
        ret

;;=REAL SINE / REAL COSINE: (HL) = its sine / cosine (in degrees in that mode).
;;NC if it's too big to do (65536 half turns or more).
;x / pi (or / 180) = n + f, n the nearest whole number of half turns (cosine: |x|, and a
;half added first): sin(f pi), minus for an odd n, is q P(q^2) with q = 2 f.
real_cosine:
        call    real_signum
        call    m,real_unary_minus
        or      1
        jr      _sc
real_sine:
        xor     a
_sc:    push    af
        ld      de,x_rpi
        ld      b,$f0
        ld      a,(m_deg)
        or      a
        jr      z,_sc_m
        ld      de,x_r180
        ld      b,$f6
_sc_m:  call    f_big
        jr      nc,_sc_tiny
        pop     af
        call    f_frac
        ret     nc
        ld      a,e
        rra
        call    c,real_unary_minus
        ld      b,$e8
        call    f_big
        jp      nc,m_zero_hl
        inc     (ix + 4)
        ld      de,x_sinser
        call    f_odd
        jp      real_multiplication
_sc_tiny:                               ;next to nothing: cosine 1; sine itself (in radians)
        pop     af
        jp      nz,x_set_one
        ld      a,(m_deg)
        cp      1
        ret     c
        ld      de,x_d2r
        jp      real_multiplication

;;=REAL TANGENT: (HL) = its tangent: sine / cosine.
real_tangent:
        call    x_to_ta
        push    de
        call    real_cosine
        ex      (sp),hl
        call    c,real_sine
        pop     de
        jp      c,real_division
        ret

;;=REAL ARCTANGENT: (HL) = its arctangent (in degrees in that mode).
;|x| below 1: t P(t^2); else pi/2 less that of 1 / |x|.
real_arctangent:
        call    real_signum
        push    af
        call    m,real_unary_minus
        ld      b,$f0
        call    f_big
        jr      nc,_at_tiny
        dec     a
        push    af
        call    p,f_recip
        ld      de,x_atnser
        call    f_odd
        call    real_multiplication
        pop     af
        ld      de,x_pio2
        call    p,real_reverse_sub
_at_tiny:
        ld      a,(m_deg)
        or      a
        ld      de,x_r2d
        call    nz,real_multiplication
        pop     af
        call    m,real_unary_minus
        scf
        ret

;;---------------------------------------------------------------------- random numbers
;;=REAL INIT RANDOM: the generator to its start.
real_init_random:
        ld      hl,$8965
        ld      (m_seed + 2),hl
        ld      hl,$6c07
        ld      (m_seed),hl
        ret
;;=REAL RANDOMIZE seed: HL -> a real: the generator's start, xor the real's first 4 bytes.
real_randomize:
        push    hl
        ex      de,hl
        call    real_init_random
        ld      hl,m_seed
        ld      b,4
_rr:    ld      a,(de)
        xor     (hl)
        ld      (hl),a
        inc     hl
        inc     de
        djnz    _rr
        pop     hl
        ret
;;=REAL RND: (HL) = the next random number (0 <= n < 1).  REAL RND0: (HL) = the last again.
;;The generator, s a 32-bit number: p = s + 1, then s = (p's low half * &8965) + ((p's high half
;;* &F56C + &6C07) << 16), modulo 2^32; the number is s / 2^32.
real_rnd:
        push    hl
        ld      hl,(m_seed)
        ld      de,(m_seed + 2)
        inc     hl
        ld      a,h
        or      l
        jr      nz,_rn1
        inc     de
_rn1:   push    de                      ;p's high half
        ld      b,h
        ld      c,l
        ld      de,$8965
        call    mul16                   ;DEHL = its low half * &8965
        ld      (m_seed),hl
        pop     bc
        push    de                      ;(the product's high half)
        ld      de,$f56c
        call    mul16
        pop     de
        add     hl,de
        ld      de,$6c07
        add     hl,de
        ld      (m_seed + 2),hl
        pop     hl
real_rnd0:
        push    hl
        ld      hl,(m_seed)
        ld      de,(m_seed + 2)
        ld      bc,0                    ;(B: above 0)
        ld      a,$80                   ;(a whole 4 bytes: below 1)
        jp      _b2r_in
;;=mul16: DEHL = BC * DE.
mul16:  ld      hl,0
        ld      a,16
_m16:   add     hl,hl
        rl      e
        rl      d
        jr      nc,_m16n
        add     hl,bc
        jr      nc,_m16n
        inc     de
_m16n:  dec     a
        jr      nz,_m16
        ret

        include "mconst.asm"
