;; DataInput.asm - in ROM A (the core) only
;;<< (TEXT) DATA INPUT
;;< (LINE) INPUT, RESTORE, READ (not DATA)
;;========================================================================
;; command LINE INPUT

command_LINE_INPUT:  ; 1.1: &DB13
        call    next_token_if_equals_inline_data_byte
        defb $a3                  ;inline token to test "INPUT"
        call    swap_both_streams_exec_TOS_and_swap_back
        call    input_display_prompt_if_given
        call    parse_and_find_or_create_a_var
        call    error_if_accumulator_is_not_a_string;can only read strings
        push    hl
        push    de
        call    input_to_buffer
        call    get_ASCIIZ_string
        pop     hl
        call    copy_accumulator_to_atHL
        pop     hl
        ret

;;=input to buffer
input_to_buffer:  ; 1.1: &DB31
        call    get_input_stream
        jp      nc,input_line_from_file;file stream? read from file
;;=input screen to buffer
input_screen_to_buffer:  ; 1.1: &DB37
        call    prob_read_buffer_and_or_break;read line to BASIC input buffer
        ld      a,(input_prompt_separator)
        cp      $3b               ;';'
        call    nz,output_new_line;new line unless followed by semicolon?
        ret

;;========================================================================
;; command INPUT

command_INPUT:  ; 1.1: &DB43
        call    swap_both_streams_exec_TOS_and_swap_back
        call    input_get_input
        push    de
_command_input_3:  ; 1.1: &DB4A
        call    parse_and_find_or_create_a_var
        ex      (sp),hl
        xor     a
        call    input_parse_item_or_error
        inc     hl
        ex      (sp),hl
        call    next_token_if_prev_is_comma
        jr      c,_command_input_3;(-$0f)
        pop     de
        ret

;;=input get input
input_get_input:  ; 1.1: &DB5B
        call    get_input_stream
        jr      nc,input_display_prompt_if_given;(+$2b) if file

_input_get_input_2:  ; 1.1: &DB60
        push    hl
        call    input_display_prompt_if_given;show prompt
        push    hl
        call    input_screen_to_buffer;input to buffer
        ex      de,hl
        pop     hl
        call    input_parse_buffer;parse input buffer
        pop     bc
        ret     c                 ;return if valid input

        push    bc
        ld      hl,redo_from_start_message;; "?Redo from start" message
        call    output_ASCIIZ_string;; display 0 terminated string
        pop     hl
        jr      _input_get_input_2;(-$19) retry

;;=redo from start message
redo_from_start_message:  ; 1.1: &DB79
        defb "?Redo from start",10,0

;;=input display prompt, if given
input_display_prompt_if_given:  ; 1.1: &DB8B
        ld      a,(hl)
        cp      $3b               ;';'
        ld      (input_prompt_separator),a
        call    z,get_next_token_skipping_space;get next token skipping space
        cp      $22               ;'"' - prompt string
        jr      nz,_input_display_prompt_if_given_11;(+$0b)
        call    input_display_prompt
        call    next_token_if_prev_is_comma
        ret     c                 ;if comma then no '? ' after

        call    next_token_if_equals_inline_data_byte
        defb $3b                  ;inline token to test ";"
_input_display_prompt_if_given_11:  ; 1.1: &DBA3
        call    get_input_stream
        ret     nc                ;exit if not reading from screen

        ld      a,$3f             ;'?'
        call    output_char       ;; display text char
        ld      a,$20             ;space char
        jp      output_char       ;; display text char

;;=input display prompt
input_display_prompt:  ; 1.1: &DBB1
        call    get_quoted_string
        call    get_input_stream
        jp      nc,get_accumulator_string_length
        jp      output_accumulator_string

;;=input parse item or error
input_parse_item_or_error:  ; 1.1: &DBBD
        push    de
        call    input_parse_item
        jr      nc,raise_Type_Mismatch_error;(+$06)
        ex      (sp),hl
        call    copy_accumulator_to_atHL_as_type_B
        pop     hl
        ret

;;=raise Type Mismatch error
raise_Type_Mismatch_error:  ; 1.1: &DBC9
        call    byte_following_call_is_error_code
        defb $0d                  ;Inline error code: Type mismatch

;;=input parse buffer
;returns Carry true if the input was valid/matched variable list etc.
input_parse_buffer:  ; 1.1: &DBCD
        push    de
        push    hl
        push    de
_input_parse_buffer_3:  ; 1.1: &DBD0
        call    prob_just_skip_over_variable
        ex      (sp),hl
        xor     a
        call    input_parse_item
        jr      nc,_input_parse_buffer_23;(+$19) end of buffer? failed
        cp      $03               ;string
        call    z,get_accumulator_string_length
        ex      (sp),hl
        call    next_token_if_prev_is_comma
        ex      (sp),hl
        ld      a,(hl)            ;next token
        jr      nc,_input_parse_buffer_20;(+$08) end of variable list?
        xor     $2c               ;','
        jr      nz,_input_parse_buffer_23;(+$08) no more entries in variable list?
        inc     hl
        ex      (sp),hl
        jr      _input_parse_buffer_3;(-$1f)

