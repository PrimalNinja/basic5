;; screen.asm - the screen pack: the mode, the screen's base and offset (hardware scroll),
;; addresses of characters and pixels, inks and the border (with flashing), filling, rolling,
;; character cells' pixels.
;;
;; A character cell (physical column, row) is at base + ((offset + row*80 + column*width) and
;; &7FF), its 8 lines &800 apart; width = 4, 2 or 1 bytes in modes 0, 1, 2. Pixel rows count
;; from the bottom (0) to the top (199).

;;=SCR INITIALISE: everything to its start, mode 1, the screen cleared.
scr_initialise:
        call    scr_reset
        ld      a,$c0
        ld      (scr_base),a
        ld      a,1
        call    scr_mode_set_quiet
        jp      scr_clear

;;=SCR RESET: the inks, border and flashing to their start; the access mode to "force".
scr_reset:
        xor     a
        ld      (scr_acc),a
        ld      (flash_ph),a
        ld      hl,def_inks
        ld      de,ink_vec
        ld      bc,34
        ldir
        ld      hl,$0a0a
        ld      (flash_per),hl
        ld      a,10
        ld      (flash_cnt),a
        ld      (inks_new),a            ;(the next flyback sets them)
        ld      hl,scr_ff_block         ;the flyback: inks and flashing
        ld      b,%10000001             ;asynchronous, near (run in the interrupt)
        ld      c,0
        ld      de,scr_flyback
        jp      kl_new_frame_fly

;;=def inks: the border, then inks 0-15: their first colours, then their second (the hardware's
;;numbers: firmware colours 1; 1, 24, 20, 6, 26, 0, 2, 8, 10, 12, 14, 16, 18, 22, then 14 as 24
;;and 1, 15 as 16 and 11: as the 6128's)
def_inks:
        defb    $04, $04,$0a,$13,$0c,$0b,$14,$15,$0d,$06,$1e,$1f,$07,$12,$19, $0a,$07
        defb    $04, $04,$0a,$13,$0c,$0b,$14,$15,$0d,$06,$1e,$1f,$07,$12,$19, $04,$17

;;=hw colours: firmware colour (0-31) -> the gate array's number (27-31 as the 6128's)
        align   32                      ;(in one page: its users count on that)
hw_colours:
        defb    $14,$04,$15,$1c,$18,$1d,$0c,$05,$0d,$16,$06,$17,$1e,$00,$1f,$0e
        defb    $07,$0f,$12,$02,$13,$1a,$19,$1b,$0a,$03,$0b
        defb    $01,$08,$09,$10,$11

;;=scr flyback
;(Every frame flyback, in the interrupt.) Flashing counted; the inks set when they changed.
scr_flyback:
        ld      hl,flash_cnt
        dec     (hl)
        jr      nz,_sf_same
        ld      a,(flash_ph)
        xor     1
        ld      (flash_ph),a
        ld      hl,(flash_per)          ;L = first's, H = second's
        jr      z,_sf_p
        ld      l,h
_sf_p:  ld      a,l
        or      a
        jr      nz,_sf_p2
        inc     a
_sf_p2: ld      (flash_cnt),a
        jr      scr_apply_inks
_sf_same:
        ld      a,(inks_new)
        or      a
        ret     z
scr_apply_inks:
        xor     a
        ld      (inks_new),a
        call    scr_cur_inks
        jp      mc_set_inks
;;=scr cur inks: DE -> the set of colours showing now (the first, or the second).
scr_cur_inks:
        ld      de,ink_vec
        ld      a,(flash_ph)
        or      a
        ret     z
        ld      de,ink_vec + 17
        ret

;;=SCR SET INK: A = an ink (0-15), B and C = its two colours (firmware numbers).
scr_set_ink:
        and     $0f
        inc     a                       ;(the border is first)
scr_set_pair:                           ;(A: 0 the border, 1-16 the inks; DE, HL kept)
        push    hl
        push    de
        ld      e,a
        ld      d,0
        ld      hl,ink_vec
        add     hl,de
        ex      de,hl                   ;DE -> its first colour
        ld      a,b
        and     $1f
        add     a,low hw_colours
        ld      l,a
        ld      h,high hw_colours
        ld      a,(hl)
        ld      (de),a
        ld      hl,17
        add     hl,de
        ex      de,hl                   ;its second
        ld      a,c
        and     $1f
        add     a,low hw_colours
        ld      l,a
        ld      h,high hw_colours
        ld      a,(hl)
        ld      (de),a
        ld      a,1
        ld      (inks_new),a
        pop     de
        pop     hl
        ret
