;; machine.asm - the machine pack: the hardware's screen mode, offset and inks, the printer,
;; the sound chip's registers, waiting for the frame flyback.

;;=MC WAIT FLYBACK: wait until the vsync is on.
mc_wait_flyback:
        push    af
        push    bc
        ld      b,PORT_PPI_B
_mwf:   in      a,(c)
        rra
        jr      nc,_mwf
        pop     bc
        pop     af
        ret

;;=MC SET MODE: A = a screen mode (0-2): set in the hardware (nothing else told).
mc_set_mode:
        and     3
        cp      3
        ret     z
        di
        exx
        xor     c                       ;the mode's two bits into BC'
        and     $03
        xor     c
        ld      c,a
        out     (c),c
        exx
        ei
        ret

;;=MC SCREEN OFFSET
;A = the screen's base (&00, &40, &80, &C0), HL = the offset (0-&7FE): set in the CRTC.
mc_screen_offset:
        push    bc
        push    hl
        rrca
        rrca                            ;base &C0 -> &30
        and     $30
        ld      b,a
        srl     h                       ;the offset in words
        rr      l
        ld      a,h
        and     $03
        or      b
        ld      bc,$bc00 + 12
        out     (c),c
        inc     b
        out     (c),a
        dec     b
        inc     c
        out     (c),c
        inc     b
        out     (c),l
        pop     hl
        pop     bc
        ret

;;=MC CLEAR INKS
;DE -> an ink vector (the border's colour, then one for every ink: hardware numbers): the
;border set from it and every ink set to the first ink's colour.
mc_clear_inks:
        push    af
        push    bc
        push    de
        ld      bc,$7f10                ;the border
        call    _mc_out
        inc     de
        ld      a,(de)
        and     $1f
        or      $40
        ld      c,0
_mci:   out     (c),c
        out     (c),a
        inc     c
        bit     4,c
        jr      z,_mci
        jr      _mc_done
;;=MC SET INKS
;DE -> an ink vector (the border, then inks 0-15, hardware colour numbers): all set.
mc_set_inks:
        push    af
        push    bc
        push    de
        ld      bc,$7f10                ;the border
        call    _mc_out
        ld      c,0
_msi:   inc     de
        out     (c),c
        ld      a,(de)
        and     $1f
        or      $40
        out     (c),a
        inc     c
        bit     4,c
        jr      z,_msi
_mc_done:
        pop     de
        pop     bc
        pop     af
        ret
_mc_out:                                ;pen C: the colour at DE
        out     (c),c
        ld      a,(de)
        and     $1f
        or      $40
        out     (c),a
        ret

;;=MC RESET PRINTER: the translation table back to its start.
mc_reset_printer:
        ld      hl,prn_def
        ld      (prn_table),hl
        ret
prn_def:
        defb    0                       ;no translations

;;=MC PRINT TRANSLATION
;HL = a table (a count, then pairs: character, what to send instead; &FF: nothing): used
;from now on.
mc_print_translation:
        ld      (prn_table),hl
        ret

;;=MC PRINT CHAR
;A = a character: translated, then sent when the printer's ready (waiting up to about 0.4
;of a second). C if sent, NC if the printer stayed busy.
mc_print_char:
        push    bc
        push    hl
        ld      hl,(prn_table)
        ld      b,(hl)
        inc     hl
        inc     b
        jr      _mpc_t
_mpc_try:
        cp      (hl)
        inc     hl
        jr      nz,_mpc_skip
        ld      a,(hl)
        cp      $ff
        jr      z,_mpc_none
        jr      _mpc_send
_mpc_skip:
        inc     hl
_mpc_t: djnz    _mpc_try
_mpc_send:
        pop     hl
        pop     bc
        jp      MC_WAIT_PRINTER
_mpc_none:
        pop     hl
        pop     bc
        scf
        ret

;;=mc wait printer (the indirection's routine)
;A = a byte: sent when the printer isn't busy (up to about 0.4 s). C if sent.
mc_wait_printer:
        push    bc
        push    af
        ld      bc,$4000                ;about 0.4 s of tries
_mwp:   call    mc_busy_printer
        jr      nc,_mwp_go
        dec     bc
        ld      a,b
        or      c
        jr      nz,_mwp
        pop     af
        pop     bc
        or      a
        ret
_mwp_go:
        pop     af
        call    mc_send_printer
        pop     bc
        scf
        ret

;;=MC BUSY PRINTER: C if the printer is busy.
mc_busy_printer:
        push    bc
        ld      c,a
        ld      b,PORT_PPI_B
        in      a,(c)
        rla
        rla                             ;bit 6: busy
        ld      a,c
        pop     bc
        ret

;;=MC SEND PRINTER
;A = a byte: out to the printer port (the strobe pulsed). C.
mc_send_printer:
        push    bc
        ld      b,PORT_PRN
        and     $7f
        out     (c),a
        or      $80                     ;strobe
        out     (c),a
        and     $7f
        out     (c),a
        pop     bc
        scf
        ret

;;=MC SOUND REGISTER: A = a sound chip register, C = the value: written.
mc_sound_register:
        push    af
        push    bc
        ld      b,PORT_PPI_A
        out     (c),a                   ;the register's number
        ld      b,PORT_PPI_C
        ld      a,$c0                   ;select it
        out     (c),a
        xor     a
        out     (c),a
        pop     bc
        push    bc
        ld      a,c
        ld      b,PORT_PPI_A
        out     (c),a                   ;the value
        ld      b,PORT_PPI_C
        ld      a,$80                   ;write
        out     (c),a
        xor     a
        out     (c),a
        pop     bc
        pop     af
        ret
