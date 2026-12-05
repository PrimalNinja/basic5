;; Detokenising.asm - in ROM B (editor and files) only
;;<< LIST AND DETOKENISING BACK TO ASCII
;;========================================================================
;; command LIST
command_LIST:  ; 1.1: &E1CD
        call    eval_line_number_range_params
        push    bc
        push    de
        call    eval_and_select_txt_stream
        call    syntax_error_if_not_02
        call    zero_current_line_address
        pop     de
        pop     bc
        call    do_LIST
        jp      REPL_Read_Eval_Print_Loop

;;========================================================================
;; do LIST
;;BC = starting line number
;;DE = ending line number

do_LIST:  ; 1.1: &E1E3
        push    de
        ld      d,b
        ld      e,c
        call    find_address_of_line
        pop     de
_do_list_5:  ; 1.1: &E1EA
        push    hl                ;BASIC5: each line into SBUF from the second 64K
        push    de
        ex      de,hl
        call    sb_load
        pop     de
        pop     bc                ;BC = the line's program address
        ret     z                 ;the end of the program

        call    test_for_break_key;key
        ld      hl,(sb_len)
        add     hl,bc
        push    hl                ;the next line's program address
        push    de
        ld      hl,(SBUF+2)       ;its line number
        ex      de,hl
        call    compare_HL_DE     ;HL=DE? Test for > final line number?
        jr      c,_do_list_37     ;(+$12)
        ld      hl,SBUF
        call    detokenise_line_atHL_to_buffer
        ld      hl,BASIC_input_area_for_lines_
_do_list_30:  ; 1.1: &E20C
        call    output_buffer_to_stream
        inc     hl
        ld      a,(hl)
        or      a
        jr      nz,_do_list_30    ;(-$08)
        call    output_new_line   ;; new text line
        or      a
_do_list_37:  ; 1.1: &E218
        pop     de
        pop     hl
        jr      nc,_do_list_5     ;(-$32) Loop for next line
        ret

;;=output buffer to stream
output_buffer_to_stream:  ; 1.1: &E21D
        call    get_output_stream
        ld      a,(hl)
        jr      c,_output_buffer_to_stream_8;(+$0a)
        call    output_raw_char
        cp      $0a
        ret     nz

        ld      a,$0d
        jr      _output_buffer_to_stream_12;(+$08)

_output_buffer_to_stream_8:  ; 1.1: &E22D
        cp      $20
        ld      a,$01
        call    c,output_raw_char
        ld      a,(hl)
_output_buffer_to_stream_12:  ; 1.1: &E235
        jp      output_raw_char

;;=detokenise line from line number
;Line number in HL
;If line number not found creates an empty buffer with the line number
detokenise_line_from_line_number:  ; 1.1: &E238
        call    find_address_of_line
        jr      c,detokenise_line_atHL_to_buffer;(+$17) Line found?
                                  ;Else create empty buffer with line number
;;=detokenise prepare buffer
detokenise_prepare_buffer:  ; 1.1: &E23D
        ex      de,hl
        call    convert_int_to_string
        ld      de,$0100          ;D=buffer length, E='append space' flag.
        ld      bc,BASIC_input_area_for_lines_;Buffer address
_detokenise_prepare_buffer_4:  ; 1.1: &E247
        ld      a,(hl)            ;Copy D bytes from (HL) to (BC) - line number?
        inc     hl
        ld      (bc),a
        inc     bc
        dec     d
        or      a
        jr      nz,_detokenise_prepare_buffer_4;(-$08)
        ld      (bc),a
        dec     bc
        jp      detokenise_append_space

;;========================================
;;detokenise line atHL to buffer
;HL=address of line
detokenise_line_atHL_to_buffer:  ; 1.1: &E254
        ld      a,h               ;BASIC5: a program address: the line into SBUF
        cp      HIGH PBASE
        jr      c,_detokenise_line_atHL_ram
        push    de
        ex      de,hl
        call    sb_load
        pop     de
_detokenise_line_atHL_ram:
        push    hl
        call    detokenise_prepare_buffer
        pop     hl
        inc     hl
        inc     hl
        inc     hl
        inc     hl
;;=detokenise item loop
detokenise_item_loop:  ; 1.1: &E25D
        ld      a,(hl)
        ld      (bc),a
        or      a
        ret     z

        call    detokenise_single_item
        jr      detokenise_item_loop;(-$09)

