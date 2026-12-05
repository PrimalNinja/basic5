;; TypeConversions.asm - in ROM A (the core) only
;;<< TYPE CONVERSIONS AND ROUNDING
;;< (from numbers to numbers)
;;========================================================
;; function ABS
function_ABS:  ; 1.1: &FDB0
        call    get_raw_abs_of_accumulator_with_reg_preserve
        ret     p

;;=negate accumulator
negate_accumulator:  ; 1.1: &FDB4
        call    return_accumulator_value_if_int_or_address_if_real
        jp      nc,REAL_UNARY_MINUS;firmware REAL negate
        call    negate_HL_and_test_if_INT;negate HL
        ld      (accumulator),hl
        call    nc,set_accumulator_as_REAL_from_unsigned_INT;Not a valid INT so convert to a REAL
        ret

;;=get raw abs of accumulator with reg preserve
get_raw_abs_of_accumulator_with_reg_preserve:  ; 1.1: &FDC4
        push    bc
        push    hl
        call    get_raw_abs_of_accumulator
        pop     hl
        pop     bc
        ret

;;=get raw abs of accumulator
;returns A = negative, 0 or positive
get_raw_abs_of_accumulator:  ; 1.1: &FDCC
        call    return_accumulator_value_if_int_or_address_if_real
        jp      c,unknown_test_HL
        jp      REAL_SIGNUMSGN

;;=round accumulator
round_accumulator:  ; 1.1: &FDD5
        push    hl
        ld      a,c
        call    copy_atHL_to_accumulator_type_A
        pop     de
        call    return_accumulator_value_if_int_or_address_if_real
        ld      a,b
        jr      nc,_round_accumulator_12;(+$0b)
        or      a
        ret     p

        call    set_accumulator_as_positive_REAL_from_HL
        call    _round_accumulator_16
        jp      function_CINT

_round_accumulator_12:  ; 1.1: &FDEC
        or      a
        jr      nz,_round_accumulator_16;(+$05)
        ld      de,REAL_TO_BINARY ;firmware REAL to bin
        jr      _function_int_3   ;(+$26)

_round_accumulator_16:  ; 1.1: &FDF4
        push    de
        push    bc
        ld      a,b
        call    REAL_10A
        call    c,REAL_TO_BINARY  ;firmware REAL to bin
        ld      a,b
        pop     bc
        pop     de
        jr      nc,_round_accumulator_29;(+$08)
        call    BINARY_TO_REAL    ;firmware bin to REAL
        xor     a
        sub     b
        jp      REAL_10A          ;firmware REAL exp A

_round_accumulator_29:  ; 1.1: &FE0A
        ex      de,hl
        jp      copy_atHL_to_accumulator_using_accumulator_type

;;========================================================
;; function FIX
function_FIX:  ; 1.1: &FE0E
        ld      de,REAL_FIX       ;firmware REAL fix
        jr      _function_int_1   ;(+$03)

;;========================================================
;; function INT
function_INT:  ; 1.1: &FE13
        ld      de,REAL_INT       ;firmware REAL int
_function_int_1:  ; 1.1: &FE16
        call    return_accumulator_value_if_int_or_address_if_real
        ret     c

_function_int_3:  ; 1.1: &FE1A
        call    JP_DE             ;JP (DE)
        ret     nc

        ld      a,(accumulator_data_type)
        call    _function_int_11
        ret     c

        call    get_accumulator_type_in_c_and_addr_in_HL
        ld      a,b
        jp      BINARY_TO_REAL    ;firmware BIN to REAL

_function_int_11:  ; 1.1: &FE2C
        ld      a,c
        cp      $03
        ret     nc

        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        call    unknown_maths_fixup_B
        ret     nc

        jp      store_HL_in_accumulator_as_INT

;;=========================================
;;convert accum and param to same numeric type
;(error if either is string).
;C=type of param
convert_accum_and_param_to_same_numeric_type:  ; 1.1: &FE3B
        ld      a,c               ;C contains a type specifier
        cp      $03
        jr      z,raise_type_mismatch_error_B;(+$2d) if string?
        ld      a,(accumulator_data_type)
        cp      $03
        jr      z,raise_type_mismatch_error_B;(+$26) if string
        cp      c
        jr      z,_convert_accum_and_param_to_same_numeric_type_22;(+$17) if same type as C
        jr      nc,_convert_accum_and_param_to_same_numeric_type_17;(+$0c) accum is real C is int
        push    hl                ;else accum is int, C is real...
        ld      hl,accumulator_data_type;...so convert accum to real
        ld      (hl),c
        inc     hl
        call    convert_INT_atHL_to_positive_REAL_atHL
        pop     de
        or      a
        ret

_convert_accum_and_param_to_same_numeric_type_17:  ; 1.1: &FE58
        call    convert_INT_atHL_to_positive_REAL_atHL
        or      a
_convert_accum_and_param_to_same_numeric_type_19:  ; 1.1: &FE5C
        ex      de,hl
        ld      hl,accumulator
        ret

