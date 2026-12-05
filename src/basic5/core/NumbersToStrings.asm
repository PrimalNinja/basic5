;; NumbersToStrings.asm - in ROM A (the core) only
;;<< NUMBERS TO STRINGS
;;=======================================================================
;;convert number a
convert_number_a:  ; 1.1: &EECF
        push    bc
        push    hl
        call    convert_number_in_base_defined
        ex      de,hl
        call    store_HL_in_accumulator_as_INT
        ex      de,hl
        pop     bc
        jr      nc,_convert_number_a_12;(+$06)
        ld      a,d
        or      e
        add     a,$ff
        jr      c,_convert_number_a_15;(+$03)
_convert_number_a_12:  ; 1.1: &EEE2
        ld      d,b
        ld      e,c
        ex      de,hl
_convert_number_a_15:  ; 1.1: &EEE5
        pop     bc
        ret

;;=======================================================================
;; convert number b
convert_number_b:  ; 1.1: &EEE7
        inc     hl
        call    skip_space_tab_or_line_feed;skip space, lf or tab
        call    convert_character_to_upper_case;; convert character to upper case

        ld      b,$02             ;; base 2
        cp      $58               ;; X
        jr      z,_convert_number_b_9

        ld      b,$10             ;; base 16
        cp      $48               ;; H
        jr      nz,_convert_number_b_11

_convert_number_b_9:  ; 1.1: &EEFA
        inc     hl
        call    skip_space_tab_or_line_feed;skip space, lf or tab
_convert_number_b_11:  ; 1.1: &EEFE
        jr      _convert_number_in_base_defined_1;(+$02)

;;=======================================================================
;; convert number in base defined
convert_number_in_base_defined:  ; 1.1: &EF00
        ld      b,$0a             ;; base 10

;; A = base: 2 for binary, 16 for hexadecimal, 10 for decimal

_convert_number_in_base_defined_1:  ; 1.1: &EF02
        ex      de,hl
        call    _convert_number_in_base_defined_27
        ld      h,$00
        ld      l,a
        jr      nc,_convert_number_in_base_defined_24;(+$1e)
        ld      c,$00
_convert_number_in_base_defined_7:  ; 1.1: &EF0D
        call    _convert_number_in_base_defined_27
        jr      nc,_convert_number_in_base_defined_22;(+$14)
        push    de
        ld      d,$00
        ld      e,a
        push    de
        ld      e,b
        call    do_16x16_multiply_with_overflow
        pop     de
        jr      c,_convert_number_in_base_defined_19;(+$03)
        add     hl,de
        jr      nc,_convert_number_in_base_defined_20;(+$02)
_convert_number_in_base_defined_19:  ; 1.1: &EF21
        ld      c,$ff
_convert_number_in_base_defined_20:  ; 1.1: &EF23
        pop     de
        jr      _convert_number_in_base_defined_7;(-$19)

_convert_number_in_base_defined_22:  ; 1.1: &EF26
        ld      a,c
        cp      $01
_convert_number_in_base_defined_24:  ; 1.1: &EF29
        ex      de,hl
        ld      a,b
        ret

_convert_number_in_base_defined_27:  ; 1.1: &EF2C
        ld      a,(de)
        inc     de
        call    test_if_digit     ;; test if ASCII character represents a decimal number digit
        jr      c,_convert_number_in_base_defined_36;(+$0a)
        call    convert_character_to_upper_case;; convert character to upper case
        cp      $41
        ccf
        jr      nc,_convert_number_in_base_defined_38;(+$05)
        sub     $07
_convert_number_in_base_defined_36:  ; 1.1: &EF3D
        sub     $30
        cp      b
_convert_number_in_base_defined_38:  ; 1.1: &EF40
        ret     c

        dec     de
        xor     a
        ret

;;============================================
;;display decimal number
display_decimal_number:  ; 1.1: &EF44
        call    convert_int_to_string
        jp      output_ASCIIZ_string;; display 0 terminated string

;;=convert int to string
convert_int_to_string:  ; 1.1: &EF4A
        push    de
        push    bc
        call    store_HL_in_accumulator_as_INT
        call    _poss_free_string_at_bc_length_a_18
        xor     a
        call    _convert_number_to_string_by_format_4
        inc     hl
        pop     bc
        pop     de
        ret

;;=convert float atHL to string
convert_float_atHL_to_string:  ; 1.1: &EF5A
        push    de
        push    bc
        xor     a
        call    convert_number_to_string_by_format
        pop     bc
        pop     de
        ld      a,(hl)
        cp      $20               ;; ' '
        ret     nz

        inc     hl
        ret

