;; MathsAgain.asm - in ROM A (the core) only
;;<< MATHS FUNCTIONS MIN, MAX and ROUND
;;========================================================================
;; function MIN
function_MIN:  ; 1.1: &D23F
        ld      b,$ff
        jr      _function_max_1   ;(+$02)

;;========================================================================
;; function MAX
function_MAX:  ; 1.1: &D243
        ld      b,$01
;;------------------------------------------------------------------------
_function_max_1:  ; 1.1: &D245
        call    eval_expression
_function_max_2:  ; 1.1: &D248
        call    next_token_if_prev_is_comma
        jp      nc,next_token_if_close_bracket;check for close bracket
        call    probably_push_accumulator_on_execution_stack
        call    eval_expression
        push    hl
        ld      a,c
        call    probably_remove_A_bytes_off_execution_stack_and_get_address
        push    bc
        push    hl
        call    infix_comparisons_plural
        pop     hl
        pop     bc
        or      a
        jr      z,_function_max_18;(+$04)
        cp      b
        call    nz,copy_atHL_to_accumulator_using_accumulator_type
_function_max_18:  ; 1.1: &D267
        pop     hl
        jr      _function_max_2   ;(-$22)

;;========================================================================
;; function ROUND
function_ROUND:  ; 1.1: &D26A
        call    eval_expression
        call    probably_push_accumulator_on_execution_stack
        call    next_token_if_prev_is_comma
        ld      de,$0000          ;##LIT##
        call    c,eval_expr_as_int;get number
        call    next_token_if_close_bracket;check for close bracket
        push    hl
        push    de
        ld      hl,$0027
        add     hl,de
        ld      de,$004f
        call    compare_HL_DE     ;HL=DE?
        jp      nc,Error_Improper_Argument;Error: Improper Argument
        pop     de
        ld      a,c
        call    probably_remove_A_bytes_off_execution_stack_and_get_address
        ld      b,e
        call    round_accumulator
        pop     hl
        ret
