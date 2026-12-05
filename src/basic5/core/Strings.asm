;; Strings.asm - in ROM A (the core) only
;;<< STRING MANIPULATION
;;< and string$ and string related functions (LEN, ASC etc)
;;< also FRE and some (unexplored) memory management stuff
;;===================================================================
;; get quoted string
;; returns with HL at end of string and B=length
get_quoted_string:  ; 1.1: &F879
        inc     hl
        call    string_getter

_get_quoted_string_2:  ; 1.1: &F87D
        ld      a,(hl)            ;read character
        cp      $22               ;double quote
        jp      z,get_next_token_skipping_space;get next token skipping space
        or      a                 ;end of line marker
        jr      z,right_trim_and_return
        inc     b                 ;increment number of characters
        inc     hl                ;increment pointer
        jr      _get_quoted_string_2

;;+---------------------------------------------------------------------------
;;get ASCIIZ string
get_ASCIIZ_string:  ; 1.1: &F88A
        call    string_getter

_get_asciiz_string_1:  ; 1.1: &F88D
        ld      a,(hl)
        or      a
        ret     z                 ;return directly to string getter

        inc     hl
        inc     b
        jr      _get_asciiz_string_1;(-$07)

;;+-------------------------------------------------------------
;;get string until $00, comma or value in A
;; returns with HL at end of string and B=length
get_string_until_00_comma_or_value_in_A:  ; 1.1: &F894
        call    string_getter

        ld      c,a
_get_string_until_00_comma_or_value_in_a_2:  ; 1.1: &F898
        ld      a,(hl)
        or      a
        jr      z,right_trim_and_return;(+$1b)
        cp      c
        jr      z,right_trim_and_return;(+$18)
        cp      $2c               ;","
        jr      z,right_trim_and_return;(+$14)
        inc     hl
        inc     b
        jr      _get_string_until_00_comma_or_value_in_a_2;(-$0f)

;;=string getter
;;get string using following code segment as subroutine
;;HL points to data (string)
string_getter:  ; 1.1: &F8A7
        ld      (address_of_last_String_used),hl
        pop     de
        ld      b,$00             ;B = string length
        call    JP_DE             ;JP (DE) call get string subroutine
        ld      a,b               ;Only the ASCIIZ variant returns here
        ld      (length_of_last_String_used),a
        jp      push_last_string_on_string_stack;$b09d = start of string.
                                  ;$b09c, A and B equal length
                                  ;HL = next byte after string (and after whitespace)

;;=right trim and return
;;remove whitespace from end of string
right_trim_and_return:  ; 1.1: &F8B7
        push    hl
        inc     b
;;=right trim loop
right_trim_loop:  ; 1.1: &F8B9
        dec     b                 ;remove character from end of string
        jr      z,_right_trim_loop_12;(+$12) length = zero?
        dec     hl
        ld      a,(hl)
        cp      $20               ;" "
        jr      z,right_trim_loop ;(-$09)
        cp      $09               ;TAB
        jr      z,right_trim_loop ;(-$0d)
        cp      $0d               ;carriage return
        jr      z,right_trim_loop ;(-$11)
        cp      $0a               ;new line
        jr      z,right_trim_loop ;(-$15)
_right_trim_loop_12:  ; 1.1: &F8CE
        pop     hl
        ret                       ;return to string getter

;;=============================================
;; output accumulator string
output_accumulator_string:  ; 1.1: &F8D0
        call    get_accumulator_string_length
        ret     z

;;=output string atDE length B
output_string_atDE_length_B:  ; 1.1: &F8D4
        ld      a,(de)
        inc     de
        call    output_raw_char
        djnz    output_string_atDE_length_B;(-$07)
        ret

;;=unknown output accumulator string
unknown_output_accumulator_string:  ; 1.1: &F8DC
        call    get_accumulator_string_length
        ret     z

        ld      a,c
        sub     b
        jr      nc,_unknown_output_accumulator_string_9;(+$05)
        add     a,b
        jr      z,_unknown_output_accumulator_string_9;(+$02)
        ld      b,a
        xor     a
_unknown_output_accumulator_string_9:  ; 1.1: &F8E9
        ld      c,a
        jr      output_string_atDE_length_B;(-$18)

