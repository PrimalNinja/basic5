;; restarts.asm - &0000-&003F: the restarts. The same bytes are copied to RAM at &0000, so they
;; work with the lower ROM switched off too: each goes to the high kernel (in RAM).

RESET_0:                                ;&0000 RST 0: reset (the lower ROM on, then the boot)
        ld      bc,$7f00 + GA_CFG0 + 1 + 8
        out     (c),c
        jp      boot
        assert  $ == $0008
        jp      hk_low_jump             ;&0008 RST 1: LOW JUMP
        assert  $ == $000b
        jp      hk_low_pchl             ;&000B KL LOW PCHL
        assert  $ == $000e
        push    bc                      ;&000E PCBC INSTRUCTION
        ret
        assert  $ == $0010
        jp      hk_side_call            ;&0010 RST 2: SIDE CALL
        assert  $ == $0013
        jp      hk_side_pchl            ;&0013 KL SIDE PCHL
        assert  $ == $0016
        push    de                      ;&0016 PCDE INSTRUCTION
        ret
        assert  $ == $0018
        jp      hk_far_call             ;&0018 RST 3: FAR CALL
        assert  $ == $001b
        jp      hk_far_pchl             ;&001B KL FAR PCHL
        assert  $ == $001e
        jp      (hl)                    ;&001E PCHL INSTRUCTION
        nop
        assert  $ == $0020
        jp      hk_ram_lam              ;&0020 RST 4: RAM LAM
        assert  $ == $0023
        jp      hk_far_icall            ;&0023 KL FAR ICALL
        nop
        nop
        assert  $ == $0028
        jp      hk_firm_jump            ;&0028 RST 5: FIRM JUMP
        nop
        nop
        nop
        nop
        nop
        assert  $ == $0030
        jp      hk_user_rst             ;&0030 RST 6: (in ROM) the user's restart, in RAM
        nop                             ;(the RAM copy is the user's: it starts as RET)
        nop
        nop
        nop
        nop
        assert  $ == $0038
        jp      hk_int                  ;&0038 RST 7: the interrupt
        assert  $ == $003b
        ret                             ;&003B EXT INTERRUPT: the user's (external interrupts)
        nop
        nop
        nop
        nop
        assert  $ == $0040