;;==================================
;;prob eval number to decimal string
prob_eval_number_to_decimal_string:  ; 1.1: &EF68
        ld      a,$40             ;'@' - Decimal specifier
;;=convert number to string by format
;Format is one of + - $ £ * # , . ^
convert_number_to_string_by_format:  ; 1.1: &EF6A
        ld      (RAM_ae52),hl
        push    af
        call    _poss_free_string_at_bc_length_a_12
        pop     af
_convert_number_to_string_by_format_4:  ; 1.1: &EF72
        push    bc
        ld      d,a
        push    de
        call    _convert_number_to_string_by_format_357
        pop     de
        call    _convert_number_to_string_by_format_25
        call    _convert_number_to_string_by_format_285
        pop     af
        ld      e,a
        ld      a,b
        or      a
        call    z,_convert_number_to_string_by_format_297
        call    _convert_number_to_string_by_format_314
        call    _convert_number_to_string_by_format_321
        call    _convert_number_to_string_by_format_339
        ld      a,d
        rra
        ret     nc

        dec     hl
        ld      (hl),$25          ;'%'
        ret

_convert_number_to_string_by_format_25:  ; 1.1: &EF96
        ld      a,d
        add     a,a
        jr      nc,_convert_number_to_string_by_format_54;(+$2d)
        jp      m,_convert_number_to_string_by_format_76
        ld      a,e
        add     a,c
        sub     $15
        jp      m,_convert_number_to_string_by_format_141
        ld      a,d
        or      $41               ;'A'
        ld      d,a
        jr      _convert_number_to_string_by_format_76;(+$43)

_convert_number_to_string_by_format_37:  ; 1.1: &EFAA
        ld      b,c
        ld      a,c
        or      a
        jr      z,_convert_number_to_string_by_format_53;(+$15)
        add     a,e
        dec     a
        ld      e,a
        call    _convert_number_to_string_by_format_244
        ld      b,$01
        ld      a,c
        cp      $07
        jr      c,_convert_number_to_string_by_format_51;(+$04)
        bit     6,d
        jr      nz,_convert_number_to_string_by_format_73;(+$26)
_convert_number_to_string_by_format_51:  ; 1.1: &EFC0
        cp      b
        call    nz,_convert_number_to_string_by_format_156
_convert_number_to_string_by_format_53:  ; 1.1: &EFC4
        jp      _convert_number_to_string_by_format_121

_convert_number_to_string_by_format_54:  ; 1.1: &EFC7
        ld      a,e
        or      a
        jp      m,_convert_number_to_string_by_format_60
        jr      nz,_convert_number_to_string_by_format_37;(-$24)
_convert_number_to_string_by_format_58:  ; 1.1: &EFCE
        ld      b,c
        ret

_convert_number_to_string_by_format_60:  ; 1.1: &EFD0
        ld      b,e
        call    _convert_number_to_string_by_format_244
        ld      a,b
        or      a
        jr      z,_convert_number_to_string_by_format_58;(-$0a)
        sub     e
        ld      e,b
        ld      b,a
        add     a,c
        add     a,e
        jp      m,_convert_number_to_string_by_format_37
        call    _convert_number_to_string_by_format_173
        jp      _convert_number_to_string_by_format_156

_convert_number_to_string_by_format_73:  ; 1.1: &EFE6
        ld      a,$06
        ld      (RAM_ae52),a
        jr      _convert_number_to_string_by_format_104;(+$2e)

_convert_number_to_string_by_format_76:  ; 1.1: &EFED
        call    _convert_number_to_string_by_format_263
        jr      nc,_convert_number_to_string_by_format_80;(+$03)
        set     0,d
        xor     a
_convert_number_to_string_by_format_80:  ; 1.1: &EFF5
        ld      b,a
        call    z,_convert_number_to_string_by_format_280
        jr      nz,_convert_number_to_string_by_format_91;(+$0e)
        set     0,d
        inc     b
        ld      a,(RAM_ae52)
        or      a
        jr      z,_convert_number_to_string_by_format_91;(+$05)
        dec     b
        inc     a
        ld      (RAM_ae52),a
_convert_number_to_string_by_format_91:  ; 1.1: &F009
        bit     1,d
        jr      z,_convert_number_to_string_by_format_98;(+$07)
        ld      a,b
        inc     b
_convert_number_to_string_by_format_95:  ; 1.1: &F00F
        dec     b
        sub     $04
        jr      nc,_convert_number_to_string_by_format_95;(-$05)