;;========================================================
;; function LOWER$
function_LOWER:  ; 1.1: &F8EC
        ld      bc,convert_character_to_lower_case;##LABEL##
        jr      string_iterator   ;(+$0c)

;;=convert character to lower case
convert_character_to_lower_case:  ; 1.1: &F8F1
        cp      $41
        ret     c

        cp      $5b
        ret     nc

        add     a,$20
        ret

;;========================================================
;; function UPPER$

function_UPPER:  ; 1.1: &F8FA
        ld      bc,convert_character_to_upper_case;##LABEL##

;;=string iterator
;; BC = routine to call for each character
string_iterator:  ; 1.1: &F8FD
        push    bc
        ld      hl,(accumulator)
        call    get_accumulator_string_length
        call    alloc_space_in_strings_area
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,c
        pop     bc
        inc     a
_string_iterator_11:  ; 1.1: &F90E
        dec     a
        jp      z,push_last_string_on_string_stack
        push    af
        ld      a,(hl)
        inc     hl
        call    JP_BC             ;JP (BC) call callback function
        ld      (de),a
        inc     de
        pop     af
        jr      _string_iterator_11;(-$0f)

;;=concat two strings
concat_two_strings:  ; 1.1: &F91D
        ld      de,(accumulator)
        ld      a,(de)
        add     a,(hl)
        jr      nc,_concat_two_strings_6;(+$04)
        call    byte_following_call_is_error_code
        defb $0f                  ;Inline error code: String too long

_concat_two_strings_6:  ; 1.1: &F929
        call    alloc_space_in_strings_area
        call    xf959_code
        push    de
        push    bc
        ld      c,b
        call    push_last_string_on_string_stack
        ld      a,c
        call    copy_bytes_LDIR__Acount_HLsource_DEdest;; copy bytes (A=count, HL=source, DE=dest)
        pop     bc
        pop     hl
        ld      a,c
        jp      copy_bytes_LDIR__Acount_HLsource_DEdest;; copy bytes (A=count, HL=source, DE=dest)

;;================================================
;;probably string comparison

probably_string_comparison:  ; 1.1: &F93F
        call    xf959_code
        xor     a
_probably_string_comparison_2:  ; 1.1: &F943
        cp      c
        jr      z,_probably_string_comparison_17;(+$0f)
        cp      b
        jr      z,_probably_string_comparison_15;(+$0a)
        dec     b
        dec     c
        ld      a,(de)
        inc     de
        sub     (hl)
        inc     hl
        jr      z,_probably_string_comparison_2;(-$0e)
        sbc     a,a
        ret     nz

_probably_string_comparison_15:  ; 1.1: &F953
        inc     a
        ret

_probably_string_comparison_17:  ; 1.1: &F955
        cp      b
        ret     z

        sbc     a,a
        ret

;;=================================================
xf959_code:  ; 1.1: &F959
        call    get_accumulator_string_length
        ld      c,b
        push    de
        call    various_get_string_from_stack_stuff
        ex      de,hl
        pop     de
        ret
;;========================================================================
;; function BIN$
function_BIN:  ; 1.1: &F964
        ld      bc,$0101
        jr      _function_hex_1   ;(+$03)

;;========================================================================
;; function HEX$
function_HEX:  ; 1.1: &F969
        ld      bc,$040f
_function_hex_1:  ; 1.1: &F96C
        push    bc
        call    eval_expression
        push    hl
        call    function_UNT
        ex      (sp),hl
        call    next_token_if_prev_is_comma
        sbc     a,a
        call    c,eval_expr_as_byte_or_error;get number and check it's less than 255
        cp      $11
        jp      nc,Error_Improper_Argument;Error: Improper Argument
        ld      b,a
        call    next_token_if_close_bracket;check for close bracket
        ld      a,b
        ex      de,hl
        pop     hl
        pop     bc
        push    de
        call    convert_based_number_to_string
        jr      _function_str_2   ;(+$31)

