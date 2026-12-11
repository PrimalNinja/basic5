;; slots.asm - the memory (ROM C): MEMORY's map, and the memory slots.
;;
;;  MEMORY              the memory line (as at start-up), then the memory's map: a line for main
;;                      RAM's four 16K blocks, then a character for each 16K page of the banks
;;                      fitted (64 to a line: up to 4 lines with 4MB).
;;  MEMORY USING k      the memory slots: 1, 2, 4 or 8 BASIC5s (Improper argument for another
;;                      number, or once another slot has run; Data memory in use if the store has
;;                      anything in it; Memory full if there aren't 2 banks for each). The banks
;;                      (without a gap from bank 0) are shared out: each slot has n of them (a
;;                      power of 2), its program bank first, its store, then its backup bank last
;;                      (4MB in 8: 512K each, a 384K store). Slot 1 is the one running; the
;;                      store is made empty for its new size.
;;  MEMORY SWAP n[, then]   to slot n (1 up): this slot's main RAM (all 64K) goes into its backup
;;                      bank and slot n's comes back from its own; slot n goes on from where it
;;                      was swapped out (a slot that hasn't run starts afresh, at Ready). then:
;;                      0 nothing more, 1 it RUNs its program, 2 it CONTinues.
;;  MEMORY SAVE n[, v]  this slot copied over slot n (a checkpoint: MEMORY SWAP n goes on from
;;                      just after the save); v: 0 here, 1 in the copy.
;;  At a reset          the records at each slot's start say whether there are slots: then
;;                      they're kept, the slot running starts again with its program (if it's
;;                      whole), and a number held puts that slot back over it; Escape held:
;;                      nothing kept.
;;  CONTROL + 1 to k    the same as MEMORY SWAP (at Ready, or as a program runs: between its
;;                      statements). The line being typed at Ready is given up.
;; Each slot keeps its own program, variables, screen, store and BASIC5's VDP (it stops while
;; the slot is swapped out, and goes on as it comes back). Sound is held at a swap and goes on
;; when the slot comes back.

KEY_CTRL        equ     23

