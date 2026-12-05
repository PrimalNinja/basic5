;; ProgramManipulation.asm - in ROM B (editor and files) only
_convert_line_addresses_to_line_numbers_24:  ; 1.1: &E7A5
        ld      a,(hl)
        cp      $20
        jr      nz,_convert_line_addresses_to_line_numbers_28;(+$01)
        inc     hl
_convert_line_addresses_to_line_numbers_28:  ; 1.1: &E7AB
        call    convert_all_line_addresses_to_line_numbers;line address to line number
        call    tokenise_a_BASIC_line
        push    hl
        call    skip_space_tab_or_line_feed;skip space, lf or tab
        or      a
        jr      z,_convert_line_addresses_to_line_numbers_63;(+$28)
        pop     hl                ;BASIC5: the line goes into the program in the second 64K
        jp      v5_put_line       ;(HL tokens, BC their count, DE the line number)

_convert_line_addresses_to_line_numbers_63:  ; 1.1: &E7E0
        pop     hl
        call    find_address_of_line_or_error
_convert_line_addresses_to_line_numbers_65:  ; 1.1: &E7E4
        jp      v5_delete_bytes   ;BASIC5: delete BC bytes at program address HL

;;========================================================================
;; command DELETE

command_DELETE:  ; 1.1: &E7EE
        call    do_DELETE_find_first_line
        call    syntax_error_if_not_02
        call    _function_instr_70
        call    do_DELETE_find_last_line
        call    _reset_basic_33
        jp      REPL_Read_Eval_Print_Loop

;;+do DELETE find first line
do_DELETE_find_first_line:  ; 1.1: &E800
        call    eval_line_number_range_params
        push    hl
        push    bc
        call    find_first_line_at_or_after_line_number
        pop     de
        push    hl
        call    find_address_of_line
        ld      (RAM_ae22),hl
        ex      de,hl
        pop     hl
        or      a
        sbc     hl,de
        ld      (RAM_ae24),hl
        pop     hl
        ret

;;+do DELETE find last line
do_DELETE_find_last_line:  ; 1.1: &E81A
        call    convert_all_line_addresses_to_line_numbers;line address to line number
        ld      bc,(RAM_ae24)
        ld      hl,(RAM_ae22)
        jp      _convert_line_addresses_to_line_numbers_65

;;=eval and convert line number to line address
;HL pounts to either a line number ($1e) or line address ($1d) token
;If it's a line address, just return it.
;If it's a line number then convert it to a line address, store
;it back in the code and return it.
find_first_line_at_or_after_line_number:  ; 1.1: &E882
        ld      hl,(address_of_end_of_ROM_lower_reserved_are)
        inc     hl
_find_first_line_at_or_after_line_number_2:  ; 1.1: &E886
        push    hl                ;BASIC5: the lines are in the second 64K
        push    de
        call    bank_peekw
        ld      b,d
        ld      c,e               ;BC = the line's length
        ld      a,b
        or      c
        scf
        jr      z,_find_first_line_at_or_after_line_number_18
        inc     hl
        inc     hl
        call    bank_peekw        ;DE = its number
        pop     hl                ;HL = the number wanted
        push    hl
        call    compare_HL_DE     ;HL=DE?
_find_first_line_at_or_after_line_number_18:  ; 1.1: &E899
        pop     de
        pop     hl
        ret     c

        add     hl,bc
        jr      _find_first_line_at_or_after_line_number_2

;;========================================================================
;; command RENUM

command_RENUM:  ; 1.1: &E89E
        ld      de,$000a
        call    nz,_command_renum_82
        push    de
        ld      de,RESET_ENTRY
        call    next_token_if_prev_is_comma
        call    c,_command_renum_82
        push    de
        ld      de,$000a
        call    next_token_if_prev_is_comma
        call    c,eval_line_number_or_error
        call    syntax_error_if_not_02
        pop     hl
        ex      de,hl
        ex      (sp),hl
        ex      de,hl
        push    de
        push    hl
        call    find_address_of_line;find address of line
        pop     de
        push    hl
        call    find_address_of_line;find address of line
        ex      de,hl
        pop     hl
        call    compare_HL_DE     ;HL=DE?
        jr      c,_command_renum_51;(+$1d)
        ex      de,hl
        pop     de
        pop     bc
        push    de
        push    hl
