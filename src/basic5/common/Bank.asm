;; Bank.asm - reading and writing the program in the second 64K (see v5mem.asm). In both ROMs.
;; A flat address's block is selected into the &4000-&7FFF window with RAM config &C4+block,
;; and main RAM is put back (&C0) straight after; only the window's 16K changes, so the
;; firmware, the stack, the screen and BASIC's own RAM stay where they are.

;;=bank map
;HL = flat address: its block goes into the window; HL = its address in the window. A corrupt.
bank_map:
        ld      a,h
        rlca
        rlca
        and     $03
        or      $c4
        push    bc
        ld      b,$7f
        out     (c),a
        pop     bc
        ld      a,h
        and     $3f
        or      $40
        ld      h,a
        ret

;;=bank unmap
;Main RAM back in the window (RAM config &C0). All registers and flags kept.
bank_unmap:
        push    bc
        ld      bc,$7fc0
        out     (c),c
        pop     bc
        ret

;;=bank peek
;A = the byte at flat HL. Other registers kept.
bank_peek:
        push    hl
        call    bank_map
        ld      a,(hl)
        call    bank_unmap
        pop     hl
        ret

;;=bank poke
;The byte at flat HL = A. All registers kept.
bank_poke:
        push    hl
        push    af
        call    bank_map
        pop     af
        ld      (hl),a
        call    bank_unmap
        pop     hl
        ret

;;=bank peek word
;DE = the word at flat HL. HL kept, A corrupt.
bank_peekw:
        call    bank_peek
        ld      e,a
        inc     hl
        call    bank_peek
        ld      d,a
        dec     hl
        ret

;;=bank poke word
;The word at flat HL = DE. All registers kept except A.
bank_pokew:
        ld      a,e
        call    bank_poke
        inc     hl
        ld      a,d
        call    bank_poke
        dec     hl
        ret

;;=bank chunk
;BC = the smaller of BC and the bytes left in flat HL's block. HL, DE kept.
bank_chunk:
        push    hl
        push    de
        ld      a,h
        and     $3f
        ld      d,a
        ld      e,l
        ld      hl,$4000
        or      a
        sbc     hl,de                   ;HL = bytes left in the block
        or      a
        sbc     hl,bc
        jr      nc,_bank_chunk_ok       ;room for all of BC
        add     hl,bc
        ld      b,h
        ld      c,l
_bank_chunk_ok:
        pop     de
        pop     hl
        ret

;;=bank get
;Copy BC bytes from flat HL to RAM DE (DE must not be in &4000-&7FFF).
;Exit: HL and DE moved on by BC, BC = 0.
bank_get:
        ld      a,b
        or      c
        ret     z
        push    bc                      ;bytes left
        call    bank_chunk
        push    bc                      ;this time
        push    hl
        call    bank_map
        ldir
        call    bank_unmap
        pop     hl
        pop     bc
        add     hl,bc
        ex      (sp),hl
        or      a
        sbc     hl,bc
        ld      b,h
        ld      c,l
        pop     hl
        jr      bank_get

;;=bank put
;Copy BC bytes from RAM HL (not in &4000-&7FFF) to flat DE.
;Exit: HL and DE moved on by BC, BC = 0.
bank_put:
        ld      a,b
        or      c
        ret     z
        push    bc                      ;bytes left
        ex      de,hl
        call    bank_chunk
        ex      de,hl
        push    bc                      ;this time
        push    de
        ex      de,hl
        call    bank_map
        ex      de,hl
        ldir
        call    bank_unmap
        pop     de
        ex      de,hl
        pop     bc
        add     hl,bc
        ex      de,hl
        ex      (sp),hl
        or      a
        sbc     hl,bc
        ld      b,h
        ld      c,l
        pop     hl
        jr      bank_put

;;=bank move
;Move BC bytes from flat HL to flat DE (they may overlap), 128 at a time through BOUNCE.
bank_move:
        ld      (mv_src),hl
        ld      (mv_dst),de
        ld      (mv_rem),bc
        ld      a,b
        or      c
        ret     z
        or      a
        sbc     hl,de
        ret     z
        jr      c,_bank_move_back
_bank_move_fwd:
        call    _bank_move_n
        ret     z
        push    bc
        ld      hl,(mv_src)
        ld      de,BOUNCE
        call    bank_get
        ld      (mv_src),hl
        pop     bc
        ld      hl,BOUNCE
        ld      de,(mv_dst)
        call    bank_put
        ld      (mv_dst),de
        jr      _bank_move_fwd

_bank_move_back:                        ;from the top end down
        ld      bc,(mv_rem)
        ld      hl,(mv_src)
        add     hl,bc
        ld      (mv_src),hl
        ld      hl,(mv_dst)
        add     hl,bc
        ld      (mv_dst),hl
_bank_move_back_loop:
        call    _bank_move_n
        ret     z
        ld      hl,(mv_src)
        or      a
        sbc     hl,bc
        ld      (mv_src),hl
        ld      hl,(mv_dst)
        or      a
        sbc     hl,bc
        ld      (mv_dst),hl
        push    bc
        ld      hl,(mv_src)
        ld      de,BOUNCE
        call    bank_get
        pop     bc
        ld      hl,BOUNCE
        ld      de,(mv_dst)
        call    bank_put
        jr      _bank_move_back_loop

_bank_move_n:                           ;BC = the smaller of what's left and BOUNCE_LEN; Z if none left
        ld      hl,(mv_rem)
        ld      a,h
        or      l
        ret     z
        ld      bc,BOUNCE_LEN
        or      a
        sbc     hl,bc
        jr      nc,_bank_move_n2
        add     hl,bc
        ld      b,h
        ld      c,l
        ld      hl,$0000
_bank_move_n2:
        ld      (mv_rem),hl
        or      1                       ;NZ
        ret

;;=bank zero
;Zero BC bytes at flat HL. HL moved on.
bank_zero:
        ld      a,b
        or      c
        ret     z
        xor     a
        call    bank_poke
        inc     hl
        dec     bc
        jr      bank_zero