;;========================================================================
;; function DEC$
function_DEC:  ; 1.1: &F98F
        call    eval_expression
        call    next_token_if_comma;check for comma
        call    probably_push_accumulator_on_execution_stack
        call    eval_expr_as_string_and_get_length
        call    next_token_if_close_bracket;check for close bracket
        push    hl
        ld      a,c
        call    probably_remove_A_bytes_off_execution_stack_and_get_address
        push    de
        ld      a,c
        call    copy_atHL_to_accumulator_type_A
        pop     de
        ld      a,b
        or      a
        call    nz,_print_using_121
        jp      nc,Error_Improper_Argument;Error: Improper Argument
        ld      a,b
        or      a
        jp      nz,Error_Improper_Argument;Error: Improper Argument
        ld      a,c
        call    convert_number_to_string_by_format
        jr      _function_str_2   ;(+$04)

;;========================================================
;; function STR$

function_STR:  ; 1.1: &F9BC
        push    hl
        call    prob_eval_number_to_decimal_string
_function_str_2:  ; 1.1: &F9C0
        push    hl
        ld      c,$ff
        xor     a
_function_str_5:  ; 1.1: &F9C4
        inc     c
        cp      (hl)
        inc     hl
        jr      nz,_function_str_5;(-$05)
        pop     hl
        ld      a,c
        call    _get_string_stack_first_free_ptr_3
        call    copy_bytes_LDIR__Acount_HLsource_DEdest;; copy bytes (A=count, HL=source, DE=dest)
        pop     hl
        ret

;;========================================================================
;; function LEFT$
function_LEFT:  ; 1.1: &F9D3
        call    _command_mid_34
        jr      _prefix_mid_6     ;(+$18)

;;========================================================================
;; function RIGHT$
function_RIGHT:  ; 1.1: &F9D8
        call    _command_mid_34
        ld      a,(de)
        sub     b
        jr      c,_prefix_mid_6   ;(+$11)
        ld      c,a
        jr      _prefix_mid_6     ;(+$0e)

;;=======================================================================
;; prefix MID$

prefix_MID:  ; 1.1: &F9E2
        call    next_token_if_open_bracket;check for open bracket
        call    _command_mid_34
        jp      z,Error_Improper_Argument;Error: Improper Argument
        dec     b
        ld      c,b
        call    _command_mid_40
;;------------------------------------------------------------------------
_prefix_mid_6:  ; 1.1: &F9F0
        call    next_token_if_close_bracket;check for close bracket
        push    hl
        ex      de,hl
        call    _command_mid_51
        call    alloc_space_in_strings_area
        call    various_get_string_from_stack_stuff
        ex      de,hl
        call    push_last_string_on_string_stack
        ld      b,$00
        add     hl,bc
        jr      _command_mid_31   ;(+$37)

;;========================================================================
;; command MID$

command_MID:  ; 1.1: &FA07
        call    next_token_if_open_bracket;check for open bracket
        call    parse_and_find_or_create_a_var
        call    error_if_accumulator_is_not_a_string
        push    hl
        ex      de,hl
        call    prob_copy_string_to_strings_area
        ex      (sp),hl
        call    _command_mid_44
        jp      z,Error_Improper_Argument;Error: Improper Argument
        dec     a
        ld      c,a
        call    _command_mid_40
        call    next_token_if_close_bracket;check for close bracket
        call    next_token_if_equals_sign
        push    bc
        call    eval_expr_as_string_and_get_length
        ld      a,b
        pop     bc
        ex      (sp),hl
        cp      b
        jr      nc,_command_mid_22;(+$01)
        ld      b,a
_command_mid_22:  ; 1.1: &FA32
        call    _command_mid_51
        inc     hl
        ld      b,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,b
        ld      b,$00
        add     hl,bc
        ex      de,hl
_command_mid_31:  ; 1.1: &FA3E
        call    copy_bytes_LDIR__Acount_HLsource_DEdest;; copy bytes (A=count, HL=source, DE=dest)
        pop     hl
        ret

_command_mid_34:  ; 1.1: &FA43
        call    eval_expr_and_error_if_not_string
        ex      de,hl
        ld      hl,(accumulator)
        ex      de,hl
        ld      c,$00
        jr      _command_mid_44   ;(+$06)

_command_mid_40:  ; 1.1: &FA4F
        ld      b,$ff
        ld      a,(hl)
        cp      $29
        ret     z

_command_mid_44:  ; 1.1: &FA55
        push    de
        call    next_token_if_comma;check for comma
        call    eval_expr_as_byte_or_error;get number and check it's less than 255
        ld      b,a
        pop     de
        or      a
        ret

