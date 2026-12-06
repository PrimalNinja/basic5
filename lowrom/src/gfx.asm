;; gfx.asm - the graphics VDU: the origin, the graphics cursor and window, pens, plotting,
;; testing, lines (with a mask), characters at the graphics cursor, filling.
;;
;; Coordinates: the user's are relative to the origin; the standard ones are 0-639 across and
;; 0-399 up (whatever the mode); base pixels are the mode's (x/4, x/2 or x; y/2). The window
;; is kept in standard coordinates, its sides on byte edges (8 across, 2 up).

;;=GRA INITIALISE: pens 1 and 0, the origin 0,0, the whole screen, the defaults.
gra_initialise:
        ld      a,1
        ld      (gra_pen),a
        xor     a
        ld      (gra_paper),a
        ld      hl,0
        ld      (gra_ox),hl
        ld      (gra_oy),hl
        call    gra_default
gra_mode_changed:
        call    gra_home
        ld      (gra_wl),hl
        ld      (gra_wb),hl
        ld      hl,639
        ld      (gra_wr),hl
        ld      hl,399
        ld      (gra_wt),hl
        jr      gra_encode

;;=GRA RESET / GRA DEFAULT: the line mask, first point, background and write mode to their start.
gra_reset:
gra_default:
        ld      a,$ff
        ld      (gra_mask),a
        ld      a,1
        ld      (gra_first),a
        xor     a
        ld      (gra_back),a
        jp      scr_access

;;=gra encode: the pens encoded.
gra_encode:
        ld      a,(gra_pen)
        call    scr_ink_encode
        ld      (gra_penenc),a
        ld      a,(gra_paper)
        call    scr_ink_encode
        ld      (gra_paperenc),a
        ret

;;=GRA SET PEN / PAPER: A = an ink.  GET PEN / PAPER: A.
gra_set_pen:
        and     $0f
        ld      (gra_pen),a
        jr      gra_encode
gra_set_paper:
        and     $0f
        ld      (gra_paper),a
        jr      gra_encode
gra_get_pen:
        ld      a,(gra_pen)
        ret
gra_get_paper:
        ld      a,(gra_paper)
        ret
;;=GRA SET BACK: A = 0 the paper written in lines' gaps and characters, else not.
gra_set_back:
        ld      (gra_back),a
        ret
;;=GRA SET FIRST: A = 0: lines leave out their first point.
gra_set_first:
        ld      (gra_first),a
        ret
;;=GRA SET LINE MASK: A = the mask (bit 7 first; 1 the pen, 0 the paper or nothing).
gra_set_line_mask:
        ld      (gra_mask),a
        ret

;;=GRA MOVE ABSOLUTE / RELATIVE: DE = x, HL = y.  ASK CURSOR: DE, HL.
gra_move_relative:
        call    gra_rel
gra_move_absolute:
        ld      (gra_x),de
        ld      (gra_y),hl
        ret
gra_ask_cursor:
        ld      de,(gra_x)
        ld      hl,(gra_y)
        ret
;;=gra rel: DE, HL (relative) + the cursor.
gra_rel:                                ;(BC kept)
        push    hl
        ld      hl,(gra_x)
        add     hl,de
        ex      de,hl
        pop     hl
        push    de
        ld      de,(gra_y)
        add     hl,de
        pop     de
        ret

;;=GRA SET ORIGIN: DE, HL (standard): the origin; the cursor there.  GET ORIGIN.
gra_set_origin:
        ld      (gra_ox),de
        ld      (gra_oy),hl
gra_home:                               ;the cursor to the origin (HL = 0)
        ld      hl,0
        ld      (gra_x),hl
        ld      (gra_y),hl
        ret
gra_get_origin:
        ld      de,(gra_ox)
        ld      hl,(gra_oy)
        ret

;;=GRA WIN WIDTH: DE, HL = two x edges (standard): the window's left and right.
gra_win_width:
        call    gra_order
        ld      a,e
        and     $f8
        ld      e,a
        ld      a,l
        or      $07
        ld      l,a
        call    gra_clip_x
        ld      (gra_wl),de
        ld      (gra_wr),hl
        ret
;;=GRA WIN HEIGHT: DE, HL = two y edges: the window's top and bottom.
gra_win_height:
        call    gra_order
        res     0,e
        set     0,l
        call    gra_clip_y
        ld      (gra_wb),de
        ld      (gra_wt),hl
        ret
