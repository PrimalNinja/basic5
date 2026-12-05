;; StringsToNumbers.asm - in ROM A (the core) only
;;<< STRINGS TO NUMBERS
;;==============================
;;possibly validate input buffer is a number

possibly_validate_input_buffer_is_a_number:  ; 1.1: &ED6F
        call    _possibly_validate_input_buffer_is_a_number_87
        jr      nz,_possibly_validate_input_buffer_is_a_number_4;(+$05)
        call    skip_space_tab_or_line_feed;skip space, lf or tab
        jr      _possibly_validate_input_buffer_is_a_number_31;(+$2f)

_possibly_validate_input_buffer_is_a_number_4:  ; 1.1: &ED79
        cp      $26
        jr      z,_possibly_validate_input_buffer_is_a_number_22;(+$1c)
        call    test_if_period_or_digit
        jr      c,_possibly_validate_input_buffer_is_a_number_31;(+$26)
        call    set_accumulator_type_to_int
        call    zero_accumulator
        scf
        ret

_possibly_validate_input_buffer_is_a_number_12:  ; 1.1: &ED8A
        push    hl
        call    _possibly_validate_input_buffer_is_a_number_18
        pop     de
        ret     c

        ex      de,hl
        ret

_possibly_validate_input_buffer_is_a_number_18:  ; 1.1: &ED92
        ld      d,$00
        ld      a,(hl)
        cp      $26
        jr      nz,_possibly_validate_input_buffer_is_a_number_31;(+$0f)
_possibly_validate_input_buffer_is_a_number_22:  ; 1.1: &ED99
        call    convert_number_b
        ex      de,hl
        push    af
        call    store_HL_in_accumulator_as_INT
        pop     af
        ex      de,hl
        ret     c

        ret     z

        jp      overflow_error

_possibly_validate_input_buffer_is_a_number_31:  ; 1.1: &EDA8
        push    hl
        ld      a,(hl)
        inc     hl
        cp      $2e
        call    z,skip_space_tab_or_line_feed;skip space, lf or tab
        call    test_if_digit     ;; test if ASCII character represents a decimal number digit
        pop     hl
        jr      c,_possibly_validate_input_buffer_is_a_number_44;(+$06)
        ld      a,(hl)
        xor     $2e
        ret     nz

        inc     hl
        ret

_possibly_validate_input_buffer_is_a_number_44:  ; 1.1: &EDBC
        call    set_accumulator_type_to_int
        push    de
        ld      bc,RESET_ENTRY
        ld      de,buffer_used_to_form_binary_or_hexadecima
        call    _possibly_validate_input_buffer_is_a_number_97
        cp      $2e
        jr      nz,_possibly_validate_input_buffer_is_a_number_56;(+$0b)
        call    _possibly_validate_input_buffer_is_a_number_170
        call    set_accumulator_type_to_real
        inc     c
        call    _possibly_validate_input_buffer_is_a_number_97
        dec     c
_possibly_validate_input_buffer_is_a_number_56:  ; 1.1: &EDD8
        ex      de,hl
        ld      (hl),$ff
        ex      de,hl
        call    _possibly_validate_input_buffer_is_a_number_120
        pop     de
        ld      e,a
        push    hl
        push    de
        ld      hl,buffer_used_to_form_binary_or_hexadecima
        call    _possibly_validate_input_buffer_is_a_number_173
        pop     de
        call    is_accumulator_a_string
        jr      nc,_possibly_validate_input_buffer_is_a_number_74;(+$08)
        push    hl
        ld      b,d
        call    _function_int_11
        pop     hl
        jr      c,_possibly_validate_input_buffer_is_a_number_83;(+$11)
_possibly_validate_input_buffer_is_a_number_74:  ; 1.1: &EDF7
        ld      a,d
        ld      c,(hl)
        inc     hl
        call    REAL_5byte_to_real
        ld      a,e
        call    REAL_10A
        ex      de,hl
        call    set_accumulator_type_to_real_and_HL_to_accumulator_addr
        call    c,REAL_copy_atDE_to_atHL
_possibly_validate_input_buffer_is_a_number_83:  ; 1.1: &EE08
        ld      a,$0a
        pop     hl
        ret     c

        jp      overflow_error

_possibly_validate_input_buffer_is_a_number_87:  ; 1.1: &EE0F
        call    skip_space_tab_or_line_feed;skip space, lf or tab
        inc     hl
        ld      d,$ff
        cp      $2d               ;'-'
        ret     z

        inc     d
        cp      $2b
        ret     z

        dec     hl
        ret

_possibly_validate_input_buffer_is_a_number_97:  ; 1.1: &EE1E
        push    hl
        call    skip_space_tab_or_line_feed;skip space, lf or tab
        inc     hl
        call    test_if_digit     ;; test if ASCII character represents a decimal number digit
        jr      c,_possibly_validate_input_buffer_is_a_number_104;(+$04)
        pop     hl
        jp      convert_character_to_upper_case;; convert character to upper case