_command_mid_51:  ; 1.1: &FA60
        ld      a,(hl)
        sub     c
        jr      nc,_command_mid_55;(+$01)
        xor     a
_command_mid_55:  ; 1.1: &FA65
        cp      b
        ret     c

        ld      a,b
        ret

;;========================================================
;; function LEN

function_LEN:  ; 1.1: &FA69
        call    get_accumulator_string_length
        jr      _function_asc_1   ;(+$03)

;;========================================================
;; function ASC

function_ASC:  ; 1.1: &FA6E
        call    get_first_char_of_string_or_error
_function_asc_1:  ; 1.1: &FA71
        jp      store_A_in_accumulator_as_INT

;;========================================================
;; function CHR$

function_CHR:  ; 1.1: &FA74
        call    param_less_than_256_or_error
_function_chr_1:  ; 1.1: &FA77
        scf

_function_chr_2:  ; 1.1: &FA78
        ld      c,a
        sbc     a,a
        and     $01
        jr      _function_space_2 ;(+$34)

;;=========================================================
;; variable INKEY$

variable_INKEY:  ; 1.1: &FA7E
        call    jp_km_read_char   ;call to firmware function: km read key
        jr      nc,_function_chr_2
        cp      $fc
        jr      z,_function_chr_2
        cp      $ef               ;token for '='
        jr      z,_function_chr_2 ;(-$13)
        jr      _function_chr_1   ;(-$16)

;;=========================================================
;; function STRING$

function_STRING:  ; 1.1: &FA8D
        call    eval_expr_as_byte_or_error;get number and check it's less than 255
        push    af
        call    next_token_if_comma;check for comma
        call    eval_expression
        call    next_token_if_close_bracket;check for close bracket
        call    get_first_char_from_accumulator_or_error
        ld      c,a
        pop     af
        jr      _function_space_2 ;(+$11)

;;=get first char from accumulator or error
get_first_char_from_accumulator_or_error:  ; 1.1: &FAA1
        call    is_accumulator_a_string
        jr      nz,param_less_than_256_or_error;(+$33)
;;=get first char of string or error
get_first_char_of_string_or_error:  ; 1.1: &FAA6
        call    get_accumulator_string_length
        jr      z,raise_improper_argument_error_E;(+$37)
        ld      a,(de)
        ret

;;========================================================
;; function SPACE$

function_SPACE:  ; 1.1: &FAAD
        call    param_less_than_256_or_error
        ld      c,$20
_function_space_2:  ; 1.1: &FAB2
        ld      b,a
        call    _get_string_stack_first_free_ptr_3
        ld      a,c
        inc     b
_function_space_6:  ; 1.1: &FAB8
        dec     b
        ret     z

        ld      (de),a
        inc     de
        jr      _function_space_6 ;(-$06)

;;========================================================
;; function VAL
;convert string to number

function_VAL:  ; 1.1: &FABE
        call    get_accumulator_string_length
        jp      z,store_A_in_accumulator_as_INT
        ex      de,hl
        push    hl
        ld      e,a
        ld      d,$00
        add     hl,de
        ld      e,(hl)
        ld      (hl),d
        ex      (sp),hl
        push    de
        call    possibly_validate_input_buffer_is_a_number
        pop     de
        pop     hl
        ld      (hl),e
        ret     c

        call    byte_following_call_is_error_code
        defb $0d                  ;Inline error code: Type Mismatch

;;=============================
;;param less than 256 or error
param_less_than_256_or_error:  ; 1.1: &FAD9
        push    hl
        call    function_CINT
        ld      a,h
        or      a
        ld      a,l
        pop     hl
        ret     z

;;=raise Improper argument error
raise_improper_argument_error_E:  ; 1.1: &FAE2
        jp      Error_Improper_Argument;Error: Improper Argument

;;========================================================================
;; function INSTR$
;find string within string
function_INSTR:  ; 1.1: &FAE5
        call    eval_expression
        call    is_accumulator_a_string
        ld      c,$01
        jr      z,_function_instr_10;(+$0e)
        call    param_less_than_256_or_error
        or      a
        jp      z,Error_Improper_Argument;Error: Improper Argument
        ld      c,a
        call    next_token_if_comma;check for comma
        call    eval_expr_and_error_if_not_string
