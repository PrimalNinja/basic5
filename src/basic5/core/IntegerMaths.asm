;; IntegerMaths.asm - in ROM A (the core) only
;;<< INTEGER MATHS
;;< (used both internally and by functions)
;;=====================================
;;unknown maths fixup
unknown_maths_fixup:  ; 1.1: &DD2A
        ld      b,h
        call    negate_HL_if_negative_and_test_if_INT
        jr      set_E_zero_C_to_2_int_type;(+$02)

;;=set B zero E zero C to 2 int type
set_B_zero_E_zero_C_to_2_int_type:  ; 1.1: &DD30
        ld      b,$00
;;=set E zero C to 2 int type
set_E_zero_C_to_2_int_type:  ; 1.1: &DD32
        ld      e,$00
        ld      c,$02
        ret

;;=unknown maths fixup
;Bit 7 of B = invert value in HL
unknown_maths_fixup_B:  ; 1.1: &DD37
        ld      a,h
        or      a
        jp      m,unknown_maths_fixup_C
        or      b
        jp      m,negate_HL_and_test_if_INT
        scf
        ret

;;--------------------------------------------------------------
;;=unknown maths fixup
unknown_maths_fixup_C:  ; 1.1: &DD42
        xor     $80               ;Toggle bit 7
        or      l
        ret     nz

        ld      a,b
        scf
        adc     a,a               ;A = 2 * B + 1
        ret

;;================================================================
;;INT addition with overflow test
INT_addition_with_overflow_test:  ; 1.1: &DD4A
        or      a
        adc     hl,de
        scf
        ret     po

        or      $ff
        ret

;;==============================================
;;INT subtraction with overflow test
INT_subtraction_with_overflow_test:  ; 1.1: &DD52
        ex      de,hl
        or      a
        sbc     hl,de
        scf
        ret     po

        or      $ff
        ret

;;=============================================
;;INT multiply with overflow test
INT_multiply_with_overflow_test:  ; 1.1: &DD5B
        call    make_both_operands_positive
        call    do_16x16_multiply_with_overflow
        jp      nc,unknown_maths_fixup_B;negate result if operands where different signs (B bit 7 set) and ??
        or      $ff
        ret

;;=make both operands positive
make_both_operands_positive:  ; 1.1: &DD67
        ld      a,h
        xor     d
        ld      b,a               ;Bit 7 of B = are both operands the same sign?
        ex      de,hl
        call    negate_HL_if_negative_and_test_if_INT
        ex      de,hl
        jp      negate_HL_if_negative_and_test_if_INT

;;=do 16x16 multiply with overflow
do_16x16_multiply_with_overflow:  ; 1.1: &DD72
        ld      a,h
        or      a
        jr      z,_do_16x16_multiply_with_overflow_8;(+$05)
        ld      a,d
        or      a
        scf
        ret     nz

        ex      de,hl
_do_16x16_multiply_with_overflow_8:  ; 1.1: &DD7B
        or      l
        ret     z

        ld      a,d
        or      e
        ld      a,l
        ld      l,e
        ld      h,d
        ret     z

        cp      $03
        jr      c,_do_16x16_multiply_with_overflow_30;(+$10)
        scf
_do_16x16_multiply_with_overflow_19:  ; 1.1: &DD88
        adc     a,a
        jr      nc,_do_16x16_multiply_with_overflow_19;(-$03)
_do_16x16_multiply_with_overflow_21:  ; 1.1: &DD8B
        add     hl,hl
        ret     c

        add     a,a
        jr      nc,_do_16x16_multiply_with_overflow_27;(+$02)
        add     hl,de
        ret     c

_do_16x16_multiply_with_overflow_27:  ; 1.1: &DD92
        cp      $80
        jr      nz,_do_16x16_multiply_with_overflow_21;(-$0b)
        ret

_do_16x16_multiply_with_overflow_30:  ; 1.1: &DD97
        cp      $01
        ret     z

        add     hl,hl
        ret

;;===================
;;INT division with overflow test
INT_division_with_overflow_test:  ; 1.1: &DD9C
        call    _int_modulo_5