_possibly_validate_input_buffer_is_a_number_104:  ; 1.1: &EE2C
        ex      (sp),hl
        pop     hl
        sub     $30
        ld      (de),a
        or      b
        jr      z,_possibly_validate_input_buffer_is_a_number_115;(+$07)
        ld      a,b
        inc     b
        cp      $0c
        jr      nc,_possibly_validate_input_buffer_is_a_number_115;(+$01)
        inc     de
_possibly_validate_input_buffer_is_a_number_115:  ; 1.1: &EE3B
        ld      a,c
        or      a
        jr      z,_possibly_validate_input_buffer_is_a_number_97;(-$21)
        inc     c
        jr      _possibly_validate_input_buffer_is_a_number_97

_possibly_validate_input_buffer_is_a_number_120:  ; 1.1: &EE42
        cp      $45               ;; 'E'
        jr      nz,_possibly_validate_input_buffer_is_a_number_129

        push    hl
        call    _possibly_validate_input_buffer_is_a_number_170
        call    _possibly_validate_input_buffer_is_a_number_87
        call    z,skip_space_tab_or_line_feed;skip space, lf or tab
        call    test_if_digit     ;; test if ASCII character represents a decimal number digit
        jr      c,_possibly_validate_input_buffer_is_a_number_131;(+$04)
        pop     hl

_possibly_validate_input_buffer_is_a_number_129:  ; 1.1: &EE56
        xor     a
        jr      _possibly_validate_input_buffer_is_a_number_151;(+$1e)

_possibly_validate_input_buffer_is_a_number_131:  ; 1.1: &EE59
        ex      (sp),hl
        pop     hl
        call    set_accumulator_type_to_real
        push    de
        push    bc
        call    convert_number_in_base_defined
        jr      nc,_possibly_validate_input_buffer_is_a_number_144;(+$09)
        ld      a,e
        sub     $64
        ld      a,d
        sbc     a,$00
        ld      a,e
        jr      c,_possibly_validate_input_buffer_is_a_number_145;(+$02)
_possibly_validate_input_buffer_is_a_number_144:  ; 1.1: &EE6E
        ld      a,$7f
_possibly_validate_input_buffer_is_a_number_145:  ; 1.1: &EE70
        pop     bc
        pop     de
        inc     d
        jr      nz,_possibly_validate_input_buffer_is_a_number_151;(+$02)
        cpl
        inc     a

_possibly_validate_input_buffer_is_a_number_151:  ; 1.1: &EE77
        add     a,$80
        ld      e,a
        ld      a,b
        sub     $0c
        jr      nc,_possibly_validate_input_buffer_is_a_number_157;(+$01)
        xor     a
_possibly_validate_input_buffer_is_a_number_157:  ; 1.1: &EE80
        sub     c
        jr      nc,_possibly_validate_input_buffer_is_a_number_165;(+$09)
        add     a,e
        jr      c,_possibly_validate_input_buffer_is_a_number_162;(+$01)
        xor     a
_possibly_validate_input_buffer_is_a_number_162:  ; 1.1: &EE87
        cp      $01
        adc     a,$80
        ret

_possibly_validate_input_buffer_is_a_number_165:  ; 1.1: &EE8C
        add     a,e
        jr      nc,_possibly_validate_input_buffer_is_a_number_168;(+$02)
        ld      a,$ff
_possibly_validate_input_buffer_is_a_number_168:  ; 1.1: &EE91
        sub     $80
        ret

_possibly_validate_input_buffer_is_a_number_170:  ; 1.1: &EE94
        call    skip_space_tab_or_line_feed;skip space, lf or tab
        inc     hl
        ret

_possibly_validate_input_buffer_is_a_number_173:  ; 1.1: &EE99
        ex      de,hl
        ld      hl,$ae3f
        ld      bc,$0501
_possibly_validate_input_buffer_is_a_number_176:  ; 1.1: &EEA0
        dec     hl
        ld      (hl),$00
        djnz    _possibly_validate_input_buffer_is_a_number_176;(-$05)
        ld      a,(de)
        cp      $ff
        ret     z

        ld      (hl),a
_possibly_validate_input_buffer_is_a_number_183:  ; 1.1: &EEAA
        ld      hl,start_of_buffer_used_to_form_hexadecimal
        inc     de
        ld      a,(de)
        cp      $ff
        ret     z

        push    de
        ld      b,c
        ld      d,$00
_possibly_validate_input_buffer_is_a_number_191:  ; 1.1: &EEB6
        push    hl
        ld      e,(hl)
        ld      h,d
        ld      l,e
        add     hl,hl
        add     hl,hl
        add     hl,de
        add     hl,hl
        ld      e,a
        add     hl,de
        ld      e,l
        ld      a,h
        pop     hl
        ld      (hl),e
        inc     hl
        djnz    _possibly_validate_input_buffer_is_a_number_191;(-$11)
        pop     de
        or      a
        jr      z,_possibly_validate_input_buffer_is_a_number_183;(-$21)
        ld      (hl),a
        inc     c
        jr      _possibly_validate_input_buffer_is_a_number_183;(-$25)
