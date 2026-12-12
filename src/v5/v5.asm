;; v5.asm - BASIC5: a clean-room BASIC for the Amstrad CPC 6128 (and 6128 Plus), compatible
;; with Locomotive BASIC 1.1's programs and files: the same keywords, the same tokens, the same
;; .BAS file format and the same 5-byte reals (the firmware's maths does the arithmetic).
;; Written from the documented behaviour, the token format and the firmware's API only.
;; © 2026 Cyborg Unicorn Pty Ltd
;;
;; The program lives in the second 64K (flat addresses PBASE.., seen through the &4000 window);
;; main RAM from VARBASE to HIMEM holds the variables, arrays and strings. A line runs from a
;; copy of it in LBUF (common/lines.asm).
;;
;; ROM A (foreground, |BASIC5) and ROM B (an extension ROM in the next slot up) share the
;; same source conventions:
;;  - HL is the text pointer. A statement's routine is entered with HL after its keyword (spaces
;;    skipped) and A = the character there; it returns with HL on the byte that ends the
;;    statement (0 = end of line, 1 = ':'). The Z80 stack is reset for every statement.
;;  - An expression's value is in FAC: fac_t = its type (T_INT 2, T_STR 3, T_REAL 5), fac = the
;;    value (an integer's 2 bytes, a real's 5, or a string's length and address).
;;  - A routine in the other ROM is called through a stub of the same name (far_*.asm).
;;
;; build: node tools/build.js   (sjasmplus --dirbol)

        include "inc/JumpblockLow.asm"
        include "inc/JumpblockMain6128.asm"
        include "inc/ram.asm"
        include "inc/errors.asm"
        include "inc/zequ.asm"

GATE    equ     $ff00                   ;the far-call gate: the same address in every ROM

;;---------------------------------------------------------------------------- ROM A
        module  ROMA
MYIDX   equ     0
        output  "../../build/basic5a.rom"
        org     $c000
        include "a/main.asm"
        include "a/text.asm"
        include "a/error.asm"
        include "a/out.asm"
        include "a/num.asm"
        include "a/eval.asm"
        include "a/str.asm"
        include "a/misc.asm"
        ;UniDOS (and other disc ROMs written for BASIC 1.1) far-calls fixed addresses in the
        ;BASIC ROM: &D297 (CAT), &F56E (MEMORY) and &F763 (free a file buffer)
ROMA_CAT_GAP:
        assert  $ <= $d297
        ds      $d297 - $, $ff
        include "a/fixed_cat.asm"
        include "a/func.asm"
        include "a/var.asm"
        include "a/exec.asm"
        include "a/flow.asm"
        include "a/print.asm"
        include "a/input.asm"
        include "a/datamem.asm"         ;(the store's DATA commands: in ROM A, for room)
        include "a/gfxusing.asm"        ;(GRAPHICS USING etc: in ROM A, for room)
ROMA_LOW_END:
        assert  $ <= $f56e
        ds      $f56e - $, $ff
        include "a/fixed_mem.asm"
        include "common/prog.asm"
        assert  $ <= $f763
        ds      $f763 - $, $ff
        include "a/fixed_buf.asm"
        include "a/ramdisc.asm"         ;(the store and GRAPHICS USING: in ROM A, for room)
        include "a/far_b.asm"
ROMA_END:
        assert  $ <= GATE
        ds      GATE - $, $ff
        include "common/gate.asm"
        assert  $ <= $10000
        ds      $10000 - $, $ff
        outend
        endmodule

;;---------------------------------------------------------------------------- ROM B
        module  ROMB
MYIDX   equ     1
        output  "../../build/basic5b.rom"
        org     $c000
        defb    $02                     ;an extension ROM: the firmware doesn't start it
        defb    5, 0, 0
        defw    romB_names
        jp      romB_name_entry         ;the entry for the ROM's name (never called)
romB_names:
        defb    "BASIC5 ","B"+$80       ;its name (|HELP etc. show it; the space stops it being a |command)
        defb    0
romB_name_entry:
        ret
        include "b/tok.asm"
        include "b/edit.asm"
        include "b/files.asm"
        include "b/gfx.asm"
        include "b/sound.asm"
        include "b/moved.asm"
        include "b/type.asm"
        include "b/sprite.asm"
        include "b/far_a.asm"
        include "a/text.asm"
        include "common/prog.asm"
        include "inc/keywords.asm"
ROMB_END:
        assert  $ <= GATE
        ds      GATE - $, $ff
        include "common/gate.asm"
        assert  $ <= $10000
        ds      $10000 - $, $ff
        outend
        endmodule

;;---------------------------------------------------------------------------- ROM C
        module  ROMC
MYIDX   equ     2
        output  "../../build/basic5c.rom"
        org     $c000
        defb    $02                     ;an extension ROM (ROM B's next): BASIC5's own VDP
        defb    $5c, $05, $00           ;(KL PROBE ROM: mark &5C, version 5: ROM B looks for it)
        defw    romC_names
        jp      romC_name_entry
romC_names:
        defb    "BASIC5 ","C"+$80
        defb    0
romC_name_entry:
        ret
        include "c/vdp.asm"
        include "c/vops.asm"
        include "c/vimg.asm"
        include "c/vdraw.asm"
        include "c/tools.asm"
        include "c/slots.asm"
        include "c/time.asm"
        include "c/hist.asm"
        include "c/mode3.asm"
        include "c/far_ab.asm"
ROMC_END:
        assert  $ <= GATE
        ds      GATE - $, $ff
        include "common/gate.asm"
        assert  $ <= $10000
        ds      $10000 - $, $ff
        outend
        endmodule

;;---------------------------------------------------------------------------- ROM D
        module  ROMD
MYIDX   equ     3
        output  "../../build/basic5d.rom"
        org     $c000
        defb    $02                     ;an extension ROM (ROM C's next): ZOSCII - KEY's and DATA's network words
        defb    $5d, $05, $00           ;(KL PROBE ROM: mark &5D, version 5: ROM B looks for it)
        defw    romD_names
        jp      romD_name_entry
romD_names:
        defb    "BASIC5 ","D"+$80
        defb    0
romD_name_entry:
        ret
        ;the sound entries, at fixed addresses from &C013 (d/snd.asm)
        jp      e_queue
        jp      e_check
        jp      e_release
        jp      e_reset
        jp      x_music                 ;&C01F: MUSIC PLAY "R:name" (d/music.asm), for BASIC5X.MUSIC
        jp      x_speech                ;&C022: a new data memory entry written (d/speech.asm), for BASIC5X.SPEECH  ; <--- NEW
        include "d/zcore.asm"
        include "d/gui.asm"
        include "d/ext.asm"
        include "d/snd.asm"
        include "d/dcopy.asm"
        include "d/music.asm"
        include "d/speech.asm"          ; <--- NEW
        include "d/far_abc.asm"
ROMD_END:
        assert  $ <= GATE
        ds      GATE - $, $ff
        include "common/gate.asm"
        assert  $ <= $10000
        ds      $10000 - $, $ff
        outend
        endmodule

;;---------------------------------------------------------------------------- BASIC5X.ZOSCII
;;KEY's words and DATA READ / DATA WRITE (docs/ZOSCII.md), out of ROM D: an extension ROM for any
;;slot from 1 to 251 (docs/BASIC5X.md). It is built here, with BASIC5, because it calls BASIC5's
;;own routines by their addresses (z/zgate.asm): the two go together, build for build (ZSTAMP).
        module  ROMZ
        output  "../../build/basic5x_zoscii.rom"
        org     $c000
        defb    $02                     ;an extension ROM (the firmware leaves it alone)
        defb    $01, $00, $00
        defw    romZ_name
        jp      key_cmd                 ;&C006: KEY's words (HL at the word, A = it)
        defw    romZ_cmds               ;&C009: it has no commands of its own to look up
        jp      data_rw                 ;&C00B: DATA READ / DATA WRITE (HL at the word, A = it)
        defw    ZSTAMP                  ;&C00E: the BASIC5 build it goes with
romZ_name:
        defb    "BASIC5X.ZOSCI","I"+$80
        defb    0
romZ_cmds:
        defb    0
        include "z/zgate.asm"
        include "z/zos.asm"
        include "z/zpi.asm"
        include "z/znet.asm"
        include "z/zpinet.asm"
        include "z/far_abcd.asm"
ROMZ_END:
        assert  $ <= $10000
        ds      $10000 - $, $ff
        outend
        endmodule