_int_division_with_overflow_test_1:  ; 1.1: &DD9F
        jp      c,unknown_maths_fixup_B
        ret

;;=INT modulo
INT_modulo:  ; 1.1: &DDA3
        ld      c,h
        call    _int_modulo_5
        ex      de,hl
        ld      b,c
        jr      _int_division_with_overflow_test_1;(-$0c)

_int_modulo_5:  ; 1.1: &DDAB
        call    make_both_operands_positive
_int_modulo_6:  ; 1.1: &DDAE
        ld      a,d
        or      e
        ret     z

        push    bc
        ex      de,hl
        ld      b,$01
        ld      a,h
        or      a
        jr      nz,_int_modulo_21 ;(+$09)
        ld      a,d
        cp      l
        jr      c,_int_modulo_21  ;(+$05)
        ld      h,l
        ld      l,$00
        ld      b,$09
_int_modulo_21:  ; 1.1: &DDC2
        ld      a,e
        sub     l
        ld      a,d
        sbc     a,h
        jr      c,_int_modulo_30  ;(+$05)
        inc     b
        add     hl,hl
        jr      nc,_int_modulo_21 ;(-$0a)
        ccf
_int_modulo_30:  ; 1.1: &DDCD
        ccf
        ld      a,b
        ld      b,h
        ld      c,l
        ld      hl,RESET_ENTRY
        jr      _int_modulo_45    ;(+$0e)

_int_modulo_36:  ; 1.1: &DDD6
        rr      b
        rr      c
        ex      de,hl
        sbc     hl,bc
        jr      nc,_int_modulo_42 ;(+$01)
        add     hl,bc
_int_modulo_42:  ; 1.1: &DDE0
        ex      de,hl
        ccf
        adc     hl,hl
_int_modulo_45:  ; 1.1: &DDE4
        dec     a
        jr      nz,_int_modulo_36 ;(-$11)
        scf
        pop     bc
        ret

;;--------------------------------------------------------------
;;=negate HL if negative and test if INT
negate_HL_if_negative_and_test_if_INT:  ; 1.1: &DDEA
        ld      a,h
        or      a
        ret     p                 ;if HL is >= 0

;;=negate HL and test if INT
;HL = -HL, then test if it's a valid INT value
;Returns NC if the result is not a valid INT
negate_HL_and_test_if_INT:  ; 1.1: &DDED
        xor     a
        sub     l
        ld      l,a               ;L = -L
        sbc     a,h               ;H = -L - H
        sub     l                 ;H = -L - H - L
        cp      h
        ld      h,a
        scf
        ret     nz

        cp      $01
        ret

;;--------------------------------------------------------------
;;=unknown test HL
;; HL = value

;; HL = 0?
unknown_test_HL:  ; 1.1: &DDF9
        ld      a,h
        or      l
        ret     z                 ;return if HL = 0

        ld      a,h
        add     a,a               ;A = H + H
        sbc     a,a               ;A = H + H - H
        ret     c

        inc     a
        ret

;;==================================================
;;prob compare DE to HL?
;if HL >= 0 and DE=HL then A := 0
prob_compare_DE_to_HL:  ; 1.1: &DE02
        ld      a,h
        xor     d
        ld      a,h
        jp      p,_prob_compare_de_to_hl_9;if H >= 0 then if DE=HL then return with A=A+1
        add     a,a               ;If A > &7f then set A to &ff, otherwise 0

_prob_compare_de_to_hl_5:  ; 1.1: &DE09
        sbc     a,a               ;if carry, A will be &ff, otherwise 0
        ret     c                 ;A=&ff

        inc     a                 ;A=1
        ret

_prob_compare_de_to_hl_9:  ; 1.1: &DE0D
        cp      d
        jr      nz,_prob_compare_de_to_hl_5;(-$07) if A <> D
        ld      a,l
        sub     e
        jr      nz,_prob_compare_de_to_hl_5;(-$0b) if A,L <> DE
        ret                       ;A=0