_convert_accum_and_param_to_same_numeric_type_22:  ; 1.1: &FE61
        xor     $02
        jr      nz,_convert_accum_and_param_to_same_numeric_type_19;(-$09)
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      hl,(accumulator)
        scf
        ret

;;=raise Type mismatch error
raise_type_mismatch_error_B:  ; 1.1: &FE6D
        jp      raise_type_mismatch_error_C

;;==================================
;;convert accum and param to REAL
convert_accum_and_param_to_REAL:  ; 1.1: &FE70
        ld      a,(accumulator_data_type)
        or      c
        cp      $02
        jr      nz,convert_accum_and_param_to_same_numeric_type;(-$3d)

;;=convert INT accum and INT param to REAL
convert_INT_accum_and_INT_param_to_REAL:  ; 1.1: &FE78
        ld      hl,(accumulator)
        call    set_accumulator_as_positive_REAL_from_HL
        ld      hl,(execution_stack_next_free_ptr)
        call    convert_INT_atHL_to_positive_REAL_atHL
        ex      de,hl
        ld      hl,accumulator
        ret

;;======================================
;;set accumulator as REAL from unsigned INT
set_accumulator_as_REAL_from_unsigned_INT:  ; 1.1: &FE89
        xor     a
        jr      set_accumulator_from_HL_with_possible_invert;(+$08)

;;=======================================
;;convert INT atHL to positive REAL atHL
convert_INT_atHL_to_positive_REAL_atHL:  ; 1.1: &FE8C
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        dec     hl
        ld      a,d
        jr      set_atHL_from_DE_with_possible_invert;(+$08)

;;=======================================
;;set accumulator as positive REAL from HL
;HL=int value
set_accumulator_as_positive_REAL_from_HL:  ; 1.1: &FE93
        ld      a,h

;;=set accumulator from HL with possible invert
;invert if bit 7 of a is set
set_accumulator_from_HL_with_possible_invert:  ; 1.1: &FE94
        ex      de,hl
        ld      hl,accumulator_data_type
        ld      (hl),$05
        inc     hl

;;=set atHL from DE with possible invert
;invert if bit 7 of a is set
set_atHL_from_DE_with_possible_invert:  ; 1.1: &FE9B
        ex      de,hl
        push    af
        or      a
        call    m,negate_HL_and_test_if_INT
        pop     af
        jp      INTEGER_TO_REAL   ;firmware INT to REAL

;;===================================
;;store int to accumulator
store_int_to_accumulator:  ; 1.1: &FEA5
        ld      (accumulator),hl

;;=====================================
;;set accumulator as REAL from BINARY zero or minus one
;binary in HL only. (useful only for -1 and zero??)
        ex      de,hl
        ld      (accumulator_plus_2),hl
        ld      hl,accumulator_data_type
        ld      (hl),$05
        inc     hl
        xor     a
        jp      BINARY_TO_REAL    ;firmware BIN to REAL

;;========================================================
;; function CINT
function_CINT:  ; 1.1: &FEB6
        call    _function_cint_3
        ret     c

        jr      raise_Overflow_error;(+$3f)

_function_cint_3:  ; 1.1: &FEBC
        call    _function_cint_12
        ld      (accumulator),hl
        ret

;;-=============================================
;
_function_cint_6:  ; 1.1: &FEC3
        ld      a,c
        call    _function_cint_16
        ex      de,hl
        call    c,_function_cint_12;carry here means we had a pointer to an int
        ret     c

        jr      raise_Overflow_error;(+$2d)

_function_cint_12:  ; 1.1: &FECE
        ld      hl,accumulator_data_type
        ld      a,(hl)
        ld      (hl),$02
        inc     hl
_function_cint_16:  ; 1.1: &FED5
        cp      $03
        jr      c,_function_cint_25;(+$0d) if type is int treat it as a pointer to the actual real and redo
        jp      z,raise_type_mismatch_error_C;error if string
        push    bc
        call    REAL_TO_INTEGER   ;firmware REAL to INT
        ld      b,a
        call    c,unknown_maths_fixup_B
        pop     bc
        ret

_function_cint_25:  ; 1.1: &FEE6
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ret

;;========================================================
;; function UNT

function_UNT:  ; 1.1: &FEEB
        call    return_accumulator_value_if_int_or_address_if_real
        ret     c

        call    REAL_TO_INTEGER
        jr      nc,raise_Overflow_error;(+$07)
        ld      b,a
        call    m,unknown_maths_fixup_B
        jp      c,store_HL_in_accumulator_as_INT

;;=raise Overflow error
raise_Overflow_error:  ; 1.1: &FEFB
        call    byte_following_call_is_error_code
        defb $06                  ;Inline error code: Overflow

;;=====================================
;;convert accumulator to type in A
;int to real or real to int only
convert_accumulator_to_type_in_A:  ; 1.1: &FEFF
        push hl
        push    de
        push    bc
        ld      hl,accumulator_data_type
        cp      (hl)
        call    nz,_convert_accumulator_to_type_in_a_10
        pop     bc
        pop     de
        pop     hl
        ret