_function_instr_10:  ; 1.1: &FAFD
        call    next_token_if_comma;check for comma
        push    hl
        ld      hl,(accumulator)
        ex      (sp),hl
        call    eval_expr_as_string_and_get_length
        call    next_token_if_close_bracket;check for close bracket
        ex      (sp),hl
        ld      a,c
        ld      c,b
        push    de
        push    af
        call    various_get_string_from_stack_stuff
        ex      de,hl
        pop     af
        ld      e,a
        ld      d,$00
        add     hl,de
        dec     hl
        ld      a,b
        sub     e
        inc     a
        ld      b,a
        ld      a,e
        pop     de
        jr      c,_function_instr_66;(+$25)
        inc     c
        dec     c
        jr      z,_function_instr_67;(+$22)
_function_instr_38:  ; 1.1: &FB26
        push    af
        ld      a,b
        cp      c
        jr      c,_function_instr_65;(+$1b)
        push    hl
        push    de
        push    bc
_function_instr_45:  ; 1.1: &FB2E
        ld      a,(de)
        cp      (hl)
        jr      nz,_function_instr_57;(+$0b)
        inc     hl
        inc     de
        dec     c
        jr      nz,_function_instr_45;(-$09)
        pop     bc
        pop     de
        pop     hl
        pop     af
        jr      _function_instr_67;(+$0b)

_function_instr_57:  ; 1.1: &FB3D
        pop     bc
        pop     de
        pop     hl
        pop     af
        inc     a
        inc     hl
        dec     b
        jr      _function_instr_38;(-$20)

_function_instr_65:  ; 1.1: &FB46
        pop     af
_function_instr_66:  ; 1.1: &FB47
        xor     a
_function_instr_67:  ; 1.1: &FB48
        call    store_A_in_accumulator_as_INT
        pop     hl
        ret

_function_instr_70:  ; 1.1: &FB4D
        push    de
        push    hl
        ld      de,_prob_copy_string_to_strings_area_11;##LABEL##
        call    iterate_all_string_variables
        pop     hl
        pop     de
        ret

;;==========================
;;prob copy string to strings area
prob_copy_string_to_strings_area:  ; 1.1: &FB58
        push    hl
        ld      a,(hl)
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      b,(hl)
        ex      de,hl
        or      a
        call    nz,_prob_copy_string_to_strings_area_11
        pop     hl
        ret

_prob_copy_string_to_strings_area_11:  ; 1.1: &FB65
        ld      hl,(address_of_end_of_free_space_)
        call    compare_HL_BC     ;HL=BC?
        jr      nc,_prob_copy_string_to_strings_area_17;(+$07)
        ld      hl,(address_of_end_of_Strings_area_)
        call    compare_HL_BC     ;HL=BC?
        ret     nc

_prob_copy_string_to_strings_area_17:  ; 1.1: &FB74
        ex      de,hl
        dec     hl
        dec     hl
        push    hl
        call    copy_last_string_used_to_strings_area
        pop     hl

;;=store last string used (descriptor) to HL
store_last_string_used_descriptor_to_HL:  ; 1.1: &FB7C
        ld      a,(length_of_last_String_used)
        ld      (hl),a
        inc     hl
        ld      de,(address_of_last_String_used)
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ret

;;=copy accumulator to strings area
copy_accumulator_to_strings_area:  ; 1.1: &FB8A
        call    is_accumulator_string_concat_area_minus_1
        ret     c

        call    copy_last_string_used_to_strings_area
        jp      push_last_string_on_string_stack

_copy_accumulator_to_strings_area_4:  ; 1.1: &FB94
        ld      hl,(accumulator)
        call    get_addr_and_len_of_last_string_in_concat_area
        ld      a,b
        or      a
        ret     z

        push    hl
        ld      hl,VARBASE        ;BASIC5: a string below VARBASE is in a line buffer: copy it
        call    compare_HL_DE     ;HL=DE?
        ld      hl,(address_of_end_of_Strings_area_)
        ex      de,hl
        call    c,compare_HL_DE   ;HL=DE?
        jr      nc,_copy_accumulator_to_strings_area_19;(+$0a)
        ld      de,VARBASE
        call    compare_HL_DE     ;HL=DE?
        call    nc,is_accumulator_string_concat_area_minus_1
