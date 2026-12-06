;; highkern.asm - the high kernel: the code that switches ROMs, so it must be in RAM (&B900)
;; where the switching can't pull it away. Copied there at boot.
;; The ROM state is kept in BC' (B' = &7F the gate array's port, C' = its mode/ROM byte now),
;; as the firmware specification says (programs must leave BC' and AF' alone): a change is made
;; with interrupts off (DI, EXX, the change, OUT (C),C, EXX, EI). cur_rom is the upper ROM
;; selected: the variable is written first, then the port.
;;
;; A "low address" word: bits 0-13 the address, bit 14 set = lower ROM off, bit 15 set = upper
;; ROM off. A routine reached through one gets back to the caller with the ROM state put back.

HK_IMAGE:
        disp    HK_BASE
hk_jb:
        jp      hk_u_rom_enable         ;&B900 KL U ROM ENABLE
        jp      hk_u_rom_disable        ;&B903 KL U ROM DISABLE
        jp      hk_l_rom_enable         ;&B906 KL L ROM ENABLE
        jp      hk_l_rom_disable        ;&B909 KL L ROM DISABLE
        jp      hk_rom_restore_a        ;&B90C KL ROM RESTORE
        jp      hk_rom_select           ;&B90F KL ROM SELECT
        jp      hk_curr_selection       ;&B912 KL CURR SELECTION
        rst     $08                     ;&B915 KL PROBE ROM (in the lower ROM)
        defw    kl_probe_rom | $8000
        jp      hk_rom_deselect         ;&B918 KL ROM DESELECT
        jp      hk_ldir                 ;&B91B KL LDIR
        jp      hk_lddr                 ;&B91E KL LDDR
        jp      hk_poll_sync            ;&B921 KL POLL SYNCHRONOUS
        jp      hk_ret                  ;&B924
        jp      hk_ret                  ;&B927
        rst     $08                     ;&B92A KL SCAN NEEDED
        defw    kl_scan_needed | $8000

;;=KL U ROM ENABLE / DISABLE, KL L ROM ENABLE / DISABLE
;Exit: A = the ROM state before (for KL ROM RESTORE). Flags corrupt.
hk_u_rom_enable:
        di
        exx
        ld      a,c
        res     3,c
        jr      hk_rom_out
hk_u_rom_disable:
        di
        exx
        ld      a,c
        set     3,c
        jr      hk_rom_out
hk_l_rom_enable:
        di
        exx
        ld      a,c
        res     2,c
        jr      hk_rom_out
hk_l_rom_disable:
        di
        exx
        ld      a,c
        set     2,c
hk_rom_out:
        out     (c),c
        exx
        ei
hk_ret:
        ret

;;=KL ROM RESTORE
;A = a ROM state (as KL U/L ROM ENABLE/DISABLE gave it: its bits 2-3 count): put back. AF corrupt.
hk_rom_restore_a:
        di
        exx
        xor     c
        and     $0c
        xor     c
        ld      c,a
        jr      hk_rom_out

;;=KL ROM SELECT
;C = the upper ROM: selected and switched on. Exit: C = the one before, B = the state before.
hk_rom_select:
        call    hk_u_rom_enable
        push    af
        ld      a,(cur_rom)
        push    af
        ld      a,c
        ld      (cur_rom),a
        ld      b,PORT_ROM
        out     (c),a
        pop     af
        ld      c,a
        pop     af
        ld      b,a
        ret

hk_curr_selection:
        ld      a,(cur_rom)
        ret

;;=KL ROM DESELECT (hk rom restore the same)
;B = a state, C = a ROM: put back. Exit: C = the ROM that was selected. AF corrupt.
hk_rom_restore:
hk_rom_deselect:
        ld      a,(cur_rom)
        push    af
        ld      a,c
        ld      (cur_rom),a
        push    bc
        ld      b,PORT_ROM
        out     (c),a
        pop     bc
        ld      a,b
        call    hk_rom_restore_a
        pop     af
        ld      c,a
        ret

