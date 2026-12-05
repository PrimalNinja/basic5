;; TextOutput.asm - in ROM A (the core) only
;;<< TEXT OUTPUT (ZONE, PRINT, WRITE)
;;=====================================
;;set zone 13
set_zone_13:  ; 1.1: &F299
        ld      a,$0d
        jr      _command_zone_1   ;(+$03)

;;========================================================================
;; command ZONE

command_ZONE:  ; 1.1: &F29D
        call    eval_expr_as_int_less_than_256
_command_zone_1:  ; 1.1: &F2A0
        ld      (ZONE_value),a
        ret

;;========================================================================
;; command PRINT

command_PRINT:  ; 1.1: &F2A4
        call    exec_BC_on_evalled_stream_and_swap_back
        call    is_next_02
        jp      c,output_new_line ;; new text line
_command_print_3:  ; 1.1: &F2AD
        cp      $ed               ;"USING"
        jp      z,PRINT_USING
        ex      de,hl
        ld      hl,PRINT_parameters_LUT
        call    get_address_from_table
        ex      de,hl
        call    JP_DE             ;JP (DE)
        call    is_next_02
        jr      nc,_command_print_3;(-$15)
        ret

;;=PRINT parameters LUT
PRINT_parameters_LUT:  ; 1.1: &F2C3
        defb $04                  ;Count of parameters
        defw PRINT_do_other       ;Jump to if not found  ##LABEL##

        defb $2c                  ;","
        defw PRINT_do_comma       ;  ##LABEL##
        defb $e5                  ;"SPC"
        defw PRINT_do_SPC         ;  ##LABEL##
        defb $ea                  ;"TAB"
        defw PRINT_do_TAB         ;  ##LABEL##
        defb $3b                  ;";"
        defw get_next_token_skipping_space;  ##LABEL##

;;+PRINT do other
PRINT_do_other:  ; 1.1: &F2D2
        call    eval_expression
        push    af
        push    hl
        call    is_accumulator_a_string
        jr      z,_print_do_other_12;(+$0f)
        call    prob_eval_number_to_decimal_string
        call    get_ASCIIZ_string
        ld      (hl),$20
        ld      hl,(accumulator)
        inc     (hl)
        ld      a,(hl)
        jr      _print_do_other_34;(+$1f)

_print_do_other_12:  ; 1.1: &F2EB
        ld      hl,(accumulator)
        ld      b,(hl)
        ld      c,$00
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        inc     b
        jr      _print_do_other_32;(+$0e)

_print_do_other_22:  ; 1.1: &F2F9
        ld      a,(hl)
        cp      $20
        inc     hl
        jr      nc,_print_do_other_31;(+$07)
        dec     a
        jr      nz,_print_do_other_33;(+$07)
        dec     b
        jr      z,_print_do_other_33;(+$04)
        inc     hl
_print_do_other_31:  ; 1.1: &F306
        inc     c
_print_do_other_32:  ; 1.1: &F307
        djnz    _print_do_other_22;(-$10)
_print_do_other_33:  ; 1.1: &F309
        ld      a,c
_print_do_other_34:  ; 1.1: &F30A
        call    poss_validate_xpos_in_D
        call    nc,output_new_line;; new text line
        call    output_accumulator_string
        pop     hl
        pop     af
        call    z,output_new_line ;; new text line
        ret

;;+PRINT do comma
PRINT_do_comma:  ; 1.1: &F319
        call    get_next_token_skipping_space;get next token skipping space
        ld      a,(ZONE_value)
        ld      c,a
        call    get_xpos_of_output_stream
        dec     a
_print_do_comma_5:  ; 1.1: &F324
        sub     c
        jr      nc,_print_do_comma_5;(-$03)
        cpl
        inc     a
        ld      b,a
        add     a,c
        call    poss_validate_xpos_in_D
        jp      nc,output_new_line;; new text line
        ld      a,b
        jr      _print_do_tab_12  ;(+$1e)

;;+PRINT do SPC
PRINT_do_SPC:  ; 1.1: &F334
        call    _print_do_tab_19
        call    _print_do_tab_23
        ld      a,e
        jr      _print_do_tab_12  ;(+$15)

;;+PRINT do TAB
PRINT_do_TAB:  ; 1.1: &F33D
        call    _print_do_tab_19
        dec     de
        call    _print_do_tab_23
        call    get_xpos_of_output_stream
        cpl
        inc     a
        inc     e
        add     a,e
        jr      c,_print_do_tab_12;(+$05)
        call    output_new_line   ;; new text line
        dec     e
        ld      a,e
_print_do_tab_12:  ; 1.1: &F352
        ld      b,a
        inc     b
_print_do_tab_14:  ; 1.1: &F354
        dec     b
        ret     z

        ld      a,$20             ;' '
        call    output_char       ;; display text char
        jr      _print_do_tab_14  ;(-$09)

