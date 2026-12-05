;; SystemVars.asm - in ROM A (the core) only
;;<< SYSTEM VARIABLES
;;< (most of them). And the @ prefix operator.
;;==========================================================================
;; variable DERR
variable_DERR:  ; 1.1: &D12B
        ld      a,(DERR__Disc_Error_No)
        jr      _variable_err_1

;;==========================================================================
;; variable ERR
variable_ERR:  ; 1.1: &D130
        ld      a,(ERR__Error_No)
_variable_err_1:  ; 1.1: &D133
        push    hl
        call    store_A_in_accumulator_as_INT
        pop     hl
        ret

;;==========================================================================
;; variable TIME
variable_TIME:  ; 1.1: &D139
        push    hl
        call    KL_TIME_PLEASE    ;; firmware function: KL TIME PLEASE
        call    store_int_to_accumulator
        pop     hl
        ret

;;=======================================================================
;; prefix ERL

prefix_ERL:  ; 1.1: &D142
        push    hl
        call    get_resume_line_number
        jr      store_UINT_to_accumulator;(+$14)

;;==========================================================================
;; variable HIMEM
variable_HIMEM:  ; 1.1: &D148
        push    hl
        ld      hl,(HIMEM_)       ;HIMEM
        jr      store_UINT_to_accumulator;(+$0e)

;;==========================================================================
;; prefix at operator @
;returns the address of (pointer to) a variable

prefix_at_operator_:  ; 1.1: &D14E
        call    parse_and_find_var
        jp      nc,Error_Improper_Argument;Error: Improper Argument

        push    hl
        ex      de,hl
        ld      a,b
        cp      $03               ;String type
        call    z,prob_copy_string_to_strings_area
;;=store UINT to accumulator
store_UINT_to_accumulator:  ; 1.1: &D15C
        call    set_accumulator_as_REAL_from_unsigned_INT
        pop     hl
        ret

;;==========================================================================
;; variable XPOS
variable_XPOS:  ; 1.1: &D161
        push    hl
        call    GRA_ASK_CURSOR    ;; firmware function: gra ask cursor
        ex      de,hl
        jr      _variable_ypos_2

;;==========================================================================
;; variable YPOS
variable_YPOS:  ; 1.1: &D168
        push    hl
        call    GRA_ASK_CURSOR    ;; firmware function: gra ask cursor
_variable_ypos_2:  ; 1.1: &D16C
        call    store_HL_in_accumulator_as_INT
        pop     hl
        ret
