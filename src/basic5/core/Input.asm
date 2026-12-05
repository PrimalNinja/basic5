;; Input.asm - in ROM A (the core) only
;;<< INPUT FUNCTIONS
;;< INKEY, JOY, KEY (DEF). Also SPEED (WRITE/KEY/INK)
;;========================================================
;; function INKEY
function_INKEY:  ; 1.1: &D456
        call    function_CINT
        ld      de,$0050
        call    compare_HL_DE     ;HL=DE?
        jr      nc,raise_improper_argument;(+$22)
        ld      a,l
        call    KM_TEST_KEY       ;firmware function: km read key
        ld      hl,$ffff          ;##LIT##;WARNING: Code area used as literal
        jr      z,_function_inkey_10;(+$03)
        ld      l,c
        ld      h,$00
_function_inkey_10:  ; 1.1: &D46D
        jp      store_HL_in_accumulator_as_INT

;;========================================================
;; function JOY
function_JOY:  ; 1.1: &D470
        call    KM_GET_JOYSTICK   ;firmware function: km get joystick
        ex      de,hl
        call    function_CINT
        ld      a,h
        or      l
        jr      z,_function_joy_8 ;(+$02)
        ld      d,e
        dec     hl
_function_joy_8:  ; 1.1: &D47D
        ld      a,h
        or      l
        ld      a,d
        jp      z,store_A_in_accumulator_as_INT

;;=raise improper argument
raise_improper_argument:  ; 1.1: &D483
        jp      Error_Improper_Argument;Error: Improper Argument

;;========================================================================
;; command KEY

command_KEY:  ; 1.1: &D486
        cp      $8d               ;DEF token
        jr      z,KEY_DEF

        call    eval_expr_as_byte_or_error;get number and check it's less than 255
        push    af
        call    next_token_if_comma;check for comma
        call    eval_expr_as_string_and_get_length
        ld      c,b
        pop     af
        ld      b,a
        push    hl
        ex      de,hl
        call    KM_SET_EXPAND     ;firmware function: KM SET EXPAND
        pop     hl
        jr      nc,raise_improper_argument;(-$1c)
        ret

;;========================================================================
;; KEY DEF
KEY_DEF:  ; 1.1: &D4A0
        call    get_next_token_skipping_space;get next token skipping space
        ld      b,$50
        call    eval_expr_and_check_less_than_B
        ld      c,a
        call    next_token_if_comma;check for comma
        ld      b,$02
        call    eval_expr_and_check_less_than_B
        rra
        sbc     a,a
        ld      b,a
        push    bc
        push    hl
        ld      a,c
        call    KM_SET_REPEAT     ;firmware function: KM SET REPEAT
        pop     hl
        pop     bc
        ld      de,KM_SET_TRANSLATE;KM SET TRANSLATE
        call    _key_def_21
        ld      de,KM_SET_SHIFT   ;KM SET SHIFT
        call    _key_def_21
        ld      de,KM_SET_CONTROL ;KM SET CONTROL
_key_def_21:  ; 1.1: &D4CB
        call    next_token_if_prev_is_comma
        ret     nc

        push    de
        call    eval_expr_as_byte_or_error;get number and check it's less than 255
        ld      b,a
        ex      (sp),hl
        ld      a,c
        call    JP_HL             ;JP (HL)
        pop     hl
        ret

;;========================================================================
;; command SPEED WRITE, SPEED KEY, SPEED INK

command_SPEED_WRITE_SPEED_KEY_SPEED_INK:  ; 1.1: &D4DB
        cp      $d9               ;token for "WRITE"
        jr      z,do_SPEED_WRITE

        cp      $a4               ;token for "KEY"
        ld      bc,KM_SET_DELAY   ;firmware function: KM SET DELAY
        jr      z,do_SPEED_KEY_SPEED_INK
        cp      $a2               ;token for "INK"
        ld      bc,SCR_SET_FLASHING;firmware function: SCR SET FLASHING
        jp      nz,Error_Syntax_Error;Error: Syntax Error

;;=do SPEED KEY, SPEED INK
do_SPEED_KEY_SPEED_INK:  ; 1.1: &D4EE
        push    bc                ;BC = routine to call to set delay
        call    get_next_token_skipping_space;get next token skipping space
        call    eval_expr_as_int_less_than_256
        ld      c,a
        call    next_token_if_comma;check for comma
        call    eval_expr_as_int_less_than_256
        ld      e,a
        ld      d,c
        pop     bc
        ex      de,hl
        call    JP_BC             ;JP (BC)
        ex      de,hl
        ret

;;=do SPEED WRITE
do_SPEED_WRITE:  ; 1.1: &D505
        call    get_next_token_skipping_space;get next token skipping space
        ld      b,$02
        call    eval_expr_and_check_less_than_B
        push    hl
        ld      hl,$00a7
        dec     a
        ld      a,$32
        jr      z,_do_speed_write_10;(+$02)
        add     hl,hl
        rrca
_do_speed_write_10:  ; 1.1: &D518
        call    CAS_SET_SPEED     ;firmware function: cas set speed
        pop     hl
        ret
