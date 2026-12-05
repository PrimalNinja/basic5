;; LoadSaveRun.asm - in ROM B (editor and files) only
command_LOAD:  ; 1.1: &EAB5
        call    LOAD_read_parameters
        jr      nc,do_LOAD_binary ;(+$06)
        call    validate_and_LOAD_BASIC
        jp      REPL_Read_Eval_Print_Loop

;;=do LOAD binary
do_LOAD_binary:  ; 1.1: &EAC0
        push    hl
        call    _raise_memory_full_error_1
        ld      hl,(address_to_load_cassette_file_to)
        call    CAS_IN_DIRECT     ;firmware function: cas in direct
        jp      z,raise_file_not_open_error_C
        pop     hl
        jp      command_CLOSEIN   ;CLOSEIN

;;=LOAD read parameters
LOAD_read_parameters:  ; 1.1: &EAD1
        call    read_filename_and_open_for_input
        and     $0e
        xor     $02
        jr      z,LOAD_read_dest_addr;(+$08)
        call    syntax_error_if_not_02
        call    _reset_basic_19
        scf
        ret

;;=LOAD read dest addr
LOAD_read_dest_addr:  ; 1.1: &EAE2
        call    next_token_if_prev_is_comma
        call    c,eval_expr_as_uint
        ld      (address_to_load_cassette_file_to),de
        call    syntax_error_if_not_02
        or      a
        ret

;;==========================================================================
;; RUN a program after loading

command_MERGE:  ; 1.1: &EB54
        call    read_filename_and_open_for_input
        call    syntax_error_if_not_02
        call    _reset_basic_22
        call    validate_and_MERGE
        jp      REPL_Read_Eval_Print_Loop

;;========================================================================
;;do MERGE
do_MERGE:  ; 1.1: &EB63
        call    _reset_basic_33   ;BASIC5: each line read is put into the program
        call    convert_all_line_addresses_to_line_numbers;line address to line number
        call    buffers_forget
_v5_merge_line:
        call    _do_merge_142     ;DE = the line's length
        jp      nc,_do_merge_102  ;EOF met
        ld      a,d
        or      e
        jp      z,_load_tokenised_23;0: the end
        push    de
        call    _do_merge_142     ;DE = its line number
        jp      nc,_do_merge_102
        pop     hl
        push    de
        ld      bc,$fffc
        add     hl,bc
        ld      b,h
        ld      c,l               ;BC = the tokens' count
        ld      hl,LBMAX
        or      a
        sbc     hl,bc
        jp      c,_do_merge_89    ;too long: Memory full
        ld      hl,(address_of_start_of_ROM_lower_reserved_a)
        push    hl
        push    bc
_v5_merge_token:
        ld      a,b
        or      c
        jr      z,_v5_merge_put
        call    _do_merge_92
        jp      nc,_do_merge_102
        ld      (hl),a
        inc     hl
        dec     bc
        jr      _v5_merge_token
_v5_merge_put:
        pop     bc
        pop     hl
        pop     de
        call    v5_put_line
        jr      _v5_merge_line

_do_merge_88:  ; 1.1: &EBF2
_do_merge_89:  ; 1.1: &EBF5
        call    zero_current_line_address
        ld      a,$07
        jr      _do_merge_103     ;(+$15)

_do_merge_92:  ; 1.1: &EBFC
        call    CAS_IN_CHAR       ;firmware function: cas in char
        ret     c

        cp      $1a
        scf
        ret     z

        ld      (DERR__Disc_Error_No),a
        ccf
        ret

_do_merge_100:  ; 1.1: &EC09
        ld      (DERR__Disc_Error_No),a
        call    _reset_basic_19
_do_merge_102:  ; 1.1: &EC0F
        ld      a,$18             ;EOF met error
_do_merge_103:  ; 1.1: &EC11
        push    af
        call    close_input_and_output_streams;close input and output streams
        pop     af
        jp      raise_error

_do_merge_107:  ; 1.1: &EC19
        push    bc
        push    de
        ld      c,(hl)
        inc     hl
        ld      b,(hl)
        dec     hl
        ld      de,(address_after_end_of_program)
        ldir
        ld      (address_after_end_of_program),de
        pop     de
        pop     bc
        ret

_do_merge_119:  ; 1.1: &EC2C
        ex      de,hl
        ld      hl,(address_after_end_of_program)
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        inc     hl
        inc     hl
        dec     de
        dec     de
        dec     de
_do_merge_130:  ; 1.1: &EC39
        dec     de
        ld      a,d
        or      e
        jr      z,_do_merge_139   ;(+$08)
        call    _do_merge_92
        ld      (hl),a
        inc     hl
        jr      c,_do_merge_130   ;(-$0c)
        ret

_do_merge_139:  ; 1.1: &EC46
        ld      (address_after_end_of_program),hl
        scf
        ret

_do_merge_142:  ; 1.1: &EC4B
        call    _do_merge_92
        ld      e,a
        call    c,_do_merge_92
        ld      d,a
        ret

;;=read filename and open for input
read_filename_and_open_for_input:  ; 1.1: &EC54
        call    close_input_and_output_streams;close input and output streams
        call    read_filename_and_open_in
        ld      (file_type_from_cassette_header),a
        ld      (file_length_from_cassette_header),bc
        ret

;;=========
;;=validate and MERGE
validate_and_MERGE:  ; 1.1: &EC62
        ld      a,(file_type_from_cassette_header)
        or      a
        jp      z,do_MERGE        ;Type 0 = tokenised, unprotected
        cp      $16
        jr      nz,raise_File_type_error;(+$0b)
