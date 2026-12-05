;; Tokenising.asm - in ROM B (editor and files) only
;;<< TOKENISING SOURCE CODE
;;==================================================
;; tokenise a BASIC line
tokenise_a_BASIC_line:  ; 1.1: &DFA4
        push    de
        ld de,(address_of_start_of_ROM_lower_reserved_a);input buffer address
        push    de
        call    clear_tokenisation_state_flag
        ld      bc,$012c          ;max tokenised line length/buffer length

_tokenise_a_basic_line_5:  ; 1.1: &DFB0
        call    tokenise_item
        ld      a,(hl)
        or      a
        jr      nz,_tokenise_a_basic_line_5;(-$07) Loop until end of buffer

        ld      a,"-"             ;'-'
        sub     c
        ld      c,a
        ld      a,$01
        sbc     a,b
        ld      b,a
        xor     a
        ld      (de),a
        inc     de
        ld      (de),a
        inc     de
        ld      (de),a
        pop     hl
        pop     de
        ret

;;=tokenise item
tokenise_item:  ; 1.1: &DFC8
        ld      a,(hl)            ;get char
        or      a
        ret     z                 ;end of buffer

        call    test_if_letter    ;is a alphabetical letter?
        jr      c,tokenise_letters;(+$1c)
        call    test_if_period_or_digit
        jp      c,tokenise_a_number
        cp      "&"               ;'&' = hex or binary prefix
        jp      z,tokenise_hex_or_binary_number
        inc     hl
        or      a
        ret     m

        cp      "!"               ;'!'
        jp      nc,tokenise_any_other_ascii_char;anything else which is not whitespace

        ld      a,(program_line_redundant_spaces_flag_);do we store whitespace?
        or      a
        ret     nz

        ld      a," "             ;' '
        jr      write_tokenised_byte_to_memory;(+$1c)

;;+----------------
;;tokenise letters
;keywords and variables??
tokenise_letters:  ; 1.1: &DFEC
        call    tokenise_identifiers
        ret     c                 ;carry set if it's already been written
                                  ;othwise it's a token >= &80
        cp      $c5               ;REM
        jp      z,copy_until_end_of_buffer
        push    hl
        ld      hl,tokenisation_table_A;DATA and DEFxxxx
        call    check_if_byte_exists_in_table;; check if byte exists in table
        pop     hl
        jr      c,token_is_in_tokenisation_table_A;(+$18) copy sanitised ASCII until end of statement
        push    af
        cp      $97               ;ELSE
        ld      a,$01
        call    z,write_tokenised_byte_to_memory;insert a New Statement token before an ELSE
        pop     af

;;+-----------------------------
;; write tokenised byte to memory
write_tokenised_byte_to_memory:  ; 1.1: &E008
        ld      (de),a            ;write token
        inc     de
        dec     bc
        ld      a,c
        or      b
        ret     nz                ;buffer full?

        call    byte_following_call_is_error_code
        defb $17                  ;Inline error code: Line too long

;;====================================
;; tokenisation table A

tokenisation_table_A:  ; 1.1: &E012

        defb $8c                  ;DATA
        defb $8e                  ;DEFINT
        defb $90                  ;DEFSTR
        defb $8f                  ;DEFREAL
        defb $00

;;+------------------------------------------
;; token is in tokenisation table A
;; copy literal data until end of statement or end of line
;ignores chars >= &80
;chars < &20 are converted to spaces
;quoted strings are copied unmodified
;; Code is jumped to - loop until return

token_is_in_tokenisation_table_A:  ; 1.1: &E017
        call    write_tokenised_byte_to_memory

_token_is_in_tokenisation_table_a_1:  ; 1.1: &E01A
        ld      a,(hl)
        or      a
        ret     z                 ;End of buffer

        cp      ":"               ;':' - end of statement
        jr      z,clear_tokenisation_state_flag;(+$14)
        inc     hl
        or      a
        jp      m,_token_is_in_tokenisation_table_a_1;ignore chars >= &80

        cp      " "               ;' '
        jr      nc,_token_is_in_tokenisation_table_a_12;(+$02)
        ld      a,$20             ;convert control codes to spaces
