;; prog.asm - the program's blocks (see ram.asm). In both ROMs.
;; A program position is a block (0-4) and a window address (&4000-&7FFF): 3 bytes when kept
;; (block, then address). A text pointer outside the window is RAM text (the typed line), and
;; its block is kept as &FF.

;BASIC5's blocks: 0 up to prog_n-1, each a RAM block given by prog_tab (its RAM config).
BLOCKS  equ     5                       ;(the most there can be)

;;=sel blk
;A = a block (0-4): it goes into the window. All registers but AF kept.
sel_blk:
        ld      (win_blk),a
        push    bc
        push    hl
        ld      hl,prog_tab
        add     a,l
        ld      l,a
        jr      nc,_sel_blk_cfg
        inc     h
_sel_blk_cfg:
        ld      a,(slot_b)              ;(this memory slot's: its program bank's port)
        ld      b,a
        ld      c,BANK_LO
        ld      a,(hl)
        out     (c),a
        pop     hl
        pop     bc
        ld      a,(win_blk)
        ret

;;=sel main
;Main RAM's own &4000-&7FFF into the window (its block 1), for CALL, PEEK, POKE and files; the
;window's block is remembered (win_blk) for sel_back. All registers kept.
sel_main:
        push    bc
        ld      bc,$7fc0
        out     (c),c
        pop     bc
        ret

;;=sel back
;The window's block back (after sel_main). All registers kept.
sel_back:
        push    af
        ld      a,(win_blk)
        call    sel_blk
        pop     af
        ret

;;=pos blk
;HL = a text pointer: A = its block (&FF if it's RAM). All other registers kept.
pos_blk:
        ld      a,h
        and     $c0
        cp      $40
        ld      a,$ff
        ret     nz
        ld      a,(win_blk)
        ret

;;=pos put
;The position of text pointer HL into the 3 bytes at DE. DE moved on, HL kept.
pos_put:
        call    pos_blk
        ld      (de),a
        inc     de
        ld      a,l
        ld      (de),a
        inc     de
        ld      a,h
        ld      (de),a
        inc     de
        ret

;;=pos get
;The position in the 3 bytes at DE: HL = its address, its block selected (unless it's RAM).
;DE moved on.
pos_get:
        ld      a,(de)
        inc     de
        push    af
        ld      a,(de)
        ld      l,a
        inc     de
        ld      a,(de)
        ld      h,a
        inc     de
        pop     af
        cp      $ff
        ret     z
        jp      sel_blk

;;=win lo
;HL = where the window's block's lines start (block 0's after the history). All else kept.
win_lo:
        push    af
        ld      a,(win_blk)
        or      a
        ld      hl,BLK_LO
        jr      nz,_wl_end
        ld      hl,BLK0_LO
_wl_end:
        pop     af
        ret

;;=line norm
;HL at a line's start (its length word): past any &FFFF (to the next block's start).
;Z if it's the end of the program (length 0). BC kept, DE corrupt.
line_norm:
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        dec     hl
        ld      a,d
        and     e
        inc     a
        jr      nz,_line_norm_test
        ld      a,(win_blk)             ;&FFFF: the next block
        inc     a
        call    sel_blk
        call    win_lo
        jr      line_norm
_line_norm_test:
        ld      a,d
        or      e
        ret

;;=line next
;HL at a line's start: HL = the next line's start (in its block). Z if that's the end.
line_next:
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        dec     hl
        add     hl,de
        jr      line_norm

;;=prog first
;HL = the first line's start (block 0 selected). Z if there's no program.
prog_first:
        xor     a
        call    sel_blk
        call    win_lo
        jr      line_norm

;;=find line
;DE = a line number: HL = the first line whose number is DE or more (or the end), its block
;selected. Z: it's line DE. NZ and C: it's the end of the program. BC kept.
;Lines found are kept in LINE_CACHE (by number), so GOTO and GOSUB find them again at once;
;any change to the program clears it (line_cache_clear).
find_line:
        push    bc
        ld      a,d                     ;(line 0 isn't a line: an empty entry holds 0)
        or      e
        jr      nz,_fl_cached
        push    hl                      ;(no entry: the search keeps nothing)
        ld      hl,LC_DUMMY
        ex      (sp),hl
        jr      _fl_search
_fl_cached:
        ld      a,e
        xor     d
        and     LC_N-1
        ld      c,a
        add     a,a
        add     a,a
        add     a,c
        ld      c,a
        ld      b,0
        ld      hl,LINE_CACHE
        add     hl,bc                   ;its entry: number, block, address
        ld      a,(hl)
        cp      e
        jr      nz,_fl_miss
        inc     hl
        ld      a,(hl)
        cp      d
        jr      nz,_fl_miss_back
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,c
        call    sel_blk
        pop     bc
        xor     a                       ;Z, NC
        ret
_fl_miss_back:
        dec     hl
_fl_miss:
        push    hl                      ;the entry
_fl_search:
        push    de
        call    prog_first
        pop     de
_find_line_loop:
        jr      z,_find_line_end
        push    hl
        inc     hl
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a                     ;the line's number
        or      a
        sbc     hl,de                   ;NC: it's DE or more
        pop     hl
        jr      nc,_find_line_got
        push    de
        call    line_next
        pop     de
        jr      _find_line_loop
_find_line_got:
        jr      nz,_find_line_not       ;(Z: this is the line: remember it)
        ex      (sp),hl                 ;HL = the entry
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ld      a,(win_blk)
        ld      (hl),a
        inc     hl
        pop     bc                      ;the line
        ld      (hl),c
        inc     hl
        ld      (hl),b
        ld      h,b
        ld      l,c
        pop     bc
        xor     a                       ;Z, NC
        ret
_find_line_not:
        pop     bc                      ;(the entry)
        pop     bc
        or      a                       ;NZ (A isn't 0: the compare said so), NC
        ld      a,1
        or      a
        ret
_find_line_end:
        pop     bc
        pop     bc
        or      1
        scf
        ret

;;=line cache clear
;After any change to the program: no line is remembered.
line_cache_clear:
        push    bc
        push    hl
        ld      hl,LINE_CACHE
        ld      b,LC_N*5
_lcc_loop:
        ld      (hl),0
        inc     hl
        djnz    _lcc_loop
        pop     hl
        pop     bc
        ret

;;=line number at
;HL at a line's start: DE = its number. HL kept.
line_number_at:
        inc     hl
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        dec     hl
        dec     hl
        dec     hl
        ret

;;=blk peekw
;A = a block, HL = an address in it: DE = the word there (the window's block kept).
blk_peekw:
        push    hl
        ld      e,a
        ld      a,(win_blk)
        push    af
        ld      a,e
        call    sel_blk
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        pop     af
        call    sel_blk
        pop     hl
        ret