;;=validate and LOAD BASIC
validate_and_LOAD_BASIC:  ; 1.1: &EC6D
        ld      a,(file_type_from_cassette_header)
        cp      $16
        jr      z,load_ASCII      ;(+$42)
        and     $fe               ;Bit 0 set = protected
        jr      z,load_tokenised  ;(+$04)
;;=raise File type error
raise_File_type_error:  ; 1.1: &EC78
        call    byte_following_call_is_error_code
        defb $19                  ;Inline error code: File type error

;;===
;;=load tokenised
load_tokenised:  ; 1.1: &EC7C
        call    _reset_basic_33   ;BASIC5: the file goes into the program in the second 64K
        call    buffers_forget
        ld      hl,(address_of_end_of_ROM_lower_reserved_are)
        inc     hl
        push    hl
        ld      bc,(file_length_from_cassette_header)
        add     hl,bc
        jp      c,_do_merge_89    ;too big: Memory full
        ld      (address_after_end_of_program),hl
        ld      a,(file_type_from_cassette_header)
        rra
        sbc     a,a
        ld      (program_protection_flag_),a
        pop     de
        call    v5_load_stream
        jp      z,_do_merge_100
_load_tokenised_23:  ; 1.1: &ECB0
        call    prob_move_vars_and_arrays_back_from_end_of_memory
        jp      command_CLOSEIN   ;CLOSEIN

;;=load ASCII
load_ASCII:  ; 1.1: &ECB6
        call    _reset_basic_33
        call    zero_current_line_address
        call    prob_move_vars_and_arrays_to_end_of_memory
_load_ascii_3:  ; 1.1: &ECBF
        call    read_line_from_cassette_or_disc
        jr      nc,_load_tokenised_23;(-$14)
        call    skip_space_tab_or_line_feed;skip space, lf or tab
        or      a
        call    nz,_load_ascii_9
        jr      _load_ascii_3     ;(-$0e)

_load_ascii_9:  ; 1.1: &ECCD
        call    convert_number_a
        jp      c,_convert_line_addresses_to_line_numbers_24
        ld      a,$15
        jr      z,_load_ascii_14  ;(+$02)
        ld      a,$06             ;Overflow error
_load_ascii_14:  ; 1.1: &ECD9
        jp      raise_error

;;========================================================================
;; command SAVE

command_SAVE:  ; 1.1: &ECDC
        call    close_input_and_output_streams;; close input and output streams
        call    command_OPENOUT   ;; OPENOUT
        ld      b,$00
        call    next_token_if_prev_is_comma
        jr      nc,save_BASIC_normal;(+$25)
        call    next_token_if_equals_inline_data_byte;read string
        defb $0d                  ;inline token to test CR
        inc     hl
        inc     hl
        ld      a,(hl)            ;parameter (,A ,B ,P)
        and     $df
        jp      p,Error_Syntax_Error;Error: Syntax Error
        push    hl
        ld      hl,save_parameters_list
        call    get_address_from_table
        ex      (sp),hl
        jp      get_next_token_skipping_space;get next token skipping space

;;=save parameters list
save_parameters_list:  ; 1.1: &ED00
        defb $03                  ;Number of parameter options
        defw Error_Syntax_Error   ; Error if not found: Syntax Error   ##LABEL##

        defb $c1                  ; ,A
        defw ASCII_save           ;  ##LABEL##
        defb $c2                  ; ,B
        defw Binary_save          ;  ##LABEL##
        defb $d0                  ; ,P
        defw Protected_BASIC_save ;  ##LABEL##

;;---------------------------------------------------
;; SAVE ,P
;;=Protected BASIC save
Protected_BASIC_save:  ; 1.1: &ED0C
        ld      b,$01
;;=save BASIC normal
save_BASIC_normal:  ; 1.1: &ED0E
        call    syntax_error_if_not_02
        push hl
        push    bc
        call    convert_all_line_addresses_to_line_numbers;line address to line number
        call    reset_variable_types_and_pointers
;; save basic?
        ld      hl,(address_of_end_of_ROM_lower_reserved_are)
        inc     hl
        ex      de,hl
        ld      hl,(address_after_end_of_program)
        or      a
        sbc     hl,de
        ex      de,hl
        pop     af
        push    af                ;BASIC5: CAS OUT DIRECT saves from a copy in free RAM
        call    v5_stage_program
        pop     af
        ld      bc,RESET_ENTRY
        jr      _binary_save_15   ;(+$20)

;; SAVE ,B
;;=Binary save
Binary_save:  ; 1.1: &ED2B
        call    next_token_if_comma;check for comma			; start
        call    eval_expr_as_uint
        push    de
        call    next_token_if_comma;check for comma			; length
        call    eval_expr_as_uint
        push    de
        call    next_token_if_prev_is_comma;execution
        ld      de,RESET_ENTRY
        call    c,eval_expr_as_uint
        push    de
        call    syntax_error_if_not_02
        ld      a,$02             ;; binary
        pop     bc
        pop     de
        ex      (sp),hl
_binary_save_15:  ; 1.1: &ED4B
        call    CAS_OUT_DIRECT    ;; firmware function: cas out direct
        jp      nc,raise_file_not_open_error_C
        jr      _ascii_save_10    ;(+$17)

;; SAVE ,A
;;=ASCII save
ASCII_save:  ; 1.1: &ED53
        call    syntax_error_if_not_02
        push    hl
        ld      a,$09
        call    select_txt_stream
        push    af
        ld      bc,$0001          ;starting line number
        ld      de,$ffff          ;ending line number ##LIT##;WARNING: Code area used as literal
        call    do_LIST
        pop     af
        call    select_txt_stream
_ascii_save_10:  ; 1.1: &ED6A
        call    command_CLOSEOUT  ;CLOSEOUT
        pop     hl
        ret
