;; ProgramEntry.asm - in ROM A (the core) only
;;<< PROGRAM ENTRY ROUTINES
;;< REPL loop, EDIT, AUTO, NEW, CLEAR (INPUT)
;;========================================================================
;; command EDIT
command_EDIT:  ; 1.1: &C046
        call    eval_line_number_or_error
        ret     nz

_command_edit_2:  ; 1.1: &C04A
        ld      sp,$c000          ;##LIT##
        call    find_address_of_line_or_error
        call    detokenise_line_atHL_to_buffer;convert line to string (detokenise)

        call    edit_text_in_BASIC_input_area_and_display_new_line;edit
        jr      c,_display_ready_message_22;(+$5f)

;;========================================
;;REPL Read Eval Print Loop
;;REPL = Read, Evaluate, Print, Loop
;;This is the command line!
REPL_Read_Eval_Print_Loop:  ; 1.1: &C058
        ld      sp,$c000          ;##LIT##
        call    buffers_forget    ;BASIC5: the program may have changed
        call    _reset_basic_16
        call    get_current_line_number
        call    c,SOUND_HOLD      ;firmware function: sound hold
        call    ON_BREAK_CONT     ;ON BREAK CONT

        call    turn_display_on
        ld      a,(program_protection_flag_);program protection flag
;; do a new
        or      a
        call    nz,reset_basic

        ld      a,(ERR__Error_No) ;; error number
        sub     $02
        jr      nz,display_ready_message;(+$09)
        ld      (ERR__Error_No),a

        call    get_resume_line_number
        ex      de,hl
        jr      c,_command_edit_2 ;(-$37)

;;=display ready message
display_ready_message:  ; 1.1: &C081
        ld      hl,ready_message  ;"Ready" message
        call    output_ASCIIZ_string;; display 0 terminated string

;;-----------------------------------------------------------------

_display_ready_message_2:  ; 1.1: &C087
        call    zero_current_line_address
_display_ready_message_3:  ; 1.1: &C08A
        ld      a,(AUTO_active_flag_);AUTO active?
        or      a
        jr      z,_display_ready_message_19;(+$1f)

;;next AUTO line number
        call    next_AUTO_line_number
        jr      nc,REPL_Read_Eval_Print_Loop;(-$3d)

        call    skip_space_tab_or_line_feed;skip space, lf or tab
        call    convert_number_a
        jr      nc,_display_ready_message_16
        call    skip_space_tab_or_line_feed;skip space, lf or tab
        or      a
        scf
        call    z,find_address_of_line
        jr      nc,_display_ready_message_3;(-$1d)
_display_ready_message_16:  ; 1.1: &C0A7
        call    nc,cancel_AUTO_mode
        ld      hl,BASIC_input_area_for_lines_
        jr      _display_ready_message_22;(+$08)

;;-----------------------------------------------------------------

_display_ready_message_19:  ; 1.1: &C0AF
        call    input_text_to_BASIC_input_area;edit
        jr      nc,_display_ready_message_19;(-$05)
        call    output_new_line   ;; new text line

;; either execute or edit/insert in program
_display_ready_message_22:  ; 1.1: &C0B7
        call    skip_space_tab_or_line_feed;skip space, lf or tab
        or      a
        jr      z,_display_ready_message_2;(-$36) empty buffer - loop
        call    convert_number_a
        jr      nc,tokenise_and_execute;(+$0b) no line number so execute
        call    _function_instr_70
        call    _convert_line_addresses_to_line_numbers_24
        call    _reset_basic_33
        jr      _display_ready_message_2;(-$46)

;;+-----------------------------------------------------------------
;;tokenise and execute
tokenise_and_execute:  ; 1.1: &C0CD
        call    tokenise_a_BASIC_line
        call    ON_BREAK_STOP     ;ON BREAK STOP
        dec     hl
        jp      execute_line_atHL

;;========================================================================
;; ready message
ready_message:  ; 1.1: &C0D7
        defb "Ready",10,0

;;========================================================================
;; cancel AUTO mode
cancel_AUTO_mode:  ; 1.1: &C0DE
        xor     a
        jr      set_auto_mode_B   ;(+$05)

;;+------------------
;; set AUTO mode
set_AUTO_mode:  ; 1.1: &C0E1
        ld      (AUTO_line_number),hl;current auto mode
        ld      a,$ff             ;auto mode active

