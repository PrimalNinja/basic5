;; gfx.asm - the screen, graphics and keyboard statements and functions.

GRA_LINE_ABSOLUTE equ   $bbf6

;;=MODE n
cmd_mode:
        call    eval_byte
        cp      4                       ;(MODE 3: mode 2's screen, the text written by c/mode3.asm)
        jr      c,_mode_set
        cp      9                       ;MODE 9: the GUI's (ROM D, d/gui.asm)
        jp      nz,improper
        call    gt_romd
        jp      gui_mode
_mode_set:
        cp      3
        jr      nz,_mode_c
        ld      a,(romc_ok)             ;(MODE 3's writer is ROM C's: without it, MODE 2)
        add     a,2
_mode_c:
        ld      c,a                     ;leaving MODE 9: its entries in the data memory go (ROM D)
        ld      a,(gui_m)
        cp      9
        ld      a,c
        call    z,gui_leave
        ld      (gui_m),a
        call    vdp_close_if            ;(BASIC5's VDP: its sprites are for the old mode)
        push    hl
        xor     a
        ld      (m3_skip),a
        ld      hl,m3_flags             ;(a new mode: every stream's window is the whole screen again)
        res     4,(hl)
        ld      a,c
        cp      3
        jr      nz,_mode_fw
        dec     a                       ;MODE 3: the firmware's mode 2
_mode_fw:
        call    sel_main                ;(main RAM at &4000: it may be the screen cleared)
        call    SCR_SET_MODE
        call    sel_back
        pop     hl
        ret

;;=INK i, c[, c2]
cmd_ink:
        call    eval_byte
        cp      16
        jp      nc,improper
        push    af
        call    comma
        call    two_colours             ;B, C
        pop     af
        push    hl
        call    SCR_SET_INK
        pop     hl
        ret

;;=BORDER c[, c2]
cmd_border:
        call    two_colours
        push    hl
        call    SCR_SET_BORDER
        pop     hl
        ret

;;=two colours
;c[, c2] (0-31): B = c, C = c2 (c if there's no c2).
two_colours:
        call    eval_byte
        cp      32
        jp      nc,improper
        ld      b,a
        ld      c,a
        call    skipsp
        cp      ','
        ret     nz
        push    bc
        call    nextc
        call    eval_byte
        cp      32
        jp      nc,improper
        pop     bc
        ld      c,a
        ret

;;=CLG [ink]
cmd_clg:
        call    at_end
        jr      c,_clg_go
        call    eval_byte
        push    hl
        call    GRA_SET_PAPER
        pop     hl
_clg_go:
        push    hl
        call    sel_main
        call    GRA_CLEAR_WINDOW
        call    sel_back
        pop     hl
        ret

;;=x y
;"x, y": DE = x, HL = y; the text pointer is left in gfx_text.
gfx_xy:
        call    eval_int
        push    de
        call    comma
        call    eval_int
        ld      (gfx_text),hl
        ex      de,hl
        pop     de
        ret

;;=ink mode
;An optional ", ink[, mode]" after x, y (text at gfx_text): set. HL = the text after.
gfx_ink_mode:
        ld      hl,(gfx_text)
        call    skipsp
        cp      ','
        ret     nz
        call    nextc
        cp      ','
        jr      z,_gim_mode
        call    eval_byte
        push    hl
        call    GRA_SET_PEN
        pop     hl
        call    skipsp
        cp      ','
        ret     nz
        call    nextc
_gim_mode:
        call    eval_byte
        push    hl
        call    SCR_ACCESS
        pop     hl
        ret

;;=PLOT / PLOTR / DRAW / DRAWR / MOVE / MOVER x, y[, ink[, mode]]
cmd_plot:
        ld      bc,GRA_PLOT_ABSOLUTE
        jr      _gfx_cmd
cmd_plotr:
        ld      bc,GRA_PLOT_RELATIVE
        jr      _gfx_cmd
cmd_draw:
        ld      bc,GRA_LINE_ABSOLUTE
        jr      _gfx_cmd
cmd_drawr:
        ld      bc,GRA_LINE_RELATIVE
        jr      _gfx_cmd
cmd_move:
        ld      bc,GRA_MOVE_ABSOLUTE
        jr      _gfx_cmd
cmd_mover:
        ld      bc,GRA_MOVE_RELATIVE
_gfx_cmd:
        push    bc
        call    gfx_xy                  ;DE = x, HL = y
        push    de
        push    hl
        call    gfx_ink_mode            ;(ink and mode before it's drawn)
        ld      (gfx_text),hl
        pop     hl
        pop     de
        pop     bc
        call    _gfx_call_bc
        ld      hl,(gfx_text)
        ret
;(the firmware draws or reads with main RAM at &4000: the second screen may be the one, not
;the program's block)
_gfx_call_bc:
        call    sel_main
        call    _gfx_bc
        jp      sel_back
_gfx_bc:
        push    bc
        ret

;;=FILL ink
cmd_fill:
        call    eval_byte
        push    hl
        push    af
        ld      hl,(free_end)           ;the free space below the strings for its work
        ld      de,(hi_arr_end)         ;(above &3FFF: the firmware uses it)
        or      a
        sbc     hl,de
        ex      de,hl                   ;HL = the space, DE = its size
        pop     af
        call    sel_main
        call    GRA_FILL
        call    sel_back
        pop     hl
        ret

;;=MASK m[, first]
cmd_mask:
        cp      ','
        jr      z,_mask_first
        call    eval_byte
        push    hl
        call    GRA_SET_LINE_MASK
        pop     hl
        call    skipsp
        cp      ','
        ret     nz
_mask_first:
        call    nextc
        call    eval_byte
        push    hl
        call    GRA_SET_FIRST
        pop     hl
        ret

;;=GRAPHICS PEN p[, mode] / GRAPHICS PAPER p
cmd_graphics:
        cp      '"'                     ;GRAPHICS "text" (or a$): the display (sprite.asm)
        jp      z,graphics_text
        cp      $03
        jp      z,graphics_text
        cp      $ed                     ;USING, START, STOP, SWAP: the second screen
        jp      z,graphics_using
        cp      $ce
        jp      z,graphics_stop
        cp      $e7
        jp      z,graphics_swap
        cp      $0d
        jp      z,graphics_start
        cp      $bb                     ;PEN
        jr      z,_graphics_pen
        cp      $ba                     ;PAPER
        jr      z,_graphics_paper
        call    gt_romd                 ;FRAME, FILL, ROUND, READ: ROM D's (d/gui.asm)
        jp      gui_graphics
_graphics_paper:
        call    nextc
        call    eval_byte
        push    hl
        call    GRA_SET_PAPER
        pop     hl
        ret
_graphics_pen:
        call    nextc
        cp      ','
        jr      z,_graphics_mode
        call    eval_byte
        push    hl
        call    GRA_SET_PEN
        pop     hl
        call    skipsp
        cp      ','
        ret     nz
_graphics_mode:
        call    nextc
        call    eval_byte
        push    hl
        call    GRA_SET_BACK
        pop     hl
        ret

;;=ORIGIN x, y[, left, right, top, bottom]
cmd_origin:
        call    gfx_xy
        push    hl
        call    GRA_SET_ORIGIN
        pop     hl
        ld      hl,(gfx_text)
        call    skipsp
        cp      ','
        ret     nz
        call    nextc
        call    eval_int
        ld      (sub_buf),de            ;left, right, top, bottom
        call    comma
        call    eval_int
        ld      (sub_buf+2),de
        call    comma
        call    eval_int
        ld      (sub_buf+4),de
        call    comma
        call    eval_int
        ld      (sub_buf+6),de
        push    hl
        ld      de,(sub_buf)
        ld      hl,(sub_buf+2)
        call    GRA_WIN_WIDTH
        ld      de,(sub_buf+4)
        ld      hl,(sub_buf+6)
        call    GRA_WIN_HEIGHT
        pop     hl
        ret

;;=TAG [#n] / TAGOFF [#n]
cmd_tag:
        ld      c,$ff
        jr      _tag
cmd_tagoff:
        ld      c,0
_tag:
        push    bc
        call    txt_stream
        pop     bc
        push    hl
        ld      a,c
        call    m3_tagf
        call    TXT_SET_GRAPHIC
        pop     hl
        jp      txt_end

;;=m3 start
;Start-up: MODE 3 (the screen is mode 2's already), if ROM C is there to write its text.
m3_start:
        xor     a
        ld      (m3_skip),a
        ld      (m3_flags),a
        ld      a,(romc_ok)
        or      a
        ret     z
        ld      a,3
        ld      (gui_m),a
        ret

;;=m3 pens, m3 wins
;PEN or PAPER (m3_pens), or WINDOW (m3_wins), is being used: noted for MODE 3. All registers kept.
m3_pens:
        push    hl
        ld      hl,m3_flags
        set     5,(hl)
        pop     hl
        ret
m3_wins:
        push    hl
        ld      hl,m3_flags
        set     4,(hl)
        pop     hl
        ret

;;=m3 tagf, m3 curf
;A = TAG (m3_tagf) or CURSOR's first number (m3_curf) as set: noted for MODE 3, whose text
;the firmware writes while either is on. All registers kept.
m3_tagf:
        push    hl
        push    de
        ld      e,4
        jr      _m3f
m3_curf:
        push    hl
        push    de
        ld      e,8
_m3f:
        ld      d,a
        ld      hl,m3_flags
        ld      a,e
        cpl
        and     (hl)
        ld      (hl),a
        ld      a,d
        or      a
        jr      z,_m3f_done
        ld      a,(hl)
        or      e
        ld      (hl),a
        ld      a,d
_m3f_done:
        pop     de
        pop     hl
        ret

;;=FRAME
cmd_frame:
        jp      MC_WAIT_FLYBACK

;;=TEST(x, y) / TESTR(x, y)
fn_test:
        ld      bc,GRA_TEST_ABSOLUTE
        jr      _fn_test
fn_testr:
        ld      bc,GRA_TEST_RELATIVE
_fn_test:
        push    bc
        call    open_bracket
        call    gfx_xy
        ld      hl,(gfx_text)
        call    close_bracket
        ld      (gfx_text),hl
        pop     bc
        call    _gfx_call_bc            ;A = the ink there
        ld      l,a
        ld      h,0
        call    fac_set_int
        ld      hl,(gfx_text)
        ret

;;=COPYCHR$(#n)
fn_copychr:
        call    open_bracket
        call    eval_stream_needed
        call    close_bracket
        cp      8
        jp      nc,improper
        push    hl
        call    TXT_STR_SELECT
        push    af
        call    sel_main
        call    TXT_RD_CHAR             ;C: A = the character there
        call    sel_back
        ld      c,0
        jr      nc,_copychr_none
        inc     c
_copychr_none:
        ld      b,a
        pop     af
        push    bc
        call    TXT_STR_SELECT
        pop     bc
        ld      a,b
        push    af
        call    new_str
        pop     af
        dec     c
        jr      nz,_copychr_done
        ld      (de),a
_copychr_done:
        pop     hl
        ret

;;=SPEED INK a, b / SPEED KEY a, b / SPEED WRITE n
cmd_speed:
        cp      $a2                     ;INK
        jr      z,_speed_ink
        cp      $a4                     ;KEY
        jr      z,_speed_key
        cp      $d9                     ;WRITE
        jp      nz,syntax_error
        call    nextc
        call    eval_byte
        push    hl
        ld      hl,167                  ;(cassette speeds: 1000 or 2000 baud)
        or      a
        jr      z,_speed_write
        ld      hl,107
_speed_write:
        ld      a,50
        call    CAS_SET_SPEED
        pop     hl
        ret
_speed_ink:
        call    nextc
        call    _speed_two
        push    hl
        ex      de,hl
        call    SCR_SET_FLASHING
        pop     hl
        ret
_speed_key:
        call    nextc
        call    _speed_two
        push    hl
        ex      de,hl
        call    KM_SET_DELAY
        pop     hl
        ret
_speed_two:                             ;a, b: D = a, E = b
        call    eval_byte
        push    af
        call    comma
        call    eval_byte
        pop     de
        ld      e,a
        ret

;;=KEY n, string / KEY DEF key, repeat[, normal[, shift[, control]]]
;;=KEY SWAP / CHAIN / RESTORE / LOAD / SAVE / LIST / DELETE / READ / WRITE: ZOSCII (ROM D)
cmd_key:
        push    hl
        ld      hl,_key_words
        ld      b,9
_key_word:
        cp      (hl)
        jr      z,_key_zoscii
        inc     hl
        djnz    _key_word
        pop     hl
        cp      $8d                     ;DEF
        jr      z,_key_def
        call    eval_byte
        push    af
        call    comma
        call    eval_str
        pop     af
        push    hl
        ld      b,a
        ld      a,(fac)
        ld      c,a
        ld      hl,(fac+1)
        call    KM_SET_EXPAND
        pop     hl
        ret     c
        jp      improper
_key_zoscii:
        pop     hl
        call    gt_romd
        jp      key_cmd
_key_words:
        defb    $e7,$85,$c7,$a8,$cb,$a7,$92,$c3,$d9
_key_def:
        call    nextc
        call    eval_byte
        ld      (key_num),a
        call    comma
        call    eval_byte
        ld      b,a
        ld      a,(key_num)
        push    hl
        call    KM_SET_REPEAT
        pop     hl
        ld      de,KM_SET_TRANSLATE
        call    _key_def_next
        ld      de,KM_SET_SHIFT
        call    _key_def_next
        ld      de,KM_SET_CONTROL
        call    _key_def_next
        ret
_key_def_next:                          ;an optional ", char": set with the routine at DE
        call    skipsp
        cp      ','
        jr      z,_key_def_have
        pop     de                      ;(no more: out of KEY DEF)
        ret
_key_def_have:
        push    de
        call    nextc
        call    eval_byte
        pop     de
        push    hl
        ld      b,a
        ld      a,(key_num)
        ld      hl,_key_def_back
        push    hl
        push    de
        ret
_key_def_back:
        pop     hl
        ret