_command_renum_30:  ; 1.1: &E8D5
        push    bc                ;BASIC5: the lines are in the second 64K
        push    de
        call    bank_peekw
        ld      b,d
        ld      c,e
        pop     de
        ld      a,b
        or      c
        jr      z,_command_renum_52;(+$13)
        add     hl,bc
        push    de
        call    bank_peekw
        ld      a,d
        or      e
        pop     de
        jr      z,_command_renum_52;(+$0c)
        pop     bc
        push    hl
        ex      de,hl
        add     hl,bc
        ex      de,hl
        pop     hl
        jr      nc,_command_renum_30;(-$18)
_command_renum_51:  ; 1.1: &E8ED
        jp      Error_Improper_Argument;Error: Improper Argument

_command_renum_52:  ; 1.1: &E8F0
        ld      bc,convert_line_numbers_to_line_addresses_callback;line number to line address  ##LABEL##
        call    iterator__call_BC_for_each_line
        pop     bc
        pop     hl
        pop     de
_command_renum_57:  ; 1.1: &E8F9
        push    bc
        push    hl
        push    de                ;BASIC5: the lines are in the second 64K
        call    bank_peekw
        ld      b,d
        ld      c,e
        pop     de
        ld      a,b
        or      c
        jr      z,_command_renum_77;(+$0c)
        inc     hl
        inc     hl
        call    bank_pokew        ;the new line number
        pop     hl
        add     hl,bc
        pop     bc
        ex      de,hl
        add     hl,bc
        ex      de,hl
        jr      _command_renum_57 ;(-$16)

_command_renum_77:  ; 1.1: &E90F
        pop     hl
        pop     hl
        ld      bc,_convert_line_numbers_to_line_addresses_callback_24;##LABEL##
        call    iterator__call_BC_for_each_line
        jp      REPL_Read_Eval_Print_Loop

_command_renum_82:  ; 1.1: &E91A
        cp      $2c
        call    nz,eval_line_number_or_error
        ret

;;----------------------------------------------------------
;;=convert line numbers to line addresses callback
;Converts line numbers within a statement to line addresses
convert_line_numbers_to_line_addresses_callback:  ; 1.1: &E920
        call    skip_next_tokenised_item
        cp      $02
        ret     c

;; convert line number to line address

        cp      $1e               ;16-bit line number
        jr      nz,convert_line_numbers_to_line_addresses_callback

;; 16-bit line number
        push    hl
        ld      d,(hl)
        dec     hl
        ld      e,(hl)
        call    find_address_of_line;find address of line
        jr      nc,_convert_line_numbers_to_line_addresses_callback_22
        dec     hl
        ex      de,hl
        pop     hl
        push    hl

;; store 16-bit line address in reverse order
        ld      (hl),d
        dec     hl
        ld      (hl),e
        dec     hl
;; store 16-bit line address marker
        ld      a,$1d             ;16 bit line address pointer
        ld      (hl),a

        ld      (line_address_vs_line_number_flag),a

_convert_line_numbers_to_line_addresses_callback_22:  ; 1.1: &E941
        pop     hl
        jr      convert_line_numbers_to_line_addresses_callback

;;-------------------------------------------------------
;;poss validate line number targets??
;Works on every line number found within a statement
_convert_line_numbers_to_line_addresses_callback_24:  ; 1.1: &E944
        call    skip_next_tokenised_item
        cp      $02
        ret     c

;; 16-bit line number?
        cp      $1e
        jr      nz,_convert_line_numbers_to_line_addresses_callback_24;(-$0a)

        push    hl
        ld      d,(hl)
        dec     hl
        ld      e,(hl)
        call    get_current_line_number
        call    undefined_line_n_in_n_error
        pop     hl
        jr      _convert_line_numbers_to_line_addresses_callback_24;(-$17)

;;=skip to ELSE statement
;Skip tokens with a line until the matching ELSE statement.
;We also need to skip nested IF statements. This is done by
;storing the nesting depth in the B register.