_convert_number_to_string_by_format_98:  ; 1.1: &F014
        ld      a,c
        or      a
        jr      z,_convert_number_to_string_by_format_105;(+$04)
        add     a,e
        sub     b
        ld      e,a
_convert_number_to_string_by_format_104:  ; 1.1: &F01B
        ld      a,b
_convert_number_to_string_by_format_105:  ; 1.1: &F01C
        push    af
        ld      b,a
        call    _convert_number_to_string_by_format_142
        pop     af
        cp      b
        jr      z,_convert_number_to_string_by_format_121;(+$0d)
        inc     e
        inc     hl
        dec     b
        push    hl
        ld      a,(hl)
        cp      $2e
        jr      nz,_convert_number_to_string_by_format_119;(+$01)
        inc     hl
_convert_number_to_string_by_format_119:  ; 1.1: &F02F
        ld      (hl),$31
        pop     hl
_convert_number_to_string_by_format_121:  ; 1.1: &F032
        ld      a,$04
        call    _convert_number_to_string_by_format_219
        push    hl
        ld      hl,$2b45
        ld      a,e
        or      a
        jp      p,_convert_number_to_string_by_format_131
        xor     a
        sub     e
        ld      h,$2d             ;'-'
_convert_number_to_string_by_format_131:  ; 1.1: &F044
        ld      ($ae4c),hl
        ld      l,$2f
_convert_number_to_string_by_format_133:  ; 1.1: &F049
        inc     l
        sub     $0a
        jr      nc,_convert_number_to_string_by_format_133;(-$05)
        add     a,$3a             ;":"
        ld      h,a
        ld      (last_byte__B),hl
        pop     hl
        ret

_convert_number_to_string_by_format_141:  ; 1.1: &F056
        call    _convert_number_to_string_by_format_173
_convert_number_to_string_by_format_142:  ; 1.1: &F059
        call    _convert_number_to_string_by_format_280
        add     a,b
        cp      c
        jr      nc,_convert_number_to_string_by_format_148;(+$05)
        call    _convert_number_to_string_by_format_188
        jr      _convert_number_to_string_by_format_153;(+$0a)

_convert_number_to_string_by_format_148:  ; 1.1: &F065
        cp      $15
        jr      c,_convert_number_to_string_by_format_151;(+$02)
        ld      a,$14
_convert_number_to_string_by_format_151:  ; 1.1: &F06B
        sub     c
        call    nz,_convert_number_to_string_by_format_219
_convert_number_to_string_by_format_153:  ; 1.1: &F06F
        ld      a,(RAM_ae52)
        or      a
        ret     z

_convert_number_to_string_by_format_156:  ; 1.1: &F074
        ld      c,$2e
        ld      a,b
_convert_number_to_string_by_format_158:  ; 1.1: &F077
        push    bc
        ld      b,a
        inc     b
        add     a,l
        ld      l,a
        adc     a,h
        sub     l
        ld      h,a
_convert_number_to_string_by_format_166:  ; 1.1: &F07F
        dec     hl
        ld      a,c
        ld      c,(hl)
        ld      (hl),a
        djnz    _convert_number_to_string_by_format_166;(-$06)
        pop     bc
        ret

_convert_number_to_string_by_format_173:  ; 1.1: &F087
        ld      a,e
        add     a,c
        ld      b,a
        ret     p

        cpl
        inc     a
        ld      b,$14
        cp      b
        jr      nc,_convert_number_to_string_by_format_183;(+$01)
        ld      b,a
_convert_number_to_string_by_format_183:  ; 1.1: &F093
        dec     hl
        ld      (hl),$30
        inc     c
        djnz    _convert_number_to_string_by_format_183;(-$06)
        ret

_convert_number_to_string_by_format_188:  ; 1.1: &F09A
        ld      c,a
        add     a,l
        ld      l,a
        adc     a,h
        sub     l
        ld      h,a
        push    hl
        push    bc
        ld      a,(hl)
        cp      $35
        call    nc,_convert_number_to_string_by_format_208
        pop     bc
        jr      c,_convert_number_to_string_by_format_205;(+$05)
        dec     hl
        ld      (hl),$31
        inc     b
        inc     c
_convert_number_to_string_by_format_205:  ; 1.1: &F0B0
        pop     hl
        dec     hl
        jr      _convert_number_to_string_by_format_253;(+$38)

