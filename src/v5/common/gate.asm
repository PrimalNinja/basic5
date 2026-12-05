;; gate.asm - the far call between BASIC5's ROMs. It is at the same address (GATE) in every
;; ROM: the ROM switch happens inside the firmware's KL ROM SELECT (code in RAM), and its
;; return lands on the next instruction in the newly selected ROM, which is this same code.
;; The ROMs are consecutive: ROM A is the foreground ROM (index 0), ROM B the next one up
;; (index 1), and so on; MYIDX is this ROM's index.
;;
;; A far call is made from a stub (far_A.asm, far_B.asm) that has the name of the routine it
;; calls:      name:   call FAR_TO_B
;;                     defw ROMB.name
;; All the registers and flags go to the routine as they were, and come back from it as it
;; left them. The routine's ROM index rides in the top two bits of the routine's address on
;; the stack (every ROM address is &C000-&FFFF), so the gate needs no RAM of its own and far
;; calls can nest (A calls B calls A...).
;;
;; KL ROM SELECT also keeps the firmware's note of the selected ROM up to date, so the
;; firmware's own far calls (RSXs, AMSDOS, events) come back to the right ROM.

FAR_TO_A:
        push    af
        ld      a,0
        jr      far_go
FAR_TO_B:
        push    af
        ld      a,1
        jr      far_go
FAR_TO_C:
        push    af
        ld      a,2
        jr      far_go
FAR_TO_D:
        push    af
        ld      a,3
far_go:                                 ; A = the ROM to go to; stack: AF, stub pointer, return
        push    hl
        push    de
        push    bc                      ; BC DE HL AF SPTR RET
        ld      c,a
        ld      hl,8
        add     hl,sp                   ; HL -> SPTR
        ld      e,(hl)
        inc     hl
        ld      d,(hl)                  ; DE -> the routine's address after the call in the stub
        ld      a,(de)
        dec     hl
        ld      (hl),a
        inc     de
        ld      a,(de)
        and     $3f
        or      MYIDX * $40             ; the caller's ROM in the top two bits
        inc     hl
        ld      (hl),a                  ; BC DE HL AF ENC RET
        call    KL_CURR_SELECTION       ; A = this ROM's number
        sub     MYIDX
        add     a,c
        ld      c,a
        call    KL_ROM_SELECT           ; ...returns into the other ROM, here:
far_in:
        pop     bc
        pop     de
        pop     hl
        pop     af                      ; ENC RET
        call    far_jump                ; (the routine returns to far_back)
far_back:                               ; ENC RET
        ex      (sp),hl                 ; HL = ENC; HL' RET
        push    af
        push    bc                      ; BC AF HL' RET
        ld      a,h
        rlca
        rlca
        and     3
        ld      b,a                     ; the caller's ROM index
        call    KL_CURR_SELECTION
        sub     MYIDX
        add     a,b
        ld      c,a
        call    KL_ROM_SELECT           ; ...returns into the caller's ROM, here:
far_out:
        pop     bc
        pop     af
        pop     hl
        ret

far_jump:                               ; far_back ENC RET: to the routine (ENC with &C000 put back)
        push    hl
        push    af
        ld      hl,6
        add     hl,sp
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        set     7,h
        set     6,h
        pop     af
        ex      (sp),hl
        ret

;; ROM A's number (the foreground ROM), for the firmware's far addresses (events, break)
rom_A_number:
        call    KL_CURR_SELECTION
        sub     MYIDX
        ret
