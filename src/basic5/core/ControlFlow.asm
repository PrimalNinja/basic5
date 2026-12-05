;; ControlFlow.asm - in ROM A (the core) only
;;<< CONTROL FLOW
;;< FOR, IF, GOTO, GOSUB, WHILE
;;========================================================================

;; command FOR

command_FOR:  ; 1.1: &C5D4
        call    parse_and_find_or_alloc_FOR_var
        push    hl
        push    bc
        push    de
        call    find_matching_NEXT
        call    to_flat           ;BASIC5: the NEXT's place as a program address
        ld      (address_of_colon_or_line_end_byte_after_),hl
        push    de
        push    hl
        ex      de,hl
        call    get_execution_stack_data
        call    z,set_execution_stack_next_free_ptr_and_its_cache
        pop     hl
        call    sb_fix_cur        ;BASIC5: back to the NEXT's line in SBUF
        call    is_next_02
        ld      de,$0000          ;##LIT##
        call    nc,parse_and_find_or_create_a_var
        ld      b,h
        ld      c,l
        pop     hl
        ex      (sp),hl
        ld      a,d
        or      e
        call    nz,compare_HL_DE  ;HL=DE?
        jp      nz,raise_Unexpected_NEXT

        ex      de,hl
        call    get_current_line_address
        ex      (sp),hl
        call    set_current_line_address
        pop     hl
        pop     af
        ex      (sp),hl
        push    de
        push    bc
        push    hl
        ld      bc,$1605
        cp      c
        jr      z,_command_for_40 ;(+$09)

        ld      bc,$1002          ;B=bytes to allocate on execution stack. C=int variable type
        cp      c
        ld      a,$0d             ;Type mismatch error
        jp      nz,raise_error

_command_for_40:  ; 1.1: &C61C
        ld      a,b
        call    possibly_alloc_A_bytes_on_execution_stack
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ex      (sp),hl

        call    next_token_if_equals_sign;test for "=" after var name
        call    eval_expression   ;Get initial value
        ld      a,c
        call    convert_accumulator_to_type_in_A
        push    hl
        ld      hl,FOR_start_value_
        call    copy_numeric_accumulator_to_atHL
        pop     hl

        call    next_token_if_equals_inline_data_byte
        defb $ec                  ;Inline token to test "TO"
        call    eval_expression   ;Read to value
        ex      (sp),hl
        ld      a,c
        call    convert_accumulator_to_type_in_A
        call    copy_numeric_accumulator_to_atHL
        ex      de,hl
        ex      (sp),hl
        ex      de,hl

        ld      hl,$0001          ;Default step to 1
        call    store_HL_in_accumulator_as_INT
        ex      de,hl
        ld      a,(hl)
        cp      $e6               ;STEP token
        jr      nz,_command_for_73;(+$06)

        call    get_next_token_skipping_space;get next token skipping space
        call    eval_expression   ;Step value

_command_for_73:  ; 1.1: &C65B
        ld      a,c
        call    convert_accumulator_to_type_in_A
        ex      (sp),hl
        call    copy_numeric_accumulator_to_atHL
        call    get_raw_abs_of_accumulator_with_reg_preserve
        ex      de,hl
        ld      (hl),a
        inc     hl
        ex      de,hl
        pop     hl
        call    syntax_error_if_not_02;Validate step is an INT
        ex      de,hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ex      de,hl

        call    get_current_line_address;Address of current line (for NEXT to jump to)
        ex      de,hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        pop     de
        ex      de,hl             ;BASIC5: as a program address
        call    to_flat
        ex      de,hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ld      de,(address_of_colon_or_line_end_byte_after_)
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ld      (hl),b
        pop     de

        ld      hl,FOR_start_value_
        call    copy_value_atHL_to_atDE_accumulator_type
        xor     a
        ld      (FORNEXT_flag_),a ;&00=NEXT not yet used
        pop     hl
        call    set_current_line_address
        ld      hl,(address_of_colon_or_line_end_byte_after_)
        jr      _command_next_2   ;(+$09)

