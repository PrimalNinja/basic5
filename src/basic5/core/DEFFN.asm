;; DEFFN.asm - in ROM A (the core) only
;;<< DEF and DEF FN
;;========================================================================
;; command DEF

command_DEF:  ; 1.1: &D171
        call    next_token_if_equals_inline_data_byte
        defb $e4                  ; inline token to test "FN"
        ex      de,hl
        call    get_current_line_number
        ex      de,hl
        ld      a,$0c             ;Invalid direct command error
        jp      nc,raise_error
        call    parse_and_find_or_create_an_FN
        ex      de,hl
        ex      de,hl             ;BASIC5: as a program address
        call    to_flat
        ex      de,hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        ex      de,hl
        jp      skip_to_end_of_statement;; DATA

;;=======================================================================
;; prefix FN

prefix_FN:  ; 1.1: &D18A
        call    parse_and_find_or_create_an_FN;find the DEF FN for this item
        push    bc
        push    hl
        ex      de,hl
        ld      e,(hl)            ;read DEF FN address
        inc     hl
        ld      d,(hl)
        ex      de,hl             ;HL=DEF FN address. We are now 'executing' the DEF FN code
        ld      a,h               ;is address zero?
        or      l
        ld      a,$12             ;Unknown user function error
        jp      z,raise_error

;alloc space on execution stack for the FN and any parameters
        call    push_FN_header_on_execution_stack
        call    fn_body_copy      ;BASIC5: the DEF FN's text, copied onto the execution stack
        ld      a,(hl)            ;Does the DEF FN have any parameters?
        cp      $28               ;'('
        jr      nz,prefix_FN_execute;(+$28) no params, skip next bit
        call    get_next_token_skipping_space;get next token skipping space
        ex      (sp),hl
        call    next_token_if_open_bracket;check for open bracket
        ex      (sp),hl

;;=prefix FN read params loop
prefix_FN_read_params_loop:  ; 1.1: &D1AB
        call    push_FN_parameter_on_execution_stack;Read both DEF FN definition parameter list...
        ex      (sp),hl           ;...and parameters passed in FN invocation
        push    de
        call    eval_expression   ;eval parameter
        ex      (sp),hl
        ld      a,b
        call    copy_accumulator_to_atHL_as_type_B
        pop     hl
        call    next_token_if_prev_is_comma;more parameters?
        jr      nc,prefix_FN_finished_reading_params;(+$06) nope, done
        ex      (sp),hl
        call    next_token_if_comma;check for comma
        jr      prefix_FN_read_params_loop;(-$19)

;;=prefix FN finished reading params
prefix_FN_finished_reading_params:  ; 1.1: &D1C4
        call    next_token_if_close_bracket;check for close bracket at end of FN
        ex      (sp),hl
        call    next_token_if_close_bracket;check for close bracket at end of DEF FN
;;=prefix FN execute
prefix_FN_execute:  ; 1.1: &D1CB
        call    copy_FN_param_start_to_FN_param_end;tidy up system variables?

        call    next_token_if_equals_sign;HL=address of the equals sign in the DEF FN
        call    eval_expression   ;eval the FN (ie run it as code)
        jp      nz,Error_Syntax_Error;Error: Syntax Error
        call    is_accumulator_a_string
        call    z,copy_accumulator_to_strings_area

        call    remove_FN_data_from_stack
        pop     hl
        pop     af
        jp      convert_accumulator_to_type_in_A