;;=detokenise single item
detokenise_single_item:  ; 1.1: &E266
        jp      m,detokenise_keyword
        cp      $02
        jr      c,detokenise_next_statement_tokens;(+$1c)
        cp      $05
        jr      c,detokenise_bit7_terminated_string;(+$42)
        cp      $0e
        jr      c,detokenise_bit7_terminated_string;(+$3e)
        cp      $20               ;' '
        jr      c,detokenise_number;(+$31)
        cp      $7c               ;'|'
        jr      z,detokenise_bar_command;(+$54)
        call    convert_variable_type_suffix
        call    nc,test_if_letter_period_or_digit
        call    c,detokenise_append_space_if_needed
        ld      a,(hl)
        jr      detokenise_colon_string_or_unknown;(+$0d)

;;=detokenise next statement tokens
;Items which follow a &01 (next statement) token
detokenise_next_statement_tokens:  ; 1.1: &E289
        inc     hl
        ld      a,(hl)
        cp      $c0               ;"'" comment
        jr      z,detokenise_comment;(+$5d)
        cp      $97               ;ELSE
        jr      z,_detokenise_keyword_2;(+$69)
        dec     hl

        ld      a,$3a             ;":" If none of the above apply then we actually have a next statement
;;=detokenise colon string or unknown
detokenise_colon_string_or_unknown:  ; 1.1: &E296
        ld      e,$00
        cp      $22               ;'"'
        jr      nz,detokenise_literal_char;(+$0b)
;;=detokenise string literal
;terninates with double quote or &00
detokenise_string_literal:  ; 1.1: &E29C
        call    detokenise_append_char_literal
        inc     hl
        ld      a,(hl)
        or      a
        ret     z

        cp      $22               ;'"'
        jr      nz,detokenise_string_literal;(-$0b)
;;=detokenise literal char
;(or unknown value)
detokenise_literal_char:  ; 1.1: &E2A7
        inc     hl
        jr      detokenise_append_char_literal;(+$20)

;;=detokenise number
detokenise_number:  ; 1.1: &E2AA
        call    detokenise_append_space_if_needed
        call    detokenise_numeric_literal
        ld      e,$01
        ret

;;=detokenise bit7 terminated string
detokenise_bit7_terminated_string:  ; 1.1: &E2B3
        call    detokenise_append_space_if_needed
        ld      a,(hl)
        push    af
        inc     hl
        inc     hl
        inc     hl
        call    detokenise_copy_bit7_terminated_string
        pop     af
        ld      e,$01
        cp      $0b
        ret     nc

        ld      e,$00
        xor     $27
        and     $fd

;;=detokenise append char literal
;Copy char in A to buffer at (BC), inc BC and dec D.
;D=remaining free chars in buffer space.
;But if buffer full (D=1) leave BC and D unchanged
;(future calls will overwrite last char in buffer)
detokenise_append_char_literal:  ; 1.1: &E2CA
        ld      (bc),a
        inc     bc
        dec     d
        ret     nz

        dec     bc
        inc     d
        ret

;;=detokenise bar command
detokenise_bar_command:  ; 1.1: &E2D1
        ld      e,$01
        call    detokenise_append_char_literal
        inc     hl
        ld      a,(hl)
        inc     hl
        or      a
        ret     nz

;;=detokenise copy bit7 terminated string
;(string where last char has bit 7 set)
detokenise_copy_bit7_terminated_string:  ; 1.1: &E2DB
        ld      a,(hl)
        and     $7f
        call    detokenise_append_char_literal
        cp      (hl)
        inc     hl
        jr      nc,detokenise_copy_bit7_terminated_string;(-$0a)
        ret

;;=detokenise append space if needed
;Appends a space is E = 1
;I think this is optionally inserting spaces. Ie if one is needed after a keyword etc.
;Thus E = 'we've just read a keyword etc' flag
detokenise_append_space_if_needed:  ; 1.1: &E2E6
        dec     e
        ret     nz

;;=detokenise append space
detokenise_append_space:  ; 1.1: &E2E8
        ld      a,$20
        jr      detokenise_append_char_literal;(-$22)

;;---------------------------------------------------------------------------
;;=detokenise comment
detokenise_comment:  ; 1.1: &E2EC
        call    _detokenise_keyword_2
_detokenise_comment_1:  ; 1.1: &E2EF
        ld      a,(hl)            ;get token
        or      a                 ;end of line?
        ret     z
        call    detokenise_append_char_literal
        inc     hl                ;increment pointer for next token
        jr      _detokenise_comment_1

;;---------------------------------------------------------------------------
;;=detokenise keyword
detokenise_keyword:  ; 1.1: &E2F8
        cp      $c5               ;REM
        jr      z,detokenise_comment;(-$10)
;; =detokenise else and comment
_detokenise_keyword_2:  ; 1.1: &E2FC
        inc     hl
        cp      $ff
        jr      nz,_detokenise_keyword_7;(+$02)
        ld      a,(hl)
        inc     hl