_copy_accumulator_to_strings_area_19:  ; 1.1: &FBB7
        pop     hl
        ret     c

;;=copy last string used to strings area
copy_last_string_used_to_strings_area:  ; 1.1: &FBB9
        ld      a,(hl)
        call    alloc_space_in_strings_area
        push    de
        ld      a,(hl)
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,c
        call    copy_bytes_LDIR__Acount_HLsource_DEdest;; copy bytes (A=count, HL=source, DE=dest)
        pop     de
        ld      hl,length_of_last_String_used
        ret

;;=================
;;get string stack first free ptr
get_string_stack_first_free_ptr:  ; 1.1: &FBCC
        ld      hl,string_stack_first
        ld      (string_stack_first_free_ptr),hl
        ret

_get_string_stack_first_free_ptr_3:  ; 1.1: &FBD3
        call    alloc_space_in_strings_area

;;=push last string on string stack
push_last_string_on_string_stack:  ; 1.1: &FBD6
        push    hl
        ld      a,$03             ;accumulator is a string
        ld      (accumulator_data_type),a
        ld      hl,(string_stack_first_free_ptr)
        ld      (accumulator),hl
        ld      de,string_stack_last + 1;also next byte after end of string stack
        call    compare_HL_DE     ;HL=DE?       ;is string stack full
        ld      a,$10             ;String expression too complex error
        jp      z,raise_error
        call    store_last_string_used_descriptor_to_HL
        ld      (string_stack_first_free_ptr),hl
        pop     hl
        ret

;;===================================
;;get accumulator string length
get_accumulator_string_length:  ; 1.1: &FBF5
        push    hl
        call    error_if_accumulator_is_not_a_string
        ld      hl,(accumulator)
        call    various_get_string_from_stack_stuff
        pop     hl
        ld      a,b
        or      a
        ret

;;===================================
;;various get string from stack stuff
;get top string on stack
;or move top to string stack to variables area???
; (or preserve TOS string in data area?)
various_get_string_from_stack_stuff:  ; 1.1: &FC03
        call    get_addr_and_len_of_last_string_in_concat_area
        ret     nz                ;string addr <> HL

        ld      a,b
        or      a
        ret     z                 ;empty string

        ld      hl,(address_of_end_of_free_space_);we've popped a string off the stack
        inc     hl
        inc     hl
        inc     hl
        call    compare_HL_DE     ;HL=DE? (DE = address of popped string)
        ret     nz

        dec     hl
        dec     hl
        ld      l,(hl)            ;length of last item?
        ld      h,$00
        add     hl,de             ;move to free space?
        dec     hl
        ld      (address_of_end_of_free_space_),hl
        ret

;;=get addr and len of last string in concat area
;returns HL=addr, B=length
;if HL=address of last item then 'pops' it off the concat stack
get_addr_and_len_of_last_string_in_concat_area:  ; 1.1: &FC1F
        push    hl
        ld      de,(string_stack_first_free_ptr)
        dec     de
        dec     de
        dec     de
        call    compare_HL_DE     ;HL=DE?
        jr      nz,_get_addr_and_len_of_last_string_in_concat_area_8;(+$04)
        ld      (string_stack_first_free_ptr),de
_get_addr_and_len_of_last_string_in_concat_area_8:  ; 1.1: &FC30
        ld      b,(hl)
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        pop     hl
        ret

;;============================
;;is accumulator string concat area minus 1
;are we testing for empty string concat area?
is_accumulator_string_concat_area_minus_1:  ; 1.1: &FC37
        ld      hl,(accumulator)
        ld      a,string_stack_first - 1 and $ff;$7d  string stack start - 1 (low byte)
        sub     l
        ld      a,string_stack_first - 1 >> 8;$b0  string stack start - 1 (high byte)
        sbc     a,h
        ret

;;==============================
;;alloc space in strings area
alloc_space_in_strings_area:  ; 1.1: &FC41
        push    hl
        push    bc
        ld      c,a
        or      a
        call    nz,alloc_C_bytes_in_string_space
        ld      a,c
        ld      (length_of_last_String_used),a
        ld      (address_of_last_String_used),hl
        ex      de,hl
        pop     bc
        pop     hl
        ret