;;=raise Unexpected NEXT
raise_Unexpected_NEXT:  ; 1.1: &C69E
        call    byte_following_call_is_error_code
        defb $01                  ;Inline error code: Unexpected NEXT

;;========================================================================
;; command NEXT
command_NEXT:  ; 1.1: &C6A2
        ld      a,$ff
        ld      (FORNEXT_flag_),a ;&ff=NEXT has been used
_command_next_2:  ; 1.1: &C6A7
        call    to_flat           ;BASIC5: frames hold program addresses
        ex      de,hl
        call    get_execution_stack_data
        jr      nz,raise_Unexpected_NEXT;(-$0f)

        ex      de,hl
        call    set_execution_stack_next_free_ptr_and_its_cache
        ex      de,hl
        push    hl
        call    update_and_test_FOR_loop_counter
        jr      z,for_loop_done   ;(+$0f)

;;Go to end of for statement
        pop     af
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        call    set_current_line_address
        ex      de,hl
        ret

;;=for loop done
;remove data from execution stack
for_loop_done:  ; 1.1: &C6C7
        ld      bc,$0005
        add     hl,bc
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        pop     hl
        call    set_execution_stack_next_free_ptr_and_its_cache
        ex      de,hl
        call    prog_fix          ;BASIC5: the NEXT's line into the line buffer
        call    next_token_if_prev_is_comma;Test for another NEXT variable
        jr      c,_command_next_2 ;(-$31) if so, process it
        ret

;;=get execution stack data
get_execution_stack_data:  ; 1.1: &C6D9
        ld      hl,(execution_stack_next_free_ptr)
_get_execution_stack_data_1:  ; 1.1: &C6DC
        push    hl
        dec     hl
        ld      b,(hl)
        inc     hl
        ld      a,l
        sub     b
        ld      l,a
        sbc     a,a
        add     a,h
        ld      h,a
        ex      (sp),hl
        ld      a,b
        cp      $07
        jr      c,_get_execution_stack_data_26;(+$0f)
        jr      nz,_get_execution_stack_data_16;(+$00)
_get_execution_stack_data_16:  ; 1.1: &C6EE
        push    hl
        dec     hl
        dec     hl
        ld      a,(hl)
        dec     hl
        ld      l,(hl)
        ld      h,a
        call    compare_HL_DE     ;HL=DE?
        pop     hl
        jr      nz,_get_execution_stack_data_30;(+$04)
_get_execution_stack_data_26:  ; 1.1: &C6FB
        ex      de,hl
        pop     hl
        ld      a,b
        ret

_get_execution_stack_data_30:  ; 1.1: &C6FF
        pop     hl
        jr      _get_execution_stack_data_1;(-$26)

;;=update and test FOR loop counter
update_and_test_FOR_loop_counter:  ; 1.1: &C702
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        push    hl
        cp      $10               ;Alternative loop counter variable type??
        jr      z,update_and_test_INT_for_loop_counter;(+$2c)

