;; lowrom.asm - a lower ROM (firmware) for the Amstrad CPC 6128, written from the published
;; firmware specification: the same jumpblocks, entry conditions and documented behaviour, its
;; own code, data and font. It runs BASIC5 and AMSDOS. Also the 6128 Plus's cartridge page 0.
;; © 2026 Cyborg Unicorn Pty Ltd
;;
;; build: node tools/lrbuild.js (in lowrom/)  ->  build/lowrom.rom
;;
;; The layout:
;;   &0000-&003F  the restarts (also copied to RAM &0000-&003F, where they work the same)
;;   &0040-       the packs: kernel, machine, keys, text, editor, graphics, screen, sound,
;;                cassette, maths
;;   &3800-&3FFF  the font (characters 0-255, 8 bytes each)
;; RAM: &B100-&B8FF the firmware's variables, &B900-&BAFF the high kernel (code copied from
;; here), &BB00-&BDF7 the jumpblock and indirections. &BE40-&BE7F is left for AMSDOS, &BE80 up
;; for programs (a reset leaves it alone), the stack from &C000 down.

        include "ram.asm"
        include "inc/JumpblockLow.asm"

        output  "../build/lowrom.rom"
        org     $0000
        include "restarts.asm"
        include "kernel.asm"
        include "events.asm"
        include "machine.asm"
        include "keys.asm"
        include "text.asm"
        include "edit.asm"
        include "screen.asm"
        include "gfx.asm"
        include "sound.asm"
        include "cas.asm"
        include "mbase.asm"
        include "maths.asm"
        include "jumpblock.asm"
        include "highkern.asm"
CODE_END:
        assert  $ <= $3800
        ds      $3800 - $, $ff
        include "font.asm"
        assert  $ == $4000
        outend

        include "vars.asm"