;;=c str
;HL = a message in this ROM (out_str is ROM A's: it would read ROM A there): it out.
c_str:
        ld      a,(gui_m)               ;MODE 3, a screen stream, nothing gathered in INBUF: straight
        cp      3                       ;to its writer (which is in this ROM, so it sees this text)
        jr      nz,_c_str_loop
        ld      a,(out_inbuf)
        or      a
        jr      nz,_c_str_loop
        ld      a,(out_stream)
        cp      8
        jp      c,m3_outz
_c_str_loop:
        ld      a,(hl)
        inc     hl
        or      a
        ret     z
        call    out_char
        jr      _c_str_loop

;BIG_SLOTS 0: on a machine with more than 512K of expansion, the memory slots are fixed at one
;for each 512K lot (start-up sets them up; MEMORY USING can't change them), and one slot never
;has more than a lot. 1: the arrangements as they were (any MEMORY USING k, a slot over
;several lots, one slot with all the memory). Set aside for now: see docs/BASIC5.md.
BIG_SLOTS       equ     0

;;=slot probe
;At start-up (from rd_boot): one slot (slot 1, 0 here); A = the store's banks (rd_probe), and
;what was found is kept for MEMORY USING and the map.
slot_probe:
        ld      a,1
        ld      (slot_k),a
        ld      (slot_used),a
        ld      a,64
        ld      (slot_n),a
        xor     a
        ld      (slot_cur),a
        ld      (slot_base),a
        ld      (slot_req),a
        ld      (slot_act),a
        ld      (slot_snd),a
        ld      a,$7f
        ld      (slot_b),a
        ld      a,$c4
        ld      (slot_c4),a
        call    rd_probe
        ld      (probe_sb),a
        push    af
        ld      a,(rd_sbanks)
        ld      (probe_sbanks),a
        ld      a,(rd_smask)
        ld      (probe_smask),a
        srl     a                       ;(bank 0's bit)
        ld      b,1                     ;the banks without a gap: 0, those of 1-7 in a row...
_spr_low:
        srl     a
        jr      nc,_spr_got
        inc     b
        jr      _spr_low
_spr_got:
        ld      a,b
        cp      8
        jr      nz,_spr_set
        pop     af                      ;...and with all of 1-7, those from 8 up
        push    af
        inc     a
_spr_set:
        ld      (ram_banks),a
        xor     a
        ld      (boot_keep),a
        call    slot_settle             ;(a keyboard scan: the keys held now; typed ones thrown away)
        ld      a,66                    ;Escape held: as after a power-off (nothing kept)
        call    hw_key
        jp      nz,_spr_cold
        call    rec_find                ;the slots' records: k, n, the slots used, the one running
        jp      nc,_spr_cold
        ld      a,(slot_k)              ;with memory slots a reset comes up in slot 1, clean. The
        dec     a                       ;others stay as they were last saved (a swap out of them, or
        jr      z,_spr_same             ;CONTROL+9): the one that was running too, if it has a save
        ld      a,(slot_cur)
        or      a
        jr      z,_spr_same
        call    slot_last               ;its backup bank's block 2 at &4000: BASIC5's variables as
        ld      a,6                     ;they were saved. A save (a swap out, MEMORY SAVE, CONTROL+9)
        call    bank_in                 ;has its stack in the stack's page; a slot come to for the
        ld      a,(slot_sp+1-$4000)     ;first time has a 0 there (slot_new)
        cp      $b0
        jr      nc,_spr_saved
                                        ;(never saved: it hasn't run, and starts afresh when come to)
        ld      a,(slot_cur)
        call    slot_bit
        cpl
        ld      hl,slot_used
        and     (hl)
        ld      (hl),a
_spr_saved:
        ld      bc,$7fc0
        out     (c),c
        xor     a
        ld      (slot_cur),a
_spr_same:
        ld      a,(slot_cur)            ;(one slot: it starts again, its program kept if it's whole)
        call    slot_set
        ld      hl,prog_tab
        ld      (hl),$c0
        inc     hl
        ld      a,(slot_c4)
        ld      b,4
_spr_tab:
        ld      (hl),a
        inc     hl
        inc     a
        djnz    _spr_tab
        ld      a,(slot_k)              ;(slots: slot 1 with no program and no second screen)
        dec     a
        jr      nz,_spr_clean
        ld      a,(slot_base)           ;(its second screen was on: block 1 isn't the program's)
        ld      e,a
        call    rec_get
        jr      nc,_spr_prog
        ld      a,(RECB+6)
        dec     a
        jr      nz,_spr_prog
        inc     a
        ld      (gfx_buf),a
        ld      hl,prog_tab+1
        ld      de,prog_tab
        ld      bc,4
        ldir
        ld      a,4
        ld      (prog_n),a
_spr_prog:
        call    prog_valid
        call    nc,hist_clear           ;(not kept: nor is the history)
        jr      nc,_spr_new
        ld      a,1
        ld      (boot_keep),a
        jr      _spr_new
_spr_clean:
        call    hist_clear
_spr_new:
        ld      a,(slot_k)
        dec     a
        jr      z,_spr_rec
        ld      a,1
        call    slot_events
        call    slot_boot_key           ;(a number held: that slot over this one; it doesn't come
        call    slot_rec                ;back)
        pop     af
        ld      a,(slot_cur)            ;A = the store's banks: this slot's
        call    slot_len
        sub     2
        jp      slot_sbanks
_spr_cold:
    if !BIG_SLOTS
        ld      a,(ram_banks)           ;over 512K: a memory slot for each port's 512K (&7F, &7E...:
        cp      10                      ;8 banks a slot), the last with the banks that are there
        jr      c,_spr_single           ;(15 banks: a slot of 8 and one of 7). 2 banks at least
        add     a,6                     ;make a slot (its program's and its backup).
        rrca
        rrca
        rrca
        and     31                      ;(the banks + 6) / 8
        cp      9
        jr      c,_spr_lots
        ld      a,8
_spr_lots:
        ld      (slot_k),a
        ld      a,1
        ld      (slot_used),a
        ld      a,8
        ld      (slot_n),a
        xor     a
        call    slot_set
        call    rec_wipe
        call    hist_clear
        ld      a,1
        call    slot_events
        call    slot_rec
        pop     af
        ld      a,6                     ;(the store: the banks between the program's and the backup)
        jp      slot_sbanks
_spr_single:
    endif
        ld      a,1                     ;one slot, nothing kept: the other slots' records go
        ld      (slot_k),a
        ld      (slot_used),a
        ld      a,64
        ld      (slot_n),a
        xor     a
        call    slot_set
        call    rec_wipe
        call    hist_clear
_spr_rec:
        call    slot_rec
        pop     af
        ret                             ;(under 16 banks: one slot with all of them, and MEMORY USING as ever)

;;=slot boot key
;(At start-up, with slots.) A number held (1 to k): if it's another slot that has run, it's
;copied over this one, all its banks, and this one goes on as that one was (it doesn't come
;back). Else nothing.
slot_boot_key:
        ld      hl,slot_keys
        ld      a,(slot_k)
        ld      b,a
        ld      c,0
_sbk_key:
        ld      a,(hl)
        push    hl
        push    bc
        call    hw_key
        pop     bc
        pop     hl
        jr      nz,_sbk_got
        inc     hl
        inc     c
        djnz    _sbk_key
        ret
_sbk_got:
        ld      a,(slot_cur)
        cp      c
        ret     z
        ld      a,c
        ld      (slot_to),a
        call    slot_bit
        ld      hl,slot_used
        and     (hl)
        ret     z                       ;(it hasn't run: nothing to put back)
        di
        ld      a,(slot_to)             ;its banks over this one's (those in use)
        call    slot_first
        ld      a,(slot_base)
        ld      d,a
        ld      c,1
        call    slot_clone
        ld      a,(slot_cur)            ;this one goes on from its backup bank (the other's now)
        exx
        ld      l,a
        exx
        call    slot_last
        call    slot_bank
        ld      ixh,b
        ld      ixl,c
        ld      a,(slot_used)
        ld      iyh,a
        ld      iyl,0
        xor     a                       ;(the drive motor is off after a reset: slot_motor)
        ex      af,af'
        jp      _sw_restore

;;=hw key
;A = a key's number: NZ if it's held, read from the keyboard itself (at start-up the firmware's
;note of the keys has no key held through the reset). BC changed.
hw_key:
        push    de
        ld      e,a
        and     7
        ld      d,a                     ;D = its bit
        ld      a,e
        rrca
        rrca
        rrca
        and     15
        or      $40
        ld      e,a                     ;E = its row (+&40: the keyboard's)
        di
        ld      bc,$f40e                ;the sound chip's register 14 (the keyboard's port)
        out     (c),c
        ld      bc,$f6c0
        out     (c),c
        ld      bc,$f600
        out     (c),c
        ld      bc,$f792                ;the PPI's port A in
        out     (c),c
        ld      b,$f6
        out     (c),e
        ld      b,$f4
        in      a,(c)                   ;the row: a 0 bit is a key held
        ld      bc,$f782
        out     (c),c
        ld      bc,$f600
        out     (c),c
        ei
        inc     d
_hk_bit:
        rrca
        dec     d
        jr      nz,_hk_bit
        ccf                             ;(C: held)
        sbc     a,a                     ;(NZ: held)
        pop     de
        ret

;;=slot self back
;(CONTROL and this slot's own number.) This slot's backup bank holds its main RAM from its last
;save to itself (MEMORY SAVE, CONTROL+9) or the last time it was left. If there is one, the
;slot goes on from there (it doesn't come back), whatever has been done since; else nothing.
slot_self_back:
        ld      a,(slot_cur)
        call    slot_last
        ld      a,6                     ;(its block 2, where BASIC5's variables are, at &4000)
        call    bank_in
        ld      a,(slot_cur-$4000)
        ld      hl,slot_cur
        cp      (hl)
        jr      nz,_ssk_no
        ld      a,(slot_k-$4000)
        ld      hl,slot_k
        cp      (hl)
        jr      nz,_ssk_no
        ld      a,(slot_sp+1-$4000)     ;(its stack as it was saved: in the stack's page)
        cp      $b0
        jr      c,_ssk_no
        call    sel_back
        call    slot_out                ;(what's here now goes: its VDP and sound stopped)
        di
        ld      a,(slot_cur)
        exx
        ld      l,a
        exx
        call    slot_last
        call    slot_bank
        ld      ixh,b
        ld      ixl,c
        ld      a,(slot_used)
        ld      iyh,a
        ld      iyl,6                   ;(6: back from a save to itself)
        xor     a
        ex      af,af'
        jp      _sw_restore
_ssk_no:
        jp      sel_back

;;=slot len
;A = a slot: A = its banks (slot_n; the last slot's may be fewer: the banks that are there).
;The other registers kept.
slot_len:
        push    de
        push    bc
        call    slot_first
        call    first_len
        pop     bc
        pop     de
        ret
;;=first len
;E = a slot's first bank: A = the slot's banks. BC changed.
first_len:
        ld      a,(slot_n)
        ld      c,a
        ld      a,(slot_k)
        dec     a
        ld      a,c
        ret     z                       ;(one slot)
        ld      a,(ram_banks)
        sub     e
        cp      c
        ret     c                       ;(fewer than a slot's are there)
        ld      a,c
        ret

;;=slot first
;A = a slot: E = its first bank (its program bank).
slot_first:
        ld      e,0
        or      a
        ret     z
        ld      b,a
        ld      a,(slot_n)
        ld      c,a
        xor     a
_sfi:
        add     a,c
        djnz    _sfi
        ld      e,a
        ret

;;=bank in
;E = a bank, A = a config (4-7: one of its pages at &4000): it in the window. BC changed.
bank_in:
        push    af
        call    slot_bank
        pop     af
        or      c
        ld      c,BANK_LO
        out     (c),a
        ret

;;=copy page
;(The interrupts off: main RAM's block 0 is the go-between.) A = a config (4-7: a page), E = a
;bank, D = another: that page of E copied over the same page of D. AF, DE kept.
copy_page:
        push    af
        push    de
        call    bank_in
        ld      hl,$4000
        ld      de,$0000
        ld      bc,$4000
        ldir
        pop     de
        pop     af
        push    af
        push    de
        ld      e,d
        call    bank_in
        ld      hl,$0000
        ld      de,$4000
        ld      bc,$4000
        ldir
        pop     de
        pop     af
        ret

;;=slot clone
;(The interrupts off: main RAM's block 0 is the go-between.) E = a slot's first bank, D =
;another's: the first slot's program bank, the pages of its store that are in use (its FAT says;
;the others are free in the copy too), and (C = 1) its backup bank, copied over the other's.
slot_clone:
        push    bc
        push    de
        ld      hl,INBUF                ;INBUF: a bit for each store page to copy
        ld      b,32
_scl_clr:
        ld      (hl),0
        inc     hl
        djnz    _scl_clr
        push    de                      ;scl_n: the banks of the smaller of the two
        call    first_len
        ld      b,a
        ld      e,d
        call    first_len
        cp      b
        jr      c,_scl_min
        ld      a,b
_scl_min:
        ld      (scl_n),a
        pop     de
        sub     3
        jr      c,_scl_go               ;(no store)
        inc     e                       ;its store's first page (the FAT): the bank after
        ld      a,4
        call    bank_in
        ld      a,(scl_n)
        sub     2
        add     a,a
        add     a,a
        ld      b,a                     ;its pages
        ld      hl,ROMA.RD_FAT
        ld      c,0
_scl_page:
        push    bc
        ld      b,16
        ld      d,0
_scl_blk:
        ld      a,(hl)
        inc     hl
        or      (hl)
        inc     hl
        jr      z,_scl_free
        ld      d,1
_scl_free:
        djnz    _scl_blk
        pop     bc
        ld      a,d
        or      a
        call    nz,_scl_mark
        inc     c
        djnz    _scl_page               ;(the window is left: no far calls here, block 0 may be
_scl_go:                                ;the go-between already, and the gate's restarts are in it)
        pop     de
        ld      a,4                     ;the program bank
_scl_prog:
        call    copy_page
        inc     a
        cp      8
        jr      c,_scl_prog
        ld      a,(scl_n)               ;the store's pages marked
        sub     2
        jr      z,_scl_back
        add     a,a
        add     a,a
        ld      b,a
        ld      c,0
_scl_st:
        push    bc
        ld      a,c
        call    _scl_test
        jr      z,_scl_st_next
        push    de
        ld      a,c                     ;(page c: bank 1 + c / 4, page c & 3)
        rrca
        rrca
        and     $3f
        inc     a
        ld      b,a
        add     a,e
        ld      e,a
        ld      a,d
        add     a,b
        ld      d,a
        ld      a,c
        and     3
        add     a,4
        call    copy_page
        pop     de
_scl_st_next:
        pop     bc
        inc     c
        djnz    _scl_st
_scl_back:
        pop     bc
        dec     c
        ret     nz                      ;(no backup bank)
        push    de                      ;the backup bank: each one's last
        ld      e,d
        call    first_len
        dec     a
        pop     de
        add     a,d
        ld      d,a
        push    de
        call    first_len
        dec     a
        pop     de
        add     a,e
        ld      e,a
        ld      a,4
_scl_bk:
        call    copy_page
        inc     a
        cp      8
        jr      c,_scl_bk
        ret
_scl_mark:                              ;C = a page: its bit set
        push    bc
        push    hl
        call    _scl_bit
        or      (hl)
        ld      (hl),a
        pop     hl
        pop     bc
        ret
_scl_test:                              ;A = a page: NZ if its bit is set
        ld      c,a
        call    _scl_bit
        and     (hl)
        ret
_scl_bit:                               ;C = a page: HL at its byte, A = its bit
        ld      a,c
        rrca
        rrca
        rrca
        and     31
        ld      hl,INBUF
        add     a,l
        ld      l,a
        jr      nc,_scb_h
        inc     h
_scb_h:
        ld      a,c
        and     7
        ld      b,a
        inc     b
        ld      a,$80
_scb_r:
        rlca
        djnz    _scb_r
        ret

;;=========================================================================== the records
;;Each slot's first bank starts with a record (8 bytes at &4000 of its first page, before its
;;first block's lines: BLK_LO): "B5", k, n, the slots used, the slot running, this slot's
;;second screen (1: GRAPHICS USING 1), a check. All but the second screen are the same in every
;;slot. At start-up they say whether the slots go on: the k for which most of the slots agree,
;;else slot 2's alone, else slot 1's with k = 1; none: as after a power-off.
RECB            equ     us_digits       ;(a record read, and the search's work: PRINT USING's)

;;=rec get
;E = a bank: RECB = the 8 bytes at its first page's start; C if they're a record.
rec_get:
        ld      a,4
        call    bank_in
        ld      hl,$4000
        ld      de,RECB
        ld      bc,8
        ldir
        call    sel_back
        ld      hl,RECB
        ld      a,(hl)
        cp      'B'
        jr      nz,_rg_no
        inc     hl
        ld      a,(hl)
        cp      '5'
        jr      nz,_rg_no
        call    rec_sum
        ld      hl,RECB+7
        cp      (hl)
        scf
        ret     z
_rg_no:
        or      a
        ret
rec_sum:                                ;A = RECB's check
        ld      hl,RECB
        ld      b,7
        ld      a,$5a
_rs:
        add     a,(hl)
        inc     hl
        djnz    _rs
        ret

;;=rec put
;A = a slot: its record written (its second screen's byte as it was there, or this slot's own).
rec_put:
        ld      (RECB+8),a
        call    slot_first
        push    de
        call    rec_get
        ld      a,0
        jr      nc,_rp_gfx
        ld      a,(RECB+6)
_rp_gfx:
        ld      (RECB+6),a
        ld      a,(RECB+8)
        ld      hl,slot_cur
        cp      (hl)
        jr      nz,_rp_fill
        ld      a,(gfx_buf)
        ld      (RECB+6),a
_rp_fill:
        ld      hl,RECB
        ld      (hl),'B'
        inc     hl
        ld      (hl),'5'
        inc     hl
        ld      a,(slot_k)
        ld      (hl),a
        inc     hl
        ld      a,(slot_n)
        ld      (hl),a
        inc     hl
        ld      a,(slot_used)
        ld      (hl),a
        inc     hl
        ld      a,(slot_cur)
        ld      (hl),a
        call    rec_sum
        ld      (RECB+7),a
        pop     de
        ld      a,4
        call    bank_in
        ld      hl,RECB
        ld      de,$4000
        ld      bc,8
        ldir
        jp      sel_back

;;=slot rec
;Every slot's record written. (This slot's only if its first page is its program's: on a
;128K machine the store can have it.) All registers kept.
slot_rec:
        push    af
        push    bc
        push    de
        push    hl
        ld      a,(slot_k)
        ld      b,a
        xor     a
_srr:
        push    bc
        push    af
        ld      hl,slot_cur
        cp      (hl)
        jr      nz,_srr_put
        ld      a,(slot_c4)
        ld      c,a
        call    mw_prog
        jr      nc,_srr_skip
_srr_put:
        pop     af
        push    af
        call    rec_put
_srr_skip:
        pop     af
        pop     bc
        inc     a
        djnz    _srr
        pop     hl
        pop     de
        pop     bc
        pop     af
        ret

;;=rec n
;A = k (2, 4, 8): A = the banks each slot would have (the banks / k, down to a power of 2), or
;0 if under 2.
rec_n:
        ld      b,a
        ld      a,(ram_banks)
_rn_div:
        srl     b
        jr      c,_rn_p2
        srl     a
        jr      _rn_div
_rn_p2:
        ld      e,a
        ld      d,1
_rn_up:
        ld      a,d
        add     a,a
        cp      e
        jr      z,_rn_ok
        jr      nc,_rn_end
_rn_ok:
        ld      d,a
        jr      _rn_up
_rn_end:
        ld      a,d
        cp      2
        ret     nc
        xor     a
        ret

;;=rec wipe
;The records at every other place a slot could start (for k = 2, 4, 8) made not records (a
;slot's but the first's).
rec_wipe:
        ld      c,2
_rw_k:
        push    bc
        ld      a,c
        call    rec_n
        pop     bc
        or      a
        jr      z,_rw_next
        ld      e,a
        ld      d,a                     ;D = n, E = the slot's first bank
        ld      b,c
        dec     b
_rw_slot:
        push    bc
        push    de
        ld      a,4
        call    bank_in
        xor     a
        ld      ($4000),a
        pop     de
        pop     bc
        ld      a,e
        add     a,d
        ld      e,a
        djnz    _rw_slot
_rw_next:
        sla     c
        ld      a,c
        cp      16
        jr      c,_rw_k
        jp      sel_back

;;=rec find
;C if the records say there are slots (or one): slot_k, slot_n, slot_used, slot_cur set.
rec_find:
        ld      c,2                     ;the k most slots agree on
_rf_cons:
        push    bc
        call    _rf_count
        pop     bc
        jr      c,_rf_set
        sla     c
        ld      a,c
        cp      16
        jr      c,_rf_cons
        ld      c,2                     ;slot 2's on its own
_rf_two:
        push    bc
        ld      a,c
        ld      (RECB+9),a
        call    rec_n
        ld      (RECB+10),a
        or      a
        jr      z,_rf_two_no
        ld      e,a
        call    _rf_match
        jr      nc,_rf_two_no
        pop     bc
        jr      _rf_set
_rf_two_no:
        pop     bc
        sla     c
        ld      a,c
        cp      16
        jr      c,_rf_two
        ld      e,0                     ;slot 1's, with one slot
        call    rec_get
        ret     nc
        ld      a,(RECB+2)
        dec     a
        jr      nz,_rf_none
        ld      a,1
        ld      (RECB+9),a
        ld      (RECB+13),a
        ld      a,64
        ld      (RECB+10),a
        xor     a
        ld      (RECB+14),a
_rf_set:
        ld      a,(RECB+9)
        ld      (slot_k),a
        ld      a,(RECB+10)
        ld      (slot_n),a
        ld      a,(RECB+13)
        ld      (slot_used),a
        ld      a,(RECB+14)
        ld      (slot_cur),a
        scf
        ret
_rf_none:
        or      a
        ret
_rf_count:                              ;C = k: C if most of its slots' records agree
        ld      a,c
        ld      (RECB+9),a
        call    rec_n
        ld      (RECB+10),a
        or      a
        ret     z
        xor     a
        ld      (RECB+11),a             ;(how many agree)
        ld      e,0
        ld      a,(RECB+9)
        ld      b,a
_rfc_slot:
        push    bc
        push    de
        call    _rf_match
        jr      nc,_rfc_no
        ld      hl,RECB+11
        inc     (hl)
_rfc_no:
        pop     de
        pop     bc
        ld      a,(RECB+10)
        add     a,e
        ld      e,a
        djnz    _rfc_slot
        ld      a,(RECB+11)             ;more than half
        add     a,a
        ld      hl,RECB+9
        cp      (hl)
        jr      z,_rfc_few
        ccf
        ret
_rfc_few:
        or      a
        ret
_rf_match:                              ;E = a slot's first bank: C if its record is one for this
        call    rec_get                 ;k (RECB+9) and n (RECB+10): its slots used and slot
        ret     nc                      ;running kept (RECB+13, +14)
        ld      a,(RECB+2)
        ld      hl,RECB+9
        cp      (hl)
        jr      nz,_rfm_no
        ld      a,(RECB+3)
        inc     hl
        cp      (hl)
        jr      nz,_rfm_no
        ld      a,(RECB+4)
        ld      (RECB+13),a
        ld      a,(RECB+5)
        ld      (RECB+14),a
        scf
        ret
_rfm_no:
        or      a
        ret

;;=prog valid
;(At start-up.) C if the program's blocks (prog_tab, prog_n) hold a whole program: each line's
;length 5 to LINE_MAX, inside its block and ending with a 0, the line numbers going up, each
;block ending in a 0 word (the end) or &FFFF (on to the next).
prog_valid:
        ld      hl,0
        ld      (RECB+16),hl            ;(the last line number)
        ld      (RECB+10),hl            ;(the lines' check: every length and number added up)
        xor     a
_pv_blk:
        ld      (RECB+18),a
        ld      hl,prog_n
        cp      (hl)
        jr      nc,_pv_no
        call    sel_blk
        call    win_lo
_pv_line:
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        dec     hl
        ld      a,d
        or      e
        jr      z,_pv_yes
        ld      a,d
        and     e
        inc     a
        jr      nz,_pv_one
        ld      a,(RECB+18)             ;&FFFF: the next block
        inc     a
        jr      _pv_blk
_pv_one:
        ld      a,d                     ;its length: 5 to LINE_MAX
        or      a
        jr      nz,_pv_len_hi
        ld      a,e
        cp      5
        jr      c,_pv_no
_pv_len_hi:
        push    hl
        ld      hl,LINE_MAX
        or      a
        sbc     hl,de
        pop     hl
        jr      c,_pv_no
        push    hl                      ;inside the block, with room for a word after it
        add     hl,de
        ex      de,hl                   ;DE = its end
        ld      hl,WIN_HI-2
        or      a
        sbc     hl,de                   ;(C: past it)
        pop     bc                      ;BC = the line
        jr      c,_pv_no
        dec     de                      ;its last byte: 0
        ld      a,(de)
        or      a
        jr      nz,_pv_no
        ld      h,b
        ld      l,c
        inc     hl
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)                  ;its number: above the last
        push    hl
        ld      hl,(RECB+16)
        or      a
        sbc     hl,de
        pop     hl
        jr      nc,_pv_no
        ld      (RECB+16),de
        ld      hl,(RECB+10)
        add     hl,de
        ld      (RECB+10),hl
        ld      h,b
        ld      l,c
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        dec     hl
        push    hl
        ld      hl,(RECB+10)
        add     hl,de
        ld      (RECB+10),hl
        pop     hl
        add     hl,de
        jr      _pv_line
_pv_yes:
        xor     a
        call    sel_blk
        scf
        ret
_pv_no:
        xor     a
        call    sel_blk
        or      a
        ret

;;=========================================================================== MEMORY SAVE
;;=MEMORY SAVE n[, v] (HL at SAVE)
;This slot, all its banks, copied over slot n (1 up): slot n is then this slot as it is now (a
;checkpoint), and a MEMORY SWAP to it goes on from here. v (a numeric variable): 0 here after
;the save, 1 in the copy when it goes on.
;With no n, or this slot's own: the slot saved to itself (its main RAM into its own backup bank,
;where a swap puts it: slot_self). A swap back to it after a reset goes on from there (v: 1 then).
mem_save:
        call    nextc
        cp      ','
        jr      z,_msv_own
        cp      2                       ;(the statement's end)
        jr      c,_msv_own
        call    eval_byte
        jr      _msv_n
_msv_own:
        ld      a,(slot_cur)
        inc     a
_msv_n:
        ld      (slot_to),a
        xor     a
        ld      (RECB+20),a             ;(1: a v)
        call    skipsp
        cp      ','
        jr      nz,_msv_end
        call    nextc
        cp      $02
        jp      c,syntax_error
        cp      $0e
        jp      nc,syntax_error
        call    get_var_ref             ;DE = its value, A = its type
        cp      T_STR
        jp      z,type_mismatch
        ld      (RECB+21),a
        ld      (RECB+22),de
        ld      a,1
        ld      (RECB+20),a
_msv_end:
        call    end_or_error
        call    slot_wr
        ld      a,(slot_to)
        or      a
        jp      z,improper
        ld      c,a
        ld      a,(slot_k)
        cp      c
        jp      c,improper
        dec     c
        ld      a,(slot_cur)
        cp      c
        jr      z,_msv_self
        call    slot_len                ;(the other can't be smaller: its store wouldn't hold this one's)
        ld      e,a
        ld      a,c
        call    slot_len
        cp      e
        jp      c,mem_full
        push    hl
        ld      hl,1                    ;v = 1 (the copy's)
        call    _msv_v
        ld      a,(slot_cur)
        push    af
        ld      a,c
        call    slot_save
        pop     af
        ld      hl,slot_cur
        cp      (hl)
        jr      nz,_msv_copy            ;(this is the copy going on: v stays 1)
        ld      hl,0
        call    _msv_v
_msv_copy:
        pop     hl
        ret
_msv_self:                              ;this slot to itself
        ld      a,(slot_k)
        dec     a
        jp      z,improper              ;(one slot: it has no backup bank)
        push    hl
        ld      hl,1
        call    _msv_v
        call    slot_self
        ld      a,(slot_res)            ;(1: it has been come back to: v stays 1)
        or      a
        jr      nz,_msv_copy
        ld      hl,0
        call    _msv_v
        jr      _msv_copy
_msv_v:                                 ;HL = v's value (if there's a v)
        ld      a,(RECB+20)
        or      a
        ret     z
        push    bc
        call    fac_set_int
        ld      a,(RECB+21)
        ld      de,(RECB+22)
        call    assign
        pop     bc
        ret

;;=slot save
;A = another slot: this slot (main RAM, then its other banks) copied over it, as a swap would
;leave it (so a swap to it goes on from here). All registers kept. In the copy, when it goes on,
;slot_cur is the other's.
slot_save:
        push    af
        push    bc
        push    de
        push    hl
        push    ix
        push    iy
        ld      (slot_to),a
        xor     a
        ld      (slot_act),a
        ld      a,(slot_to)             ;it's a slot that has run now
        call    slot_bit
        ld      hl,slot_used
        or      (hl)
        ld      (hl),a
        call    slot_out
        push    af
        ld      (slot_sp),sp
        ld      a,(slot_to)             ;its backup bank: this main RAM
        call    slot_last
        call    slot_bank
        ld      ixh,b
        ld      ixl,c
        di
        call    _sw_save
        ld      a,(slot_to)             ;this slot's other banks over its (those in use)
        call    slot_first
        ld      d,e
        ld      a,(slot_base)
        ld      e,a
        ld      c,0
        call    slot_clone
        ld      a,4                     ;block 0 back (its page 0 there is it)
        ld      hl,$4000
        ld      de,$0000
        call    _sw_copy
        ld      bc,$7fc0
        out     (c),c
        jp      _sw_back

;;=slot motor / slot spin
;The disc drive's motor and the slot that has just come in. The disc ROM keeps its note of the
;motor (AMS_MOTOR), and the time-out that turns it off, in the slot's own memory, so a slot left
;with the motor running still believes it is when it comes back, though another slot's time-out
;may have stopped it since: its next read would fail (disc missing). And a slot that never uses
;the disc would leave a motor running that the slot before had started.
;slot_motor (the interrupts off; A' = AMS_MOTOR as the slot left had it, which is how the motor
;is): the motor is made what this slot believes - on (and slot_fresh not 0 if it was off: it
;needs its second to get to speed), or off. slot_spin (the interrupts on) waits that second.
slot_motor:
        ex      af,af'
        ld      e,a
        ld      bc,$fa7e                ;(the motor's port)
        xor     a
        ld      (slot_fresh),a
        ld      a,(AMS_MOTOR)
        or      a
        jr      z,_smo_off
        ld      a,1
        out     (c),a
        ld      a,e
        or      a
        ret     nz                      ;(it was running)
        inc     a
        ld      (slot_fresh),a
        ret
_smo_off:
        ld      a,e
        or      a
        ret     z
        xor     a
        out     (c),a
        ret
slot_spin:
        ld      a,(slot_fresh)
        or      a
        ret     z
        ld      b,50
_ssp_wait:
        push    bc
        call    MC_WAIT_FLYBACK
        halt
        halt
        pop     bc
        djnz    _ssp_wait
        ret

;;=slot wr
;File already open if a file is being written here (OPENOUT, until its CLOSEOUT). A slot isn't
;left, copied or saved then: the disc ROM keeps what it has given the file in this slot's
;memory, and another slot writing to the same disc would give the same parts out again (both
;files spoilt). A file being read is no trouble, nor is the data memory (R: and S: are each
;slot's own, and nothing there is left open). AF changed.
slot_wr:
        ld      a,(file_out_open)
        or      a
        ret     z
        ld      a,E_OPEN
        jp      error

;;=slot warn
;A hot key (CONTROL + 1-9) while a file is being written: nothing happens but the border red
;for a quarter of a second, then as it was.
slot_warn:
        call    SCR_GET_BORDER
        push    bc
        ld      bc,$0606                ;(bright red)
        call    SCR_SET_BORDER
        ld      b,13
_swn_wait:
        push    bc
        call    MC_WAIT_FLYBACK
        halt
        halt
        pop     bc
        djnz    _swn_wait
        pop     bc
        call    SCR_SET_BORDER
        call    MC_WAIT_FLYBACK
        halt
        ret

;;=slot self
;This slot saved to itself: its main RAM into its own backup bank, as a swap leaves it, and the
;slot goes on. After a reset (which comes up in slot 1) a swap to it comes back to here (slot_res 1 then). All
;registers kept.
slot_self:
        push    af
        push    bc
        push    de
        push    hl
        push    ix
        push    iy
        xor     a
        ld      (slot_act),a
        ld      a,1
        ld      (slot_res),a            ;(1 in the save: it has been come back to; 0 as this goes on)
        call    slot_out
        push    af
        ld      (slot_sp),sp
        ld      a,(slot_cur)
        call    slot_last
        call    slot_bank
        ld      ixh,b
        ld      ixl,c
        di
        call    _sw_save
        ld      a,4                     ;block 0 back (its page 0 there is it)
        ld      hl,$4000
        ld      de,$0000
        call    _sw_copy
        ld      bc,$7fc0
        out     (c),c
        xor     a
        ld      (slot_res),a
        jp      _sw_back

;;=slot poll
;(do_events' end: between statements, at Ready, and in Break checks.) A hot key's swap: the
;frame flyback's note of one, or CONTROL and a key held now.
slot_poll:
        ld      a,(slot_req)
        or      a
        jr      nz,_spo_go
        ld      a,(slot_k)
        dec     a
        ret     z
        call    slot_key
        ret     nc
        inc     a
_spo_go:
        dec     a
        ld      c,a
        ld      a,(file_out_open)       ;a file being written here: the slot stays, and isn't saved
        or      a                       ;(the border red for a moment)
        jr      nz,_spo_no
        ld      a,c
        cp      8
        jr      z,_spo_self
        cp      9
        jr      z,_spo_back
        push    af
        xor     a
        ld      (slot_req),a
        call    KM_FLUSH
        pop     af
        ld      d,0
        jp      slot_swap
_spo_back:                              ;CONTROL + this slot's number: back to its save, if it has one
        xor     a                       ;(else nothing)
        ld      (slot_req),a
        call    slot_self_back

_spo_no:
        xor     a
        ld      (slot_req),a
        call    slot_warn
        jr      _spo_up                 ;(until the keys are let go: one flash a press)
_spo_self:                              ;CONTROL+9: this slot saved to itself
        xor     a
        ld      (slot_req),a
        call    slot_self
_spo_up:                                ;(until the keys are let go: one save a press, and none
        call    slot_key                ;straight after coming back to one)
        jr      c,_spo_up
        jp      KM_FLUSH

;;=slot hot
;The frame flyback (asynchronous: it runs when the interrupt finds BASIC5 running, not the
;firmware): CONTROL and 1 to k (another slot) kicks the synchronous event, and slot_poll swaps
;once it's done. (At Ready, CONTROL with 1-8 is Escape: the line editor ends, and slot_poll
;finds the keys held.)
slot_hot:
        ld      a,(slot_req)
        or      a
        ret     nz
        call    slot_key
        ret     nc
        inc     a
        ld      (slot_req),a
        ld      hl,slot_sy
        jp      KL_EVENT

;;=slot key
;C if CONTROL and one of 1 to k are held: A = that slot (0 up), or 9 for this slot's own number
;(back to its save). CONTROL and 9 (this slot saved to itself): C, A = 8.
slot_key:
        ld      a,KEY_CTRL
        call    KM_TEST_KEY
        ret     z                       ;(NC)
        ld      a,33
        call    KM_TEST_KEY
        ld      a,8
        scf
        ret     nz
        ld      hl,slot_keys
        ld      a,(slot_k)
        ld      b,a
        ld      c,0
_sk_key:
        ld      a,(hl)
        push    hl
        push    bc
        call    KM_TEST_KEY
        pop     bc
        pop     hl
        jr      nz,_sk_got
        inc     hl
        inc     c
        djnz    _sk_key
        or      a
        ret
_sk_got:
        ld      a,(slot_cur)
        cp      c
        ld      a,c
        scf
        ret     nz
        ld      a,9                     ;(this one: back to its save)
        ret
slot_kick:                              ;(the synchronous event: nothing of its own)
        ret
slot_keys:
        defb    64,65,57,56,49,48,41,40 ;the keys 1-8

;;=slot ctl set
;With memory slots: CONTROL with the keys 1 to k gives B (&FC Escape; the line editor's token at
;Ready: hist.asm).
slot_ctl_set:
        ld      a,(slot_k)
        dec     a
        ret     z
        inc     a
        ld      c,a
        ld      hl,slot_keys
_scs_key:
        ld      a,(hl)
        push    hl
        push    bc
        call    KM_SET_CONTROL
        pop     bc
        pop     hl
        inc     hl
        dec     c
        jr      nz,_scs_key
        ld      a,33                    ;(and 9: the slot saved to itself)
        jp      KM_SET_CONTROL

;;=slot blank
;(Before the swap's copy.) At the frame flyback every pen is given the border's colour, and the
;interrupts go off: the copy, and the other slot's mode and screen being set, aren't seen. The
;slot coming in sets its inks (slot_hw; a new slot's SCR RESET), and the firmware puts them out
;at the next flyback: its picture appears whole. IX IY kept.
slot_blank:
        call    SCR_GET_BORDER          ;B = its colour (0-26)
        ld      a,b
        cp      27
        jr      c,_sbl_ok
        xor     a
_sbl_ok:
        add     a,low _sbl_hw
        ld      l,a
        ld      a,high _sbl_hw
        adc     a,0
        ld      h,a
        ld      e,(hl)
        call    MC_WAIT_FLYBACK
        di
        ld      bc,$7f00
        xor     a
_sbl_pen:
        out     (c),a                   ;the pen...
        out     (c),e                   ;...its colour
        inc     a
        cp      16
        jr      c,_sbl_pen
        ret
_sbl_hw:                                ;the 27 colours as the gate array has them
        defb    $54,$44,$55,$5c,$58,$5d,$4c,$45,$4d,$56,$46,$57,$5e,$40
        defb    $5f,$4e,$47,$4f,$52,$42,$53,$5a,$59,$5b,$4a,$43,$4b

;;=slot events
;The hot keys on (A not 0) or off. On: CONTROL with 1 to k is Escape (so the line editor ends:
;their translations are kept in slot_ctl, and put back when they go off).
slot_events:
        push    af
        ld      (slot_to),a
        ld      hl,slot_ctl
        ld      de,slot_keys
        ld      bc,$0800                ;B = 8, C = the key (0 up)
_sev_key:
        push    bc
        push    de
        push    hl
        ld      a,(de)
        call    KM_GET_CONTROL          ;A = its translation now
        pop     hl
        pop     de
        cp      $fc
        jr      z,_sev_had
        ld      (hl),a                  ;(kept: it isn't ours)
_sev_had:
        pop     bc
        push    bc
        ld      a,(slot_to)
        or      a
        ld      b,(hl)                  ;off: as it was
        jr      z,_sev_set
        ld      a,(slot_k)
        dec     a
        cp      c
        jr      c,_sev_set              ;(past k: as it was)
        ld      b,$fc                   ;(Escape: the line editor ends)
_sev_set:
        ld      a,(de)
        push    de
        push    hl
        call    KM_SET_CONTROL
        pop     hl
        pop     de
        pop     bc
        inc     hl
        inc     de
        inc     c
        djnz    _sev_key
        ld      a,33                    ;and CONTROL with 9
        call    KM_GET_CONTROL
        cp      $fc
        jr      z,_sev_9
        ld      (slot_ctl9),a
_sev_9:
        ld      a,(slot_to)
        or      a
        ld      b,$fc
        jr      nz,_sev_9set
        ld      a,(slot_ctl9)
        ld      b,a
_sev_9set:
        ld      a,33
        call    KM_SET_CONTROL
        ld      hl,slot_ff
        call    KL_DEL_FRAME_FLY
        ld      hl,slot_sy
        call    KL_DEL_SYNCHRONOUS
        pop     af
        or      a
        ret     z
        call    KL_CURR_SELECTION
        ld      c,a
        ld      b,%00000010             ;synchronous, priority 1, a far address (this ROM)
        ld      hl,slot_sy
        ld      de,slot_kick
        call    KL_INIT_EVENT
        call    KL_CURR_SELECTION
        ld      c,a
        ld      b,%01000000             ;asynchronous, a far address
        ld      hl,slot_ff
        ld      de,slot_hot
        jp      KL_NEW_FRAME_FLY

;;=slot bank
;E = a bank (0-63): B = its port (&7F - E / 8), C = &C0 + 8 x (E & 7) (a config: add 0-7).
slot_bank:
        ld      a,e
        rrca
        rrca
        rrca
        and     7
        ld      b,a
        ld      a,$7f
        sub     b
        ld      b,a
        ld      a,e
        and     7
        add     a,a
        add     a,a
        add     a,a
        or      $c0
        ld      c,a
        ret

;;=slot set
;A = a slot: it's this one (slot_cur, slot_base, slot_b, slot_c4).
slot_set:
        ld      (slot_cur),a
        ld      b,a
        xor     a
        ld      hl,slot_n
        inc     b
        jr      _sst_next
_sst_add:
        add     a,(hl)
_sst_next:
        djnz    _sst_add
        ld      (slot_base),a
        ld      e,a
        call    slot_bank
        ld      a,b
        ld      (slot_b),a
        ld      a,c
        or      4
        ld      (slot_c4),a
        ret

;;=slot last
;A = a slot: E = its last bank (its backup).
slot_last:
        push    bc
        call    slot_first
        call    first_len
        dec     a
        add     a,e
        ld      e,a
        pop     bc
        ret

;;=slot sbanks
;A = the store's banks (with slots: banks 1 up of the slot's): rd_sbanks (7 at most) and
;rd_smask (bits 1 up). A kept.
slot_sbanks:
        push    af
        cp      8
        jr      c,_ssb_n
        ld      a,7
_ssb_n:
        ld      (rd_sbanks),a
        ld      b,a
        ld      c,0
        or      a
        jr      z,_ssb_set
_ssb_bit:
        sla     c
        set     1,c
        djnz    _ssb_bit
_ssb_set:
        ld      a,c
        ld      (rd_smask),a
        pop     af
        ret

;;=slot store
;A = the store's banks (rd_smask, rd_sbanks set): an empty store on them with an R: drive and
;no S: (GRAPHICS USING 0,0,1); none if A is 0.
slot_store:
        add     a,a
        add     a,a
        ld      (rd_big),a
        ld      (rd_pages),a
        ld      b,a
        xor     a
        ld      (rd_mini),a
        ld      (gu_s),a
        ld      (rd_ron),a
        ld      (gu_r),a
        ld      a,b
        or      a
        ret     z
        ld      a,1
        ld      (rd_ron),a
        ld      (gu_r),a
        ld      a,16
        ld      (rd_sys),a
        ld      hl,ROMA.RD_DIR
        ld      (rd_dir),hl
        xor     a
        ld      (rd_dirn),a
        ld      a,3
        ld      (rd_sp0),a
        ld      a,(rd_sbanks)
        add     a,a
        add     a,a
        ld      (rd_slim),a
        call    rd_format
        jp      sel_back

;;=slot store empty
;Data memory in use if the store has an entry (on R: or S:).
slot_store_empty:
        ld      a,(rd_pages)
        or      a
        ret     z
        xor     a
        call    rd_sel
        ld      hl,(rd_dir)
        ld      a,(rd_dirn)
        ld      b,a
        ld      de,32
_sse_entry:
        ld      a,(hl)
        or      a
        jr      nz,_sse_used
        add     hl,de
        djnz    _sse_entry
        jp      sel_back
_sse_used:
        call    sel_back
        ld      a,E_DATA_INUSE
        jp      error

;;=========================================================================== MEMORY USING
;;=MEMORY USING k (HL at USING)
mem_using:
        call    nextc
        call    eval_byte
        push    hl
        ld      c,a
        cp      1
        jr      z,_mu_k
        cp      2
        jr      z,_mu_k
        cp      4
        jr      z,_mu_k
        cp      8
        jp      nz,improper
_mu_k:
        ld      a,(slot_k)
        cp      c
        jr      z,_mu_done              ;(as it is)
    if !BIG_SLOTS
        ld      a,(ram_banks)           ;with a slot for each port (start-up) they are fixed
        cp      10
        jp      nc,improper
    endif
        ld      a,(slot_used)           ;(only this slot, slot 1, has run)
        dec     a
        jp      nz,improper
        push    bc
        call    slot_store_empty
        pop     bc
        ld      a,c
        dec     a
        jr      z,_mu_one
        ld      a,(ram_banks)           ;n: the banks / k, down to a power of 2
        ld      b,c
_mu_div:
        srl     b
        jr      c,_mu_p2
        srl     a
        jr      _mu_div
_mu_p2:
        ld      e,a
        ld      d,1
_mu_p2_up:
        ld      a,d
        add     a,a
        cp      e
        jr      z,_mu_p2_ok
        jr      nc,_mu_p2_end
_mu_p2_ok:
        ld      d,a
        jr      _mu_p2_up
_mu_p2_end:
        ld      a,d
        cp      2
        jp      c,mem_full
        ld      a,c
        ld      (slot_k),a
        ld      a,d
        ld      (slot_n),a
        sub     2                       ;the store: the banks between the program's and the backup
        call    slot_sbanks
        call    slot_store
        ld      a,1
        call    slot_events
        jr      _mu_rec
_mu_one:                                ;one: all the memory, as at start-up
        ld      a,1
        ld      (slot_k),a
        ld      a,64
        ld      (slot_n),a
        ld      a,(probe_smask)
        ld      (rd_smask),a
        ld      a,(probe_sbanks)
        ld      (rd_sbanks),a
        ld      a,(probe_sb)
        call    slot_store
        xor     a
        call    slot_events
_mu_rec:
        call    rec_wipe                ;(no slot's record but this one's, and those of the new k)
        call    slot_rec
_mu_done:
        pop     hl
        ret

;;=========================================================================== MEMORY NEW
;;=MEMORY NEW (HL at NEW)
;Back to one memory slot with all the memory, as at start-up: the other slots are forgotten
;(their programs and screens with them) and the data memory is emptied. This slot's program
;and variables stay. Only from slot 1 (Improper argument in another). MEMORY USING works again
;after it.
mem_new:
        call    nextc
        call    end_or_error
        push    hl
        ld      a,(slot_cur)
        or      a
        jp      nz,improper
        call    vdp_close_if            ;(its table and images are in the data memory)
        ld      a,1
        ld      (slot_used),a
        jp      _mu_one

;;=========================================================================== MEMORY CLEAR
;;=MEMORY CLEAR n (HL at CLEAR)
;Slot n (1 up, another than this one) is as if it had never run: when it's next come to it
;starts afresh (no program, no variables, its data memory empty). Improper argument for this
;slot itself or a slot there isn't.
mem_clear:
        call    nextc
        call    eval_byte
        push    af
        call    end_or_error
        pop     af
        or      a
        jp      z,improper
        ld      c,a
        ld      a,(slot_k)
        cp      c
        jp      c,improper
        dec     c
        ld      a,(slot_cur)
        cp      c
        jp      z,improper
        push    hl
        ld      a,c
        call    slot_bit
        cpl
        ld      hl,slot_used
        and     (hl)
        ld      (hl),a
        call    slot_rec
        pop     hl
        ret

;;=========================================================================== MEMORY COPY
;;=MEMORY COPY source,destination (HL after COPY)
;A whole memory slot copied over another, from any slot: its program bank, the pages of its store
;that are in use, and its main RAM (its backup bank: the slot as it was last saved or left).
;The source has to have run; the destination can't be smaller (Memory full). From this slot it
;is MEMORY SAVE destination. To this slot: this slot goes on as the source was left.
;Between two others main RAM's block 0 carries the pages: it is kept in the last page of the
;destination's backup bank meanwhile, and changed places with that page's own bytes at the end.
mem_copy:
        call    eval_byte
        push    af
        call    skipsp
        cp      ','
        jp      nz,syntax_error
        call    nextc
        call    eval_byte
        ld      c,a
        pop     af
        ld      b,a
        push    bc
        call    end_or_error
        call    slot_wr
        pop     bc
        ld      a,b
        or      a
        jp      z,improper
        ld      a,c
        or      a
        jp      z,improper
        ld      a,(slot_k)
        cp      b
        jp      c,improper
        cp      c
        jp      c,improper
        dec     b
        dec     c
        ld      a,b
        cp      c
        jp      z,improper
        ld      a,(slot_cur)
        cp      b
        jr      nz,_mcp_other
        ld      a,c                     ;from this slot: MEMORY SAVE destination
        inc     a
        ld      (slot_to),a
        xor     a
        ld      (RECB+20),a
        jp      _msv_end
_mcp_other:
        push    bc
        ld      a,b                     ;the source has run?
        call    slot_bit
        pop     bc
        ld      e,a
        ld      a,(slot_used)
        and     e
        jp      z,improper
        ld      a,c                     ;the destination as big?
        call    slot_len
        ld      e,a
        ld      a,b
        call    slot_len
        ld      d,a
        ld      a,e
        cp      d
        jp      c,mem_full
        ld      a,b
        ld      (INBUF+44),a
        ld      a,c
        ld      (INBUF+45),a
        ld      a,(slot_cur)
        cp      c
        jp      z,_mcp_here
        push    hl
        ld      a,b                     ;INBUF+40: the source's first bank, its last, the
        call    slot_first              ;destination's first, its last
        ld      a,e
        ld      (INBUF+40),a
        ld      a,(INBUF+44)
        call    slot_last
        ld      a,e
        ld      (INBUF+41),a
        ld      a,(INBUF+45)
        call    slot_first
        ld      a,e
        ld      (INBUF+42),a
        ld      a,(INBUF+45)
        call    slot_last
        ld      a,e
        ld      (INBUF+43),a
        ld      a,(INBUF+45)            ;the destination has run now
        call    slot_bit
        ld      hl,slot_used
        or      (hl)
        ld      (hl),a
        call    KL_L_ROM_DISABLE
        push    af
        di
        ld      a,(INBUF+43)            ;block 0 kept in the destination's backup bank, page 3
        ld      e,a
        ld      a,7
        call    bank_in
        ld      hl,$0000
        ld      de,$4000
        ld      bc,$4000
        ldir
        ld      a,(INBUF+40)            ;the program bank and the store's pages in use
        ld      e,a
        ld      a,(INBUF+42)
        ld      d,a
        ld      c,0
        call    slot_clone
        ld      a,(INBUF+41)            ;the backup bank: pages 0 to 2
        ld      e,a
        ld      a,(INBUF+43)
        ld      d,a
        ld      a,4
        call    copy_page
        inc     a
        call    copy_page
        inc     a
        call    copy_page
        ld      a,7                     ;its page 3 into block 0, then block 0 and the
        call    bank_in                 ;destination's page 3 (block 0 as it was) change places
        ld      hl,$4000
        ld      de,$0000
        ld      bc,$4000
        ldir
        ld      a,(INBUF+43)
        ld      e,a
        ld      a,7
        call    bank_in
        ld      hl,$0000
        ld      de,$4000
_mcp_x:
        ld      a,(de)
        ld      c,(hl)
        ld      (hl),a
        ld      a,c
        ld      (de),a
        inc     de
        inc     hl
        ld      a,h
        cp      $40
        jr      nz,_mcp_x
        ld      bc,$7fc0
        out     (c),c
        pop     af
        call    KL_ROM_RESTORE
        ei
        call    slot_rec
        pop     hl
        ret
_mcp_here:                              ;over this slot: it goes on as the source was left
        ld      a,b
        ld      (slot_to),a
        call    slot_out
        call    slot_blank              ;(the interrupts off)
        ld      a,(AMS_MOTOR)
        ex      af,af'
        ld      a,(slot_to)
        call    slot_first
        ld      a,(slot_base)
        ld      d,a
        ld      c,1
        call    slot_clone
        ld      a,(slot_cur)
        exx
        ld      l,a
        exx
        call    slot_last
        call    slot_bank
        ld      ixh,b
        ld      ixl,c
        ld      a,(slot_used)
        ld      iyh,a
        ld      iyl,0
        jp      _sw_restore

;;=========================================================================== MEMORY SWAP
;;=MEMORY SWAP n[, then] (HL at SWAP)
mem_swap:
        call    nextc
        call    eval_byte
        ld      (slot_to),a
        xor     a
        ld      (slot_act),a
        call    skipsp
        cp      ','
        jr      nz,_msw_end
        call    nextc
        call    eval_byte
        cp      3
        jp      nc,improper
        ld      (slot_act),a
_msw_end:
        call    end_or_error
        call    slot_wr
        ld      a,(slot_to)
        or      a
        jp      z,improper
        ld      c,a
        ld      a,(slot_k)
        cp      c
        jp      c,improper
        ld      a,(slot_act)
        ld      d,a
        ld      a,c
        dec     a
        ld      c,a
        ld      a,(slot_cur)
        cp      c
        ret     z                       ;(this one)
        ld      a,c
        push    hl
        call    slot_swap
        pop     hl
        ret

;;=slot swap
;A = another slot (0 up), D = what it does then (0 nothing, 1 RUN, 2 CONT). This slot's main
;RAM goes into its backup bank and the other's comes back from its own (a slot that hasn't run
;starts afresh): the other goes on from its own swap. All registers kept (as they were in the
;other: its swap comes back).
slot_swap:
        push    af
        push    bc
        push    de
        push    hl
        push    ix
        push    iy
        ld      (slot_to),a
        ld      a,d
        ld      (slot_act),a
        call    slot_out                ;(the VDP stopped, the sound held, the stack noted)
        push    af
        ld      (slot_sp),sp            ;(the stack as it comes back)
        ld      a,(slot_to)             ;its bit: has it run?
        call    slot_bit
        ld      c,a
        ld      a,(slot_used)
        ld      b,a
        and     c
        ld      (slot_fresh),a
        ld      a,b
        or      c
        ld      iyh,a                   ;IY: carried over (the slots used, what it does then)
        ld      a,(slot_act)
        ld      iyl,a
        ld      a,(slot_cur)            ;this slot's backup bank
        call    slot_last
        call    slot_bank
        ld      ixh,b
        ld      ixl,c
        call    _sw_hid
        jr      nz,_sw_seen
        call    TXT_GET_CURSOR          ;a hidden one: the load's error rides back in H' (with
        ld      a,(DERR)                ;DERR in D' and the cursor's row in E': the disc ROM may
        ld      h,a                     ;have said what was wrong); the picture (block 3) and
        ld      a,(slot_err)            ;the display stay as they are
        push    hl
        di                              ;(off before the EXX: an interrupt between the two finds the main
        exx                             ;registers where the firmware keeps BC' for itself, and the machine
        pop     de                      ;resets)
        ld      h,a
        exx
        ld      a,(AMS_MOTOR)           ;(the drive motor as this slot's disc ROM has it: slot_motor)
        ex      af,af'
        call    _sw_s012
        jr      _sw_saved
_sw_seen:
        call    slot_blank              ;(the screen blanked at the flyback; the interrupts off)
        ld      a,(AMS_MOTOR)
        ex      af,af'
        call    _sw_save
_sw_saved:
        ld      a,(slot_fresh)
        or      a
        jp      z,slot_new              ;(it hasn't run: it starts now)
        ld      a,(slot_to)             ;its backup bank
        exx
        ld      l,a                     ;(L': the slot it is)
        exx
        call    slot_last
        call    slot_bank
        ld      ixh,b
        ld      ixl,c
;;=sw restore
;(The interrupts off.) IX = a backup bank: main RAM back from it, and the slot it was saved from
;goes on as slot L' (a copy saved over another slot, or put back at start-up, is fixed to be
;the slot it's in now); IY = carried over (IYH the slots used, IYL what it does then).
_sw_restore:
        call    _sw_hid                 ;(a hidden swap: block 3 stays)
        jr      z,_swr_012
        ld      a,7                     ;blocks 3 and 1 through block 0, then 2 (the stack's: none
        ld      hl,$4000                ;used after) and 0
        ld      de,$0000
        call    _sw_copy
        ld      a,3
        ld      hl,$0000
        ld      de,$4000
        call    _sw_copy
_swr_012:
        ld      a,5
        ld      hl,$4000
        ld      de,$0000
        call    _sw_copy
        xor     a
        ld      hl,$0000
        ld      de,$4000
        call    _sw_copy
        ld      a,ixl
        or      6
        ld      c,BANK_LO
        ld      b,ixh
        out     (c),a
        ld      hl,$4000
        ld      de,$8000
        ld      bc,$4000
        ldir
        ld      a,ixl
        or      4
        ld      c,BANK_LO
        ld      b,ixh
        out     (c),a
        ld      hl,$4000
        ld      de,$0000
        ld      bc,$4000
        ldir
        ld      bc,$7fc0
        out     (c),c
        ld      sp,(slot_sp)            ;(the other's: its own swap comes back from here)
        ld      a,iyh
        ld      (slot_used),a
        ld      a,iyl
        ld      (slot_act),a
        and     15
        cp      5                       ;(back from a hidden load: its error)
        jr      nz,_swr_fix
        exx
        ld      a,e                     ;(the row)
        ld      (slot_to),a
        ld      a,h
        ld      (slot_err),a
        or      a
        jr      z,_swr_noerr
        ld      a,d                     ;(DERR as the load left it)
        ld      (DERR),a
_swr_noerr:
        exx
_swr_fix:
        exx
        ld      a,l
        exx
        call    slot_fix
        ld      a,(slot_act)
        and     15
        cp      4                       ;(4: a hidden load here: the hardware stays the other's)
        call    nz,slot_hw
        call    slot_motor
_sw_back:                               ;(this slot going on)
        pop     af
        call    KL_ROM_RESTORE
        ei
        call    slot_spin
        ld      a,(slot_act)
        and     15
        cp      4
        jr      nz,_swb_seen
        call    slot_rec                ;(a hidden load: no sound, no VDP)
        call    sel_back
        jr      _swb_pops
_swb_seen:
        call    slot_settle
        call    slot_rec
        ld      hl,(snd_base)           ;(chips 1-3: d/snd.asm)
        ld      a,h
        or      l
        call    nz,snd_swap_in
        ld      a,(slot_snd)
        or      a
        call    nz,SOUND_CONTINUE
        call    sel_back
        call    slot_vdp_on
_swb_pops:
        pop     iy
        pop     ix
        pop     hl
        pop     de
        pop     bc
        ld      a,(slot_act)
        or      a
        jr      nz,_sw_act
        pop     af
        ret
_sw_hid:                                ;Z: IYL says a hidden swap (4 there, 5 back). A changed.
        ld      a,iyl
        and     14
        cp      4
        ret
_sw_act:                                ;RUN, CONT, RUN "file", or a hidden load's and a save's
        ld      c,a
        pop     af
        xor     a
        ld      (slot_act),a
        ld      a,c
        and     15
        cp      3
        ld      a,c
        jr      z,slot_runname
        and     15
        cp      5                       ;(back from a hidden load: run_slot goes on)
        ret     z
        ld      b,0
        cp      4
        jp      z,slot_hload
        cp      6
        jr      nz,_sw_runs
        ld      a,1                     ;(back at a save to itself: the keys are held
        ld      (slot_res),a            ;still, and aren't to be typed)
        push    bc
        push    hl
        call    _spo_up
        pop     hl
        pop     bc
        ret
_sw_runs:
        xor     a
        ld      (TOKBUF),a
        ld      hl,TOKBUF
        dec     c
        jp      z,cmd_run
        jp      cmd_cont

;;=slot runname
;A = 3 + 16 x (a slot + 1): the file that slot named (RUN "file",n: its name, in quotes, is in
;its SPILLBUF, in its backup bank's page 0 now) is run here.
slot_runname:
        rrca
        rrca
        rrca
        rrca
        and     15
        dec     a
        call    slot_last
        call    slot_bank
        ld      a,c
        or      4
        ld      c,BANK_LO
        out     (c),a
        ld      hl,$4000 + SPILLBUF
_srn_copy:
        ld      de,TOKBUF
        ld      bc,24
        ldir
        call    sel_back
        ld      hl,TOKBUF
        ld      a,'"'
        jp      cmd_run

;;=RUN "file", n[, how] (HL at the comma; the name is in FNAME_BUF, B = its length)
;Memory slot n runs the file: it's loaded there in place of what the slot had. This slot stops
;here, as at MEMORY SWAP, and goes on from the next statement when it's swapped back to.
;how 1: the file is loaded into slot n now, but this slot stays (its picture too) and goes
;straight on; slot n runs the program when it's next come to. how 2: the same, only if slot n
;hasn't run yet (else nothing). An error in the load is this statement's. Not for this slot
;itself, nor after GRAPHICS START (Improper argument).
run_slot:
        push    bc
        call    nextc
        call    eval_byte
        ld      (slot_to),a
        xor     a
        ld      (slot_res),a
        call    skipsp
        cp      ','
        jr      nz,_rsl_end
        call    nextc
        call    eval_byte
        cp      3
        jp      nc,improper
        ld      (slot_res),a
_rsl_end:
        call    end_or_error
        call    slot_wr
        pop     bc
        ld      a,(slot_to)
        ld      c,a
        or      a
        jp      z,improper
        ld      a,(slot_k)
        cp      c
        jp      c,improper
        push    hl
        ld      hl,SPILLBUF             ;"name" and its end, as RUN reads it
        ld      (hl),'"'
        inc     hl
        ld      de,FNAME_BUF
        ld      a,b
        or      a
        jr      z,_rsl_quote
_rsl_char:
        ld      a,(de)
        ld      (hl),a
        inc     hl
        inc     de
        djnz    _rsl_char
_rsl_quote:
        ld      (hl),'"'
        inc     hl
        ld      (hl),0
        pop     hl
        dec     c
        ld      a,(slot_res)
        or      a
        jr      nz,_rsl_load
        ld      a,(slot_cur)
        cp      c
        jr      z,_rsl_here
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        add     a,$13                   ;3, and this slot + 1 in the top four bits
        ld      d,a
        ld      a,c
        push    hl
        call    slot_swap
        pop     hl
        ret
_rsl_here:                              ;this slot: RUN "file"
        ld      hl,SPILLBUF
        jp      _srn_copy
_rsl_load:                              ;A = how (1, 2): loaded there, this slot staying
        ld      e,a
        ld      a,(slot_cur)
        cp      c
        jp      z,improper
        ld      a,(gfx_draw)
        or      a
        jp      nz,improper
        ld      a,e
        cp      2
        jr      nz,_rsl_do
        ld      a,c                     ;(2: only a slot that hasn't run)
        push    bc
        call    slot_bit
        pop     bc
        ld      e,a
        ld      a,(slot_used)
        and     e
        ret     nz
_rsl_do:
        xor     a
        ld      (slot_err),a
        ld      a,(slot_cur)
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        add     a,$14                   ;4, and this slot + 1 in the top four bits
        ld      d,a
        ld      a,c
        push    hl
        call    slot_swap
        pop     hl
        ld      a,(slot_err)
        or      a
        ret     z
        ld      a,(slot_to)             ;(the cursor under what the disc ROM showed)
        ld      l,a
        ld      h,1
        call    TXT_SET_CURSOR
        ld      a,(slot_err)
        jp      error
_sw_save:                               ;(the interrupts off) main RAM into bank IX: block 0 to
        call    _sw_s012                ;its page 0 first (then block 0 is free for the rest),
        ld      a,3                     ;block 2 to page 2, block 1 to page 1 and block 3 to page 3
        ld      hl,$4000                ;through block 0 (config 3: block 3 at &4000)
        ld      de,$0000
        call    _sw_copy
        ld      a,7
        ld      hl,$0000
        ld      de,$4000
        jr      _sw_copy
_sw_s012:                               ;(blocks 0, 2 and 1: a hidden swap leaves the picture)
        ld      a,4
        ld      hl,$0000
        ld      de,$4000
        call    _sw_copy
        ld      a,6
        ld      hl,$8000
        ld      de,$4000
        call    _sw_copy
        xor     a
        ld      hl,$4000
        ld      de,$0000
        call    _sw_copy
        ld      a,5
        ld      hl,$0000
        ld      de,$4000
_sw_copy:                               ;A = a config (0-7) of bank IX: HL to DE, 16K
        or      ixl
        ld      c,BANK_LO
        ld      b,ixh
        out     (c),a
        ld      bc,$4000
        ldir
        ret

;;=slot out
;(Before this slot's main RAM is saved.) Its VDP stopped, its sound held (slot_snd), the lower
;ROM off: A = how it was (for KL ROM RESTORE as it goes on).
slot_out:
        call    slot_vdp_off
        ld      hl,(snd_base)           ;(chips 1-3 silent: d/snd.asm)
        ld      a,h
        or      l
        call    nz,snd_swap_out
        call    SOUND_HOLD              ;C: it was playing
        ld      a,0
        rla
        ld      (slot_snd),a
        jp      KL_L_ROM_DISABLE

;;=slot bit
;A = a slot: A = its bit.
slot_bit:
        ld      b,a
        inc     b
        ld      a,$80
_sbt:
        rlca
        djnz    _sbt
        ret

;;=slot fix
;A = the slot main RAM has just come back in. If it was saved from another (a copy: MEMORY SAVE,
;or put back at start-up) it's made this one's: slot_cur and its banks, the program's blocks in
;this slot's bank; with slots of under 8 banks its VDP is closed (its pages were the other's).
slot_fix:
        ld      hl,slot_cur
        cp      (hl)
        ret     z
        push    af
        ld      a,(slot_c4)
        ld      c,a
        pop     af
        push    bc
        call    slot_set
        pop     bc
        ld      a,(slot_c4)
        sub     c
        ld      c,a                     ;C = the move
        ld      hl,prog_tab
        ld      b,5
_sfx_tab:
        ld      a,(hl)
        cp      $c0
        jr      z,_sfx_next
        add     a,c
        ld      (hl),a
_sfx_next:
        inc     hl
        djnz    _sfx_tab
        xor     a
        ld      (ld_cfg),a
        ld      a,(slot_n)
        cp      8
        ret     nc
        xor     a
        ld      (vdp_kind),a
        ret

;;=slot vdp off
;(Before a swap.) BASIC5's VDP, if it's open, stops for now: its flyback event off, and the
;ASIC's hardware sprites off; all it has is kept with the slot.
slot_vdp_off:
        ld      a,(vdp_kind)
        or      a
        ret     z
        ld      hl,vdp_ff
        call    KL_DEL_FRAME_FLY
        ld      hl,vdp_ff+2             ;(and out of the synchronous queue, if it's waiting there: its
        call    KL_DEL_SYNCHRONOUS      ;block is set up again when it goes on)
        ld      a,(vdp_kind)
        and     $7f
        cp      2
        ret     nz
        jp      v_asic_off

;;=slot vdp on
;(As the slot comes back.) Its VDP goes on: the ASIC set up again, every hardware sprite's frame
;loaded again, and the flyback event back (its time from now: the sprites go on from where they
;were).
slot_vdp_on:
        ld      a,(vdp_kind)
        or      a
        ret     z
        and     $7f
        cp      2
        jr      nz,_svo_ff
        call    v_asic_open
        call    v_first
_svo_hw:
        ld      (iy+SE_HWFR),0
        call    v_next
        jr      c,_svo_hw
        call    v_back
_svo_ff:
        call    KL_TIME_PLEASE
        ld      (vdp_time),hl
        call    KL_CURR_SELECTION
        ld      c,a
        ld      b,%00000010             ;(as vdp_open has it)
        ld      hl,vdp_ff
        ld      de,vdp_tick
        jp      KL_NEW_FRAME_FLY

;;=slot settle
;(The interrupts on.) The keyboard as it is now: the firmware's note of the keys held is the
;slot's from when it was swapped out until a scan (one a frame flyback), so a frame and a bit
;go by; what the scan made of the keys is thrown away.
slot_settle:
        call    KL_TIME_PLEASE          ;(300ths)
        ld      b,l
_sse_wait:
        push    bc
        call    KL_TIME_PLEASE
        pop     bc
        ld      a,l
        sub     b
        cp      20                      ;(two scans and a bit: a key is seen held after two)
        jr      c,_sse_wait
        jp      KM_FLUSH

;;=slot hw
;The hardware as this slot's firmware has it: the mode, the inks, the screen shown.
slot_hw:
        call    SCR_GET_MODE
        call    MC_SET_MODE
        xor     a
_shw_ink:
        push    af
        call    SCR_GET_INK
        pop     af
        push    af
        call    SCR_SET_INK
        pop     af
        inc     a
        cp      16
        jr      c,_shw_ink
        call    SCR_GET_BORDER
        call    SCR_SET_BORDER
        call    SCR_GET_LOCATION        ;A = the screen drawn on, HL = the offset
        ld      c,a
        ld      a,(gfx_draw)            ;(GRAPHICS START: the other one is shown)
        or      a
        jr      z,_shw_base
        xor     $80
        ld      c,a
_shw_base:
        ld      a,c
        jp      MC_SCREEN_OFFSET

;;=slot new
;(From slot_swap, the interrupts off: main RAM is the old slot's still.) Slot slot_to starts:
;BASIC5 as at start-up (MODE 2, no program, its store empty), the firmware's state kept.
slot_new:
        ld      a,4                     ;block 0 back as it was (it held block 3 last), from this
        ld      hl,$4000                ;slot's backup bank's page 0 (IX)
        ld      de,$0000
        call    _sw_copy
        ld      sp,$c000
        ld      a,iyh
        ld      (slot_used),a
        ld      a,iyl                   ;(what it does then: RUN "file" works in a new slot too)
        ld      (slot_act),a
        ld      a,(slot_to)             ;(its backup bank isn't a save of it yet: start-up's check)
        call    slot_last
        call    slot_bank
        ld      a,c
        or      6
        ld      c,BANK_LO
        out     (c),a
        xor     a
        ld      (slot_sp+1-$4000),a
        ld      bc,$7fc0
        out     (c),c
        call    _sn_hid
        jr      nz,_sn_seen
        ld      a,(slot_to)             ;a hidden load: the picture and the inks stay the other
        call    slot_last               ;slot's. This one's own picture, for when it's first
        call    slot_bank               ;shown, is its backup bank's page 3: made empty
        ld      a,c
        or      7
        ld      c,BANK_LO
        out     (c),a
        ld      hl,$4000
_sn_zero:
        ld      (hl),0
        inc     l
        jr      nz,_sn_zero
        inc     h
        bit     7,h
        jr      z,_sn_zero
        ld      bc,$7fc0
        out     (c),c
        jr      _sn_set
_sn_seen:
        ld      hl,$c000                ;the old slot's picture goes while nothing is seen (the pens are
_sn_clear:                              ;all the border's colour still), and the screen shown is &C000:
        ld      (hl),0                  ;when the firmware next puts the inks out there's only paper
        inc     l                       ;(written, not copied: a read here is this ROM)
        jr      nz,_sn_clear
        inc     h
        jr      nz,_sn_clear
        ld      a,$c0
        ld      hl,0
        call    MC_SCREEN_OFFSET
        call    SCR_GET_BORDER          ;and the firmware's inks are all the border's too, until
        xor     a                       ;SCR RESET below gives the new slot its own
_sn_ink:
        push    af
        push    bc
        call    SCR_SET_INK
        pop     bc
        pop     af
        inc     a
        cp      16
        jr      c,_sn_ink
_sn_set:
        ld      a,(slot_to)
        call    slot_set
        xor     a
        ld      (slot_req),a
        ld      (slot_snd),a
        ei
        call    slot_settle
        call    SOUND_RESET
        call    CAS_IN_ABANDON
        call    CAS_OUT_ABANDON
        call    _sn_hid
        call    nz,gfx_stop
        xor     a
        ld      (file_in_open),a
        ld      (file_out_open),a
        ld      (out_stream),a
        ld      (in_stream),a
        ld      (auto_on),a
        ld      (trace),a
        ld      (protected),a
        ld      (in_handler),a
        ld      (break_on),a
        ld      (events_off),a
        ld      (gfx_buf),a
        ld      (win_blk),a
        ld      (spr_open),a
        ld      (vdp_kind),a
        ld      (MOVEBUF),a
        ld      (sym_table),a
        ld      (sym_table+1),a
        ld      hl,prog_tab             ;the program's blocks: 1, then the slot's program bank
        ld      (hl),$c0
        inc     hl
        ld      a,(slot_c4)
        ld      b,4
_sn_tab:
        ld      (hl),a
        inc     hl
        inc     a
        djnz    _sn_tab
        ld      a,5
        ld      (prog_n),a
        ld      a,(slot_cur)
        call    slot_len
        sub     2
        call    slot_sbanks
        call    slot_store
        call    slot_rec
        ld      hl,(mem_top)
        ld      (HIMEM),hl
        inc     hl
        ld      (str_end),hl
        ld      (free_end),hl
        call    _sn_hid
        jr      z,_sn_quiet
        call    SCR_RESET
        call    m3_boot                 ;(MODE 3, as at start-up)
        ld      hl,msg_slot_new
        call    c_str
        ld      a,(slot_cur)
        inc     a
        ld      l,a
        ld      h,0
        call    out_uint
        call    out_newline
        call    out_newline
_sn_quiet:
        call    cmd_new_all
        ld      de,240
        call    symbol_after_de
        call    _sn_hid
        call    nz,boot_msg
        ld      a,(slot_act)
        ld      c,a
        xor     a
        ld      (slot_act),a
        ld      a,c
        and     15
        ld      b,1                     ;(a hidden load into a new slot)
        cp      4
        jp      z,slot_hload
        cp      3
        jp      nz,repl
        ld      a,c
        jp      slot_runname
_sn_hid:                                ;Z: this new slot is for a hidden load. A changed.
        ld      a,(slot_act)
        and     15
        cp      4
        ret

;;=slot hload
;(In the slot a hidden load is for: RUN "file",n,1. Its main RAM is in, the picture and the
;display are the other slot's still.) C = 4 + 16 x (the other slot + 1), B = 1 if this slot is
;new. The file the other named (in its SPILLBUF, in its backup bank's page 0) is loaded here in
;place of what this slot had; then back to the other, hidden too (slot_hdone, from Ready or an
;error: a/main.asm, a/error.asm look at slot_trap).
slot_hload:
        ld      sp,$c000
        ld      a,c
        rrca
        rrca
        rrca
        rrca
        and     15
        dec     a
        ld      e,a
        ld      a,b
        rrca                            ;(bit 7: a new slot)
        or      e
        ld      (slot_res),a
        ld      a,e
        call    slot_last
        call    slot_bank
        ld      a,c
        or      4
        ld      c,BANK_LO
        out     (c),a
        ld      hl,$4000 + SPILLBUF
        ld      de,TOKBUF
        ld      bc,24
        ldir
        call    sel_back
        xor     a
        ld      (vdp_kind),a
        ld      (spr_open),a
        ld      h,a
        ld      l,a
        ld      (cur_line),hl
        inc     a
        ld      (slot_trap),a
        ld      hl,TOKBUF
        jp      cmd_load

;;=slot hdone
;(From Ready or an error with slot_trap set: the hidden load is over.) A = its error (0: none).
;Back to the slot that asked, which gets the error. This slot goes on from here when it's next
;come to: a new one gets its screen (MODE 2), then the program loaded runs (Ready if it didn't
;load).
slot_hdone:
        ld      sp,$c000
        ld      (slot_err),a
        or      a
        jr      z,_shd_back
        xor     a
        ld      (loading),a
        call    CAS_IN_ABANDON
_shd_back:
        xor     a
        ld      (slot_trap),a
        ld      a,(slot_res)
        and     15
        ld      d,5
        call    slot_swap
        ld      a,(slot_res)
        rla
        jr      nc,_shd_run
        call    SCR_RESET
        call    m3_boot                 ;(MODE 3, as at start-up)
_shd_run:
        ld      a,(slot_err)
        or      a
        jp      nz,repl
        ld      (TOKBUF),a
        ld      hl,TOKBUF
        jp      cmd_run

;;=========================================================================== MEMORY
;;=MEMORY (HL at its end)
;The memory line, then the map: main RAM (V variables and BASIC5's, P the program's, D a
;screen), then each 16K page of the banks: P the program's, R and S the store's R: and S:
;(r, s with nothing in them), * the store's own, B a slot's backup, 1-8 another slot's, - not
;in use, . not fitted.
mem_show:
        push    hl
        call    boot_msg
_mw_main:
        ld      a,'V'
        call    out_char
        ld      c,$c0
        call    mw_prog
        ld      a,'D'
        jr      nc,_mw_b1
        ld      a,'P'
_mw_b1:
        call    out_char
        ld      a,'V'
        call    out_char
        ld      a,'D'
        call    out_char
        call    out_newline
        call    mw_top                  ;B = the banks shown
        ld      e,0
_mw_bank:
        ld      d,0
_mw_page:
        push    bc
        push    de
        call    mw_char
        call    out_char
        pop     de
        pop     bc
        inc     d
        ld      a,d
        cp      4
        jr      nz,_mw_page
        inc     e
        ld      a,e
        and     15
        call    z,out_newline
        djnz    _mw_bank
        ld      a,e
        and     15
        call    nz,out_newline
        call    sel_back
        pop     hl
        ret
;;=slot pre
;"Memory slot n of k, " (the start of the memory line: "1 of 1" with one slot). All
;registers kept.
slot_pre:
        push    hl
        push    de
        push    bc
        ld      hl,msg_slot
        call    c_str
        ld      a,(slot_cur)
        inc     a
        ld      l,a
        ld      h,0
        call    out_uint
        ld      hl,msg_of
        call    c_str
        ld      a,(slot_k)              ;(one slot: "1 of 1")
        or      a
        jr      nz,_spe_k
        inc     a
_spe_k:
        ld      l,a
        ld      h,0
        call    out_uint
        ld      hl,msg_comma
        call    c_str
        pop     bc
        pop     de
        pop     hl
        ret
msg_slot:
        defb    "Memory slot ",0
msg_of:
        defb    " of ",0
msg_slot_new:
        defb    "BASIC 5.0 memory slot ",0
msg_comma:
        defb    ", ",0

;;=mw prog
;C = a RAM config: C if it's one of the program's blocks.
mw_prog:
        ld      hl,prog_tab
        ld      a,(prog_n)
        ld      b,a
_mwp:
        ld      a,(hl)
        cp      c
        scf
        ret     z
        inc     hl
        djnz    _mwp
        or      a
        ret

;;=mw top
;B = the banks to show: up to the last fitted.
mw_top:
        ld      a,(probe_sbanks)
        ld      c,a
        ld      a,(probe_sb)
        sub     c
        jr      z,_mwt_low
        add     a,8
        ld      b,a
        ret
_mwt_low:                               ;(none from 8 up: the last of 1-7 fitted)
        ld      a,(probe_smask)
        ld      b,8
_mwt_bit:
        rlca
        ret     c
        djnz    _mwt_bit
        inc     b
        ret

;;=mw fitted
;E = a bank: C if it's fitted.
mw_fitted:
        ld      a,e
        or      a
        scf
        ret     z
        cp      8
        jr      nc,_mwf_hi
        ld      b,a
        ld      a,(probe_smask)
_mwf_bit:
        rrca
        djnz    _mwf_bit
        rrca
        ret
_mwf_hi:
        sub     8
        ld      b,a
        ld      a,(probe_sbanks)
        ld      c,a
        ld      a,(probe_sb)
        sub     c                       ;the banks from 8 up
        cp      b
        ret     z
        ccf
        ret

;;=mw char
;E = a bank, D = a page of it: A = its character in the map.
mw_char:
        call    mw_fitted
        ld      a,'.'
        ret     nc
        ld      a,(slot_n)
        ld      c,a
        ld      a,e
        ld      b,0
_mc_div:
        cp      c
        jr      c,_mc_dv
        sub     c
        inc     b
        jr      _mc_div
_mc_dv:                                 ;B = its slot, L = the bank in it
        ld      l,a
        ld      a,(slot_k)
        dec     a
        cp      b
        ld      a,'-'
        ret     c                       ;(past the slots)
        ld      a,(slot_k)
        dec     a
        jr      z,_mc_slot
        ld      a,b
        call    slot_len
        dec     a
        cp      l
        ld      a,'B'
        ret     z                       ;(a backup bank)
_mc_slot:
        ld      a,(slot_cur)
        cp      b
        jr      z,_mc_mine
        ld      a,b
        add     a,'1'
        ret
_mc_mine:
        ld      a,l
        or      a
        jr      nz,_mc_store
        ld      a,(slot_c4)             ;the program bank
        add     a,d
        ld      c,a
        call    mw_prog
        ld      a,'P'
        ret     c
        ld      a,(rd_mini)             ;(a 128K machine: store page n is block 7-n)
        or      a
        ld      a,'-'
        ret     z
        ld      a,3
        sub     d
        jr      mw_page
_mc_store:                              ;the store's banks: those of 1-7 fitted, then 8 up
        cp      8
        jr      nc,_mc_hi
        ld      a,(rd_smask)
        ld      c,a
        ld      b,l
        ld      h,0
        srl     c
_mc_bits:
        srl     c
        dec     b
        jr      z,_mc_this
        jr      nc,_mc_bits
        inc     h
        jr      _mc_bits
_mc_this:
        ld      a,'-'
        ret     nc
        ld      a,h
        jr      _mc_idx
_mc_hi:
        sub     8
        ld      h,a
        ld      a,(rd_sbanks)
        add     a,h
_mc_idx:
        add     a,a
        add     a,a
        add     a,d
;;=mw page
;A = a store page: its character (* the store's own, S/s, R/r; - past the store).
mw_page:
        ld      c,a
        ld      a,(rd_pages)
        ld      b,a
        ld      a,c
        cp      b
        ld      a,'-'
        ret     nc
        push    bc
        xor     a
        call    rd_sel
        pop     bc
        ld      l,c
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      de,ROMA.RD_FAT
        add     hl,de
        ld      b,16
        ld      de,0                    ;D: the system's blocks, E: 1 if one's in use
_mp_blk:
        ld      a,(hl)
        inc     hl
        or      (hl)
        jr      z,_mp_next
        dec     hl
        ld      a,(hl)
        inc     hl
        cp      $fe
        jr      nz,_mp_used
        ld      a,(hl)
        inc     a
        jr      nz,_mp_used
        inc     d
        jr      _mp_next
_mp_used:
        ld      e,1
_mp_next:
        inc     hl
        djnz    _mp_blk
        ld      a,d
        cp      16
        ld      a,'*'
        ret     z
        ld      a,c
        call    rd_s_page               ;Z: an S: page
        ld      a,'S'
        jr      z,_mp_case
        ld      a,'R'
_mp_case:
        bit     0,e
        ret     nz
        add     a,$20
        ret