_print_do_tab_19:  ; 1.1: &F35D
        call    get_next_token_skipping_space;get next token skipping space
        call    next_token_if_open_bracket;check for open bracket
        call    eval_expr_as_int  ;get number
        jp      next_token_if_close_bracket;check for close bracket

_print_do_tab_23:  ; 1.1: &F369
        ld      a,d
        rla
        jr      nc,_print_do_tab_27;(+$03)
        ld      de,$0000          ;##LIT##
_print_do_tab_27:  ; 1.1: &F370
        call    pos_is_xpos_in_D_in_range
        ret     nc

        push    hl
        ex      de,hl
        ld      e,a
        ld      d,$00
        call    _int_modulo_6
        pop     hl
        ret

;;=PRINT USING
PRINT_USING:  ; 1.1: &F37E
        call    get_next_token_skipping_space;get next token skipping space
        call    eval_expr_and_error_if_not_string
        call    next_token_if_equals_inline_data_byte
        defb $3b                  ;inline token to test ";"
        push    hl
        ld      hl,(accumulator)
        ex      (sp),hl
        call    eval_expression
        xor     a
        ld      (RAM_ae5d),a
_print_using_10:  ; 1.1: &F394
        pop     de
        push    de
        ex      de,hl
        ld      b,(hl)
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ex      de,hl
        call    _print_using_42
        jp      nc,_print_using_187
_print_using_22:  ; 1.1: &F3A4
        call    is_next_02
        jr      c,_print_using_32 ;(+$11)
        call    _print_using_64
        jr      z,_print_using_32 ;(+$0c)
        push    de
        call    eval_expression
        pop     de
        call    _print_using_42
        jr      nc,_print_using_10;(-$24)
        jr      _print_using_22   ;(-$16)

_print_using_32:  ; 1.1: &F3BA
        push    af
        ld      a,$ff
        ld      (RAM_ae5d),a
        call    _print_using_42
        pop     af
        call    c,output_new_line ;; new text line
        ex      (sp),hl
        call    various_get_string_from_stack_stuff
        pop     hl
        ret

_print_using_42:  ; 1.1: &F3CD
        ld      a,b
        or      a
        ret     z

        push    hl
_print_using_46:  ; 1.1: &F3D1
        ld      a,(de)
        cp      $5f               ;"_"
        jr      nz,_print_using_54;(+$07)
        inc     de
        djnz    _print_using_57   ;(+$0c)
        inc     b
        dec     de
        jr      _print_using_57   ;(+$08)

_print_using_54:  ; 1.1: &F3DD
        call    _print_using_67
        call    nc,_print_using_107
        jr      c,_print_using_62 ;(+$08)
_print_using_57:  ; 1.1: &F3E5
        ld      a,(de)
        call    output_char       ;; display text char
        inc     de
        djnz    _print_using_46   ;(-$1b)
        or      a
_print_using_62:  ; 1.1: &F3ED
        pop     hl
        ret

_print_using_64:  ; 1.1: &F3EF
        cp      $3b               ;";"
        jp      z,get_next_token_skipping_space;get next token skipping space
        jp      next_token_if_comma;check for comma

_print_using_67:  ; 1.1: &F3F7
        ld      a,(de)
        ld      c,$00
        cp      $26               ;"&"
        jr      z,_print_using_93 ;(+$1e)
        inc     c
        cp      $21               ;"!"
        jr      z,_print_using_93 ;(+$19)
        xor     $5c               ;"\"
        ret     nz

        push    bc
        push    de
_print_using_78:  ; 1.1: &F408
        inc     de
        dec     b
        jr      z,_print_using_87 ;(+$0a)
        inc     c
        ld      a,(de)
        cp      $5c               ;"\"
        jr      z,_print_using_91 ;(+$08)
        cp      $20               ;" "
        jr      z,_print_using_78 ;(-$0e)
_print_using_87:  ; 1.1: &F416
        pop     de
        pop     bc
        or      a
        ret

_print_using_91:  ; 1.1: &F41A
        pop     af
        pop     af
_print_using_93:  ; 1.1: &F41C
        inc     de
        dec     b
        push    bc
        push    de
        ld      a,(RAM_ae5d)
        or      a
        jr      nz,_print_using_103;(+$07)
        call    unknown_output_accumulator_string
        ld      a,c
        call    _print_do_tab_12
_print_using_103:  ; 1.1: &F42D
        pop     de
        pop     bc
        scf
        ret

_print_using_107:  ; 1.1: &F431
        call    _print_using_121
        ret     nc

        ld      a,(RAM_ae5d)
        or      a
        jr      nz,_print_using_119;(+$0b)
        push    bc
        push    de
        ld      a,c
        call    convert_number_to_string_by_format
        call    output_ASCIIZ_string;; display 0 terminated string
        pop     de
        pop     bc
_print_using_119:  ; 1.1: &F446
        scf
        ret

_print_using_121:  ; 1.1: &F448
        push    bc
        push    de
        ld      c,$80
        ld      h,$00
        ld      a,(de)
        cp      $2b               ;'+'
        jr      nz,_print_using_133
        inc     de
        dec     b
        jr      z,_print_using_153;(+$24)
        inc     h
        ld      c,$88