_convert_accumulator_to_type_in_a_10:  ; 1.1: &FF0D
        sub     $03
        jr      c,function_CINT   ;(-$5b)
        jp      z,error_if_accumulator_is_not_a_string

;;========================================================
;; function CREAL
function_CREAL:  ; 1.1: &FF14
        call    return_accumulator_value_if_int_or_address_if_real
        jp      c,set_accumulator_as_positive_REAL_from_HL
        ret

;;========================================
;;zero accumulator
zero_accumulator:  ; 1.1: &FF1B
        push    hl                ;##LIT##
        ld      hl,RESET_ENTRY
        ld      (accumulator),hl
        ld      (accumulator_plus_2),hl
        ld      (accumulator_plus_3),hl
        pop     hl
        ret

;;========================================================
;; function SGN
function_SGN:  ; 1.1: &FF2A
        call    get_raw_abs_of_accumulator_with_reg_preserve

;;=store sign extended byte in A in accumulator
store_sign_extended_byte_in_A_in_accumulator:  ; 1.1: &FF2D
        ld      l,a
        add     a,a
        sbc     a,a
        jr      store_AL_in_accumulator_as_INT;(+$02)

;;=store A in accumulator as INT
store_A_in_accumulator_as_INT:  ; 1.1: &FF32
        ld      l,a
        xor     a
;;=store AL in accumulator as INT
store_AL_in_accumulator_as_INT:  ; 1.1: &FF34
        ld      h,a

;;=store HL in accumulator as INT
store_HL_in_accumulator_as_INT:  ; 1.1: &FF35
        ld      (accumulator),hl
;;=set accumulator type to int
set_accumulator_type_to_int:  ; 1.1: &FF38
        ld      a,$02             ;int
;;=set accumulator data type
set_accumulator_data_type:  ; 1.1: &FF3A
        ld      (accumulator_data_type),a
        ret

;;=set accumulator type to real and HL to accumulator addr
set_accumulator_type_to_real_and_HL_to_accumulator_addr:  ; 1.1: &FF3E
        ld      hl,accumulator
;;=set accumulator type to real
set_accumulator_type_to_real:  ; 1.1: &FF41
        ld      a,$05             ;real
        jr      set_accumulator_data_type;(-$0b)

;;======================================
;;get accumulator type in c and addr in HL
get_accumulator_type_in_c_and_addr_in_HL:  ; 1.1: &FF45
        ld      hl,accumulator_data_type
        ld      c,(hl)
        inc     hl
        ret

;;=====================================
;;get accumulator data type
get_accumulator_data_type:  ; 1.1: &FF4B
        ld      a,(accumulator_data_type)
        ret

;;======================================
;;return accumulator value if int or address if real
return_accumulator_value_if_int_or_address_if_real:  ; 1.1: &FF4F
        ld      a,(accumulator_data_type)
        cp      $03               ;string
        jr      z,raise_type_mismatch_error_C;(+$0c) error if string
        ld      hl,(accumulator)
        ret     c

        ld      hl,accumulator
        ret

;;==================================
;;error if accumulator is not a string
error_if_accumulator_is_not_a_string:  ; 1.1: &FF5E
        call    is_accumulator_a_string
        ret     z

;;=raise Type Mismatch error
raise_type_mismatch_error_C:  ; 1.1: &FF62
        call    byte_following_call_is_error_code
        defb $0d                  ;Inline error code: Type mismatch

;;=======================================================
;;is accumulator a string?
is_accumulator_a_string:  ; 1.1: &FF66
        ld      a,(accumulator_data_type);accumulator type
        cp      $03               ;string marker
        ret

;;================
;;copy atHL to accumulator type A
copy_atHL_to_accumulator_type_A:  ; 1.1: &FF6C
        ld      (accumulator_data_type),a
;;=copy atHL to accumulator using accumulator type
copy_atHL_to_accumulator_using_accumulator_type:  ; 1.1: &FF6F
        ld      de,accumulator
        jr      copy_value_atHL_to_atDE_accumulator_type;(+$13)

;;================
;;probably push accumulator on execution stack
probably_push_accumulator_on_execution_stack:  ; 1.1: &FF74
        push    de
        push    hl
        ld      a,(accumulator_data_type)
        ld      c,a
        call    possibly_alloc_A_bytes_on_execution_stack
        call    copy_numeric_accumulator_to_atHL
        pop     hl
        pop     de
        ret

;;========================================
;;copy numeric accumulator to atHL
copy_numeric_accumulator_to_atHL:  ; 1.1: &FF83
        ex      de,hl
        ld      hl,accumulator

;;=copy value atHL to atDE accumulator type
copy_value_atHL_to_atDE_accumulator_type:  ; 1.1: &FF87
        push    bc
        ld      a,(accumulator_data_type)
        ld      c,a
        ld      b,$00
        ldir
        pop     bc
        ret
