;; LoadSaveRun.asm - in ROM A (the core) only
;;<< FILE HANDLING
;;< RUN, LOAD, CHAIN, MERGE, SAVE
;;==========================================================================
;; command RUN

command_RUN:  ; 1.1: &EA78
        call    is_next_02
        ld      de,(address_of_end_of_ROM_lower_reserved_are)
        jr      c,_command_run_15 ;(+$1d)
        cp      $1e               ;16-bit line number
        jr      z,_command_run_13 ;(+$15)
        cp      $1d
        jr      z,_command_run_13 ;(+$11)
        call    LOAD_read_parameters
        ld      hl,RUN_a_program_after_loading;##LABEL##
        jp      nc,MC_BOOT_PROGRAM;firmware function: mc boot program

        call    validate_and_LOAD_BASIC
        ld      hl,(address_of_end_of_ROM_lower_reserved_are)
        jr      _command_run_21   ;(+$12)

_command_run_13:  ; 1.1: &EA9A
        call    eval_and_convert_line_number_to_line_address
        ret     nz
_command_run_15:  ; 1.1: &EA9E
        push    de
        call    close_input_and_output_streams;close input and output streams
        call    _reset_basic_22
        call    _reset_basic_33
        call    _reset_basic_14
        pop     hl
_command_run_21:  ; 1.1: &EAAC
        ex      (sp),hl
        call    GRA_DEFAULT
        pop     hl
        inc     hl
        jp      execute_end_of_line

;;========================================================================
;; command LOAD

command_CHAIN:  ; 1.1: &EAFD
        xor     $ab
        ld      (RAM_ae28),a
        call    z,get_next_token_skipping_space;get next token skipping space
        call    read_filename_and_open_for_input
        ld      de,RESET_ENTRY
        call    next_token_if_prev_is_comma
        jr      nc,_command_chain_10;(+$06)
        ld      a,(hl)
        cp      $2c
        call    nz,eval_expr_as_uint
_command_chain_10:  ; 1.1: &EB16
        push    de
        call    next_token_if_prev_is_comma
        jr      nc,_command_chain_17;(+$08)
        call    next_token_if_equals_inline_data_byte
        defb $92                  ;Inline token to test for "DELETE"
        call    do_DELETE_find_first_line
        scf
_command_chain_17:  ; 1.1: &EB24
        push    af
        call    syntax_error_if_not_02
        call    _function_instr_70
        call    _function_fre_6
        call    clear_DEFFN_list_and_reset_variable_types_and_pointers
        pop     af
        call    c,do_DELETE_find_last_line
        call    _command_chain_34
        pop     de
        ld      hl,(address_of_end_of_ROM_lower_reserved_are)
        ld      a,d
        or      e
        ret     z

        call    zero_current_line_address
        call    find_address_of_line_or_error
        dec     hl
        ret

_command_chain_34:  ; 1.1: &EB47
        ld      a,(RAM_ae28)
        or      a
        jp      z,validate_and_MERGE
        call    _reset_basic_31
        jp      validate_and_LOAD_BASIC

;;========================================================================
;; command MERGE
