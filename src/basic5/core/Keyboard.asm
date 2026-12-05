;; Keyboard.asm - in ROM A (the core) only
;;<< LOW LEVEL KEYBOARD HANDLING
;;< including BREAK key handler
;;=======================================================================================
;;jp km read char
jp_km_read_char:  ; 1.1: &C46F
        jp      KM_READ_CHAR      ;firmware function: km read char

;;=======================================================================================
;;test for break key
test_for_break_key:  ; 1.1: &C472
        call    KM_READ_CHAR      ;firmware function: km read char
        ret     nc
        cp      $fc               ;Break?
        ret     nz
        call    break_pause       ;key
        jp      c,unknown_execution_error

;;=arm break handler
arm_break_handler:  ; 1.1: &C47F
        push    hl
;;=arm break handler
arm_break_handler_B:  ; 1.1: &C480
        push    bc
        push    de
        ld      de,break_handling_routine;##LABEL##
        push    af
        call    rom_A_number      ; the break routine is in ROM A, whichever ROM is selected
        ld      c,a
        pop     af             ;ROM select address for break handling routine
        ld      a,(ON_BREAK_flag_);&00=ON BREAK CONTINUE, else ON BREAK STOP
        or      a
        call    nz,KM_ARM_BREAK   ;firmware function: km arm break
        pop     de
        pop     bc
        pop     hl
        ret

;;=======================================================================================
;;break handling routine
;Called from firmware break handler
break_handling_routine:  ; 1.1: &C492
        call    KM_READ_CHAR      ;firmware function: km read char
        jr      nc,_break_handling_routine_4;(+$04) No key available
        cp      $ef
        jr      nz,break_handling_routine;(-$09) Loop until $ef. Code for break released?

_break_handling_routine_4:  ; 1.1: &C49B
        call    break_pause       ;wait for second break, or resume
        jp      do_ON_BREAK

;;=======================================================================================
;;=break pause
;Wait for second break key (break)
;or any other key (continue execution)
break_pause:  ; 1.1: &C4A1
        push    bc
        push    de
        push    hl
        call    SOUND_HOLD        ;firmware function: sound hold
        push    af
        call    TXT_ASK_STATE     ;firmware function: txt ask state
        ld      b,a
        call    TXT_CUR_ON        ;firmware function: txt cur on
_break_pause_8:  ; 1.1: &C4AF
        call    KM_WAIT_CHAR      ;firmware function: km wait char
        cp      $ef               ;token for '='
        jr      z,_break_pause_8  ;(-$07)
        bit     1,b
        call    nz,TXT_CUR_OFF    ;firmware function: txt cur off
        cp      $fc
        scf
        jr      z,_break_pause_22 ;(+$0b)
        cp      $20               ;' '
        call    nz,KM_CHAR_RETURN ;firmware function: km char return
        pop     af
        push    af
        call    c,SOUND_CONTINUE  ;firmware function: sound continue
        or      a
_break_pause_22:  ; 1.1: &C4CB
        pop     hl
        pop     hl
        pop     de
        pop     bc
        ret

;;========================================================================
;; ON BREAK CONT
ON_BREAK_CONT:  ; 1.1: &C4D0
        xor     a
        jr      _on_break_stop_1  ;(+$02)

;;========================================================================
;; ON BREAK STOP
ON_BREAK_STOP:  ; 1.1: &C4D3
        ld      a,$ff
;;------------------------------------------------------------------------
_on_break_stop_1:  ; 1.1: &C4D5
        ld      (ON_BREAK_flag_),a
        push    hl
        call    KM_DISARM_BREAK   ;firmware function: km disarm break
        jr      arm_break_handler_B;(-$5e)