_token_is_in_tokenisation_table_a_12:  ; 1.1: &E02C
        cp      $22               ;'"'
        jr      nz,token_is_in_tokenisation_table_A;(-$19) write byte and next
        call    tokenise_string
        jr      _token_is_in_tokenisation_table_a_1;(-$1b) next

;;+----------------------
;;clear tokenisation state flag
clear_tokenisation_state_flag:  ; 1.1: &E035
        xor     a
        ld      (tokenisation_state_flag),a
        ret

;;===================================================
;; tokenise identifiers
;tokens >= &80 are returned with carry set, for caller to process
;other items are written by as, and carry returns clear

tokenise_identifiers:  ; 1.1: &E03A
        push    bc
        push    de
        push    hl

        ld      a,(hl)            ;; get initial character of BASIC keyword
        inc     hl
        call    convert_character_to_upper_case;; convert character to upper case
        call    get_keyword_table_for_letter;; get list of keywords beginning with this letter
        call    keyword_to_token_within_single_table
        jr      nc,tokenise_variable;;not found? - it's a variable!

        ld      a,c
        and     $7f
        call    test_if_letter_period_or_digit
        jr      nc,_tokenise_identifiers_18;(+$09)
        ld      a,(de)            ;get prev token
        cp      $e4               ;FN token
        ld      a,(hl)
        call    nz,test_if_letter_period_or_digit
        jr      c,tokenise_variable;(+$15) tokenise variable name after FN

_tokenise_identifiers_18:  ; 1.1: &E05B
        pop     af
        ld      a,(de)            ;get prev token
        or      a                 ;tokens >= &80 = statements and miscellaneous
        jp      m,test_for_specially_encoded_keywords;do tests and return the token for caller to process
        pop     de                ;tokens <&80 = functions
        pop     bc
        push    af
        ld      a,$ff             ;functions have a &ff prefix
        call    write_tokenised_byte_to_memory
        pop     af
        call    write_tokenised_byte_to_memory;write function token
        xor     a
        jr      set_tokenisation_status_flag;(+$3a)

;;=tokenise variable
tokenise_variable:  ; 1.1: &E070
        pop     hl
        pop     de
        pop     bc
        push    hl
        dec     hl

_tokenise_variable_5:  ; 1.1: &E075
        inc     hl                ;skip over the variable name to get to the type char
        ld      a,(hl)
        call    test_if_letter_period_or_digit;I was today years old when I learnt variable names can contain periods :)
        jr      c,_tokenise_variable_5;(-$07)

        call    convert_variable_type_suffix;interpret the type suffix
        jr      c,_tokenise_variable_13;(+$04)
        ld      a,$0d             ;no type suffix - default to a real
        jr      got_var_type      ;(+$06)

_tokenise_variable_13:  ; 1.1: &E085
        inc     hl
        cp      $05               ;massage var type from 2/3/5 (internal data type) to 2/3/4 (token data type)
        jr      nz,got_var_type   ;(+$01)
        dec     a
;;=got var type
got_var_type:  ; 1.1: &E08B
        call    write_tokenised_byte_to_memory;write type type token
        xor     a                 ;write null link pointer (to variable data storage)
        call    write_tokenised_byte_to_memory
        xor     a
        call    write_tokenised_byte_to_memory
        ex      (sp),hl

;;=tokenise variable name loop
tokenise_variable_name_loop:  ; 1.1: &E097
        ld      a,(hl)            ;copy the variable name
        call    test_if_letter_period_or_digit
        jr      nc,_tokenise_variable_name_loop_7;(+$07) done
        ld      a,(hl)
        call    write_tokenised_byte_to_memory
        inc     hl
        jr      tokenise_variable_name_loop;(-$0d)

_tokenise_variable_name_loop_7:  ; 1.1: &E0A4
        call    set_bit7_of_prev_byte;set bit 7 of last char of name
        pop     hl
        ld      a,$ff
