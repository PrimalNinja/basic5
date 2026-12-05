;; InfixOperators.asm - in ROM A (the core) only
;;<< INFIX OPERATORS
;;< Infix +, -, *, / etc. including boolean operators
;;=========================================
;; infix plus +
infix_plus_:  ; 1.1: &FD0C
        call    convert_accum_and_param_to_same_numeric_type
        jr      nc,_infix_plus__5 ;(+$09)
        call    INT_addition_with_overflow_test
        jp      c,store_HL_in_accumulator_as_INT
        call    convert_INT_accum_and_INT_param_to_REAL
_infix_plus__5:  ; 1.1: &FD1A
        call    REAL_ADDITION     ;firmware REAL addition
        ret     c

;;=overflow error
overflow_error_B:  ; 1.1: &FD1E
        jp      overflow_error

;;==========================================
;; infix minus -
infix_minus_:  ; 1.1: &FD21
        call    convert_accum_and_param_to_same_numeric_type
        jr      nc,_infix_minus__5;(+$09)
        call    INT_subtraction_with_overflow_test
        jp      c,store_HL_in_accumulator_as_INT
        call    convert_INT_accum_and_INT_param_to_REAL
_infix_minus__5:  ; 1.1: &FD2F
        call    REAL_REVERSE_SUBTRACTION;firmware REAL reverse subtraction
        ret     c

        jr      overflow_error_B  ;(-$17)

;;==========================================
;; infix multiply *
infix_multiply_:  ; 1.1: &FD35
        call    convert_accum_and_param_to_same_numeric_type
        jr      nc,_infix_multiply__5;(+$09)
        call    INT_multiply_with_overflow_test
        jp      c,store_HL_in_accumulator_as_INT
        call    convert_INT_accum_and_INT_param_to_REAL
_infix_multiply__5:  ; 1.1: &FD43
        call    REAL_MULTIPLICATION;firmware REAL mltiplication
        ret     c

        jr      overflow_error_B  ;(-$2b)

;;===============================================
;; infix comparisons (plural)
infix_comparisons_plural:  ; 1.1: &FD49
        call    convert_accum_and_param_to_same_numeric_type
        jp      c,prob_compare_DE_to_HL
        jp      REAL_COMPARISON   ;firmwware REAL compare

;;=============================================
;;infix divide /
infix_divide_:  ; 1.1: &FD52
        call    convert_accum_and_param_to_REAL
        ex      de,hl
        push    de
        call    REAL_DIVISION     ;firmware REAL division??
        pop     de
        ld      bc,$0005
        ldir
        ret     c

        jp      z,division_by_zero_error
        jp      overflow_error

;;=================================================
;;infix integer division
infix_integer_division:  ; 1.1: &FD67
        call    _function_cint_6
        ex      de,hl
        call    INT_division_with_overflow_test
        jp      c,store_HL_in_accumulator_as_INT
        jr      z,_infix_mod_4    ;(+$10)
        ld      hl,$8000
        jp      set_accumulator_as_REAL_from_unsigned_INT

;;=================================================
;;infix MOD
infix_MOD:  ; 1.1: &FD79
        call    _function_cint_6
        ex      de,hl
        call    INT_modulo
        jp      c,store_HL_in_accumulator_as_INT
_infix_mod_4:  ; 1.1: &FD83
        call    byte_following_call_is_error_code
        defb $0b                  ;Inline error code: Division by zero

;;============================================
;; infix AND
infix_AND:  ; 1.1: &FD87
        call    _function_cint_6
        ld      a,e
        and     l
        ld      l,a
        ld      a,h
        and     d

;;=infix logic done
infix_logic_done:  ; 1.1: &FD8F
        jp      store_AL_in_accumulator_as_INT

;;=============================================
;; infix OR
infix_OR:  ; 1.1: &FD92
        call    _function_cint_6
        ld      a,e
        or      l
        ld      l,a
        ld      a,d
        or      h
        jr      infix_logic_done  ;(-$0d)

;;==============================================
;; infix XOR
infix_XOR:  ; 1.1: &FD9C
        call    _function_cint_6
        ld      a,e
        xor     l
        ld      l,a
        ld      a,h
        xor     d
        jr      infix_logic_done  ;(-$17)

;;===============================================
;;bitwise complement/invert
bitwise_complementinvert:  ; 1.1: &FDA6
        call    function_CINT
        ld      a,l
        cpl
        ld      l,a
        ld      a,h
        cpl
        jr      infix_logic_done  ;(-$21)