;;=set auto mode
;A=ff=active, A=0=inactive
set_auto_mode_B:  ; 1.1: &C0E6
        ld      (AUTO_active_flag_),a;current auto mode
        ret

;;==================================================================
;; command AUTO
command_AUTO:  ; 1.1: &C0EA
        ld      de,$000a          ;default line number is 10
        jr      z,_command_auto_3 ;no parameters

        cp      $2c               ;',' no first parameter
_command_auto_3:  ; 1.1: &C0F1
        call    nz,eval_line_number_or_error;read initial line number, if given
        push    de
        ld      de,$000a          ;default increment is 10
        call    next_token_if_prev_is_comma
        call    c,eval_line_number_or_error;read increment if given
        call    syntax_error_if_not_02
        ex      de,hl
        ld      (AUTO_increment_step),hl;AUTO increment step
        pop     hl
        call    set_AUTO_mode     ;store line number to create or edit
        pop     bc
        jp      _display_ready_message_2

;;=-----------------------------------------------------------------
;;next AUTO line number
next_AUTO_line_number:  ; 1.1: &C10D
        ld      hl,(AUTO_line_number)
        ex      de,hl
        push    de
        call    detokenise_line_from_line_number
        call    cancel_AUTO_mode
        call    edit_text_in_BASIC_input_area_and_display_new_line;edit
        pop     de
        ret     nc
;;========================================================================

        push    hl
        ld      hl,(AUTO_increment_step);AUTO increment step
        add     hl,de
        call    nc,set_AUTO_mode
        pop     hl
        scf
        ret

;;========================================================================
;; command NEW
command_NEW:  ; 1.1: &C128
        ret     nz
        call    reset_basic
        jp      REPL_Read_Eval_Print_Loop

;;=============================================================================
;; command CLEAR, CLEAR INPUT

command_CLEAR_CLEAR_INPUT:  ; 1.1: &C12F
        cp      $a3               ;token for "INPUT"
        jr      z,CLEAR_INPUT     ;CLEAR INPUT

        push    hl
        call    _reset_basic_22
        call    _reset_basic_13
        call    _reset_basic_33
        pop     hl
        ret

;;========================================================================
;; CLEAR INPUT
CLEAR_INPUT:  ; 1.1: &C13F
        call    get_next_token_skipping_space;get next token skipping space
        jp      KM_FLUSH          ;firmware function: km flush

;;========================================================================
;; reset basic
;; clear all memory and reset
reset_basic:  ; 1.1: &C145
        ld      hl,(address_of_start_of_ROM_lower_reserved_a);input buffer/start of BASIC memory
        ex      de,hl

        ld      hl,(HIMEM_)       ;HIMEM
        call    BC_equal_HL_minus_DE;BC = HL-DE
        ld      h,d
        ld      l,e
        inc     de
        xor     a
        ld      (hl),a
        ldir
        ld      (program_protection_flag_),a
        call    delete_program
        call    _reset_basic_19
_reset_basic_13:  ; 1.1: &C15F
        call    close_input_and_output_streams;close input and output streams
_reset_basic_14:  ; 1.1: &C162
        xor     a
        call    SET_ANGLE_MODE    ;maths: set angle mode

_reset_basic_16:  ; 1.1: &C166
        call    get_string_stack_first_free_ptr;string catenation
        call    clear_FN_params_data
        jp      select_txt_stream_zero

;;-------------------------------------------------------------------

_reset_basic_19:  ; 1.1: &C16F
        call    command_TROFF     ;; TROFF
        call    cancel_AUTO_mode
        call    _reset_basic_31
_reset_basic_22:  ; 1.1: &C178
        push    bc
        push    hl
        call    empty_strings_area
        call    delete_program
        call    defreal_a_to_z
        call    reset_variable_types_and_pointers
        pop     hl
        pop     bc
        ret

;;-----------------------------------------------------------------
_reset_basic_31:  ; 1.1: &C189
        call    set_zone_13
        call    poss_clear_program_area;; ?

;;-----------------------------------------------------------------
_reset_basic_33:  ; 1.1: &C18F
        call    clear_error_handlers
        call    clear_last_RUN_error_line_address
        call    initialise_event_system
        call    prob_clear_execution_stack
        call    clear_DEFFN_list_and_reset_variable_types_and_pointers
        jp      reset_READ_pointer
