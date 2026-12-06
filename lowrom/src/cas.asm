;; cas.asm - the cassette manager. The motor and the settings; the file and block routines
;; answer "not available" (a disc ROM such as AMSDOS takes the file routines over).

;;=CAS INITIALISE: the settings to their start, the motor off.
cas_initialise:
        ld      hl,333
        ld      (cas_speed),hl
        ld      a,25
        ld      (cas_precomp),a
        xor     a
        ld      (cas_quiet),a
        ld      (cas_in_open_f),a
        ld      (cas_out_open_f),a
        jr      cas_stop_motor

;;=CAS SET SPEED: HL = half a zero bit's length (microseconds), A = the precompensation.
cas_set_speed:
        ld      (cas_speed),hl
        ld      (cas_precomp),a
        ret
;;=CAS NOISY: A = 0 the messages shown, else not.
cas_noisy:
        ld      (cas_quiet),a
        ret

;;=CAS START MOTOR / STOP MOTOR: the motor on / off. C; A = the state before.
cas_start_motor:
        ld      a,$10
        jr      cas_restore_motor
cas_stop_motor:
        xor     a
;;=CAS RESTORE MOTOR: A = a state (bit 4: on): set. C; A = the state before.
cas_restore_motor:
        push    bc
        and     $10
        ld      c,a
        ld      a,(cas_motor)
        push    af
        ld      a,c
        ld      (cas_motor),a
        ld      bc,$f600
        or      c
        out     (c),a
        pop     af
        pop     bc
        scf
        ret

;;=the file and block routines: not open / not available (NC, A = &0E).
cas_in_open:
cas_out_open:
cas_in_char:
cas_in_direct:
cas_test_eof:
cas_out_char:
cas_out_direct:
cas_catalog:
cas_write:
cas_read:
cas_check:
cas_return:
        ld      a,$0e
        or      a
        ret
cas_in_close:
cas_in_abandon:
cas_out_close:
cas_out_abandon:
        scf
        ret
