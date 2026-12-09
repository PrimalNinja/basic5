;; zgate.asm - the BASIC5X.ZOSCII ROM's way into BASIC5's own ROMs.
;; © 2026 Cyborg Unicorn Pty Ltd
;;
;; BASIC5's gate (common/gate.asm) is for its four ROMs in a row. This ROM is in any slot, so it
;; goes through the firmware's far call instead. Its stubs (z/far_abcd.asm, made by
;; tools/v5far.js) have the same shape as the others':
;;      name:   call FAR_TO_A
;;              defw ROMA.name
;; ROM A's number is in zrom_a (ROM D's key_cmd and data_rw put it there before they call this
;; ROM); the far address goes in BASIC5's 3 bytes for the extension ROM that is running
;; (ext_far). All the registers and flags go to the routine as they were and come back as it
;; left them, but for IY (the firmware's far call uses it), which this ROM's code doesn't use.
;; The addresses are those of one build of BASIC5: ZSTAMP (z/far_abcd.asm) is that build's
;; mark, kept at &C00E, and ROM D only calls a BASIC5X.ZOSCII ROM whose mark is its own.

FAR_TO_A:
        push    af
        xor     a
        jr      zfar
FAR_TO_B:
        push    af
        ld      a,1
        jr      zfar
FAR_TO_C:
        push    af
        ld      a,2
        jr      zfar
FAR_TO_D:
        push    af
        ld      a,3
zfar:                                   ;A = the ROM's place (0-3); stack: AF, the stub's pointer, return
        push    hl
        push    de
        ld      hl,zrom_a
        add     a,(hl)
        ld      (ext_far+2),a
        ld      hl,6
        add     hl,sp
        ld      e,(hl)
        inc     hl
        ld      d,(hl)                  ;DE -> the routine's address in the stub
        ex      de,hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      (ext_far),de
        pop     de
        pop     hl
        pop     af
        inc     sp                      ;(the stub's pointer goes: the return is next)
        inc     sp
        rst     $18
        defw    ext_far
        ret
