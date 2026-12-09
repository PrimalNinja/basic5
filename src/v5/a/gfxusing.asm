;; gfxusing.asm - GRAPHICS USING / START / STOP / SWAP: the memory's layout and the second
;; screen (see ramdisc.asm for the store). In the low part of ROM A, for room.

;;========================================================================== GRAPHICS USING
;;The memory's layout, and the second screen (double buffering). Normally everything is drawn
;;on, and shown from, &C000.
;;  GRAPHICS USING d[, s[, r]]
;;    d  1: main RAM's block 1 (&4000-&7FFF) becomes a second screen, and isn't the program's
;;       (in a direct command the program is packed down first; Memory full if it doesn't
;;       fit). 0: block 1 is the program's again (a STOP first).
;;    s  the S: drive's size in K (the compiled sprites'), r the R: drive's: multiples of 16
;;       (Improper argument if not), Memory full if there isn't that much. Left out: as they
;;       are.
;;       A 128K machine: taken from the top of the second 64K: S: is block 7 (s: 0 or 16), R:
;;       the blocks below (r: 0-64, s + r 64 at most). The program loses them; with none left
;;       it's Memory full. They can only change while the store is empty (Data memory in use),
;;       and not while a program running has lines in the blocks.
;;       With an expansion: S: is page 3 of the first s / 16 of banks 1-7 (112K at most, 16K
;;       for each fitted); R: is always there, the rest of the store (r isn't used). S: can
;;       only change size while it's empty and its new pages hold none of R:'s data.
;;  GRAPHICS START     shown from &C000, drawn on &4000 (USING 1 needed: Improper argument)
;;  GRAPHICS STOP      shown from and drawn on &C000
;;  GRAPHICS SWAP      after the frame flyback: the screen drawn on is shown, and the other
;;                     drawn on (after a START: Improper argument if not)
;;The firmware does the drawing: SCR SET BASE moves both the picture and the drawing, SCR SET
;;POSITION only the drawing. gfx_draw: where it's drawn (&40 or &C0), 0 when stopped.

;;=GRAPHICS USING d[, s[, r]] (HL at USING)
graphics_using:
        call    nextc
        call    eval_byte
        cp      2
        jp      nc,improper
        ld      (gu_d),a
        ld      a,(gu_s)                ;C = s, B = r: as they are unless given
        ld      c,a
        ld      a,(gu_r)
        ld      b,a
        call    skipsp
        cp      ','
        jr      nz,_gu_end
        push    bc
        call    nextc
        call    _gu_k
        pop     bc
        ld      c,a
        call    skipsp
        cp      ','
        jr      nz,_gu_end
        push    bc
        call    nextc
        call    _gu_k
        pop     bc
        ld      b,a
_gu_end:
        push    bc
        call    end_or_error
        pop     bc
        push    hl
        ld      a,(rd_big)
        or      a
        jr      z,_gu_128
        ld      a,c                     ;with an expansion: s = S:'s K, 16 for each bank of
        rrca                            ;1-7 it has page 3 of (Memory full past those fitted);
        rrca                            ;R: is always there, the rest of the store (r isn't
        rrca                            ;used)
        rrca
        ld      e,a
        ld      a,(rd_sbanks)
        cp      e
        jp      c,mem_full
        ld      a,e
        push    bc
        call    set_spr
        pop     bc
        ld      a,c
        ld      (gu_s),a
        xor     a                       ;the program: blocks 1 (unless it's the second screen)
        call    gu_layout               ;and 4-7
        jp      _gu_d
_gu_k:                                  ;A = a size in K: a multiple of 16 (Improper argument
        call    eval_int16              ;if not), 240 for anything over 255 (too big anyway:
        ld      a,e                     ;Memory full)
        and     15
        jp      nz,improper
        ld      a,d
        or      a
        ld      a,e
        ret     z
        ld      a,240
        ret

_gu_128:                                ;a 128K machine: sizes (S: 0 or 16, S: + R: 64 at most)
        ld      a,c
        cp      17
        jp      nc,mem_full
        ld      a,b
        add     a,c
        jp      c,mem_full
        cp      65
        jp      nc,mem_full
        ld      a,(gu_s)
        cp      c
        jr      nz,_g1_change
        ld      a,(gu_r)
        cp      b
        jr      nz,_g1_change
        call    gu_pages                ;as they are: just the second screen
        call    gu_layout
        jp      _gu_d
_g1_change:                             ;(whatever the store had is lost)
        push    bc
        call    gu_pages                ;the program: blocks 1, 4, 5, 6, 7 less those the
        call    gu_layout               ;store takes from the end (Memory full: nothing changed)
        pop     bc
        ld      a,c
        ld      (gu_s),a
        ld      a,b
        ld      (gu_r),a
        xor     a
        ld      (rd_mini),a
        ld      (rd_ron),a
        call    gu_pages
        ld      (rd_pages),a
        or      a
        jr      z,_gu_d                 ;no store
        ld      a,1
        ld      (rd_mini),a
        ld      (rd_sys),a
        ld      hl,RD_DIR_128
        ld      (rd_dir),hl
        ld      a,24
        ld      (rd_dirn),a
        xor     a
        ld      (rd_sp0),a
        ld      a,b
        or      a
        jr      z,_g1_nor
        ld      a,1
_g1_nor:
        ld      (rd_ron),a
        ld      a,c
        or      a
        jr      z,_g1_nos
        ld      a,1
_g1_nos:
        ld      (rd_slim),a
        push    af
        call    rd_format
        pop     af
        or      a
        jr      z,_g1_back
        ld      (RD_SPR),a              ;S: is page 0, less its system block
        call    rd_s_blocks
        ld      (RD_SFREE),hl
        ex      de,hl
        ld      hl,(RD_FREE)
        or      a
        sbc     hl,de
        ld      (RD_FREE),hl
_g1_back:
        call    sel_back
        jr      _gu_d
_gu_d:                                  ;the second screen
        ld      a,(gu_d)
        or      a
        jr      nz,_gu_on
        call    gfx_stop
_gu_on:
        ld      hl,gfx_buf
        cp      (hl)
        ld      (hl),a
        jr      z,_gu_same
        or      a                       ;block 1 newly a screen: cleared (it held the program's
        jr      z,_gu_same              ;lines, or whatever was there)
        ld      bc,$7fc0
        out     (c),c
        ld      hl,$4000
        ld      de,$4001
        ld      bc,$3fff
        ld      (hl),l
        ldir
        call    sel_back
_gu_same:
        pop     hl
        ld      a,(romc_ok)             ;(the slots' records again: blocks may have moved over this
        or      a                       ;one's, and its second screen is in it)
        ret     z
        jp      slot_rec

;;=gu pages
;C = s, B = r (K, on a 128K machine): A = the pages they take. BC kept.
gu_pages:
        ld      a,b
        add     a,c
        rrca
        rrca
        rrca
        rrca
        and     7
        ret

;;=gu layout
;A = the blocks the store takes from the end (0-4: 7, then 6, 5, 4). The program's blocks are
;1, 4, 5, 6, 7 in that order, without block 1 when gu_d is 1 (the second screen) and without
;those the store takes. When block 1 comes or goes, the blocks in use move up or down one
;(16K at a time, through blk_copy), so each of BASIC5's blocks keeps what it had and a
;running program carries on. Memory full if the program doesn't fit (after packing its lines
;down, in a direct command). BC kept.
gu_layout:
        push    bc
        ld      c,a
        ld      a,4                     ;B = the blocks of 4-7 kept
        sub     c
        ld      b,a
        ld      a,(gu_d)                ;C = 1 with block 1 (first)
        xor     1
        ld      c,a
        add     a,b                     ;A = how many
        jp      z,mem_full
        ld      (gl_want),a
        push    bc
        call    prog_scan
        pop     bc
        call    _gl_used
        ld      hl,gl_want
        cp      (hl)
        jr      z,_gl_fits
        jr      c,_gl_fits
        call    g1_direct
        push    bc
        call    prog_pack
        pop     bc
        call    _gl_used
        ld      hl,gl_want
        cp      (hl)
        jr      z,_gl_fits
        jp      nc,mem_full
_gl_fits:
        ld      (gl_used),a
        ld      hl,MOVEBUF+320-8        ;the new list (at MOVEBUF's end: blk_copy uses its start)
        ld      a,c
        or      a
        jr      z,_gl_no1
        ld      (hl),$c0
        inc     hl
_gl_no1:
        ld      a,b
        or      a
        jr      z,_gl_list
        ld      a,(slot_c4)             ;(this memory slot's program bank)
_gl_4up:
        ld      (hl),a
        inc     hl
        inc     a
        djnz    _gl_4up
_gl_list:
        ld      a,(prog_tab)            ;block 1 comes or goes: the blocks in use move
        cp      $c0
        ld      a,0
        jr      nz,_gl_had
        inc     a
_gl_had:
        cp      c
        jr      z,_gl_set               ;(no: nothing moves)
        jr      c,_gl_down
        ld      a,(gl_used)             ;it goes: up one, from the last in use down
        ld      b,a
_gl_up:
        dec     b
        call    _gl_move
        inc     b
        djnz    _gl_up
        jr      _gl_set
_gl_down:
        ld      a,(gl_used)             ;it comes: down one, from the first up
        ld      c,a
        ld      b,0
_gl_dn:
        call    _gl_move
        inc     b
        ld      a,b
        cp      c
        jr      nz,_gl_dn
_gl_set:
        ld      hl,MOVEBUF+320-8
        ld      de,prog_tab
        ld      bc,5
        ldir
        ld      a,(gl_want)
        ld      (prog_n),a
        call    sel_back
        call    prog_scan
        pop     bc
        ret
_gl_move:                               ;BASIC5's block B: from its old block to its new one
        push    bc
        ld      hl,prog_tab
        ld      a,b
        call    add_hl_a
        ld      d,(hl)
        ld      hl,MOVEBUF+320-8
        ld      a,b
        call    add_hl_a
        ld      e,(hl)
        call    blk_copy
        pop     bc
        ret
_gl_used:                               ;A = the program's blocks in use (its last + 1)
        ld      a,(last_blk)
        inc     a
        ret

;;=add hl a
;HL = HL + A. A changed.
add_hl_a:
        add     a,l
        ld      l,a
        ret     nc
        inc     h
        ret

;;=blk copy
;D = a block's RAM config, E = another's: the first's 16K copied to the second, through the
;file buffers (4K at a time) when no file is open, else MOVEBUF (256 bytes at a time). BC kept.
blk_copy:
        push    bc
        push    ix
        ld      a,(file_in_open)
        ld      hl,file_out_open
        or      (hl)
        ld      bc,4096
        ld      ix,FILE_IN_BUF
        jr      z,_bc_size
        ld      bc,256
        ld      ix,MOVEBUF
_bc_size:
        ld      hl,WIN_LO
_bc_loop:
        push    bc
        ld      a,(slot_b)
        ld      b,a
        ld      c,BANK_LO
        out     (c),d
        pop     bc
        push    hl
        push    bc
        push    de
        push    ix
        pop     de
        ldir
        pop     de
        pop     bc
        pop     hl
        push    bc
        ld      a,(slot_b)
        ld      b,a
        ld      c,BANK_LO
        out     (c),e
        pop     bc
        push    bc
        push    de
        ex      de,hl
        push    ix
        pop     hl
        ldir
        ex      de,hl
        pop     de
        pop     bc
        ld      a,h
        cp      $80
        jr      c,_bc_loop
        pop     ix
        pop     bc
        ret

;;=g1 direct
;Lines have to move: only in a direct command (a program running can't be moved under
;itself): Memory full if not.
g1_direct:
        ld      hl,(cur_line)
        ld      a,h
        or      l
        ret     z
        jp      mem_full

;;=set spr
;A = S:'s banks (0-7, with an expansion): page 3 of the first A of banks 1-7 (0: no S:). A size
;that changes needs S: empty (and its new pages free of R:'s data): Data memory in use if not.
set_spr:
        ld      c,a
        xor     a
        call    rd_sel
        ld      a,(RD_SPR)
        cp      c
        jr      z,_ss_done              ;(as it is)
        or      a
        jr      z,_ss_on
        call    rd_s_blocks             ;off first: S: must be empty
        ld      de,(RD_SFREE)
        or      a
        sbc     hl,de
        jr      nz,_ss_inuse
        ld      hl,(RD_FREE)
        add     hl,de
        ld      (RD_FREE),hl
        ld      hl,0
        ld      (RD_SFREE),hl
        xor     a
        ld      (RD_SPR),a
_ss_on:
        ld      a,c
        or      a
        jr      z,_ss_done
        add     a,a
        add     a,a
        ld      (rd_slim),a             ;its pages: page 3 of the first C banks
        ld      de,RD_FAT+3*16*2        ;they must be free of R:'s data
        ld      b,c
_ss_page:
        push    bc
        ld      h,d
        ld      l,e
        ld      b,32
_ss_byte:
        ld      a,(hl)
        or      a
        jr      nz,_ss_inuse_bc
        inc     hl
        djnz    _ss_byte
        ld      hl,4*16*2               ;on to the next bank's page 3 (4 pages of 16 words on)
        add     hl,de
        ex      de,hl
        pop     bc
        djnz    _ss_page
        call    rd_s_blocks
        ld      (RD_SFREE),hl
        ex      de,hl
        ld      hl,(RD_FREE)
        or      a
        sbc     hl,de
        ld      (RD_FREE),hl
        ld      a,c
        ld      (RD_SPR),a
_ss_done:
        jp      sel_back
_ss_inuse_bc:
        pop     bc
_ss_inuse:
        call    sel_back
        ld      a,E_DATA_INUSE
        jp      error

;;=GRAPHICS START (HL at the name START)
graphics_start:
        ld      de,ROMA.word_start      ;(match_word is in ROM A: so are its words)
        call    match_word
        jp      nz,syntax_error
        call    end_or_error
        ld      a,(gfx_buf)
        or      a
        jp      z,improper
        push    hl
        ld      a,$c0                   ;shown from &C000, drawn on &4000
        ld      c,$40
        call    gfx_set
        pop     hl
        ret

;;=GRAPHICS STOP
graphics_stop:
        call    nextc
        call    end_or_error
        push    hl
        call    gfx_stop
        pop     hl
        ret

;;=GRAPHICS SWAP
graphics_swap:
        call    nextc
        call    end_or_error
        ld      a,(gfx_draw)
        or      a
        jp      z,improper
        push    hl
        push    af
        call    MC_WAIT_FLYBACK
        pop     af
        ld      c,a                     ;the screen drawn on is shown, the other drawn on
        xor     $80
        ld      b,a
        ld      a,c
        ld      c,b
        call    gfx_set
        pop     hl
        ret

;;=gfx stop
;Shown from and drawn on &C000 (if it wasn't already). All registers kept.
gfx_stop:
        push    af
        ld      a,(gfx_draw)
        or      a
        jr      z,_gs_done
        push    bc
        push    de
        push    hl
        call    SCR_GET_LOCATION        ;HL = the offset (scrolling): kept
        push    hl
        ld      a,$c0
        call    SCR_SET_BASE
        pop     hl
        call    SCR_SET_OFFSET
        xor     a
        ld      (gfx_draw),a
        pop     hl
        pop     de
        pop     bc
_gs_done:
        pop     af
        ret

;;=gfx set
;A = the screen to show, C = the one to draw on (&40 or &C0): the firmware's offset is kept.
gfx_set:
        push    bc
        push    af
        call    SCR_GET_LOCATION        ;HL = the offset
        pop     af
        push    hl
        call    SCR_SET_BASE            ;shown (and drawn) there, at the same offset...
        pop     hl
        push    hl
        call    SCR_SET_OFFSET
        pop     hl
        pop     bc
        ld      a,c
        ld      (gfx_draw),a
        jp      SCR_SET_POSITION        ;...then drawn on the other

;;=prog pack
;Every line moved as far down the blocks as it goes (a line still never crosses a block), so
;the blocks at the end come free. Direct mode only: the program's places all move.
prog_pack:
        call    prog_scan
        ld      c,0                     ;C = the block being filled
_pp_next:
        ld      a,c
        inc     a
        ld      b,a                     ;B = the block the next line is in
_pp_find:
        ld      a,(prog_n)              ;(past the program's last block)
        dec     a
        cp      b
        jr      c,_pp_done
        ld      a,b
        call    get_blk_end
        ld      a,h
        or      l
        jr      z,_pp_done              ;not in use: no more lines
        ld      a,b
        call    sel_blk
        ld      hl,(BLK_LO)
        ld      a,h
        or      l
        jr      z,_pp_done              ;the program's end
        ld      a,h
        and     l
        inc     a
        jr      nz,_pp_line
        inc     b                       ;an empty block: on to the next
        jr      _pp_find
_pp_line:                               ;HL = its length
        push    hl
        ld      a,c
        call    blk_room
        pop     de
        or      a
        sbc     hl,de
        jr      c,_pp_full
        push    bc                      ;it fits: out of block B (into SPILLBUF) ...
        push    de
        ld      a,b
        call    sel_blk
        ld      hl,BLK_LO
        ld      de,SPILLBUF
        pop     bc
        push    bc
        ldir
        ld      hl,BLK_LO
        call    line_delete_real
        pop     bc                      ;(its length)
        pop     de                      ;(D, E = blocks B, C)
        push    de
        ld      a,e                     ;... and onto block C's end
        call    get_blk_end
        ld      a,e
        ld      de,SPILLBUF
        call    raw_insert
        pop     bc
        jr      _pp_next
_pp_full:
        inc     c
        ld      a,(prog_n)
        dec     a
        cp      c
        jr      nc,_pp_next
        dec     c
_pp_done:                               ;block C has the last line: the program ends there
        ld      a,c
        call    sel_blk
        call    get_blk_end
        ld      (hl),0
        inc     hl
        ld      (hl),0
        jp      prog_scan