;;========================================================
;; function FRE
;count free memory (and do garbage collection)
function_FRE:  ; 1.1: &FC53
        call    is_accumulator_a_string
        jr      nz,_function_fre_4;(+$06)
        call    get_accumulator_string_length
        call    _function_fre_6
_function_fre_4:  ; 1.1: &FC5E
        call    get_free_space_byte_count_in_HL_addr_in_DE
        jp      set_accumulator_as_REAL_from_unsigned_INT

_function_fre_6:  ; 1.1: &FC64
        push    hl
        push    de
        push    bc
        ld      hl,string_stack_first
        jr      _function_fre_21  ;(+$0c)

_function_fre_11:  ; 1.1: &FC6C
        ld      a,(hl)
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      b,(hl)
        ex      de,hl
        or      a
        call    nz,poss_free_string_at_BC_length_A
        ex      de,hl
        inc     hl
_function_fre_21:  ; 1.1: &FC78
        ld      de,(string_stack_first_free_ptr)
        call    compare_HL_DE     ;HL=DE?
        jr      nz,_function_fre_11;(-$15)
        ld      de,poss_free_string_at_BC_length_A;##LABEL##
        call    iterate_all_string_variables
        ld      hl,(address_of_end_of_Strings_area_)
        push    hl
        ld      hl,(address_of_end_of_free_space_)
        inc     hl
        ld      e,l
        ld      d,h
        jr      _function_fre_49  ;(+$14)

_function_fre_33:  ; 1.1: &FC93
        ld      c,(hl)
        inc     hl
        ld      b,(hl)
        inc     b
        dec     b
        jr      z,_function_fre_47;(+$0b)
        dec     hl
        ld      a,(bc)
        ld      c,a
        ld      b,$00
        inc     bc
        inc     bc
        ldir
        jr      _function_fre_49  ;(+$02)

_function_fre_47:  ; 1.1: &FCA5
        inc     hl
        add     hl,bc
_function_fre_49:  ; 1.1: &FCA7
        pop     bc
        push    bc
        call    compare_HL_BC     ;HL=BC?
        jr      c,_function_fre_33;(-$1b)
        dec     de
        ld      hl,(address_of_end_of_free_space_)
        ex      de,hl
        call    BC_equal_HL_minus_DE;BC = HL-DE
        pop     de
        call    compare_HL_DE     ;HL=DE?
        push    af
        push    de
        call    copy_bytes_LDDR_BCcount_HLsource_DEdest;copy bytes LDDR (BC = count)
        ex      de,hl
        ld      (address_of_end_of_free_space_),hl
        pop     bc
        inc     hl
        jr      _function_fre_83  ;(+$12)

_function_fre_67:  ; 1.1: &FCC7
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        dec     hl
        ld      a,(de)
        ld      (hl),a
        inc     hl
        ld      (hl),$00
        inc     hl
        ex      de,hl
        ld      (hl),d
        dec     hl
        ld      (hl),e
        ld      l,a
        ld      h,$00
        add     hl,de
_function_fre_83:  ; 1.1: &FCD9
        call    compare_HL_BC     ;HL=BC?
        jr      c,_function_fre_67;(-$17)
        pop     af
        pop     bc
        pop     de
        pop     hl
        ret

;;=================================
;;poss free string at BC length A
poss_free_string_at_BC_length_A:  ; 1.1: &FCE3
        ld      hl,(address_of_start_of_free_space_)
        call    compare_HL_BC     ;HL=BC?
        ret     nc

        dec     bc
        ld      a,d
        ld      (bc),a
        dec     bc
        ld      a,(bc)
        ld      (de),a
        ld      a,e
        ld      (bc),a
        ret

_poss_free_string_at_bc_length_a_12:  ; 1.1: &FCF3
        call    return_accumulator_value_if_int_or_address_if_real
        jp      nc,REAL_prepare_for_decimal;firmware maths??
        call    unknown_maths_fixup
        ld      (accumulator),hl
        ld      hl,accumulator_plus_1
        ret

_poss_free_string_at_bc_length_a_18:  ; 1.1: &FD03
        call    function_UNT
        ld      hl,accumulator_plus_1
        jp      set_B_zero_E_zero_C_to_2_int_type