_convert_number_to_string_by_format_208:  ; 1.1: &F0B4
        ld      a,c
        or      a
        ret     z

        dec     hl
        dec     c
        ld      a,(hl)
        inc     (hl)
        cp      $39
        ret     c

        ld      (hl),$30
        jr      _convert_number_to_string_by_format_208;(-$0e)

_convert_number_to_string_by_format_219:  ; 1.1: &F0C2
        push    de
        push    bc
        ex      de,hl
        ld      b,a
        ld      a,e
        sub     b
        ld      l,a
        sbc     a,a
        add     a,d
        ld      h,a
        push    hl
_convert_number_to_string_by_format_230:  ; 1.1: &F0CD
        ld      a,(de)
        inc     de
        ld      (hl),a
        inc     hl
        or      a
        jr      nz,_convert_number_to_string_by_format_230;(-$07)
        dec     hl
_convert_number_to_string_by_format_237:  ; 1.1: &F0D5
        ld      (hl),$30
        inc     hl
        djnz    _convert_number_to_string_by_format_237;(-$05)
        pop     hl
        pop     bc
        pop     de
        ret

_convert_number_to_string_by_format_244:  ; 1.1: &F0DE
        ld      hl,$ae50
_convert_number_to_string_by_format_245:  ; 1.1: &F0E1
        dec     hl
        ld      a,(hl)
        cp      $30
        jr      nz,_convert_number_to_string_by_format_253;(+$05)
        dec     c
        inc     b
        jr      nz,_convert_number_to_string_by_format_245;(-$0a)
        dec     hl
_convert_number_to_string_by_format_253:  ; 1.1: &F0EC
        push    de
        push    bc
        ld      de,$ae4f
        ld      b,$00
        call    copy_bytes_LDDR_BCcount_HLsource_DEdest;copy bytes LDDR (BC = count)
        ex      de,hl
        inc     hl
        pop     bc
        pop     de
        ret

_convert_number_to_string_by_format_263:  ; 1.1: &F0FB
        push    bc
        ld      a,d
        and     $04
        rra
        rra
        ld      b,a
        bit     4,d
        jr      nz,_convert_number_to_string_by_format_276;(+$07)
        ld      a,d
        add     a,a
        or      e
        jp      p,_convert_number_to_string_by_format_276
        inc     b
_convert_number_to_string_by_format_276:  ; 1.1: &F10D
        ld      a,($ae53)
        sub     b
        pop     bc
        ret

_convert_number_to_string_by_format_280:  ; 1.1: &F113
        ld      a,(RAM_ae52)
        or      a
        ret     z

        dec     a
        ret

_convert_number_to_string_by_format_285:  ; 1.1: &F11A
        bit     1,d
        ret     z

        ld      a,b
_convert_number_to_string_by_format_288:  ; 1.1: &F11E
        sub     $03
        ret     c

        ret     z

        push    af
        ld      c,$2c             ;','
        call    _convert_number_to_string_by_format_158
        inc     b
        pop     af
        jr      _convert_number_to_string_by_format_288;(-$0e)

_convert_number_to_string_by_format_297:  ; 1.1: &F12C
        push    hl
_convert_number_to_string_by_format_298:  ; 1.1: &F12D
        ld      a,(hl)
        inc     hl
        dec     a
        cp      $30
        jr      c,_convert_number_to_string_by_format_298;(-$07)
        inc     a
        jr      nz,_convert_number_to_string_by_format_306;(+$01)
        ld      e,a
_convert_number_to_string_by_format_306:  ; 1.1: &F138
        pop     hl
        ld      a,d
        xor     $80
        call    p,_convert_number_to_string_by_format_263
        ret     c

        ret     z

        ld      a,$30             ;'0'
        jr      _convert_number_to_string_by_format_317

_convert_number_to_string_by_format_314:  ; 1.1: &F145
        bit     2,d
        ret     z

        ld      a,(RAM_ae54)
_convert_number_to_string_by_format_317:  ; 1.1: &F14B
        inc     b
        dec     hl
        ld      (hl),a
        ret

_convert_number_to_string_by_format_321:  ; 1.1: &F14F
        ld      a,e
        add     a,a
        ld      a,$2d             ;'-'
        jr      c,_convert_number_to_string_by_format_333
        ld      a,d
        and     $98
        xor     $80
        ret     z

        and     $08
        ld      a,$2b             ;'+'
        jr      nz,_convert_number_to_string_by_format_333
        ld      a,$20             ;' '