_input_parse_buffer_20:  ; 1.1: &DBEF
        or      a                 ;A=next token. If zero we have end of line = success
        jr      nz,_input_parse_buffer_23;(+$01)
        scf                       ;success!!
_input_parse_buffer_23:  ; 1.1: &DBF3
        pop     hl
        pop     hl
        pop     de
        ret

;;=input parse item
input_parse_item:  ; 1.1: &DBF7
        ld      e,a               ;what variable type to we have?
        call    is_accumulator_a_string
        push    af
        jr      nz,input_parse_number;(+$06)
        call    input_parse_string
        scf
        jr      _input_parse_number_3;(+$09)

;;=input parse number
input_parse_number:  ; 1.1: &DC04
        call    get_input_stream
        call    nc,input_from_file_ignore_leading_whitespace
        call    possibly_validate_input_buffer_is_a_number
_input_parse_number_3:  ; 1.1: &DC0D
        push    af

;;=input parse item done
        call    c,skip_space_tab_or_line_feed;skip space, lf or tab
        pop     af
        pop     de
        ld      a,d
        ret

;;=input parse string
;inputs quoted string (keyboard) or ASCIIZ string (not keyboard)
input_parse_string:  ; 1.1: &DC15
        call    get_input_stream
        jr      c,input_parse_quoted_string;(+$06)
        call    input_item_from_file
        jp      get_ASCIIZ_string

;;=input parse quoted string
input_parse_quoted_string:  ; 1.1: &DC20
        call    skip_space_tab_or_line_feed;skip space, lf or tab
        cp      $22               ;'"'
        jp      z,get_quoted_string
        ld      a,e
        jp      get_string_until_00_comma_or_value_in_A

;;=====================================
;INPUT from a file
;;=input from file ignore leading whitespace
input_from_file_ignore_leading_whitespace:  ; 1.1: &DC2C
        call    input_char_from_file_ignore_whitespace
        ld      de,is_A_space_tab_cr_comma_lf;##LABEL##
        jr      c,input_from_file ;(+$2b)

;;=raise EOF met error
raise_EOF_met_error:  ; 1.1: &DC34
        call    byte_following_call_is_error_code
        defb $18                  ;Inline error code: EOF met

;;=input item from file
;reads item terminated by comma or LF, or quoted string
input_item_from_file:  ; 1.1: &DC38
        call input_char_from_file_ignore_whitespace
        jr nc,raise_EOF_met_error ;Manually calculated!!! Object code should be 31f7
        cp      $22               ;'"'
        jr      z,input_quoted_string_from_file;(+$05)
        ld      de,is_A_comma_lf  ;##LABEL##
        jr      input_from_file   ;(+$19)

;;=input quoted string from file
input_quoted_string_from_file:  ; 1.1: &DC46
        call    input_char_from_file
        ld      de,is_A_double_quotes;##LABEL##
        jr      c,input_from_file ;(+$11)
        ld      hl,BASIC_input_area_for_lines_
        ld      (hl),$00
        ret

;;=is A double quotes
is_A_double_quotes:  ; 1.1: &DC54
        cp      $22               ;"'
        ret

;;=input line from file
input_line_from_file:  ; 1.1: &DC57
        call    input_char_from_file
        jr      nc,raise_EOF_met_error;(-$28)
        ld      de,is_A_lf        ;end of input test routine ##LABEL##

;;=input from file
;;this code takes an address to call in DE
;this routine is called with a character in A and returns Z flag set if it's a terminating character
input_from_file:  ; 1.1: &DC5F
        ld      hl,BASIC_input_area_for_lines_
        push    hl
        ld      b,$ff             ;max line length
_input_from_file_3:  ; 1.1: &DC65
        call    JP_DE             ;JP (DE) - test for termination char
        jr      z,_input_from_file_12;(+$0c)
        ld      (hl),a
        inc     hl
        dec     b
        jr      z,_input_from_file_11;(+$05)
        call    input_char_from_file;read next char
        jr      c,_input_from_file_3;(-$0f)    loop for more chars

_input_from_file_11:  ; 1.1: &DC74
        or      $ff
_input_from_file_12:  ; 1.1: &DC76
        ld      (hl),$00
        pop     hl
        ret     nz

        cp      $0d               ;CR
        ret     z

        cp      $22               ;'"'
        call    nz,is_A_space_tab_cr
        ret     nz

        call    input_char_from_file_ignore_whitespace
        ret     nc

        call    is_A_comma_lf
        call    nz,CAS_RETURN     ;firmware function: CAS RETURN
        ret

;;=input char from file, ignore whitespace
input_char_from_file_ignore_whitespace:  ; 1.1: &DC8E
        call    input_char_from_file
        ret     nc

        call    is_A_space_tab_cr
        jr      z,input_char_from_file_ignore_whitespace;(-$09)
        scf
        ret