_print_using_133:  ; 1.1: &F45A
        ld      a,(de)
        cp      $2e               ;'.'
        jr      z,_print_using_157
        cp      $23               ;'#'
        jr      z,_print_using_180
        inc     de
        dec     b
        jr      z,_print_using_153;(+$14)
        ex      de,hl
        cp      (hl)
        ex      de,hl
        jr      nz,_print_using_153;(+$0f)
        inc     h
        inc     h
        ld      l,$04
        call    _print_using_248
        jr      z,_print_using_174;(+$24)
        ld      l,$20
        cp      $2a
        jr      z,_print_using_166;(+$11)
_print_using_153:  ; 1.1: &F47B
        pop     de
        pop     bc
        or      a
        ret

_print_using_157:  ; 1.1: &F47F
        inc     de
        dec     b
        jr      z,_print_using_153;(-$08)
        ld      a,(de)
        cp      $23               ;'#'
        jr      nz,_print_using_153;(-$0d)
        dec     de
        inc     b
        jr      _print_using_180  ;(+$15)

_print_using_166:  ; 1.1: &F48C
        inc     de
        dec     b
        jr      z,_print_using_177;(+$0e)
        ld      a,(de)
        call    _print_using_248
        jr      nz,_print_using_177;(+$08)
        inc     h
        ld      l,$24             ;"$"
_print_using_174:  ; 1.1: &F499
        ld      (RAM_ae54),a
        inc     de
        dec     b
_print_using_177:  ; 1.1: &F49E
        ld      a,c
        or      l
        ld      c,a
_print_using_180:  ; 1.1: &F4A1
        pop     af
        pop     af
        call    _print_using_188
        ld      a,h
        add     a,l
        cp      $15
        ret     c

_print_using_187:  ; 1.1: &F4AB
        jp      Error_Improper_Argument;Error: Improper Argument

_print_using_188:  ; 1.1: &F4AE
        xor     a
        ld      l,a
        or      b
        ret     z

_print_using_192:  ; 1.1: &F4B2
        ld      a,(de)
        cp      $2e               ;'.'
        jr      z,_print_using_204;(+$0f)
        cp      $23               ;'#'
        jr      z,_print_using_200;(+$06)
        cp      $2c               ;","
        jr      nz,_print_using_211;(+$10)
        set     1,c
_print_using_200:  ; 1.1: &F4C1
        inc     h
        inc     de
        djnz    _print_using_192  ;(-$13)
        ret

_print_using_204:  ; 1.1: &F4C6
        inc     l
        inc     de
        dec     b
        ret     z

        ld      a,(de)
        cp      $23               ;'#'
        jr      z,_print_using_204;(-$09)
_print_using_211:  ; 1.1: &F4CF
        ex      de,hl
        push    hl
        cp      $5e               ;"^"
        jr      nz,_print_using_231;(+$16)
        inc     hl
        cp      (hl)
        jr      nz,_print_using_231;(+$12)
        inc     hl
        cp      (hl)
        jr      nz,_print_using_231;(+$0e)
        inc     hl
        cp      (hl)
        jr      nz,_print_using_231;(+$0a)
        inc     hl
        ld      a,b
        sub     $04
        jr      c,_print_using_231;(+$04)
        ld      b,a
        ex      (sp),hl
        set     6,c
_print_using_231:  ; 1.1: &F4EB
        pop     hl
        ex      de,hl
        inc     b
        dec     b
        ret     z

        bit     3,c
        ret     nz

        ld      a,(de)
        cp      $2d               ;'-'
        jr      z,_print_using_244
        cp      $2b               ;'+'
        ret     nz

        set     3,c
_print_using_244:  ; 1.1: &F4FD
        set     4,c
        inc     de
        dec     b
        ret

_print_using_248:  ; 1.1: &F502
        cp      $24               ;'$'
        ret     z

        cp      $a3               ;'£'
        ret

;;========================================================================
;; command WRITE
command_WRITE:  ; 1.1: &F508
        call    exec_BC_on_evalled_stream_and_swap_back
        call    is_next_02
        jp      c,output_new_line ;; new text line
_command_write_3:  ; 1.1: &F511
        call    eval_expression
        push    af
        push    hl
        call    is_accumulator_a_string
        jr      z,_command_write_11;(+$08)
        call    convert_float_atHL_to_string
        call    output_ASCIIZ_string;; display 0 terminated string
        jr      _command_write_16 ;(+$0d)

_command_write_11:  ; 1.1: &F523
        ld      a,$22             ;'"'
        call    output_char       ;; display text char
        call    output_accumulator_string
        ld      a,$22             ;'"'
        call    output_char       ;; display text char
_command_write_16:  ; 1.1: &F530
        pop     hl
        pop     af
        jp      z,output_new_line ;; new text line
        call    _print_using_64
        ld      a,$2c
        call    output_char       ;; display text char
        jr      _command_write_3  ;(-$2e)