;;=SCR SET BORDER: B and C = its colours.
scr_set_border:
        xor     a
        jr      scr_set_pair
;;=SCR GET INK: A = an ink: B, C = its colours.
scr_get_ink:
        and     $0f
        inc     a
scr_get_pair:                           ;(the hardware's numbers looked up in hw_colours)
        push    hl
        push    de
        ld      e,a
        ld      d,0
        ld      hl,ink_vec + 17
        add     hl,de
        ld      a,(hl)
        call    _sgp_fw
        ld      de,-17
        add     hl,de
        ld      e,a                     ;(its second)
        ld      a,(hl)
        call    _sgp_fw
        ld      b,a
        ld      c,e
        pop     de
        pop     hl
        ret
_sgp_fw:                                ;A = a hardware number: A = the firmware colour (HL, DE kept)
        push    hl
        ld      hl,hw_colours
        ld      bc,32
        cpir
        ld      a,31
        sub     c
        pop     hl
        ret
scr_get_border:
        xor     a
        jr      scr_get_pair

;;=SCR SET FLASHING: H = the first colours' time, L = the second's (frames).
scr_set_flashing:                       ;(HL kept)
        ld      a,h
        ld      (flash_per),a
        ld      a,l
        ld      (flash_per + 1),a
        ret
;;=SCR GET FLASHING: H, L.
scr_get_flashing:
        ld      hl,(flash_per)
        ld      a,h
        ld      h,l
        ld      l,a
        ret

;;---------------------------------------------------------------------- the mode
;;=SCR SET MODE: A = 0-2: the screen cleared, text and graphics windows to the whole screen.
scr_set_mode:
        and     3
        cp      3
        ret     z
        push    af
        call    scr_cur_inks            ;(every ink the first's colour while it's done: nothing
        call    mc_clear_inks           ;of the change shows)
        pop     af
        call    scr_mode_set_quiet
        call    SCR_MODE_CLEAR
        call    txt_mode_changed
        call    gra_mode_changed
        jp      scr_apply_inks

scr_mode_set_quiet:
        ld      (scr_mode),a
        jp      mc_set_mode

;;=SCR GET MODE: A = the mode; C if 0, Z if 1.
scr_get_mode:
        ld      a,(scr_mode)
        cp      1
        ret

;;=SCR CHAR LIMITS: B = the last column, C = the last row.
scr_char_limits:
        ld      a,(scr_mode)
        ld      b,19
        or      a
        jr      z,_scl
        ld      b,39
        dec     a
        jr      z,_scl
        ld      b,79
_scl:   ld      c,24
        ret

;;=scr width: A = a character's width in bytes (4, 2, 1).
scr_width:
        ld      a,(scr_mode)
        or      a
        ld      a,4
        ret     z
        ld      a,(scr_mode)
        dec     a
        ld      a,2
        ret     z
        dec     a
        ret

;;=scr mode clear (the indirection's routine): the whole screen to ink 0, the offset 0.
scr_mode_clear:
scr_clear:
        ld      hl,0
        ld      (scr_offset),hl
        call    scr_hw_set
        ld      a,(scr_base)
        ld      h,a
        ld      l,0
        ld      d,h
        ld      e,1
        ld      (hl),0
        ld      bc,$3fff
        ldir
        ret

;;=scr hw set: the CRTC told the base and offset.
scr_hw_set:
        ld      a,(scr_base)
        ld      hl,(scr_offset)
        jp      mc_screen_offset

;;=SCR SET OFFSET: HL = the offset (made even, &000-&7FE).
scr_set_offset:
        ld      a,(scr_base)
scr_set_location:
        call    scr_set_position
        jr      scr_hw_set
;;=SCR SET BASE: A = the base (&00, &40, &80, &C0).
scr_set_base:
        ld      hl,(scr_offset)
        jr      scr_set_location
;;=SCR SET POSITION: A = the base, HL = the offset: noted (the hardware not told). Exit: the
;;same, masked.
scr_set_position:
        and     $c0
        ld      (scr_base),a
        ld      a,h
        and     $07
        ld      h,a
        res     0,l
        ld      (scr_offset),hl
        ld      a,(scr_base)
        ret
;;=SCR GET LOCATION: A = the base, HL = the offset.
scr_get_location:
        ld      a,(scr_base)
        ld      hl,(scr_offset)
        ret

;;---------------------------------------------------------------------- addresses
;;=SCR CHAR POSITION: H = a physical column, L = a row: HL = the cell's top line address,
;;B = its width in bytes. (scr_cell)

;;=scr cell
;H = a physical column, L = a row: HL = the cell's address, B = its width. (Others kept.)
scr_char_position:
scr_cell:
        push    de
        call    scr_width
        ld      b,a
        ld      a,h
        ld      h,0
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,hl
        add     hl,de                   ;5 row
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl                   ;80 row
        ld      e,a
        ld      a,b
_sc_w:  rra
        jr      c,_sc_cw
        sla     e
        rl      d
        jr      _sc_w
_sc_cw: add     hl,de                   ;+ column * width
        ld      de,(scr_offset)
        add     hl,de
        ld      a,h
        and     $07
        ld      h,a
        ld      a,(scr_base)
        or      h
        ld      h,a
        pop     de
        ret

;;=scr cell split: HL = a cell's address, B = its width: C if its bytes go round the end of
;;the screen's 2K ring (a rolled screen's seam). All kept but A.
scr_cell_split:
        ld      a,h
        cpl
        and     $07
        ret     nz                      ;(NC)
        ld      a,l
        dec     a
        add     a,b                     ;its last byte past &FF: C
        ret
;;=SCR DOT POSITION
;DE = x, HL = y (base pixels: x 0..159/319/639, y 0 at the bottom .. 199): HL = the byte's
;address, C = the pixel's mask, B = pixels in a byte - 1.
scr_dot_position:
        push    de
        ld      a,199
        sub     l                       ;the line from the top
        ld      l,a
        and     7
        add     a,a
        add     a,a
        add     a,a
        push    af                      ;its line in the cell * 8 (-> &800s)
        srl     l
        srl     l
        srl     l                       ;the cell row
        ld      h,0
        ld      b,h
        ld      c,l
        add     hl,hl
        add     hl,hl
        add     hl,bc
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl                   ;80 * row
        call    scr_ppb                 ;B = pixels in a byte, C = the left one's mask
        ld      a,b
        dec     a
        and     e                       ;which pixel in its byte
        jr      z,_sdp_m
_sdp_s: srl     c
        dec     a
        jr      nz,_sdp_s
_sdp_m: ld      a,b
_sdp_x: srl     a                       ;x / pixels in a byte
        jr      c,_sdp_xd
        srl     d
        rr      e
        jr      _sdp_x
_sdp_xd:
        dec     b
        add     hl,de
        ld      de,(scr_offset)
        add     hl,de
        ld      a,h
        and     $07
        ld      h,a
        pop     af                      ;the line * 8
        or      h
        ld      h,a
        ld      a,(scr_base)
        or      h
        ld      h,a
        pop     de
        ret

;;=SCR NEXT BYTE / PREV BYTE: HL = a screen address: the next/previous byte on its line
;;(within the 2K ring).
scr_next_byte:
        push    af
        ld      a,l
        add     a,1
        ld      l,a
        ld      a,h
        jr      nc,_snb
        inc     a
        xor     h
        and     $07
        xor     h
        ld      h,a
_snb:   pop     af
        ret
scr_prev_byte:
        push    af
        ld      a,l
        sub     1
        ld      l,a
        jr      nc,_spb
        ld      a,h
        dec     a
        xor     h
        and     $07
        xor     h
        ld      h,a
_spb:   pop     af
        ret

;;=SCR NEXT LINE / PREV LINE: HL = a screen address: the same place a line down/up.
scr_next_line:
        push    af
        ld      a,h
        add     a,$08
        ld      h,a
        and     $38
        jr      nz,_snl                 ;still in the cell
        ld      a,h
        sub     $40
        ld      h,a
        push    de
        ld      de,80
        call    scr_ring_add
        pop     de
_snl:   pop     af
        ret
scr_prev_line:
        push    af
        ld      a,h
        and     $38
        jr      z,_spl_top
        ld      a,h
        sub     $08
        ld      h,a
        pop     af
        ret
_spl_top:
        ld      a,h
        add     a,$38
        ld      h,a
        push    de
        ld      de,-80
        call    scr_ring_add
        pop     de
        pop     af
        ret

;;=scr ring add: HL = an address, DE = a step: HL + DE within its 2K ring (lines and base kept).
scr_ring_add:
        push    bc
        ld      a,h
        and     $f8
        ld      b,a
        add     hl,de
        ld      a,h
        and     $07
        or      b
        ld      h,a
        pop     bc
        ret

;;---------------------------------------------------------------------- inks in bytes
;;=SCR INK ENCODE: A = an ink: A = a byte with every pixel that ink.
scr_ink_encode:
        push    bc
        ld      c,a
        ld      a,(scr_mode)
        or      a
        jr      z,_sie0
        dec     a
        jr      z,_sie1
        ld      a,c                     ;mode 2
        rra
        sbc     a,a
        pop     bc
        ret
_sie1:  xor     a
        bit     0,c
        jr      z,_sie1b
        or      $f0
_sie1b: bit     1,c
        jr      z,_sie_r
        or      $0f
        jr      _sie_r
_sie0:  xor     a
        bit     0,c
        jr      z,_sie0a
        or      $c0
_sie0a: bit     1,c
        jr      z,_sie0b
        or      $0c
_sie0b: bit     2,c
        jr      z,_sie0c
        or      $30
_sie0c: bit     3,c
        jr      z,_sie_r
        or      $03
_sie_r: pop     bc
        ret

;;=SCR INK DECODE: A = an encoded byte: A = the ink of its first (left) pixel.
scr_ink_decode:
        push    bc
        ld      c,a
        ld      a,(scr_mode)
        or      a
        jr      z,_sid0
        dec     a
        jr      z,_sid1
        ld      a,c
        rlca
        and     1
        pop     bc
        ret
_sid1:  xor     a
        bit     7,c
        jr      z,_sid1b
        inc     a
_sid1b: bit     3,c
        jr      z,_sie_r
        or      2
        jr      _sie_r
_sid0:  jr      _spi0d                  ;(as a pixel's: C = the byte, its left pixel)

;;=scr pixel ink
;A = a screen byte, C = a pixel's mask: A = that pixel's ink.
scr_pixel_ink:
        push    bc
        and     c                       ;just its bits
        ld      b,a
        ld      a,(scr_mode)
        or      a
        jr      z,_spi0
        dec     a
        jr      z,_spi1
        ld      a,b                     ;mode 2
        or      a
        jr      z,_spi_r
        ld      a,1
        jr      _spi_r
_spi1:  ld      a,b                     ;mode 1: bit 0 in the high nibble, bit 1 in the low
        and     $0f
        ld      c,0
        jr      z,_spi1a
        ld      c,2
_spi1a: ld      a,b
        and     $f0
        ld      a,c
        jr      z,_spi_r
        inc     a
        jr      _spi_r
_spi0:  ld      a,b                     ;mode 0: move the pixel to the left one's place
        bit     0,c
        jr      z,_spi0l
        add     a,a
_spi0l: ld      c,a
_spi0d: xor     a
        bit     7,c
        jr      z,_spi0a
        or      1
_spi0a: bit     3,c
        jr      z,_spi0b
        or      2
_spi0b: bit     5,c
        jr      z,_spi0c
        or      4
_spi0c: bit     1,c
        jr      z,_spi_r
        or      8
_spi_r: pop     bc
        ret

;;---------------------------------------------------------------------- pixels
;;=SCR ACCESS: A = the graphics write mode (0 force, 1 XOR, 2 AND, 3 OR).
scr_access:
        and     3
        ld      (scr_acc),a
        ret

;;=scr write (the indirection's routine) / SCR PIXELS
;HL = a screen address, C = the pixels' mask, B = an encoded ink: written as the access
;mode says.
scr_pixels:
scr_write:
        push    de
        ld      a,b
        and     c
        ld      d,a                     ;ink's bits in the mask
        ld      a,(scr_acc)
        or      a
        jr      z,_sw_force
        dec     a
        jr      z,_sw_xor
        dec     a
        jr      z,_sw_and
        ld      a,(hl)                  ;OR
        or      d
        jr      _sw_put
_sw_xor:
        ld      a,(hl)
        xor     d
        jr      _sw_put
_sw_and:
        ld      a,c
        cpl
        or      d
        and     (hl)
        jr      _sw_put
_sw_force:
        ld      a,c
        cpl
        and     (hl)
        or      d
_sw_put:
        ld      (hl),a
        pop     de
        ret

;;=scr read (the indirection's routine): HL = a screen address, C = a pixel's mask: A = its ink.
scr_read:
        ld      a,(hl)
        jr      scr_pixel_ink

;;=SCR HORIZONTAL: A = an encoded ink, DE = the first x, BC = the last, HL = y (base pixels).
;;=SCR VERTICAL: A = an encoded ink, DE = x, HL = the first y, BC = the last. A line.
scr_horizontal:
        ld      (pl_ink),a
        ld      a,1
        jr      scr_hv
scr_vertical:
        ld      (pl_ink),a
        xor     a
        ex      de,hl                   ;DE = the first y, HL = x
scr_hv: ld      (hv_dir),a              ;DE = from, BC = to, HL = the other coordinate
        push    hl
        ld      h,b
        ld      l,c
        or      a
        sbc     hl,de
        jr      nc,_shv_n               ;to >= from
        add     hl,de
        ex      de,hl                   ;DE = the lower, HL = the higher
        or      a
        sbc     hl,de
_shv_n: inc     hl
        ld      b,h
        ld      c,l                     ;how many
        pop     hl
        ld      a,(hv_dir)
        or      a
        jr      nz,_shh
_shv:   push    bc                      ;vertical: from the lower end up, a line at a time
        ex      de,hl                   ;(DE = x, HL = y)
        call    scr_dot_position
        pop     de                      ;DE = how many
_shv_l: ld      a,(pl_ink)
        ld      b,a
        call    SCR_WRITE
        call    scr_prev_line
        dec     de
        ld      a,d
        or      e
        jr      nz,_shv_l
        ret
_shh:                                   ;horizontal: a byte at a time where it can
        push    bc
        call    scr_dot_position        ;HL -> the first, C = its mask, B = pixels a byte - 1
        inc     b
        pop     de                      ;DE = how many
_shh_l: bit     7,c                     ;at a byte's start with a whole byte to go: all of it
        jr      z,_shh_px
        ld      a,d
        or      a
        jr      nz,_shh_by
        ld      a,e
        cp      b
        jr      c,_shh_px
_shh_by:
        push    bc
        ld      c,$ff
        call    _shw
_shh_d: dec     de                      ;(DE less a byte's dots)
        djnz    _shh_d
        pop     bc
        call    scr_next_byte
        jr      _shh_t
_shh_px:
        call    _shw                    ;a dot
        dec     de
        srl     c
        jr      nc,_shh_t
        set     7,c                     ;(off the byte's end: the next's first)
        call    scr_next_byte
_shh_t: ld      a,d
        or      e
        jr      nz,_shh_l
        ret
_shw:   push    bc                      ;(SCR WRITE keeps all but AF)
        ld      a,(pl_ink)
        ld      b,a
        call    SCR_WRITE
        pop     bc
        ret

;;---------------------------------------------------------------------- boxes and rolls
;;=SCR FILL BOX
;A = an encoded ink, H = the left column, D = the right, L = the top row, E = the bottom
;(physical): the cells filled.
scr_fill_box:
        ld      (sbx_ink),a
        ld      a,d
        sub     h
        inc     a
        ld      c,a                     ;columns
        ld      a,e
        sub     l
        inc     a
        ld      b,a                     ;rows
        push    bc
        call    scr_cell                ;HL; B = the width
        ld      a,b
        pop     bc
        ld      d,a
        xor     a
_sfb_m: add     a,c
        dec     d
        jr      nz,_sfb_m
        ld      c,a                     ;bytes on a line
        ld      a,(sbx_ink)

;;=scr box
;A = an encoded ink, HL = a cell's address, C = bytes on a line, B = rows: filled.
scr_box:
        ld      e,a
_sbx_row:
        push    hl
_sbx_line:
        call    scr_run
        ld      a,h
        add     a,8
        ld      h,a
        and     $38
        jr      nz,_sbx_line
        pop     hl
        push    de
        ld      de,80
        call    scr_ring_add
        pop     de
        djnz    _sbx_row
        ret
;;=scr run: HL = a screen address, C = how many bytes (1-255), E = a byte: that many along the
;;line (round the 2K ring) set to it. BC, E, HL kept.
scr_run:
        push    hl
        push    bc
        ld      a,h
        cpl
        and     $07
        jr      nz,_srn_one
        ld      a,l
        add     a,c
        jr      nc,_srn_one
        jr      z,_srn_one              ;(it ends at the ring's end)
        push    af                      ;two pieces: to the ring's end, then from its start
        ld      a,l
        neg
        ld      c,a
        call    _srn_fill
        pop     af
        ld      c,a
        ld      a,h
        and     $f8
        ld      h,a
        ld      l,0
_srn_one:
        call    _srn_fill
        pop     bc
        pop     hl
        ret
_srn_fill:
        ld      (hl),e
        dec     c
        ret     z
        push    de
        ld      d,h
        ld      e,l
        inc     de
        ld      b,0
        ldir
        pop     de
        ret
;;=SCR FLOOD BOX
;C = an encoded ink, HL = a screen address, D = the width in bytes, E = the height in lines.
scr_flood_box:
        ld      b,e
        ld      e,c
        ld      c,d
_sflb_line:
        call    scr_run
        call    scr_next_line
        djnz    _sflb_line
        ret
;;=SCR CHAR INVERT: B, C = two encoded inks, H = a column, L = a row: the cell's pixels of
;;either ink swapped to the other (XOR with B xor C).
scr_char_invert:
        ld      a,b
        xor     c
        ld      e,a
        call    scr_cell
        ld      c,b
        call    scr_cell_split
        jr      c,_sci_slow
_sci_fl:
        push    hl
        ld      b,c
_sci_fb:
        ld      a,(hl)
        xor     e
        ld      (hl),a
        inc     hl
        djnz    _sci_fb
        pop     hl
        ld      a,h
        add     a,8
        ld      h,a
        and     $38
        jr      nz,_sci_fl
        ret
_sci_slow:
        ld      b,8
_sci_line:
        push    bc
        push    hl
        ld      b,c
_sci_b: ld      a,(hl)
        xor     e
        ld      (hl),a
        call    scr_next_byte
        djnz    _sci_b
        pop     hl
        call    scr_next_line
        pop     bc
        djnz    _sci_line
        ret
;;=SCR HW ROLL
;B = 0: the screen rolled down a row (the top row new), else up (the bottom row new); A = the
;encoded ink for the new row. (The hardware's offset moved.)
scr_hw_roll:
        push    af
        ld      a,b
        ld      (roll_dir),a
        ld      hl,(scr_offset)
        ld      de,80
        or      a
        jr      nz,_shr_up
        ld      de,-80
_shr_up:
        add     hl,de
        ld      a,h
        and     $07
        ld      h,a
        ld      (scr_offset),hl
        call    scr_hw_set
        call    scr_char_limits         ;B = the last column
        ld      d,b
        ld      h,0
        ld      l,24
        ld      a,(roll_dir)
        or      a
        jr      nz,_shr_row
        ld      l,0
_shr_row:
        ld      e,l
        pop     af
        jp      scr_fill_box

;;=SCR SW ROLL
;B = 0 down / else up, A = the encoded ink for the new row, H, D = the left and right columns,
;L, E = the top and bottom rows: the area's rows moved one (copied), the new row filled.
scr_sw_roll:
        ld      (sbx_ink),a
        ld      (roll_l),hl             ;L = top, H = left
        ld      (roll_r),de             ;E = bottom, D = right
        ld      a,e
        sub     l
        jr      z,_ssr_fill             ;one row: just fill
        ld      c,a                     ;rows to copy
        ld      a,b
        or      a
        jr      z,_ssr_down
_ssr_up:                                ;row r+1 -> r, from the top
        ld      a,(roll_l)
        ld      l,a
_ssr_u: push    bc
        ld      a,(roll_l + 1)
        ld      h,a
        push    hl
        inc     l
        call    scr_cell
        ex      de,hl                   ;DE = the source
        pop     hl
        push    hl
        call    scr_cell                ;HL = the destination
        call    scr_copy_row
        pop     hl
        inc     l
        pop     bc
        dec     c
        jr      nz,_ssr_u
        ld      a,(roll_r)              ;the bottom row new
        jr      _ssr_new
_ssr_down:
        ld      a,(roll_r)
        ld      l,a
_ssr_d: push    bc
        ld      a,(roll_l + 1)
        ld      h,a
        push    hl
        dec     l
        call    scr_cell
        ex      de,hl
        pop     hl
        push    hl
        call    scr_cell
        call    scr_copy_row
        pop     hl
        dec     l
        pop     bc
        dec     c
        jr      nz,_ssr_d
        ld      a,(roll_l)
_ssr_new:
        ld      l,a
        ld      e,a
        jr      _ssr_f
_ssr_fill:
        ld      hl,(roll_l)
        ld      e,l
_ssr_f: ld      a,(roll_l + 1)
        ld      h,a
        ld      a,(roll_r + 1)
        ld      d,a
        ld      a,(sbx_ink)
        jp      scr_fill_box

;;=scr copy row
;DE = a cell (the source), HL = a cell (the destination), on the same row widths: the
;columns from roll_l's to roll_r's copied, all 8 lines.
scr_copy_row:
        ld      a,(roll_r + 1)
        ld      b,a
        ld      a,(roll_l + 1)
        ld      c,a
        ld      a,b
        sub     c
        inc     a
        ld      c,a                     ;columns
        call    scr_width
        ld      b,a
        xor     a
_scr_mw:
        add     a,c
        djnz    _scr_mw
        ld      c,a                     ;bytes on a line
        ld      b,8
_scr_l: push    bc
        push    de
        push    hl
        ld      b,c
_scr_b: ld      a,(de)
        ld      (hl),a
        ex      de,hl
        call    scr_next_byte
        ex      de,hl
        call    scr_next_byte
        djnz    _scr_b
        pop     hl
        call    scr_next_line
        pop     de
        ex      de,hl
        call    scr_next_line
        ex      de,hl
        pop     bc
        djnz    _scr_l
        ret

;;---------------------------------------------------------------------- matrices
;;=scr expand
;A = a matrix row (8 pixels): the masks for it, at (DE) on: 1, 2 or 4 bytes (mode 2, 1, 0);
;each byte has 1s where the pixels are set. DE moved past them. B kept.
scr_expand:
        push    bc
        push    hl
        ld      c,a
        ld      a,(scr_mode)
        or      a
        jr      z,_sx0
        dec     a
        jr      z,_sx1
        ld      a,c
        ld      (de),a
        inc     de
        jr      _sx_r
_sx1:   ld      a,c                     ;the left four, twice
        rrca
        rrca
        rrca
        rrca
        xor     c
        and     $0f
        xor     c
        ld      (de),a
        inc     de
        ld      a,c                     ;the right four, twice
        rlca
        rlca
        rlca
        rlca
        xor     c
        and     $f0
        xor     c
        ld      (de),a
        inc     de
        jr      _sx_r
_sx0:   ld      b,4
_sx0l:  xor     a
        rl      c
        jr      nc,_sx0a
        or      $aa
_sx0a:  rl      c
        jr      nc,_sx0b
        or      $55
_sx0b:  ld      (de),a
        inc     de
        djnz    _sx0l
_sx_r:  pop     hl
        pop     bc
        ret
;;=SCR UNPACK: HL -> a matrix, DE -> an area: the matrix as masks for the mode (8, 16 or 32
;;bytes: set pixels all 1s).
scr_unpack:
        ld      b,8
_su:    ld      a,(hl)
        inc     hl
        call    scr_expand
        djnz    _su
        ret

;;=SCR REPACK
;A = an encoded ink, H = a column, L = a row, DE -> 8 bytes: the cell's matrix, 1 where its
;pixels are that ink.
scr_repack:
        call    scr_ink_decode
        ld      (rp_ink),a
        call    scr_cell                ;HL, B = width
        ld      c,8
_srp_l: push    bc
        push    hl
        ld      a,b
        push    de
        call    scr_row_bits            ;A = the row's bits (pixels == rp_ink)
        pop     de
        ld      (de),a
        inc     de
        pop     hl
        call    scr_next_line
        pop     bc
        dec     c
        jr      nz,_srp_l
        ret

;;=scr row bits
;HL = a cell's line: A = 8 bits, 1 for each pixel of ink rp_ink (left = bit 7).
scr_row_bits:
        ld      d,0
        ld      e,8
_srb_b: call    scr_ppb
_srb_p: ld      a,(hl)
        call    scr_pixel_ink
        push    hl
        ld      hl,rp_ink
        cp      (hl)
        pop     hl
        scf
        jr      z,_srb_s
        or      a
_srb_s: rl      d
        dec     e
        jr      z,_srb_done
        srl     c
        djnz    _srb_p
        call    scr_next_byte
        jr      _srb_b
_srb_done:
        ld      a,d
        ret

;;=scr ppb: B = pixels in a byte, C = the first (left) pixel's mask.
scr_ppb:
        ld      a,(scr_mode)
        ld      bc,$02aa
        or      a
        ret     z
        ld      bc,$0488
        dec     a
        ret     z
        ld      bc,$0880
        ret