;;=input char from file
;turns CR+LF and LF+CR into single char (returns the first of the pair)
input_char_from_file:  ; 1.1: &DC99
        call    read_byte_from_cassette_or_disc;read byte from cassette or disc
        ret     nc

        push    af
        push    bc
        ld      bc,$0a0d          ;LF CR
        cp      c                 ;CR? test for CR LF
        jr      z,_input_char_from_file_10;(+$04)
        cp      b                 ;not LF? - return as is
        jr      nz,_input_char_from_file_14;(+$0a)
        ld      b,c
_input_char_from_file_10:  ; 1.1: &DCA9
        call    read_byte_from_cassette_or_disc;read byte from cassette or disc
        jr      nc,_input_char_from_file_14;(+$04)
        cp      b                 ;CR followed by LF or LF followed by CR? if not, put the second char back
        call    nz,CAS_RETURN     ;; firmware function: cas return
_input_char_from_file_14:  ; 1.1: &DCB2
        pop     bc
        pop     af                ;get back the original char we read
        ret

;;========================================================================
;; is A space tab cr comma lf
is_A_space_tab_cr_comma_lf:  ; 1.1: &DCB5
        call    is_A_space_tab_cr
        ret     z

;;=is A comma lf
is_A_comma_lf:  ; 1.1: &DCB9
        cp      $2c               ;; ,
        ret     z

;;=is A lf
is_A_lf:  ; 1.1: &DCBC
        cp      $0d               ;; lf
        ret

;;========================================================================
;;is A space tab cr
is_A_space_tab_cr:  ; 1.1: &DCBF
        cp      $20               ;; space
        ret     z

        cp      $09               ;; tab
        ret     z

        cp      $0a               ;; cr
        ret

;;========================================================================
;; command RESTORE
command_RESTORE:  ; 1.1: &DCC8
        jr      z,reset_READ_pointer;(+$0a)
        call    eval_line_number_or_error
        push    hl
        call    find_address_of_line_or_error
        dec     hl
        jr      set_READ_pointer  ;(+$31)

;;=reset READ pointer
reset_READ_pointer:  ; 1.1: &DCD4
        push    hl
        ld      hl,(address_of_end_of_ROM_lower_reserved_are);first line
        jr      set_READ_pointer  ;(+$2b)

;;========================================================================
;; command READ
command_READ:  ; 1.1: &DCDA
        push    hl
        ld      hl,(READ_pointer)
        ld      de,(address_of_line_number_LB_of_last_BASIC_)
        call    sb_fix            ;BASIC5: the DATA's line into SBUF
;;=READ item loop
READ_item_loop:  ; 1.1: &DCDE
        call    update_READ_pointer
        ex      (sp),hl
        call    parse_and_find_or_create_a_var
        ex      (sp),hl
        inc     hl
        ld      a,$01
        call    input_parse_item_or_error;read data
        ld      a,(hl)            ;next token
        cp      $02
        jr      c,_read_item_loop_15;(+$0d) end of line/statement
        cp      $2c               ;','
        jr      z,_read_item_loop_15;(+$09) comma
        ld      hl,(address_of_line_number_LB_of_last_BASIC_);anything else is error
        call    set_current_line_address
        jp      Error_Syntax_Error;Error: Syntax Error

_read_item_loop_15:  ; 1.1: &DCFE
        ex      (sp),hl
        call    next_token_if_prev_is_comma;another value to read?
        ex      (sp),hl
        jr      c,READ_item_loop  ;(-$27) if so, loop
;;=set READ pointer
set_READ_pointer:  ; 1.1: &DD05
        call    to_flat           ;BASIC5: as a program address
        ld      (READ_pointer),hl
        pop     hl
        ret

;;=update READ pointer
;move to comma before next data item, if not currently at one
update_READ_pointer:  ; 1.1: &DD0A
        ld      a,(hl)
        cp      $2c               ;','
        ret     z

_update_read_pointer_3:  ; 1.1: &DD0E
        call    skip_to_end_of_statement;; DATA
        or      a
        jr      nz,_update_read_pointer_15;(+$0e) not end of line
        call    next_line         ;BASIC5: the next line into the buffer
        jr      nc,_update_read_pointer_ram
        ld      a,$04             ;DATA exhausted error
        jp      z,raise_error
        inc     hl
        inc     hl
        inc     de
        inc     de
        ld      (address_of_line_number_LB_of_last_BASIC_),de;update line address
        inc     hl
        jr      _update_read_pointer_15
_update_read_pointer_ram:
        inc     hl
        ld      a,(hl)            ;test for last line
        inc     hl
        or      (hl)
        inc     hl
        ld      a,$04             ;DATA exhausted error
        jp      z,raise_error
        ld      (address_of_line_number_LB_of_last_BASIC_),hl;update line address
        inc     hl
_update_read_pointer_15:  ; 1.1: &DD22
        call    get_next_token_skipping_space;get next token skipping space
        cp      $8c               ;DATA token
        jr      nz,_update_read_pointer_3;(-$1b) loop if not DATA token
        ret