;;=GRA GET W WIDTH: DE = left, HL = right.  GET W HEIGHT: DE = top, HL = bottom.
gra_get_w_width:
        ld      de,(gra_wl)
        ld      hl,(gra_wr)
        ret
gra_get_w_height:                       ;(as the firmware gives them: the top's row's
        ld      de,(gra_wt)             ;bottom edge, the bottom's row's top)
        dec     de
        ld      hl,(gra_wb)
        inc     hl
        ret
;;=gra order: DE <= HL (signed).
gra_order:
        push    hl
        or      a
        sbc     hl,de
        pop     hl
        ret     p                       ;(HL - DE >= 0 ... sign test)
        ex      de,hl
        ret
;;=gra clip x / y: DE..HL kept within 0..639 / 0..399.
gra_clip_x:                             ;(BC kept)
        push    bc
        ld      bc,639
        jr      gra_clip
gra_clip_y:
        push    bc
        ld      bc,399
gra_clip:
        call    _gclip
        ex      de,hl
        call    _gclip
        ex      de,hl
        pop     bc
        ret
_gclip: bit     7,h                     ;HL within 0..BC
        jr      nz,_gcz
        push    hl
        or      a
        sbc     hl,bc
        pop     hl
        ret     c
        ld      h,b
        ld      l,c
        ret
_gcz:   ld      hl,0
        ret

;;=GRA CLEAR WINDOW: the window in the paper; the cursor to the origin. (The window's sides
;;are on byte edges: whole bytes are written.)
gra_clear_window:
        ld      hl,(gra_wr)             ;bytes a row
        ld      de,(gra_wl)
        or      a
        sbc     hl,de
        ld      b,3
_gcw_n: srl     h
        rr      l
        djnz    _gcw_n
        inc     l
        ld      a,l
        ld      (gc_acc),a
        ld      hl,(gra_wb)             ;base rows: bottom/2 .. top/2: how many
        sra     h
        rr      l
        push    hl
        ex      de,hl
        ld      hl,(gra_wt)
        sra     h
        rr      l
        or      a
        sbc     hl,de
        inc     hl
        ld      (gc_y),hl
        ld      de,(gra_wl)             ;the bottom row's address
        call    gra_x_base
        pop     hl
        call    scr_dot_position
_gcw_row:
        push    hl
        ld      a,(gc_acc)
        ld      b,a
        ld      a,(gra_paperenc)
        ld      (hl),a                  ;the row within its 2K? then copied along
        dec     b
        jr      z,_gcw_e
        push    hl
        ld      c,b
        ld      b,0
        ld      a,h
        or      $f8
        ld      h,a
        add     hl,bc
        pop     hl
        jr      c,_gcw_w
        ld      d,h
        ld      e,l
        inc     de
        ldir
        jr      _gcw_e
_gcw_w: ld      b,c
        inc     b
        ld      a,(hl)
_gcw_b: ld      (hl),a
        inc     l                       ;(the next byte: its low byte, unless it carries)
        jr      nz,_gcw_c
        dec     l
        call    scr_next_byte
_gcw_c: djnz    _gcw_b
_gcw_e: pop     hl                      ;the row above
        call    scr_prev_line
        push    hl
        ld      hl,(gc_y)
        dec     hl
        ld      (gc_y),hl
        ld      a,h
        or      l
        pop     hl
        jr      nz,_gcw_row
_gcw_done:
        jp      gra_home

;;=gra x base: DE = a standard x: DE = the base pixel's x.
gra_x_base:
        ld      a,(scr_mode)
        cp      2
        ret     z
        sra     d
        rr      e
        or      a
        ret     nz
        sra     d
        rr      e
        ret

;;=gra std: DE, HL (user): DE, HL standard. As the firmware does it: the point and the origin
;;each taken toward 0 to a whole base pixel (x: 4, 2, 1 by the mode; y: 2), then added.
gra_std:                                ;(BC kept)
        push    bc
        push    hl
        ex      de,hl                   ;HL = x
        ld      a,(scr_mode)            ;A = x's mask: 3 >> the mode
        ld      b,a
        inc     b
        ld      a,6
_gs_m:  srl     a
        djnz    _gs_m
        push    af
        call    _gs_t
        ex      de,hl
        ld      hl,(gra_ox)
        pop     af
        call    _gs_t
        add     hl,de
        ex      de,hl                   ;DE = x
        pop     hl
        push    de
        call    _gs_t1
        ex      de,hl
        ld      hl,(gra_oy)
        call    _gs_t1
        add     hl,de                   ;HL = y
        pop     de
        pop     bc
        ret