_detokenise_keyword_7:  ; 1.1: &E303
        push    af
        push    hl
        call    convert_token_to_keyword_text_ptr
        or      a
        jr      z,_detokenise_keyword_16;(+$08)
        push    af
        call    detokenise_append_space_if_needed
        pop     af

;Copy keyword text to buffer
        call    detokenise_append_char_literal
_detokenise_keyword_16:  ; 1.1: &E313
        ld      a,(hl)
        and     $7f
        cp      $09               ;Filter out TAB chars. These are used in GO TO and GO SUB...
        call    nz,detokenise_append_char_literal;...so you can type them in either way.
        cp      (hl)
        inc     hl
        jr      z,_detokenise_keyword_16;(-$0c)

;Set E depending on whether keyword ends in a letter/number or not
;(E='need a space after this' flag)
        call    test_if_letter_period_or_digit
        ld      e,$00
        jr      nc,_detokenise_keyword_27;(+$02)
        ld      e,$01
_detokenise_keyword_27:  ; 1.1: &E328
        pop     hl
        pop     af
        sub     $e4
        ret     nz

        ld      e,a
        ret

;;----------------------------------------------------
;;=detokenise numeric literal
detokenise_numeric_literal:  ; 1.1: &E32F
        push    de

        ld      a,(hl)            ;; get token
        inc     hl
        cp      $1f               ;floating point value
        jr      z,detokenise_floating_point

        ld      e,(hl)            ;; read 16-bit value
        inc     hl
        ld      d,(hl)
        inc     hl

;; DE = 16-bit value
;; A = token value (indicates type of 16-bit data)

        cp      $1b               ;16-bit integer binary value
        jr      z,detokenise_binary_number
        cp      $1c               ;16-bt integer hexadecimal value
        jr      z,detokenise_hex_number
        cp      $1e               ;16-bit integer BASIC line number
        jr      z,detokenise_line_number
        cp      $1d               ;16-bit BASIC program line memory address pointer
        jr      z,detokenise_line_number_ptr
        cp      $1a               ;16-bit integer decimal value
        jr      z,detokenise_16bit_decimal

;;------------------------
;;=detokenise 8-bit value

        dec     hl
        ld      d,$00
        cp      $19               ;8-bit integer decimal value
        jr      z,detokenise_16bit_decimal;(+$04)
        dec     hl
        sub     $0e
        ld      e,a

;;=detokenise 16bit decimal
detokenise_16bit_decimal:  ; 1.1: &E359
        ex      (sp),hl
        ex      de,hl
        call    store_HL_in_accumulator_as_INT
        jr      _detokenise_floating_point_4;(+$3a)

;;=detokenise line number ptr
detokenise_line_number_ptr:  ; 1.1: &E360
        push    hl
        ex      de,hl
        inc     hl
        inc     hl
        inc     hl
        call    prog_line_number  ;BASIC5: the target line's number, from the program
        ex      de,hl
        pop     hl
;;=detokenise line number
detokenise_line_number:  ; 1.1: &E369
        ex      (sp),hl
        ex      de,hl
        call    convert_int_to_string
        jr      detokenise_copy_asciiz;(+$2d)

;;=detokenise binary number
detokenise_binary_number:  ; 1.1: &E370
        ex      (sp),hl
        ld      a,$58             ;"X" - binary number prefix
        scf
        push    af
        push    bc
        ld      bc,$0101
        jr      detokenise_based_number;(+$07)

;;=detokenise hex number
detokenise_hex_number:  ; 1.1: &E37B
        ex      (sp),hl
        or      a
        push    af
        push    bc
        ld      bc,$040f

;;=detokenise based number
;BC=format. See convert_based_number_to_string
detokenise_based_number:  ; 1.1: &E382
        ex      de,hl
        xor     a
        call    convert_based_number_to_string
        pop     bc
        ld      a,$26             ;"&"
        call    detokenise_append_char_literal
        pop     af
        call    c,detokenise_append_char_literal;Append binary number prefix
        jr      detokenise_copy_asciiz;(+$0a)

;;------------------------------------------------
;;=detokenise floating point

detokenise_floating_point:  ; 1.1: &E393
        ld      a,$05
        call    copy_atHL_to_accumulator_type_A
        ex      (sp),hl
        ex      de,hl

;;------------------------------------------------
_detokenise_floating_point_4:  ; 1.1: &E39A
        call    convert_float_atHL_to_string

;;=detokenise copy asciiz
detokenise_copy_asciiz:  ; 1.1: &E39D
        ld      a,(hl)
        inc     hl
        call    detokenise_append_char_literal
        ld      a,(hl)
        or      a
        jr      nz,detokenise_copy_asciiz;(-$09)
        pop     hl
        ret
