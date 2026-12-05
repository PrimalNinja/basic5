;; basic5.asm - Locomotive BASIC 5: BASIC 1.1 (from Bread80's unassembly) split over ROMs.
;; ROM A: the foreground ROM (the core: everything a running program uses). ROM B: an
;; extension ROM (type 2) in the next ROM slot up (the line editor's tokeniser, LIST, RENUM,
;; DELETE, LOAD, SAVE, MERGE). Each ROM is its own sjasmplus module, so a routine both ROMs
;; need is assembled into each from the same source (common/), and a routine one ROM calls in
;; the other is called through a stub of the same name (far_A.asm, far_B.asm, gate.asm).
;; core/, edit/, common/, far_*.asm and rom*.asm are made by tools/split.js.
;; (c) 2026 Cyborg Unicorn Pty Ltd; BASIC 1.1 (c) 1985 Locomotive Software
;;
;; build: node tools/build.js   (sjasmplus --dirbol)

        include "include/JumpblockLow.asm"
        include "include/JumpblockMain6128.asm"
        include "include/MemoryBASIC.asm"
        include "v5mem.asm"

GATE    equ     $ff00                   ; the far-call gate: the same address in every ROM

;;---------------------------------------------------------------------------- ROM A
        module  ROMA
MYIDX   equ     0
        output  "../../build/basic5a.rom"
        org     $c000
        include "romA.asm"
        include "common/Bank.asm"
        include "common/Lines.asm"
        assert  $ <= GATE
        ds      GATE - $, $ff
        include "gate.asm"
        assert  $ <= $10000
        ds      $10000 - $, $ff
        outend
        endmodule

;;---------------------------------------------------------------------------- ROM B
        module  ROMB
MYIDX   equ     1
        output  "../../build/basic5b.rom"
        org     $c000
        defb    $02                     ; extension ROM: the firmware doesn't start it
        defb    5, 0, 0                 ; mark, version, modification
        defw    romB_names
romB_names:
        defb    0                       ; no names (an extension ROM must not be found by |name)
        include "romB.asm"
        include "common/Bank.asm"
        include "common/Lines.asm"
        assert  $ <= GATE
        ds      GATE - $, $ff
        include "gate.asm"
        assert  $ <= $10000
        ds      $10000 - $, $ff
        outend
        endmodule