_gs_t1: ld      a,1
_gs_t:                                  ;HL toward 0 to a multiple of A + 1 (A = 0, 1, 3)
        ld      c,a
        bit     7,h
        jp      z,_gs_p
        ld      b,0
        add     hl,bc
_gs_p:  ld      a,c
        cpl
        and     l
        ld      l,a
        ret

;;=gra out: DE, HL (standard): A = 0 (Z) if inside the window, else the sides it's beyond:
;;bit 3 left, 2 right, 1 below, 0 above. All else kept.
gra_out:
        push    bc
        push    hl
        push    de
        ex      de,hl                   ;HL = x
        xor     a
        ld      bc,(gra_wl)
        call    _go_lt                  ;x < the left
        ld      b,h
        ld      c,l
        ld      hl,(gra_wr)
        call    _go_lt                  ;the right < x
        pop     de
        pop     hl
        ld      bc,(gra_wb)
        call    _go_lt                  ;y < the bottom
        push    hl
        ld      b,h
        ld      c,l
        ld      hl,(gra_wt)
        call    _go_lt                  ;the top < y
        pop     hl
        pop     bc
        or      a
        ret
_go_lt: push    hl                      ;HL < BC (signed): into A from the bottom. HL kept.
        or      a
        sbc     hl,bc
        jp      pe,_gol_v
        add     hl,hl
        jr      _gol_d
_gol_v: add     hl,hl
        ccf
_gol_d: pop     hl
        rla
        ret
;;=gra base: DE, HL (standard): DE, HL base pixels.
gra_base:
        call    gra_x_base
        sra     h
        rr      l
        ret