;;=set tokenisation status flag
set_tokenisation_status_flag:  ; 1.1: &E0AA
        ld      (tokenisation_state_flag),a
        scf
        ret

;;==================================
;; test for specially encoded keywords
;sets tokenisation state flag (ae20) to &ff if token is one of these
test_for_specially_encoded_keywords:  ; 1.1: &E0AF
        push    hl
        ld      c,a
        ld      hl,specially_encoded_keywords
        call    check_if_byte_exists_in_table;;check if byte exists in table
        sbc     a,a
        and     $01
        ld      (tokenisation_state_flag),a
        ld      a,c
        pop     hl
        pop     de
        pop     bc
        or      a
        ret

;;================================================
;; specially encoded keywords
;; keywords which need special encoding(??)
specially_encoded_keywords:  ; 1.1: &E0C3

        defb $c7                  ;RESTORE
        defb $81                  ;AUTO
        defb $c6                  ;RENUM
        defb $92                  ;DELETE
        defb $96                  ;EDIT
        defb $c8                  ;RESUME
        defb $e3                  ;ERL
        defb $97                  ;ELSE
        defb $ca                  ;RUN
        defb $a7                  ;LIST
        defb $a0                  ;GOTO
        defb $eb                  ;THEN
        defb $9f                  ;GOSUB
        defb $00

;;===========================================
;; convert variable type suffix

convert_variable_type_suffix:  ; 1.1: &E0D1
        cp      "!"               ;'!' real
        jr      z,_convert_variable_type_suffix_7;(+$07)
        cp      "&"               ;'&' we want < '&'
        ret     nc

        cp      "$"               ;'$' string
        ccf
        ret     nc                ;we want >= '$'

_convert_variable_type_suffix_7:  ; 1.1: &E0DC
        sbc     a,$1f             ;Use maths to massage them into 2,3,5 (int, string, real)
        xor     $07
        scf
        ret

;;==============================================
;;tokenise a number

tokenise_a_number:  ; 1.1: &E0E2
        ld      a,(tokenisation_state_flag)
        or      a
        jr      z,_tokenise_a_number_12;(+$10)
        ld      a,(hl)
        inc     hl
        jp      m,write_tokenised_byte_to_memory
        dec     hl
        push    de
        call    convert_number_a
        jr      nc,_tokenise_a_number_37;(+$32)
        ld      a,$1e             ;16-bit line number
        jr      _tokenise_hex_or_binary_number_9;(+$4d)

_tokenise_a_number_12:  ; 1.1: &E0F8
        push    de
        push    bc
        call    _possibly_validate_input_buffer_is_a_number_12
        pop     bc
        jr      nc,_tokenise_a_number_37;(+$26)
        call    is_accumulator_a_string
        ld      a,$1f
        jr      nc,_tokenise_hex_or_binary_number_9;(+$3e)
        ld      de,(accumulator)
        ld      a,d
        or      a
        ld      a,$1a
        jr      nz,_tokenise_hex_or_binary_number_9;(+$34)
        ex      (sp),hl
        ex      de,hl
        ld      a,l
        cp      $0a
        jr      nc,_tokenise_a_number_32;(+$04)
        add     a,$0e
        jr      _tokenise_a_number_35;(+$06)

_tokenise_a_number_32:  ; 1.1: &E11C
        ld      a,$19
        call    write_tokenised_byte_to_memory
        ld      a,l
_tokenise_a_number_35:  ; 1.1: &E122
        pop     hl
        jp      write_tokenised_byte_to_memory

_tokenise_a_number_37:  ; 1.1: &E126
        ld      a,(hl)
        inc     hl
        ex      (sp),hl
        ex      de,hl
        call    write_tokenised_byte_to_memory
        ex      de,hl
        ex      (sp),hl
        call    compare_HL_DE     ;HL=DE?
        jr      nz,_tokenise_a_number_37;(-$0e)
        pop     de
        ret