_convert_number_to_string_by_format_333:  ; 1.1: &F163
        bit     4,d
        jr      z,_convert_number_to_string_by_format_317;(-$1c)
        ld      ($ae50),a
        xor     a
        ld      (RAM_ae51),a
        ret

_convert_number_to_string_by_format_339:  ; 1.1: &F16F
        ld      a,d
        or      a
        ret     p

        ld      a,($ae53)
        sub     b
        ret     z

        jr      c,_convert_number_to_string_by_format_355;(+$0e)
        ld      b,a
        bit     5,d
        ld      a,$2a
        jr      nz,_convert_number_to_string_by_format_351;(+$02)
        ld      a,$20
_convert_number_to_string_by_format_351:  ; 1.1: &F182
        dec     hl
        ld      (hl),a
        djnz    _convert_number_to_string_by_format_351;(-$04)
        ret

_convert_number_to_string_by_format_355:  ; 1.1: &F187
        set     0,d
        ret

_convert_number_to_string_by_format_357:  ; 1.1: &F18A
        ld      de,buffer_used_to_form_binary_or_hexadecima
        xor     a
        ld      b,a
_convert_number_to_string_by_format_360:  ; 1.1: &F18F
        or      (hl)
        dec     hl
        jr      nz,_convert_number_to_string_by_format_366;(+$05)
        dec     c
        jr      nz,_convert_number_to_string_by_format_360;(-$07)
        jr      _convert_number_to_string_by_format_397;(+$28)

_convert_number_to_string_by_format_366:  ; 1.1: &F198
        scf
_convert_number_to_string_by_format_367:  ; 1.1: &F199
        adc     a,a
        jr      nc,_convert_number_to_string_by_format_367;(-$03)
        ex      de,hl
        push    de
        ld      d,a
        jr      _convert_number_to_string_by_format_388;(+$11)

_convert_number_to_string_by_format_373:  ; 1.1: &F1A1
        ld      a,(de)
        dec     de
        push    de
        scf
        adc     a,a
_convert_number_to_string_by_format_378:  ; 1.1: &F1A6
        ld      d,a
        ld      e,b
_convert_number_to_string_by_format_380:  ; 1.1: &F1A8
        ld      a,(hl)
        adc     a,a
        daa
        ld      (hl),a
        inc     hl
        dec     e
        jr      nz,_convert_number_to_string_by_format_380;(-$08)
        jr      nc,_convert_number_to_string_by_format_390;(+$03)
_convert_number_to_string_by_format_388:  ; 1.1: &F1B2
        inc     b
        ld      (hl),$01
_convert_number_to_string_by_format_390:  ; 1.1: &F1B5
        ld      hl,buffer_used_to_form_binary_or_hexadecima
        ld      a,d
        add     a,a
        jr      nz,_convert_number_to_string_by_format_378;(-$16)
        pop     de
        dec     c
        jr      nz,_convert_number_to_string_by_format_373;(-$1f)
_convert_number_to_string_by_format_397:  ; 1.1: &F1C0
        ex      de,hl
        ld      hl,$ae50
        ld      (hl),$00
        ld      a,b
        add     a,a
        ld      c,a
        ret     z

        ld      a,$30             ;; '0'
        ex      de,hl
_convert_number_to_string_by_format_406:  ; 1.1: &F1CD
        rrd
        dec     de
        ld      (de),a
        rrd
        dec     de
        ld      (de),a
        inc     hl
        djnz    _convert_number_to_string_by_format_406;(-$0b)
        ex      de,hl
        cp      $30
        ret     nz

        dec     c
        inc     hl
        ret

;;===============================
;;convert based number to string
;C=base (01=binary, 0f=hex)
;B=number of bits per output digit (01 for binary, 04 for hex)
convert_based_number_to_string:  ; 1.1: &F1DF
        push    de
        ex      de,hl
        ld      hl,last_byte_
        ld      (hl),$00
        dec     a
_convert_based_number_to_string_5:  ; 1.1: &F1E7
        push    af
        ld      a,e
        and     c
        or      $f0
        daa
        add     a,$a0
        adc     a,$40             ;; 'A'-1
        dec     hl
        ld      (hl),a
        ld      a,b
_convert_based_number_to_string_15:  ; 1.1: &F1F4
        srl     d
        rr      e
        djnz    _convert_based_number_to_string_15;(-$06)
        ld      b,a
        pop     af
        dec     a
        jp      p,_convert_based_number_to_string_5
        ld      a,d
        or      e
        ld      a,$00
        jr      nz,_convert_based_number_to_string_5;(-$1f)
        pop     de
        ret