;;=gra plot (the indirection's routine): DE, HL (user): the point in the pen (in the window).
gra_plot:
        call    gra_std
gra_plot_std:
        call    gra_out
        ret     nz
        call    gra_base
        call    scr_dot_position
        ld      a,(gra_penenc)
        ld      b,a
        jp      SCR_WRITE

;;=GRA PLOT ABSOLUTE / RELATIVE: the cursor moved there, the point plotted.
gra_plot_relative:
        call    gra_rel
gra_plot_absolute:
        call    gra_move_absolute
        jp      GRA_PLOT

;;=gra test (the indirection's routine): DE, HL (user): A = the ink there (the paper outside).
gra_test:
        call    gra_std
        call    gra_out
        ld      a,(gra_paper)
        ret     nz
        call    gra_base
        call    scr_dot_position
        jp      SCR_READ
;;=GRA TEST ABSOLUTE / RELATIVE: the cursor moved there; A = its ink.
gra_test_relative:
        call    gra_rel
gra_test_absolute:
        call    gra_move_absolute
        jp      GRA_TEST

;;=GRA LINE ABSOLUTE / RELATIVE: a line from the cursor to DE, HL; the cursor moved there.
gra_line_relative:
        call    gra_rel
gra_line_absolute:
        jp      GRA_LINE

;;=gra line (the indirection's routine)
;DE, HL (user): a line there from the cursor, in base pixels, each point in the window as the
;mask says (1 the pen; 0 the paper, or nothing with a transparent background). As the original:
;drawn along its longer side the way that goes up (the mask from that end), the other side
;rounded to the nearest (a half: on); the point left out (first point off) is the cursor's.
gra_line:
        push    de
        push    hl
        call    gra_cur_base
        ld      (ln_x),de
        ld      (ln_y),hl
        pop     hl
        pop     de
        ld      (gra_x),de
        ld      (gra_y),hl
        call    gra_from_user
        ld      (ln_x2),de
        ld      (ln_y2),hl
        ;both ends beyond the same side of the window: nothing of it shows. A whole-mask line
        ;straight across or straight up with both ends in the window: the quick way
        call    gl_in_base
        ld      b,a
        ld      de,(ln_x)
        ld      hl,(ln_y)
        call    gl_in_base
        ld      c,a
        and     b
        ret     nz
        ld      a,c
        or      b
        ld      (ln_clip),a             ;(0: all of it is in the window: no point needs testing)
        jr      nz,_gl_gen
        ld      a,(gra_mask)
        inc     a
        jr      nz,_gl_gen
        ld      a,(gra_first)
        or      a
        jr      z,_gl_gen
        ld      bc,(ln_y2)              ;(DE = the start's x, HL = its y)
        or      a
        sbc     hl,bc
        add     hl,bc
        ld      a,(gra_penenc)
        jr      nz,_gl_nh
        ld      bc,(ln_x2)
        jp      scr_horizontal
_gl_nh: push    hl
        ld      hl,(ln_x2)
        or      a
        sbc     hl,de
        pop     hl
        jp      z,scr_vertical
_gl_gen:
        ld      hl,(ln_y2)
        ld      de,(ln_y)
        call    _gl_d
        push    hl                      ;dy
        ld      hl,(ln_x2)
        ld      de,(ln_x)
        call    _gl_d                   ;dx
        pop     de
        or      a
        sbc     hl,de
        ld      hl,ln_x                 ;dx >= dy: along x, else along y
        ld      de,ln_y
        jr      nc,_gl_xm
        ex      de,hl
_gl_xm: ld      (ln_pm),hl
        ld      (ln_pn),de
        ex      de,hl                   ;the other side: its sign, 2 * its length
        call    _gl_ld
        call    _gl_d
        push    bc
        add     hl,hl
        ld      (ln_a),hl
        ld      hl,(ln_pm)              ;the long side: n, e = -n, 2n
        call    _gl_ld
        call    _gl_d
        ld      (ln_n),hl
        push    hl
        call    neg_hl
        ld      (ln_e),hl
        pop     hl
        add     hl,hl
        ld      (ln_b),hl
        pop     de                      ;E = the other side's step
        ld      a,(gra_first)
        dec     c                       ;the long side going up? else from the other end
        ld      c,a                     ;C = the first point plotted, B = the last
        ld      b,1
        jr      z,_gl_ns
        ld      b,a
        ld      c,1
        ld      hl,(ln_x2)
        ld      (ln_x),hl
        ld      hl,(ln_y2)
        ld      (ln_y),hl
        xor     a
        sub     e
        ld      e,a
_gl_ns: ld      (ln_plot),bc
        ld      a,e
        ld      (ln_sm),a
_gl_loop:
        ld      hl,(ln_n)
        ld      a,h
        or      l
        ld      a,(ln_plot)
        jr      nz,_gl_p
        or      a                       ;(the last point)
        jr      z,_gl_p
        ld      a,(ln_last)
_gl_p:  or      a
        call    nz,gl_point
        ld      a,1
        ld      (ln_plot),a
        ld      hl,(ln_n)
        ld      a,h
        or      l
        ret     z
        dec     hl
        ld      (ln_n),hl
        ld      hl,(ln_pm)              ;on along the long side
        call    _gl_inc
        ld      hl,(ln_e)
        ld      de,(ln_a)
        add     hl,de
        bit     7,h
        jr      nz,_gl_e
        ld      de,(ln_b)               ;and the other way
        or      a
        sbc     hl,de
        ld      (ln_e),hl
        ld      hl,(ln_pn)
        ld      a,(ln_sm)
        dec     a
        jr      nz,_gl_dec
        call    _gl_inc
        jr      _gl_loop
_gl_dec:
        ld      a,(hl)
        dec     (hl)
        or      a
        jr      nz,_gl_loop
        inc     hl
        dec     (hl)
        jr      _gl_loop
_gl_e:  ld      (ln_e),hl
        jr      _gl_loop
_gl_inc:
        inc     (hl)
        ret     nz
        inc     hl
        inc     (hl)
        ret
_gl_ld:                                 ;HL -> ln_x / ln_y: DE = it, HL = its end's (4 on)
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        inc     hl
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ret
_gl_d:  or      a                       ;HL = |HL - DE|, BC = its sign (1 / -1)
        sbc     hl,de
        ld      bc,1
        ret     p
        ld      bc,-1
        jp      neg_hl

;;=gl point: the line's point at (ln_x, ln_y) (base), as the mask says.
gl_point:
        ld      a,(gra_mask)
        rlca
        ld      (gra_mask),a
        ld      a,(gra_penenc)
        jr      c,_glp_ink
        ld      a,(gra_back)
        or      a
        ret     nz
        ld      a,(gra_paperenc)
_glp_ink:
        ld      (pl_ink),a
        ld      de,(ln_x)
        ld      hl,(ln_y)
        ld      a,(ln_clip)
        or      a
        jr      z,gl_put_nw
gl_put_base:                            ;DE, HL base: in the window? then (pl_ink) written
        call    gl_in_base              ;(DE, HL kept)
        ret     nz
gl_put_nw:                              ;(known to be in it)
        push    de
        push    hl
        call    scr_dot_position
gl_put_at:                              ;(HL = its address, C = its mask)
        ld      a,(pl_ink)
        ld      b,a
        call    SCR_WRITE
        pop     hl
        pop     de
        ret
;;=gl in base: DE, HL (base pixels): A = 0 (Z) if inside the window, else the sides it's
;;beyond (as gra out).
gl_in_base:
        push    de
        push    hl
        ex      de,hl                   ;standard x = base x * scale
        ld      a,(scr_mode)
        cp      2
        jr      z,_gib_x
        add     hl,hl
        or      a
        jr      nz,_gib_x
        add     hl,hl
_gib_x: ex      de,hl
        add     hl,hl
        call    gra_out
        pop     hl
        pop     de
        ret

;;=neg hl / neg de
neg_hl:
        xor     a
        sub     l
        ld      l,a
        sbc     a,a
        sub     h
        ld      h,a
        ret
neg_de:
        xor     a
        sub     e
        ld      e,a
        sbc     a,a
        sub     d
        ld      d,a
        ret

;;=GRA WR CHAR: A = a character: its matrix drawn with its top left at the cursor (in the pen;
;;the paper too unless transparent); the cursor moved right by its width.
gra_wr_char:
        call    txt_matrix
        ld      (gw_mat),hl
        call    gra_cur_base
        ld      (gw_x),de
        ld      (gw_y),hl
        ld      c,8
_gwc_row:
        push    bc
        ld      hl,(gw_mat)
        ld      a,(hl)
        inc     hl
        ld      (gw_mat),hl
        ld      (gw_bits),a
        ld      de,(gw_x)
        ld      b,8
_gwc_px:
        push    bc
        push    de
        ld      a,(gw_bits)
        rlca
        ld      (gw_bits),a
        ld      a,(gra_penenc)
        jr      c,_gwc_ink
        ld      a,(gra_back)
        or      a
        jr      nz,_gwc_skip
        ld      a,(gra_paperenc)
_gwc_ink:
        ld      (pl_ink),a
        ld      hl,(gw_y)
        call    gl_put_base
_gwc_skip:
        pop     de
        inc     de
        pop     bc
        djnz    _gwc_px
        ld      hl,(gw_y)
        dec     hl
        ld      (gw_y),hl
        pop     bc
        dec     c
        jr      nz,_gwc_row
        call    scr_ppb                 ;the cursor on by 8 base pixels: 64 / pixels in a byte
        ld      a,$80
_gwc_mv:
        rrca
        srl     b
        jr      nz,_gwc_mv
        ld      e,a
        ld      d,b
        ld      hl,(gra_x)
        add     hl,de
        ld      (gra_x),hl
        ret

;;=gra cur base: DE, HL = the cursor in base pixels.
gra_cur_base:
        ld      de,(gra_x)
        ld      hl,(gra_y)
;;=GRA FROM USER: DE, HL (user): DE, HL base pixels.
gra_from_user:
        call    gra_std
        jp      gra_base

;;=GRA FILL
;A = an ink, HL -> a buffer, DE = its length: the area around the cursor (pixels that are
;neither the pen's ink nor this one, joined across and up/down) filled in the ink. C if it was
;all done, NC if the buffer ran out. Spans across: each found from one place, walked left, then
;filled right from its address; the places above and below that start runs go on the buffer.
gra_fill:
        call    scr_ink_encode
        ld      (pl_ink),a
        ld      (gf_buf),hl
        ld      (gf_sp),hl
        add     hl,de
        ld      (gf_end),hl
        ld      a,1
        ld      (gf_ok),a
        ld      a,(scr_mode)            ;the window's left and right in base pixels
        ld      hl,(gra_wl)
        ld      de,(gra_wr)
_gfw:   cp      2
        jr      z,_gfw_d
        srl     d                       ;right: down
        rr      e
        srl     h                       ;left: up
        rr      l
        jr      nc,_gfw_n
        inc     hl
_gfw_n: inc     a
        jr      _gfw
_gfw_d: ld      (gf_xl),hl
        ld      (gf_xr),de
        call    gra_cur_base
        call    gl_in_base              ;(the places put on the buffer are in the window)
        call    z,gf_push
_gf_next:
        call    gf_pop
        jp      nc,_gf_done
        ld      (gf_y),hl
        call    scr_dot_position        ;HL = its address, C = its mask (DE kept)
        call    gf_rd
        jr      nc,_gf_next
_gf_lw: ld      a,(gf_xl)               ;left while it can be filled
        cp      e
        jr      nz,_gf_l1
        ld      a,(gf_xl + 1)
        cp      d
        jr      z,_gf_le
_gf_l1: dec     de
        rlc     c
        call    c,scr_prev_byte
        call    gf_rd
        jr      c,_gf_lw
        inc     de
        rrc     c
        call    c,scr_next_byte
_gf_le: push    hl                      ;the span's left: the lines above and below, theirs
        call    scr_prev_line
        ld      (gf_ua),hl
        pop     hl
        push    hl
        call    scr_next_line
        ld      (gf_da),hl
        ld      hl,(gf_y)
        inc     hl
        call    gl_in_base
        sub     1
        sbc     a,a
        ld      (gf_uok),a
        dec     hl
        dec     hl
        call    gl_in_base
        sub     1
        sbc     a,a
        ld      (gf_dok),a
        xor     a
        ld      (gf_urun),a
        ld      (gf_drun),a
        pop     hl
_gf_sp: call    gf_rd
        jr      nc,_gf_next
        ld      a,(pl_ink)
        ld      b,a
        call    SCR_WRITE
        push    hl
        ld      hl,gf_uok
        ld      b,0
        call    gf_side
        ld      hl,gf_dok
        ld      b,2
        call    gf_side
        pop     hl
        ld      a,(gf_xr)               ;the window's right?
        cp      e
        jr      nz,_gf_r1
        ld      a,(gf_xr + 1)
        cp      d
        jp      z,_gf_next
_gf_r1: inc     de
        rrc     c
        jr      nc,_gf_sp
        call    scr_next_byte
        push    hl
        ld      hl,(gf_ua)
        call    scr_next_byte
        ld      (gf_ua),hl
        ld      hl,(gf_da)
        call    scr_next_byte
        ld      (gf_da),hl
        pop     hl
        jr      _gf_sp
_gf_done:
        ld      hl,(gf_buf)             ;(HL as it was)
        ld      a,(gf_ok)
        rra
        ret
;;=gf rd: HL, C = a pixel: C if it's to be filled (neither the pen's ink nor the fill's).
gf_rd:  ld      a,(gra_penenc)
        xor     (hl)
        and     c
        jr      z,_gfr_no
        ld      a,(pl_ink)
        xor     (hl)
        and     c
        scf
        ret     nz
_gfr_no:
        or      a
        ret
;;=gf side: HL -> a side's record (in the window &FF, in a run, its address), B = 0 above, 2
;;below, C = the mask, DE = x: a run's first place there (one to fill) put on the buffer.
gf_side:
        ld      a,(hl)
        inc     hl
        rra
        jr      nc,_gs_no
        push    hl
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        call    gf_rd
        pop     hl
        jr      nc,_gs_no
        ld      a,(hl)
        ld      (hl),1
        or      a
        ret     nz
        ld      hl,(gf_y)
        inc     hl
        bit     1,b
        jp      z,_gsd_p
        dec     hl
        dec     hl
_gsd_p:  push    bc
        call    gf_push
        pop     bc
        ret
_gs_no: ld      (hl),0
        ret
;;=gf push / pop: DE, HL on / off the buffer (C popped; NC empty).
gf_push:
        push    hl
        push    de
        ld      hl,(gf_sp)
        ld      bc,4
        add     hl,bc
        ld      bc,(gf_end)
        or      a
        sbc     hl,bc
        jr      z,_gfp_ok
        jr      c,_gfp_ok
        xor     a
        ld      (gf_ok),a
        pop     de
        pop     hl
        ret
_gfp_ok:
        ld      hl,(gf_sp)
        pop     de
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        pop     bc
        ld      (hl),c
        inc     hl
        ld      (hl),b
        inc     hl
        ld      (gf_sp),hl
        ld      h,b
        ld      l,c
        ret
gf_pop:
        ld      hl,(gf_sp)
        ld      de,(gf_buf)
        or      a
        sbc     hl,de
        ret     z
        add     hl,de
        dec     hl                      ;(read from the RAM: the buffer can be under this ROM)
        rst     $20
        ld      b,a
        dec     hl
        rst     $20
        ld      c,a
        dec     hl
        rst     $20
        ld      d,a
        dec     hl
        rst     $20
        ld      e,a
        ld      (gf_sp),hl
        ld      h,b
        ld      l,c
        scf
        ret