;counter is a float
        ld      bc,$0005
        ld      a,c
        ex      de,hl
        call    copy_atHL_to_accumulator_type_A
        pop     hl
        ld      a,(FORNEXT_flag_)
        or      a
        jr      z,_update_and_test_for_loop_counter_27;(+$10) &00=NEXT not yet used (we're still in the FOR!)

        push    hl                ;Otherwise update FOR variable (var = var + step)
        add     hl,bc
        call    infix_plus_
        pop     hl
        push    hl
        dec     hl
        ld      d,(hl)
        dec     hl
        ld      e,(hl)
        ex      de,hl
        call    copy_numeric_accumulator_to_atHL
        pop     hl

_update_and_test_for_loop_counter_27:  ; 1.1: &C72A
        push    hl                ;Compare counter to 'to' value
        ld      c,$05             ;Comparison operation? greater or equals?
        call    infix_comparisons_plural
        pop     hl
        ld      bc,$000a
        add     hl,bc
        sub     (hl)
        ret

;;=update and test INT for loop counter
update_and_test_INT_for_loop_counter:  ; 1.1: &C737
        ex      de,hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      a,(FORNEXT_flag_)
        or      a
        jr      z,_update_and_test_int_for_loop_counter_24;(+$16) &00=NEXT not yet used (still in FOR statement!)

        ex      (sp),hl
        push    hl
        inc     hl
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        call    INT_addition_with_overflow_test
        ld      a,$06             ;Overflow error
        jp      nc,raise_error

        ex      de,hl
        pop     hl
        ex      (sp),hl
        ld      (hl),d
        dec     hl
        ld      (hl),e

_update_and_test_int_for_loop_counter_24:  ; 1.1: &C757
        pop     hl                ;Test loop counter against 'to' condition
        ld      a,(hl)
        inc     hl
        push    hl
        ld      h,(hl)
        ld      l,a
        ex      de,hl
        call    prob_compare_DE_to_HL
        pop     hl
        inc     hl
        inc     hl
        inc     hl
        sub     (hl)
        ret

;;========================================================================
;; command IF

command_IF:  ; 1.1: &C767
        call    eval_expression
        cp      $a0               ;GOTO token
        jr      z,_command_if_5   ;(+$04) IF [cond] GOTO [n] syntax
        call    next_token_if_equals_inline_data_byte
        defb $eb                  ;Token to test "THEN"

_command_if_5:  ; 1.1: &C772
        call    get_raw_abs_of_accumulator_with_reg_preserve;test condition
        call    z,skip_to_ELSE_statement;condition false - skip to ELSE
        ret     z                 ;No else?

        call    is_next_02
        ret     c                 ;end of statement/line

        cp      $1e               ;16-bit integer BASIC line number
        jr      z,command_GOTO    ;if so it's a GOTO
        cp      $1d               ;16-bit BASIC program line memory address pointer
        jp      nz,execute_command_token;if not memory address pointer then execute whatever it is
                                  ;otherwise fall through to...

;;========================================================================
;; command GOTO

command_GOTO:  ; 1.1: &C786
        call    eval_and_convert_line_number_to_line_address
        ret     nz

        ex      de,hl
        ret

;;========================================================================
;; command GOSUB

command_GOSUB:  ; 1.1: &C78C
        call    eval_and_convert_line_number_to_line_address
        ret     nz

;;=GOSUB HL
GOSUB_HL:  ; 1.1: &C790
        ex      de,hl
        ld      c,$00             ;C=type of GOSUB. &00=regular

;;=special GOSUB HL
;C=gosub type (e.g. ON ERROR, ON BREAK, event etc).
;This code sets the next current line pointer and returns eith execution address in HL
special_GOSUB_HL:  ; 1.1: &C793
        ex      de,hl             ;BASIC5: the return address as a program address
        call    to_flat
        ex      de,hl
        push    hl
        ld      a,$06
        call    possibly_alloc_A_bytes_on_execution_stack
        ld      (hl),c
        inc     hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ex      de,hl
        call    get_current_line_address
        ex      de,hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ld      (hl),$06
        inc     hl
        call    set_execution_stack_next_free_ptr_and_its_cache
        pop     hl
        ret

;;========================================================================
;; command RETURN

command_RETURN:  ; 1.1: &C7B0
        ret     nz
        call    find_last_RETURN_item_on_execution_stack
        call    set_execution_stack_next_free_ptr_and_its_cache
        ld      c,(hl)
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        call    set_current_line_address
        ex      de,hl
        ld      a,c
        cp      $01
        ret     c

        jp      z,prob_RETURN_from_event_handler
        jp      prob_RETURN_from_break_handler

;;=find last RETURN item on execution stack
find_last_RETURN_item_on_execution_stack:  ; 1.1: &C7CF
        ld      hl,(execution_stack_next_free_ptr)
_find_last_return_item_on_execution_stack_1:  ; 1.1: &C7D2
        dec     hl
        ld      a,(hl)
        push    af
        ld      a,l
        sub     (hl)
        ld      l,a
        sbc     a,a
        add     a,h
        ld      h,a
        inc     hl
        pop     af
        cp      $06
        ret     z

        or      a
        jr      nz,_find_last_return_item_on_execution_stack_1;(-$11)
        call    byte_following_call_is_error_code
        defb $03                  ;Inline error code: Unexpected RETURN

;;========================================================================
;; command WHILE
command_WHILE:  ; 1.1: &C7E7
        call    to_flat           ;BASIC5: the WHILE's place as a program address...
        push    hl
        call    prog_fix          ;...but scan from the line buffer
        call    find_matching_WEND
        call    to_flat           ;the WEND's place as a program address
        push    hl
        ex      de,hl

;Find data on execution stack
        ld      (address_of_LB_of_the_line_number_contain),hl
        call    find_WHILEWEND_data_on_execution_stack
        call    z,set_execution_stack_next_free_ptr_and_its_cache

;Data not found on execution stack so add it
        ld      a,$07
        call    possibly_alloc_A_bytes_on_execution_stack
        ex      de,hl
        call    get_current_line_address
        ex      de,hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        pop     de
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ex      de,hl
        ex      (sp),hl
        ex      de,hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ld      (hl),$07
        inc     hl
        call    set_execution_stack_next_free_ptr_and_its_cache
        ex      de,hl
        pop     de
        jr      eval_WHILE_condition;(+$2a)

;;========================================================================
;; command WEND

command_WEND:  ; 1.1: &C81A
        ret     nz
        call    to_flat           ;BASIC5: frames hold program addresses
        ex      de,hl
        call    find_WHILEWEND_data_on_execution_stack
        ld      a,$1e             ;Unexpected WEND error
        jp      nz,raise_error

        push    hl
        ld      de,$0007
        add     hl,de
        call    set_execution_stack_next_free_ptr_and_its_cache
        call    get_current_line_address
        ld      (address_of_LB_of_the_line_number_contain),hl
        pop     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ex      de,hl
        call    set_current_line_address;Go to the WHILE statement?
        ex      de,hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a

;;=eval WHILE condition
eval_WHILE_condition:  ; 1.1: &C844
        call    prog_fix          ;BASIC5: the WHILE's line into the line buffer
        push    de
        call    eval_expression
        call    get_raw_abs_of_accumulator_with_reg_preserve
        pop     de
        ret     nz                ;Condition true? - continue after the WHILE

        ld      hl,(address_of_LB_of_the_line_number_contain);else remove execution stack data and continue after the WEND
        call    set_current_line_address
        ld      a,$07
        call    probably_remove_A_bytes_off_execution_stack_and_get_address
        call    set_execution_stack_next_free_ptr_and_its_cache
        ex      de,hl
        ret

;;=find WHILE/WEND data on execution stack
find_WHILEWEND_data_on_execution_stack:  ; 1.1: &C85D
        ld      hl,(execution_stack_next_free_ptr)
_find_whilewend_data_on_execution_stack_1:  ; 1.1: &C860
        dec     hl
        push    hl
        ld      a,l
        sub     (hl)
        ld      l,a
        sbc     a,a
        add     a,h
        ld      h,a
        inc     hl
        ex      (sp),hl
        ld      a,(hl)
        cp      $07
        jr      c,_find_whilewend_data_on_execution_stack_24;(+$0e)
        jr      nz,_find_whilewend_data_on_execution_stack_26;(+$0e)
        dec     hl
        dec     hl
        dec     hl
        ld      a,(hl)
        dec     hl
        ld      l,(hl)
        ld      h,a
        call    compare_HL_DE     ;HL=DE?
        jr      nz,_find_whilewend_data_on_execution_stack_26;(+$02)
_find_whilewend_data_on_execution_stack_24:  ; 1.1: &C87D
        pop     hl
        ret

_find_whilewend_data_on_execution_stack_26:  ; 1.1: &C87F
        pop     hl
        jr      _find_whilewend_data_on_execution_stack_1;(-$22)