;;=KL LDIR, KL LDDR: with both ROMs off (and interrupts off for it).
hk_ldir:
        call    hk_roms_off
        ldir
        jr      hk_roms_back
hk_lddr:
        call    hk_roms_off
        lddr
hk_roms_back:
        exx
        jr      hk_rom_out
hk_roms_off:                            ;(C' kept: the state to put back; A and the flags kept)
        di
        exx
        ld      e,c
        set     2,e
        set     3,e
        out     (c),e
        exx
        ret

;;=KL POLL SYNCHRONOUS: nothing waiting is answered here (NC), the rest in the lower ROM.
hk_poll_sync:
        ld      a,(sync_head + 1)       ;(an event block is never in page 0)
        or      a
        ret     z
        rst     $08
        defw    kl_poll_sync | $8000

;;=RAM LAM (RST 4): A = (HL) from the RAM. Flags kept.
hk_ram_lam:
        di
        exx
        ld      e,c
        set     2,e
        set     3,e
        out     (c),e
        exx
        ld      a,(hl)
        exx
        out     (c),c
        exx
        ei
        ret

;;---------------------------------------------------------------------- low jumps
;;=FIRM JUMP (RST 5): the inline word is a lower ROM address: the lower ROM on for it (the
;;upper as it is), and off again when the routine returns.
hk_firm_jump:
        di
        exx
        pop     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        res     2,c
        out     (c),c
        ld      (_hfj_call + 1),de
        exx
        ei
_hfj_call:
        call    0
        di
        exx
        set     2,c
        out     (c),c
        exx
        ei
        ret
;;=the user restart, from the ROM: RAM &0030 with the lower ROM off
hk_user_rst:
        di
        exx
        ld      de,$0030
        ex      af,af'
        ld      a,c
        or      $04
        jr      lj_set

;;=KL LOW PCHL: HL = a low address.
hk_low_pchl:
        di
        push    hl
        exx
        pop     de
        jr      lj_go
;;=LOW JUMP (RST 1): the inline word is a low address.
hk_low_jump:
        di
        exx
        pop     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
;;=lj go
;(Interrupts off, the other registers in.) DE = a low address: the ROM state set from its top
;bits, the routine run, and the state put back when it returns.
lj_go:
        ex      af,af'
        ld      a,d                     ;bits 15,14 -> 3,2
        rrca
        rrca
        rrca
        rrca
        xor     c
        and     $0c
        xor     c
lj_set:
        res     7,d
        res     6,d
        push    bc                      ;the state to put back
        call    lj_enter                ;(its return address: the way back)
        di
        exx
        ex      af,af'
        pop     hl                      ;L = the state before
        ld      a,c                     ;(the mode as it is now, the ROMs as they were)
        xor     l
        and     $f3
        xor     l
        ld      c,a
        out     (c),c
        ex      af,af'
        exx
        ei
        ret
lj_enter:
        push    de
        ld      c,a
        out     (c),c
        ex      af,af'
        exx
        ei
        ret

;;---------------------------------------------------------------------- far calls
;;=SIDE CALL (RST 2): the inline word: bits 0-13 the address (+&C000), bits 14-15 which ROM
;;after the foreground one. A call: back after the inline word.
hk_side_call:
        di
        ex      af,af'
        exx
        pop     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        push    hl
        jr      sc_core
;;=KL SIDE PCHL: HL = a side address.
hk_side_pchl:
        di
        push    hl
        ex      af,af'
        exx
        pop     de
sc_core:
        ld      a,d
        rlca
        rlca
        and     3
        ld      hl,fg_rom
        add     a,(hl)
        set     7,d
        set     6,d
        jr      fc_core

;;=KL FAR PCHL: HL = a routine, C = its ROM byte.
hk_far_pchl:
        di
        ex      af,af'
        ld      a,c
        push    hl
        exx
        pop     de
        jr      fc_core

;;=KL FAR ICALL: HL = the address of a far address.
hk_far_icall:
        di
        push    hl
        ex      af,af'
        exx
        pop     hl
        jr      fc_far

;;=FAR CALL (RST 3): the inline word is the address of a far address (address, ROM byte). A
;call: it comes back after the inline word. (The routine sees three words on the stack above
;its return address: its way back, the ROM and state, IY - AMSDOS counts on that shape.)
hk_far_call:
        di
        ex      af,af'
        exx
        pop     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        push    hl
        ex      de,hl
fc_far:
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      a,(hl)
;;=fc core
;(Interrupts off, the other registers in, the caller's AF in AF'.) DE = the routine, A = the
;ROM byte: &00-&FB that upper ROM, on, the lower off (and IY = a background ROM's area);
;&FC both on, &FD upper only, &FE lower only, &FF both off (no change of ROM).
fc_core:
        push    iy
        ld      hl,(cur_rom)            ;L = the ROM selected now
        ld      h,l
        ld      l,c                     ;HL: the ROM, the state
        push    hl
        ld      hl,fc_back
        push    hl
        push    de
        cp      $fc
        jr      nc,_fcc_special
        ld      (cur_rom),a
        ld      b,PORT_ROM
        out     (c),a
        ld      b,PORT_GA
        cp      16
        jr      nc,_fcc_noiy
        add     a,a
        add     a,low rom_iy
        ld      l,a
        ld      h,high rom_iy
        ld      a,(hl)
        inc     l
        ld      h,(hl)
        ld      l,a
        or      h
        jr      z,_fcc_noiy
        push    hl
        pop     iy
_fcc_noiy:
        ld      a,c
        and     $f3
        or      $04
_fcc_set:
        ld      c,a
        out     (c),c
        exx
        ex      af,af'
        ei
        ret
_fcc_special:                           ;FC 00, FD 04, FE 08, FF 0C
        add     a,a
        add     a,a
        xor     c
        and     $0c
        xor     c
        jr      _fcc_set

;;=fc back
;From a far-called routine: [the ROM and state][IY][caller]. Both put back.
fc_back:
        di
        exx
        ex      af,af'
        pop     hl                      ;L = the state, H = the ROM
        ld      a,h
        ld      (cur_rom),a
        ld      b,PORT_ROM
        out     (c),a
        ld      b,PORT_GA
        ld      a,c
        xor     l
        and     $f3
        xor     l
        ld      c,a
        out     (c),c
        ex      af,af'
        exx
        pop     iy
        ei
        ret

;;---------------------------------------------------------------------- the interrupt
;;=hk int
;Every interrupt (300 a second): the lower ROM on for int_main, then the ROM state put back.
hk_int:
        push    af
        exx
        push    bc                      ;the state before
        res     2,c
        out     (c),c
        call    int_main
        pop     hl                      ;L = the state before: its ROMs back, the rest as now
        ld      a,c
        xor     l
        and     $f3
        xor     l
        ld      c,a
        out     (c),c
        exx
        pop     af
        ei
        ret

;;=hk start
;MC START PROGRAM's last step (interrupts off): HL = the entry, C = the ROM byte: the ROMs set
;as the byte says, then the program entered with DE = the first free byte, HL = the last.
hk_start:
        ld      a,c
        cp      $fc
        jr      nc,_hs_special
        ld      (fg_rom),a
        ld      (cur_rom),a
        ld      b,PORT_ROM
        out     (c),a
        ld      a,$01                   ;(as &FD: the upper ROM only)
_hs_special:
        add     a,a
        add     a,a
        push    hl
        call    hk_rom_restore_a
        ld      de,FREE_LO
        ld      hl,FREE_HI
        ld      bc,FREE_HI + 1
        ret

HK_CODE_END:
        assert  $ <= HK_END
        ent
HK_IMAGE_END:
HK2_CODE_END    equ     HK_CODE_END