;;===========================================
;; tokenise hex or binary number
tokenise_hex_or_binary_number:  ; 1.1: &E136
        push    de
        push    bc
        call    _possibly_validate_input_buffer_is_a_number_12
        pop     bc
        jr      nc,_tokenise_a_number_37;(-$18)
        cp      $02
        ld      a,$1b
        jr      z,_tokenise_hex_or_binary_number_9;(+$01)
        inc     a

_tokenise_hex_or_binary_number_9:  ; 1.1: &E145
        pop     de
        call    write_tokenised_byte_to_memory
        push    hl
        ld      hl,accumulator
        call    get_accumulator_data_type
_tokenise_hex_or_binary_number_14:  ; 1.1: &E150
        push    af
        ld      a,(hl)
        inc     hl
        call    write_tokenised_byte_to_memory
        pop     af
        dec     a
        jr      nz,_tokenise_hex_or_binary_number_14;(-$0a)
        pop     hl
        ret

;;=====================================
;; tokenise any other ascii char
;; Any ASCII char between $33 and $127 which is not a letter, number, period or '&'

tokenise_any_other_ascii_char:  ; 1.1: &E15C
        cp      $22               ;'"'
        jr      z,tokenise_string ;(+$35)
        cp      "|"               ;'|'
        jr      z,tokenise_bar_command;(+$3f)
        push    bc
        push    de
        xor     $3f
        ld      b,$bf
        jr      z,_tokenise_any_other_ascii_char_18;(+$10)
        dec     hl
        ld      de,symbols_table
        call    keyword_to_token_within_single_table
        ld      a,(de)
        jr      c,_tokenise_any_other_ascii_char_16;(+$02)
        ld      a,(hl)
        inc     hl
_tokenise_any_other_ascii_char_16:  ; 1.1: &E178
        ld      b,a
        call    _tokenise_any_other_ascii_char_25
_tokenise_any_other_ascii_char_18:  ; 1.1: &E17C
        ld      (tokenisation_state_flag),a
        ld      a,b
        pop     de
        pop     bc
        cp      $c0               ;"'" comment
        jr      z,tokenise_single_quote_comment;(+$36)
        jp      write_tokenised_byte_to_memory

_tokenise_any_other_ascii_char_25:  ; 1.1: &E189
        dec     a
        ret     z

        xor     $22               ;'"'
        ret     z

        ld      a,(tokenisation_state_flag)
        inc     a
        ret     z

        dec     a
        ret

;;=============================================
;; tokenise string
;; Called after a double quote
tokenise_string:  ; 1.1: &E195
        call    write_tokenised_byte_to_memory
        ld      a,(hl)
        or      a
        ret     z

        inc     hl
        cp      $22               ;'"'
        jr      nz,tokenise_string;(-$0b)
        jp      write_tokenised_byte_to_memory

;;=============================
;;tokenise bar command

tokenise_bar_command:  ; 1.1: &E1A3
        call    write_tokenised_byte_to_memory
        xor     a
        ld      (tokenisation_state_flag),a
_tokenise_bar_command_3:  ; 1.1: &E1AA
        call    write_tokenised_byte_to_memory
        ld      a,(hl)
        inc     hl
        call    test_if_letter_period_or_digit
        jr      c,_tokenise_bar_command_3;(-$0a)
        dec     hl

;;=set bit7 of prev byte
set_bit7_of_prev_byte:  ; 1.1: &E1B5
        dec     de
        ld      a,(de)
        or      $80
        ld      (de),a
        inc     de
        ret

;;====================================
;; tokenise single quote comment
tokenise_single_quote_comment:  ; 1.1: &E1BC
        ld      a,$01
        call    write_tokenised_byte_to_memory
        ld      a,$c0             ;"'"
;;=copy until end of buffer
copy_until_end_of_buffer:  ; 1.1: &E1C3
        call    write_tokenised_byte_to_memory
        ld      a,(hl)
        inc     hl
        or      a
        jr      nz,copy_until_end_of_buffer;(-$08)
        dec     hl
        ret
