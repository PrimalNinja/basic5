;; gui.asm - ROM D: MODE 9 and the screen's lines (docs/GUI.md).
;; © 2026 Cyborg Unicorn Pty Ltd
;;
;;   MODE 9                          the GUI's mode: mode 2's screen
;;   GRAPHICS FRAME x,y,w,h          an outlined box (x, y its bottom left; any mode)
;;   GRAPHICS FILL x,y,w,h           a filled box
;;   GRAPHICS ROUND x,y,r            a circle
;;   GRAPHICS READ "file"            a screen drawn from its lines: a text file (the current drive, PI:)
;;   GRAPHICS READ "R:tag"           the same from the data memory (DATA LOAD "R:tag","file" puts it there)
;;
;; A screen is lines of text, the VDU protocol's (CyborgOS's tools/vdu): the word form (LOCATE 5 5)
;; and the letter form (l5,5:p"Hello"), a line either. gl_line draws one. Unknown commands are
;; passed over, so a newer writer doesn't break this display.
;; The working bytes: the line in ZBUF, the rest in ZCODE (inc/ram.asm) - free while a statement runs.

G_P             equ     ZCODE           ;a command's numbers (8 words)
g_txt           equ     ZCODE + 16      ;its text
g_len           equ     ZCODE + 18
g_nl            equ     ZCODE + 19      ;1: a new line after it
g_np            equ     ZCODE + 20      ;how many numbers it had
g_src           equ     ZCODE + 21      ;where the lines come from: 0 a file, 1 the data memory
g_base          equ     ZCODE + 22      ;the objects' block (in the window)
g_rec           equ     ZCODE + 24      ;the record being done
g_cx            equ     ZCODE + 26      ;a control's place on the screen: its row, then its column
g_hold          equ     ZCODE + 28      ;the pointer: frames a cursor key has been held
g_wait          equ     ZCODE + 29      ;frames to its next step
g_idle          equ     ZCODE + 30      ;frames until it hides (2)
g_shown         equ     ZCODE + 32      ;1: it's on the screen
g_btn           equ     ZCODE + 33      ;COPY was down last frame
g_which         equ     ZCODE + 34      ;the pick: 1 COPY, 2 CONTROL and COPY
g_xacc          equ     ZCODE + 35      ;a mouse's counts across not yet a cell
g_sbtn          equ     ZCODE + 36      ;the SYMBiFACE mouse's buttons, as last told
g_half          equ     ZCODE + 38      ;the pointer drawn: 1 if it's half a cell along
g_col           equ     ZCODE + 39      ;and its column
g_mbtn          equ     ZCODE + 37      ;every mouse's buttons this frame: bit 0 left, bit 1 right, bit 2 middle
g_mopen         equ     ZBUF + 128      ;the menu that's open (0: none): its title is drawn inverse
g_msel          equ     ZBUF + 129      ;its row under the pointer (0: none)
g_mx            equ     ZBUF + 130      ;its box: column, row, width, height (cells, from 1)
g_my            equ     ZBUF + 131      ;  (a window being moved: where it was, from 0, and its size)
g_mw            equ     ZBUF + 132
g_mh            equ     ZBUF + 133
g_drow          equ     ZBUF + 134      ;a window being moved: the pointer's cell when it was taken (row, column)
g_ox            equ     ZBUF + 136      ;and its outline's place now (from 0)
g_oy            equ     ZBUF + 137
g_hwid          equ     ZBUF + 138      ;the window the pointer is on (0: none)
g_code          equ     ZBUF + 139      ;and what of it: 1 a control or its close gadget, 2 its title bar, 3 its inside
g_mid           equ     ZBUF + 140      ;the menu being worked
g_org           equ     ZBUF + 141      ;that window's top left: row, column (2)
g_hw            equ     ZBUF + 143      ;and its object (2)
g_sx            equ     ZBUF + 146      ;a window's kept background: its first column and row (from 0),
g_sy            equ     ZBUF + 147
g_sw            equ     ZBUF + 148      ;  bytes across, lines,
g_sl            equ     ZBUF + 149
g_slpb          equ     ZBUF + 150      ;  lines in a block of the data memory, blocks
g_snb           equ     ZBUF + 151
g_sid           equ     ZBUF + 152      ;  the window's id
g_sdir          equ     ZBUF + 153      ;  0 being kept, 1 being put back
g_sleft         equ     ZBUF + 154      ;  lines to go
g_fast          equ     ZBUF + 155      ;an erase that needs no redraw
g_sscr          equ     ZBUF + 156      ;  the screen line (2)
g_sptr          equ     ZBUF + 158      ;  the place in the table of blocks (2)
g_sblk          equ     ZBUF + 160      ;  its blocks (20 words)
g_full          equ     ZBUF + 202      ;1: a redraw is on a screen the front window isn't on (its background can be kept)
g_prev          equ     ZBUF + 200      ;  the block before, as the chain is made (2)
G_RD_FREE       equ     $4006           ;(the data memory's free blocks, in its system page: RD_FREE)
G_DSFIRST       equ     SPILLBUF + 31   ;(a new entry's first block and length: ds_first, ds_len)
G_DSLEN         equ     SPILLBUF + 33
GROT            equ     ZBUF + 64       ;an object on its way to the table's end (OSZ)
G_DTAG          equ     SPILLBUF        ;(the data memory's: a tag and its drive, as a/datamem.asm's DS_TAG, DS_DRV)
G_DDRV          equ     SPILLBUF + 11
G_DSTYPE        equ     SPILLBUF + 48   ;(a new entry's type, load and run addresses: ds_type ...)
G_DE_FIRST      equ     20              ;(an entry's first block: DE_FIRST)
NOBJ            equ     24              ;objects at most
OSZ             equ     40              ;an object: id, kind, parent, x, y, w, h, value (2), its text's length, 30 of text
O_ID            equ     0
O_KIND          equ     1
O_PARENT        equ     2
O_X             equ     3
O_Y             equ     4
O_W             equ     5
O_H             equ     6
O_VAL           equ     7
O_LEN           equ     9
O_TEXT          equ     10
TOK_ROUND       equ     $7a             ;(after &FF)
GRA_LINE_ABSOLUTE equ   $bbf6           ;(not in the jumpblock's list: ROM B has its own too)

;;=gui mode
;MODE 9 (A = 9, HL = the text after it): mode 2's screen, the GUI's mode noted.
gui_mode:
        ld      (gui_m),a
        push    hl
        ld      hl,2
        ld      (G_P),hl
        call    ex_mode
        ld      a,(rd_pages)            ;(no data memory: the drawing words still work)
        or      a
        jr      z,_gmd_done
        call    gm_open                 ;no objects; the pointer in the middle
        ld      hl,(cur_line)           ;(typed after a Break: the objects stay, and are drawn)
        ld      a,h
        or      l
        ld      hl,(g_base)
        jr      nz,_gmd_new
        ld      a,(hl)
        or      a
        jr      z,_gmd_new
        ld      (hl),0
        call    gd_redraw
        jr      _gmd_sel
_gmd_new:
        ld      d,h
        ld      e,l
        inc     de
        ld      (hl),0
        ld      bc,1023
        ldir
        ld      hl,(g_base)
        inc     hl
        ld      (hl),80
        inc     hl
        ld      (hl),100
_gmd_sel:
        call    sel_back
_gmd_done:
        pop     hl
        ret

;;=gui graphics
;GRAPHICS and a word that isn't ROM B's (A = it, HL at it): FRAME, FILL, ROUND, READ.
gui_graphics:
        cp      $e0                     ;FRAME
        jr      z,_gg_frame
        cp      $dd                     ;FILL
        jr      z,_gg_fill
        cp      $c3                     ;READ
        jp      z,gui_read
        cp      $ff
        jp      nz,syntax_error
        inc     hl
        ld      a,(hl)
        cp      TOK_ROUND
        jp      nz,syntax_error
        ld      b,3
        call    g_args
        push    hl
        call    ex_circle
        pop     hl
        ret
_gg_frame:
        ld      b,4
        call    g_args
        push    hl
        call    ex_box
        pop     hl
        ret
_gg_fill:
        ld      b,4
        call    g_args
        push    hl
        call    ex_fill
        pop     hl
        ret

;;=g args
;HL at a word: after it, B numbers with commas between: into G_P. HL = the text after.
g_args:
        push    bc
        call    nextc
        ld      de,G_P
        ld      (g_txt),de
        pop     bc
_ga_next:
        push    bc
        call    eval_int                ;DE = it
        push    hl
        ld      hl,(g_txt)
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ld      (g_txt),hl
        pop     hl
        pop     bc
        dec     b
        ret     z
        push    bc
        call    comma
        pop     bc
        jr      _ga_next

;;=GRAPHICS READ "file"
;The file's lines drawn, to its end.
gui_read:
        call    z_enter
        xor     a
        ld      (g_src),a
        push    hl                      ;(the name's text)
        call    eval_str
        call    end_or_error
        ex      (sp),hl                 ;the text after, kept; HL = the name's
        ld      a,(fac)
        cp      3
        jr      c,_gr_file
        push    hl
        ld      hl,(fac+1)
        inc     hl
        ld      a,(hl)
        dec     hl
        cp      ':'
        jr      nz,_gr_notag
        ld      a,(hl)
        and     $df
        cp      'R'
        jr      z,_gr_store
        cp      'S'
        jr      z,_gr_store
_gr_notag:
        pop     hl
_gr_file:
        ld      a,(fac)
        or      a
        jp      z,improper
        cp      21
        jp      nc,improper
        ld      c,a
        ld      b,0
        ld      hl,(fac+1)
        ld      de,FNAME_BUF
        push    bc
        ldir
        pop     bc
        ld      b,c
        ld      hl,FNAME_BUF
        call    f_open_in
        jr      _gr_line
;"R:tag" (or S:): an entry of the data memory, read where it is
_gr_store:
        pop     hl
        ld      de,G_DTAG
        call    ds_tag
        ld      a,(G_DDRV)
        call    ds_need
        ld      de,G_DTAG
        call    ds_find_or_fail
        call    ds_read_start
        call    sel_back
        ld      a,1
        ld      (g_src),a
_gr_line:
        call    gl_read
        jr      nc,_gr_end
        call    gl_line
        jr      _gr_line
_gr_end:
        xor     a                       ;(a STREAM in the file: BASIC's is stream 0 again)
        call    TXT_STR_SELECT
        call    z_cleanup
        pop     hl
        ret

;;=gl read
;The file's next line into ZBUF (255 characters at most), a 0 after it. NC: no more.
gl_read:
        ld      hl,ZBUF
        ld      b,0
_glr_next:
        call    gl_byte
        jr      nc,_glr_eof
        cp      $1a
        jr      z,_glr_eof
        cp      10
        jr      z,_glr_done
        cp      13
        jr      z,_glr_next
        inc     b
        jr      z,_glr_full
        ld      (hl),a
        inc     hl
        jr      _glr_next
_glr_full:
        dec     b
        jr      _glr_next
_glr_eof:
        ld      a,b
        or      a
        jr      nz,_glr_done
        call    sel_back
        or      a
        ret
_glr_done:
        ld      (hl),0
        call    sel_back                ;(the window: the program's block again, once a line)
        scf
        ret

;;=gl byte
;The screen's next byte: C and A. NC: its end. BC DE HL kept. (A file: the firmware's own
;call a byte, with none of in_byte's care - nothing here needs the window between bytes.)
gl_byte:
        ld      a,(g_src)
        or      a
        jp      nz,ds_get
        push    hl
        push    de
        push    bc
        call    CAS_IN_CHAR
        pop     bc
        pop     de
        pop     hl
        ret     c
        or      a                       ;(its end, or it failed: either way no more)
        ret

;;=gl line
;The line in ZBUF drawn: the letter form if it starts with a small letter or -, else the word form.
gl_line:
        ld      hl,ZBUF
_gl_space:
        ld      a,(hl)
        cp      ' '
        jr      nz,_gl_first
        inc     hl
        jr      _gl_space
_gl_first:
        or      a
        ret     z
        cp      '-'
        jp      z,gl_dialect
        cp      'a'
        jr      c,gl_word
        cp      'z'+1
        jp      c,gl_dialect
;the word form: the word, then its numbers with spaces between (PRINT: its text as it is)
gl_word:
        ld      de,gl_words
        ld      c,0
_gw_try:
        ld      a,(de)
        or      a
        ret     z                       ;(not one of ours: passed over)
        push    hl
_gw_cmp:
        ld      a,(de)
        or      a
        jr      z,_gw_end
        ld      b,a
        ld      a,(hl)
        and     $df
        cp      b
        jr      nz,_gw_no
        inc     hl
        inc     de
        jr      _gw_cmp
_gw_end:
        ld      a,(hl)
        or      a
        jr      z,_gw_hit
        cp      ' '
        jr      z,_gw_hit
_gw_no:
        pop     hl
_gw_skip:
        ld      a,(de)
        inc     de
        or      a
        jr      nz,_gw_skip
        inc     c
        jr      _gw_try
_gw_hit:
        pop     de
        ld      a,c
        cp      2
        jr      z,_gw_print
        call    gl_nums
        jp      gl_exec
_gw_print:
        ld      a,(hl)
        cp      ' '
        jr      nz,_gwp_at
        inc     hl
_gwp_at:
        ld      (g_txt),hl
        ld      b,0
_gwp_len:
        ld      a,(hl)
        or      a
        jr      z,_gwp_end
        inc     hl
        inc     b
        jr      _gwp_len
_gwp_end:
        ld      a,1
        ld      (g_nl),a
        ld      a,b
        or      a
        jr      z,_gwp_set
        dec     hl
        ld      a,(hl)
        cp      ';'
        jr      nz,_gwp_set
        dec     b
        xor     a
        ld      (g_nl),a
_gwp_set:
        ld      a,b
        ld      (g_len),a
        jp      ex_print

;the letter form: a letter, its numbers with commas between, text in quotes (\ before a
;character keeps it), a colon between commands
gl_dialect:
        ld      a,(hl)
        or      a
        ret     z
        inc     hl
        cp      ':'
        jr      z,gl_dialect
        cp      ' '
        jr      z,gl_dialect
        ld      c,a                     ;the letter
        xor     a
        ld      (g_len),a
        inc     a
        ld      (g_nl),a
        call    gl_nums                 ;(to the line's end, a colon or a quote)
        ld      a,(hl)
        cp      '"'
        jr      nz,_gd_exec
        inc     hl
        ld      (g_txt),hl
        ld      d,h
        ld      e,l
        ld      b,0
_gd_quote:
        ld      a,(hl)
        or      a
        jr      z,_gd_qend
        inc     hl
        cp      '"'
        jr      z,_gd_qend
        cp      $5c
        jr      nz,_gd_qchar
        ld      a,(hl)
        or      a
        jr      z,_gd_qend
        inc     hl
_gd_qchar:
        ld      (de),a
        inc     de
        inc     b
        jr      _gd_quote
_gd_qend:
        ld      a,b
        ld      (g_len),a
_gd_tail:
        ld      a,(hl)                  ;(what's after the text - a zone's place - isn't used yet)
        or      a
        jr      z,_gd_exec
        cp      ':'
        jr      z,_gd_exec
        inc     hl
        jr      _gd_tail
_gd_exec:
        push    hl
        ld      a,c
        cp      't'                     ;t: p with no new line
        jr      nz,_gd_find
        xor     a
        ld      (g_nl),a
        ld      c,'p'
_gd_find:
        ld      hl,gl_letters
        ld      b,0
_gd_look:
        ld      a,(hl)
        or      a
        jr      z,_gd_none
        cp      c
        jr      z,_gd_found
        inc     hl
        inc     b
        jr      _gd_look
_gd_found:
        ld      c,b
        call    gl_exec
_gd_none:
        pop     hl
        jr      gl_dialect

;;=gl nums
;HL = text: its numbers (spaces or commas between) into G_P, g_np how many. It ends at the
;line's end, a colon or a quote: HL there. C kept.
gl_nums:
        push    bc
        push    hl
        ld      hl,G_P
        ld      b,12
_gn_clear:
        ld      (hl),0
        inc     hl
        djnz    _gn_clear
        xor     a
        ld      (g_np),a
        pop     hl
_gn_next:
        ld      a,(hl)
        or      a
        jr      z,_gn_done
        cp      ':'
        jr      z,_gn_done
        cp      '"'
        jr      z,_gn_done
        cp      ' '
        jr      z,_gn_skip
        cp      ','
        jr      z,_gn_skip
        call    gl_num
        push    hl
        ld      a,(g_np)
        cp      6
        jr      nc,_gn_kept
        inc     a
        ld      (g_np),a
        dec     a
        add     a,a
        ld      l,a
        ld      h,0
        push    de
        ld      de,G_P
        add     hl,de
        pop     de
        ld      (hl),e
        inc     hl
        ld      (hl),d
_gn_kept:
        pop     hl
        jr      _gn_next
_gn_skip:
        inc     hl
        jr      _gn_next
_gn_done:
        pop     bc
        ret

;;=gl num
;HL at a number (a - before it or not): DE = it, HL after it. What isn't a number is stepped over.
gl_num:
        ld      de,0
        ld      b,0
        ld      a,(hl)
        cp      '-'
        jr      nz,_gm_digit
        inc     hl
        inc     b
_gm_digit:
        ld      a,(hl)
        sub     '0'
        cp      10
        jr      nc,_gm_end
        inc     hl
        push    hl
        ld      h,d
        ld      l,e
        add     hl,hl
        add     hl,hl
        add     hl,de
        add     hl,hl
        ld      e,a
        ld      d,0
        add     hl,de
        ex      de,hl
        pop     hl
        set     7,b
        jr      _gm_digit
_gm_end:
        bit     7,b
        jr      nz,_gm_sign
        ld      a,(hl)
        or      a
        jr      z,_gm_sign
        inc     hl
_gm_sign:
        bit     0,b
        ret     z
        xor     a
        sub     e
        ld      e,a
        sbc     a,a
        sub     d
        ld      d,a
        ret

;;=gl exec
;Command C (its place in gl_words), its numbers in G_P, its text at g_txt.
gl_exec:
        ld      a,c
        cp      19
        ret     nc
        add     a,a
        ld      l,a
        ld      h,0
        ld      de,gl_jump
        add     hl,de
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        jp      (hl)
gl_jump:
        defw    ex_mode,ex_cls,ex_print,ex_locate,ex_pen,ex_paper,ex_ink,ex_border
        defw    ex_stream,ex_window,ex_origin,ex_move,ex_draw,ex_plot,ex_gpen,ex_clg
        defw    ex_box,ex_fill,ex_circle
gl_words:
        defb    "MODE",0,"CLS",0,"PRINT",0,"LOCATE",0,"PEN",0,"PAPER",0,"INK",0,"BORDER",0
        defb    "STREAM",0,"WINDOW",0,"ORIGIN",0,"MOVE",0,"DRAW",0,"PLOT",0,"GPEN",0,"CLG",0
        defb    "BOX",0,"FILL",0,"CIRCLE",0,0
gl_letters:
        defb    "mcplfaibswhvdxgeruo",0

;;= the commands
ex_mode:
        ld      a,(G_P)
        cp      3
        jr      c,_em_set
        ld      a,2
_em_set:
        push    af
        call    vdp_close_if
        call    sel_main
        pop     af
        call    SCR_SET_MODE
        jp      sel_back
ex_cls:
        jp      TXT_CLEAR_WINDOW
ex_print:
        ld      hl,(g_txt)
        ld      a,(g_len)
        or      a
        jr      z,_ep_nl
        ld      b,a
_ep_char:
        ld      a,(hl)
        inc     hl
        push    hl
        push    bc
        call    TXT_WR_CHAR
        pop     bc
        pop     hl
        djnz    _ep_char
_ep_nl:
        ld      a,(g_nl)
        or      a
        ret     z
        ld      a,13
        call    TXT_OUTPUT
        ld      a,10
        jp      TXT_OUTPUT
ex_locate:
        ld      a,(G_P)
        ld      h,a
        ld      a,(G_P+2)
        ld      l,a
        jp      TXT_SET_CURSOR
ex_pen:
        ld      a,(G_P)
        jp      TXT_SET_PEN
ex_paper:
        ld      a,(G_P)
        jp      TXT_SET_PAPER
ex_ink:
        ld      a,(G_P+2)
        ld      b,a
        ld      c,a
        ld      a,(G_P)
        jp      SCR_SET_INK
ex_border:
        ld      a,(G_P)
        ld      b,a
        ld      c,a
        jp      SCR_SET_BORDER
ex_stream:
        ld      a,(G_P)
        and     7
        jp      TXT_STR_SELECT
ex_window:
        ld      a,(G_P)
        dec     a
        ld      h,a
        ld      a,(G_P+2)
        dec     a
        ld      d,a
        ld      a,(G_P+4)
        dec     a
        ld      l,a
        ld      a,(G_P+6)
        dec     a
        ld      e,a
        jp      TXT_WIN_ENABLE
ex_origin:
        ld      de,(G_P)
        ld      hl,(G_P+2)
        jp      GRA_SET_ORIGIN
ex_move:
        ld      de,(G_P)
        ld      hl,(G_P+2)
        jp      GRA_MOVE_ABSOLUTE
ex_draw:
        ld      de,(G_P)
        ld      hl,(G_P+2)
        jp      GRA_LINE_ABSOLUTE
ex_plot:
        ld      de,(G_P)
        ld      hl,(G_P+2)
        jp      GRA_PLOT_ABSOLUTE
ex_gpen:
        ld      a,(G_P)
        jp      GRA_SET_PEN
ex_clg:
        ld      a,(g_np)
        or      a
        jr      z,_ecg_clear
        ld      a,(G_P)
        call    GRA_SET_PAPER
_ecg_clear:
        jp      GRA_CLEAR_WINDOW

;x, y, w, h in G_P: the far corner into G_P+8 (x) and G_P+10 (y)
ex_corners:
        ld      hl,(G_P)
        ld      de,(G_P+4)
        add     hl,de
        dec     hl
        ld      (G_P+8),hl
        ld      hl,(G_P+2)
        ld      de,(G_P+6)
        add     hl,de
        dec     hl
        ld      (G_P+10),hl
        ret
ex_box:
        call    ex_corners
        ld      de,(G_P)
        ld      hl,(G_P+2)
        call    GRA_MOVE_ABSOLUTE
        ld      de,(G_P+8)
        ld      hl,(G_P+2)
        call    GRA_LINE_ABSOLUTE
        ld      de,(G_P+8)
        ld      hl,(G_P+10)
        call    GRA_LINE_ABSOLUTE
        ld      de,(G_P)
        ld      hl,(G_P+10)
        call    GRA_LINE_ABSOLUTE
        ld      de,(G_P)
        ld      hl,(G_P+2)
        jp      GRA_LINE_ABSOLUTE
;a filled box. On whole character cells (as a GUI's are), with the origin at 0, 0: the
;firmware's box of cells, which is quick. Otherwise a line across for each of its screen
;lines (2 of y's units each).
ex_fill:
        call    ex_corners
        call    _ef_cells
        ret     z
        ld      hl,(G_P+6)
        bit     7,h
        ret     nz
        inc     hl
        srl     h
        rr      l
        ld      a,h
        or      l
        ret     z
        ld      b,h
        ld      c,l
_ef_line:
        push    bc
        ld      de,(G_P)
        ld      hl,(G_P+2)
        call    GRA_MOVE_ABSOLUTE
        ld      de,(G_P+8)
        ld      hl,(G_P+2)
        call    GRA_LINE_ABSOLUTE
        ld      hl,(G_P+2)
        inc     hl
        inc     hl
        ld      (G_P+2),hl
        pop     bc
        dec     bc
        ld      a,b
        or      c
        jr      nz,_ef_line
        ret
;Z: the box was on whole cells and is filled. NZ: it isn't (nothing done).
_ef_cells:
        call    GRA_GET_ORIGIN
        ld      a,d
        or      e
        or      h
        or      l
        ret     nz
        call    SCR_GET_MODE
        cpl
        add     a,4
        ld      b,a                     ;1 (mode 2), 2, 3
        add     a,2
        ld      (g_len),a               ;a cell is 2 to this many units across: 3, 4, 5
        ld      c,3
_efc_mask:
        scf
        rl      c
        djnz    _efc_mask               ;C = 7, 15, 31
        ld      hl,(G_P)
        ld      de,(G_P+4)
        ld      a,l                     ;x and w whole cells?
        or      e
        and     c
        ret     nz
        ld      a,(G_P+2)               ;y and h?
        ld      b,a
        ld      a,(G_P+6)
        or      b
        and     15
        ret     nz
        ld      a,(G_P+3)               ;none negative or huge
        or      h
        or      d
        ld      b,a
        ld      a,(G_P+7)
        or      b
        and     $fc
        ret     nz
        ld      a,d
        or      e
        jr      z,_efc_no
        add     hl,de                   ;x + w: 640 at most
        push    hl
        ld      bc,641
        or      a
        sbc     hl,bc
        pop     hl
        jr      nc,_efc_no
        call    _efc_cols
        dec     l
        ld      a,l
        ld      (g_txt+1),a             ;the right column
        ld      hl,(G_P)
        call    _efc_cols
        ld      a,l
        ld      (g_txt),a               ;the left
        ld      hl,(G_P+2)
        ld      de,(G_P+6)
        ld      a,d
        or      e
        jr      z,_efc_no
        add     hl,de
        ex      de,hl                   ;y + h: 400 at most
        ld      hl,400
        or      a
        sbc     hl,de
        jr      c,_efc_no
        call    _efc_16
        ld      c,l                     ;the top row
        ld      de,(G_P+2)
        ld      hl,400
        or      a
        sbc     hl,de
        call    _efc_16
        dec     l
        ld      e,l                     ;the bottom row
        push    de
        push    bc
        call    GRA_GET_PEN
        call    SCR_INK_ENCODE
        pop     bc
        pop     de
        ld      l,c
        ld      bc,(g_txt)
        ld      h,c
        ld      d,b
        call    SCR_FILL_BOX
        xor     a
        ret
_efc_no:
        or      1
        ret
_efc_cols:
        ld      a,(g_len)
        ld      b,a
        jr      _efc_shift
_efc_16:
        ld      b,4
_efc_shift:
        srl     h
        rr      l
        djnz    _efc_shift
        ret
;a circle (x, y, r in G_P): the midpoint way, in steps of 2 units (a screen line), each point
;2 units wide so mode 2's has no gaps. G_P+6: a, G_P+8: b, G_P+10: d.
ex_circle:
        ld      hl,(G_P+4)
        srl     h
        rr      l
        ld      (G_P+8),hl
        ex      de,hl
        ld      hl,0
        ld      (G_P+6),hl
        inc     hl
        or      a
        sbc     hl,de
        ld      (G_P+10),hl
_ec_loop:
        ld      hl,(G_P+8)
        ld      de,(G_P+6)
        or      a
        sbc     hl,de
        ret     c
        ld      bc,(G_P+6)
        ld      de,(G_P+8)
        call    _ec_4
        ld      bc,(G_P+8)
        ld      de,(G_P+6)
        call    _ec_4
        ld      hl,(G_P+10)
        bit     7,h
        jr      z,_ec_pos
        ld      de,(G_P+6)
        add     hl,de
        add     hl,de
        ld      de,3
        add     hl,de
        jr      _ec_next
_ec_pos:
        ld      de,(G_P+6)
        add     hl,de
        add     hl,de
        ld      de,(G_P+8)
        or      a
        sbc     hl,de
        or      a
        sbc     hl,de
        ld      de,5
        add     hl,de
        push    hl
        ld      hl,(G_P+8)
        dec     hl
        ld      (G_P+8),hl
        pop     hl
_ec_next:
        ld      (G_P+10),hl
        ld      hl,(G_P+6)
        inc     hl
        ld      (G_P+6),hl
        jr      _ec_loop
_ec_4:
        sla     c                       ;BC, DE = half the distances across and up
        rl      b
        sla     e
        rl      d
        call    _ec_2
        xor     a
        sub     e
        ld      e,a
        sbc     a,a
        sub     d
        ld      d,a
_ec_2:
        push    bc
        push    de
        ld      hl,(G_P+2)
        add     hl,de
        push    hl
        ld      hl,(G_P)
        add     hl,bc
        ex      de,hl
        pop     hl
        call    _ec_point
        pop     de
        pop     bc
        push    bc
        push    de
        ld      hl,(G_P+2)
        add     hl,de
        push    hl
        ld      hl,(G_P)
        or      a
        sbc     hl,bc
        ex      de,hl
        pop     hl
        call    _ec_point
        pop     de
        pop     bc
        ret
_ec_point:
        push    de
        push    hl
        call    GRA_PLOT_ABSOLUTE
        pop     hl
        pop     de
        inc     de
        jp      GRA_PLOT_ABSOLUTE

;;========================================================================== the objects
;; Windows and controls are objects the display keeps and draws itself: the program says what
;; there is, never how it looks. What the program's statements make is a record of a few bytes
;; (the protocol: the same bytes go to another display):
;;   &40 id kind parent x y w h len text   an object (kind 1 window, 2 button, 3 tick box, 4 label, 5 field)
;;   &41 id len text                       its text
;;   &42 id lo hi                          its value
;;   &43 id                                gone (a window: with what's in it)
;; The objects are in a 1K entry of the data memory, R:GUI: 16 bytes (the pointer's place at
;; +1 and +2), then NOBJ of OSZ bytes. Places and sizes are character cells; a control's are
;; from its window's top left.

;;=gui window
;WINDOW NEW / WRITE / READ / INPUT / ERASE (A = the word, HL at it).
gui_window:
        cp      $b1
        jr      z,gw_new
        cp      $a3
        jp      z,gw_input
        cp      $9b
        jr      z,gw_delete
        cp      $d9
        jr      z,gw_write
        jp      gw_read

;;=WINDOW NEW id,kind,parent,x,y,w,h[,"text"]
gw_new:
        ld      b,7
        call    g_args
        push    hl
        ld      hl,ZBUF
        ld      (hl),$40
        inc     hl
        ld      de,G_P
        ld      b,7
_gwn_byte:
        ld      a,(de)
        ld      (hl),a
        inc     hl
        inc     de
        inc     de
        djnz    _gwn_byte
        ld      (hl),0
        pop     hl
        call    skipsp
        cp      ','
        jr      nz,gw_do
        call    comma
        call    eval_str
        ld      de,ZBUF+8
        call    gw_text
gw_do:
        call    end_or_error
        push    hl
        ld      hl,ZBUF
        call    gd_exec
        pop     hl
        ret
;FAC's string to DE: its length (30 at most), then it. HL kept.
gw_text:
        push    hl
        ld      a,(fac)
        cp      31
        jr      c,_gwt_len
        ld      a,30
_gwt_len:
        ld      (de),a
        inc     de
        or      a
        jr      z,_gwt_done
        ld      c,a
        ld      b,0
        ld      hl,(fac+1)
        ldir
_gwt_done:
        pop     hl
        ret

;;=WINDOW ERASE id
gw_delete:
        ld      b,1
        call    g_args
        ld      a,$43
gw_id:
        ld      (ZBUF),a
        ld      a,(G_P)
        ld      (ZBUF+1),a
        jr      gw_do

;;=WINDOW WRITE id,"text" / WINDOW WRITE id,n
gw_write:
        ld      b,1
        call    g_args
        call    comma
        call    eval
        ld      a,(fac_t)
        cp      3
        jr      z,_gww_text
        push    hl
        call    fac_to_int
        ld      (ZBUF+2),hl
        pop     hl
        ld      a,$42
        jr      gw_id
_gww_text:
        ld      de,ZBUF+2
        call    gw_text
        ld      a,$41
        jr      gw_id

;;=WINDOW READ id,v[,t$]
;The object's value into v, and its text into t$.
gw_read:
        ld      b,1
        call    g_args
        call    comma
        push    hl
        call    gm_open
        ld      a,(G_P)
        or      a
        jr      z,_gwr_none
        call    go_find
        jr      nz,_gwr_none
        ld      de,O_VAL
        add     hl,de
        ld      de,ZBUF                 ;its value, its text's length, its text: out of the window
        ld      bc,33
        ldir
        jr      _gwr_got
_gwr_none:
        ld      hl,0
        ld      (ZBUF),hl
        ld      (ZBUF+2),hl
_gwr_got:
        call    sel_back
        pop     hl
        ld      de,(ZBUF)
        call    gw_let
        call    skipsp
        cp      ','
        ret     nz
        call    nextc
        call    get_var_ref
        push    hl
        push    af
        push    de
        ld      a,(ZBUF+2)
        ld      c,a
        call    str_alloc               ;DE = room for it
        ld      (fac+1),de
        ld      a,(ZBUF+2)
        ld      (fac),a
        or      a
        jr      z,_gwr_set
        ld      c,a
        ld      b,0
        ld      hl,ZBUF+3
        ldir
_gwr_set:
        ld      a,3
        ld      (fac_t),a
        ld      a,1
        ld      (str_new),a
        pop     de
        pop     af
        call    assign
        pop     hl
        ret
;HL at a variable, DE = a number: the variable takes it. HL after it.
gw_let:
        push    de
        call    get_var_ref
        ex      (sp),hl
        push    af
        push    de
        call    fac_set_int
        pop     de
        pop     af
        call    assign
        pop     hl
        ret

;;=WINDOW INPUT v[,b]
;Waits until the user picks or changes something: v = its id, b = 1 (COPY: it's done) or 2
;(CONTROL and COPY: only told). After a Break (CONT comes back here) the screen is put back.
gw_input:
        call    nextc
        push    hl
        call    gm_open
        ld      hl,(g_base)
        ld      a,(hl)
        or      a
        call    nz,gm_back
        call    gi_loop
        push    af
        call    sel_back
        pop     af
        pop     hl
        ld      e,a
        ld      d,0
        call    gw_let
        call    skipsp
        cp      ','
        ret     nz
        call    nextc
        ld      a,(g_which)
        ld      e,a
        ld      d,0
        jr      gw_let

;;=gm back
;After a Break: mode 2 again and every object drawn (the block in the window, and left there).
gm_back:
        ld      (hl),0
        ld      a,9
        ld      (gui_m),a
        ld      hl,2
        ld      (G_P),hl
        call    ex_mode
        call    gm_open
        jp      gd_redraw

;;=gm open
;The objects' block into the window (made, empty, if it isn't there): g_base = its address.
;"Data memory full" with no R:.
gm_open:
        ld      hl,gm_tag
        ld      de,G_DTAG
        ld      bc,12
        ldir
        ld      a,1
        call    ds_need
        ld      de,G_DTAG
        call    ds_find
        jr      z,_gmo_have
        ld      de,G_DTAG
        call    ds_not_there
        push    hl
        ld      hl,G_DSTYPE
        ld      b,5
_gmo_type:
        ld      (hl),0
        inc     hl
        djnz    _gmo_type
        call    ds_write_start
        ld      bc,1024
_gmo_zero:
        xor     a
        call    ds_put
        dec     bc
        ld      a,b
        or      c
        jr      nz,_gmo_zero
        pop     hl
        ld      de,G_DTAG
        call    ds_new_entry
        ld      a,1
        call    ds_need
        ld      de,G_DTAG
        call    ds_find
_gmo_have:
        ld      de,G_DE_FIRST
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        call    ds_blk_addr
        ld      (g_base),hl
        jp      rd_sel
gm_tag:
        defb    "GUI        ",1

;;=go find
;A = an id (0: a free place): Z and HL = its object. NZ: there's none. A kept.
go_find:
        ld      hl,(g_base)
        ld      de,16
        add     hl,de
        ld      de,OSZ
        ld      b,NOBJ
_gof_next:
        cp      (hl)
        ret     z
        add     hl,de
        djnz    _gof_next
        dec     b
        ret

;;=gd exec
;HL = a record: done (the display's side). The window: the program's block again after.
gd_exec:
        ld      (g_rec),hl
        xor     a
        ld      (g_mopen),a
        call    gm_open
        ld      hl,(g_rec)
        ld      a,(hl)
        inc     hl
        cp      $40
        jr      z,gd_new
        cp      $41
        jr      z,gd_text
        cp      $42
        jp      z,gd_value
        cp      $43
        jp      z,gd_delete
gd_done:
        jp      sel_back
gd_new:
        ld      a,(hl)
        or      a
        jp      z,gd_done
        push    hl
        call    go_find                 ;(an id that's there already: made again in its place)
        jr      z,_gdn_place
        xor     a
        call    go_find
        jr      z,_gdn_place
        pop     hl
        jp      gd_done
_gdn_place:
        ex      de,hl
        pop     hl
        push    de
        ld      bc,7
        ldir
        xor     a
        ld      (de),a
        inc     de
        ld      (de),a
        inc     de
        ld      c,(hl)
        inc     c
        ld      b,0
        ldir                            ;its text's length, and it
        pop     hl
        inc     hl
        ld      a,(hl)
        dec     hl
        dec     a
        jr      nz,_gdn_draw
        call    gd_rot                  ;a window: the front one
        call    gs_last
        call    gw_save                 ;(what's under it kept)
_gdn_draw:
        call    gd_show
        jp      gd_done
gd_text:
        ld      a,(hl)
        push    hl
        call    go_find
        pop     de
        jp      nz,gd_done
        push    hl
        ld      bc,O_LEN
        add     hl,bc
        ld      a,(hl)
        ld      (g_wait),a              ;(how long it was)
        ex      de,hl
        inc     hl
        ld      c,(hl)
        inc     c
        ld      b,0
        ldir
        pop     hl
        call    gd_pre
        push    hl
        call    gdraw_obj
        pop     ix
        ld      a,(ix+O_KIND)           ;a label or a tick box made shorter: the rest of the old one goes
        sub     3
        cp      2
        jr      nc,_gdt_above
        ld      a,(g_wait)
        sub     (ix+O_LEN)
        jr      z,_gdt_above
        jr      c,_gdt_above
        ld      b,a
        ld      a,' '
        call    t_rep
_gdt_above:
        push    ix
        pop     hl
        call    gd_above
        jp      gd_done
gd_value:
        ld      a,(hl)
        push    hl
        call    go_find
        pop     de
        jp      nz,gd_done
        push    hl
        ld      bc,O_VAL
        add     hl,bc
        ex      de,hl
        inc     hl
        ldi
        ldi
        pop     hl
        call    gd_show
        jp      gd_done
gd_delete:
        ld      a,(hl)
        or      a
        jp      z,gd_done
        ld      c,a
        push    bc
        call    go_find                 ;the front window, its background kept: put back, and no
        jr      nz,_gdd_slow            ;more to draw
        call    gw_valid
        jr      nz,_gdd_slow
        call    gw_load
        ld      a,1
        jr      _gdd_how
_gdd_slow:
        xor     a
_gdd_how:
        ld      (g_fast),a
        pop     bc
        ld      hl,(g_base)             ;it, and what's in it
        ld      de,16
        add     hl,de
        ld      b,NOBJ
_gdd_next:
        ld      a,(hl)
        cp      c
        jr      z,_gdd_gone
        inc     hl
        inc     hl
        ld      a,(hl)
        dec     hl
        dec     hl
        cp      c
        jr      nz,_gdd_keep
_gdd_gone:
        ld      (hl),0
_gdd_keep:
        ld      de,OSZ
        add     hl,de
        djnz    _gdd_next
        call    gs_first                ;and what was in those (a menu's items)
_gdd_orphan:
        push    bc
        push    hl
        ld      a,(hl)
        or      a
        jr      z,_gdd_on
        inc     hl
        inc     hl
        ld      a,(hl)
        or      a
        jr      z,_gdd_on
        call    go_find
        jr      z,_gdd_on
        pop     hl
        push    hl
        ld      (hl),0
_gdd_on:
        pop     hl
        pop     bc
        ld      de,OSZ
        add     hl,de
        djnz    _gdd_orphan
        ld      a,(g_fast)
        or      a
        jr      z,_gdd_redraw
        call    gw_none
        jp      gd_done
_gdd_redraw:
        call    gd_redraw
        jp      gd_done

;;=gs first / gs last
;HL = the first object's place, DE = OSZ, B = NOBJ. / HL = the last one's (DE kept).
gs_first:
        ld      hl,(g_base)
        ld      de,16
        add     hl,de
        ld      de,OSZ
        ld      b,NOBJ
        ret
gs_last:
        push    de
        ld      hl,(g_base)
        ld      de,16 + (NOBJ-1)*OSZ
        add     hl,de
        pop     de
        ret

;;=gd rot
;HL = an object's place: it goes to the table's end (the ones after it move down one).
;The table's order is the windows' order, back to front.
gd_rot:
        push    hl
        ld      de,GROT
        ld      bc,OSZ
        ldir
        ld      b,h
        ld      c,l                     ;BC = the next one
        ld      hl,(g_base)
        ld      de,16 + NOBJ*OSZ
        add     hl,de
        or      a
        sbc     hl,bc                   ;HL = bytes after it
        pop     de
        ld      a,h
        or      l
        jr      z,_gro_put
        push    hl
        ld      h,b
        ld      l,c
        pop     bc
        ldir
_gro_put:
        ld      hl,GROT
        ld      bc,OSZ
        ldir
        ret

;;=gd front
;HL = a window's place: if a window is in front of it, it goes to the front and is drawn (NZ).
;Z: it was the front one.
gd_front:
        push    hl
_gfr_next:
        ld      de,OSZ
        add     hl,de
        ex      de,hl
        ld      hl,(g_base)
        ld      bc,16 + NOBJ*OSZ
        add     hl,bc
        or      a
        sbc     hl,de
        ex      de,hl
        jr      z,_gfr_none
        ld      a,(hl)
        or      a
        jr      z,_gfr_next
        inc     hl
        ld      a,(hl)
        dec     hl
        dec     a
        jr      nz,_gfr_next
        pop     hl
        call    gd_rot
        call    gw_none                 ;(what's kept isn't what's under this one)
        call    gs_last
        call    gd_win
        or      1
        ret
_gfr_none:
        pop     hl
        xor     a
        ret

;;=gd show / gd above
;HL = an object: drawn, then (gd above) the windows in front of its own drawn again, as it may
;be under them.
gd_show:
        call    gd_pre
        push    hl
        call    gdraw_obj
        pop     hl
gd_above:
        ld      a,(hl)
        or      a
        ret     z
        inc     hl
        ld      a,(hl)
        dec     hl
        cp      12
        ret     z
        dec     a
        jr      z,_gab_win
        inc     hl
        inc     hl
        ld      a,(hl)
        or      a
        jr      z,_gab_all
        call    go_find
        ret     nz
_gab_win:
        ld      de,OSZ
        add     hl,de
        jr      gd_from
_gab_all:
        call    gs_first
;;=gd from
;Every window from the place HL to the table's end drawn, each with what's in it.
gd_from:
        ex      de,hl
        ld      hl,(g_base)
        ld      bc,16 + NOBJ*OSZ
        add     hl,bc
        or      a
        sbc     hl,de
        ret     z
        ret     c
        ex      de,hl
        ld      a,(hl)
        or      a
        jr      z,_gfm_next
        inc     hl
        ld      a,(hl)
        dec     hl
        dec     a
        jr      nz,_gfm_next
        push    hl
        push    hl
        call    gs_front                ;(the front one: everything behind it is drawn now)
        pop     de
        or      a
        sbc     hl,de
        ex      de,hl
        jr      nz,_gfm_draw
        ld      a,(g_full)              ;(only when it isn't on the screen itself)
        or      a
        call    nz,gw_save
_gfm_draw:
        call    gd_win
        pop     hl
_gfm_next:
        ld      de,OSZ
        add     hl,de
        jr      gd_from

;;=gd win / gd kids
;HL = a window: it and what's in it drawn. / C = an id: every object in it drawn (0: the
;screen's own; windows aren't in anything).
gd_win:
        ld      a,(hl)
        push    af
        call    gdraw_obj
        pop     af
        ld      c,a
gd_kids:
        call    gs_first
_gkd_next:
        push    bc
        push    hl
        ld      a,(hl)
        or      a
        jr      z,_gkd_no
        inc     hl
        ld      a,(hl)
        dec     a
        jr      z,_gkd_no
        inc     hl
        ld      a,(hl)
        cp      c
        jr      nz,_gkd_no
        pop     hl
        push    hl
        call    gdraw_obj
_gkd_no:
        pop     hl
        pop     bc
        ld      de,OSZ
        add     hl,de
        djnz    _gkd_next
        ret

;;=gd redraw
;The screen cleared and everything drawn again: the screen's own controls, then the windows
;back to front.
gd_redraw:
        xor     a
        ld      (g_mopen),a
        inc     a
        ld      (g_full),a
        call    TXT_CLEAR_WINDOW
        ld      c,0
        call    gd_kids
        call    gs_first
        jr      gd_from

;;=gdraw obj
;HL = an object: drawn.
gdraw_obj:
        push    hl
        pop     ix
        ld      a,(ix+O_KIND)
        dec     a
        jp      z,d_win
        push    af
        ld      a,(ix+O_PARENT)         ;a control: where it is on the screen
        ld      de,0
        or      a
        jr      z,_gdo_at
        call    go_find
        ld      de,0
        jr      nz,_gdo_at
        inc     hl
        inc     hl
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      e,(hl)
_gdo_at:
        ld      a,(ix+O_X)
        add     a,d
        ld      h,a
        ld      a,(ix+O_Y)
        add     a,e
        ld      l,a
        ld      (g_cx),hl
        call    TXT_SET_CURSOR
        pop     af
        dec     a
        jr      z,d_button
        dec     a
        jr      z,d_check
        dec     a
        jr      z,d_label
        dec     a
        jr      z,d_field
        cp      6
        ret     nz
        ld      a,(g_mopen)             ;a menu's title (inverse while it's open)
        cp      (ix+O_ID)
        call    z,t_inv
        ld      a,' '
        call    t_chr
        ld      c,30
        call    t_str
        ld      a,' '
        call    t_chr
        jp      t_norm
d_button:
        ld      a,'['
        call    t_chr
        ld      a,' '
        call    t_chr
        ld      c,30
        call    t_str
        ld      a,' '
        call    t_chr
        ld      a,']'
        jp      t_chr
d_check:
        ld      a,'['
        call    t_chr
        ld      a,(ix+O_VAL)
        or      a
        ld      a,' '
        jr      z,_dc_mark
        ld      a,'X'
_dc_mark:
        call    t_chr
        ld      a,']'
        call    t_chr
        ld      a,' '
        call    t_chr
d_label:
        ld      c,30
        jp      t_str
d_field:
        call    t_inv
        ld      c,(ix+O_W)
        call    t_str
        ld      a,(ix+O_W)
        sub     b
        jr      z,_df_done
        jr      c,_df_done
        ld      b,a
        ld      a,' '
        call    t_rep
_df_done:
        jp      t_norm
;a window: its shadow, its inside cleared, its title bar, its frame
d_win:
        ld      a,(ix+O_X)              ;its shadow: the column to its right ...
        add     a,(ix+O_W)
        dec     a
        cp      80
        jr      nc,_dw_under
        ld      h,a
        ld      d,a
        ld      l,(ix+O_Y)
        ld      a,l
        add     a,(ix+O_H)
        sub     2
        cp      25
        jr      c,_dw_sfoot
        ld      a,24
_dw_sfoot:
        ld      e,a
        call    gs_shade
_dw_under:
        ld      a,(ix+O_Y)              ;... and the row under it
        add     a,(ix+O_H)
        dec     a
        cp      25
        jr      nc,_dw_inside
        ld      l,a
        ld      e,a
        ld      h,(ix+O_X)
        ld      a,h
        add     a,(ix+O_W)
        dec     a
        cp      80
        jr      c,_dw_sright
        ld      a,79
_dw_sright:
        ld      d,a
        call    gs_shade
_dw_inside:
        xor     a
        call    SCR_INK_ENCODE
        push    af
        ld      a,(ix+O_X)
        dec     a
        ld      h,a
        add     a,(ix+O_W)
        dec     a
        ld      d,a
        ld      a,(ix+O_Y)
        dec     a
        ld      l,a
        add     a,(ix+O_H)
        dec     a
        ld      e,a
        pop     af
        call    SCR_FILL_BOX
        ld      h,(ix+O_X)
        ld      l,(ix+O_Y)
        call    TXT_SET_CURSOR
        call    t_inv
        ld      a,' '
        call    t_chr
        ld      a,$cb
        call    t_chr
        ld      a,' '
        call    t_chr
        ld      a,(ix+O_W)
        sub     3
        ld      c,a
        call    t_str
        ld      a,c
        sub     b
        jr      z,_dw_bar
        ld      b,a
        ld      a,' '
        call    t_rep
_dw_bar:
        call    t_norm
        ld      a,(ix+O_H)
        sub     2
        jr      z,_dw_bottom
        jr      c,_dw_bottom
        ld      b,a
        ld      c,(ix+O_Y)
_dw_side:
        inc     c
        push    bc
        ld      h,(ix+O_X)
        ld      l,c
        call    TXT_SET_CURSOR
        ld      a,$95
        call    t_chr
        pop     bc
        push    bc
        ld      a,(ix+O_X)
        add     a,(ix+O_W)
        dec     a
        ld      h,a
        ld      l,c
        call    TXT_SET_CURSOR
        ld      a,$95
        call    t_chr
        pop     bc
        djnz    _dw_side
_dw_bottom:
        ld      h,(ix+O_X)
        ld      a,(ix+O_Y)
        add     a,(ix+O_H)
        dec     a
        ld      l,a
        call    TXT_SET_CURSOR
        ld      a,$93
        call    t_chr
        ld      a,(ix+O_W)
        sub     2
        ld      b,a
        ld      a,$9a
        call    t_rep
        ld      a,$99
        jp      t_chr

;;=gs shade
;The cells from column H to D, row L to E (from 0) filled with a checkerboard of single pixels:
;a window's shadow.
gs_shade:
        ld      a,d
        sub     h
        inc     a
        ld      c,a                     ;bytes across
        ld      a,e
        sub     l
        inc     a
        add     a,a
        add     a,a
        add     a,a
        ld      b,a                     ;lines
        push    bc
        call    SCR_CHAR_POSITION
        pop     bc
        ld      e,$aa
_gsh_line:
        push    bc
        push    hl
        ld      b,c
_gsh_byte:
        ld      (hl),e
        call    SCR_NEXT_BYTE
        djnz    _gsh_byte
        pop     hl
        push    de
        call    SCR_NEXT_LINE
        pop     de
        pop     bc
        ld      a,e
        cpl
        ld      e,a
        djnz    _gsh_line
        ret

;the text's helpers (IX = the object)
t_inv:
        xor     a
        call    TXT_SET_PEN
        ld      a,1
        jp      TXT_SET_PAPER
t_norm:
        ld      a,1
        call    TXT_SET_PEN
        xor     a
        jp      TXT_SET_PAPER
t_chr:
        push    af
        push    hl
        push    de
        push    bc
        call    TXT_WR_CHAR
        pop     bc
        pop     de
        pop     hl
        pop     af
        ret
t_rep:
        call    t_chr
        djnz    t_rep
        ret
;the object's text, C characters of it at most: B = how many were printed. C kept.
t_str:
        ld      a,(ix+O_LEN)
        cp      c
        jr      c,_ts_len
        ld      a,c
_ts_len:
        ld      b,a
        or      a
        ret     z
        push    bc
        push    ix
        pop     hl
        ld      de,O_TEXT
        add     hl,de
_ts_char:
        ld      a,(hl)
        call    t_chr
        inc     hl
        djnz    _ts_char
        pop     bc
        ret

;;========================================================================== the pointer
;;=gi loop
;The pointer shown and worked until something is picked: A = its id (0: a press on nothing),
;g_which = the button. What the display does by itself on the way: a window pressed comes to
;the front, a title bar held moves its window, a menu's title opens it.
gi_loop:
        xor     a
        ld      (g_hold),a
        ld      (g_wait),a
        ld      (g_shown),a
        ld      (g_xacc),a
        ld      (g_sbtn),a
        ld      (g_mopen),a
        inc     a
        ld      (g_btn),a               ;(COPY held from before isn't a pick)
_gl_again:
        call    gp_show
_gl_main:
        call    gi_tick
        jr      z,_gl_main
        call    gp_hide
        call    gi_hit
        or      a
        ret     z                       ;nothing there: object 0
        ld      (g_code),a
        ld      a,(g_hwid)
        or      a
        jr      z,_gl_act
        call    go_find
        call    gd_front
        call    nz,gi_hit               ;(it moved in the table)
_gl_act:
        ld      a,(g_which)
        dec     a
        jr      nz,_gl_id               ;not the left button: only told
        ld      a,(g_code)
        cp      3
        jr      z,_gl_again             ;a window's inside: it came to the front, no more
        cp      2
        jr      nz,_gl_ctl
        call    gi_drag
        jr      _gl_again
_gl_ctl:
        ld      a,(ix+O_KIND)
        cp      11
        jr      nz,_gl_notmenu
        call    gi_menu
        or      a
        ret     nz
        jr      _gl_again
_gl_notmenu:
        cp      1
        jr      z,_gl_value             ;a window's close gadget: its value counts up
        cp      2
        jr      z,_gl_value             ;a button: its clicks
        cp      3
        jr      z,_gl_tick
        call    gi_edit                 ;a field
        jr      _gl_value
_gl_tick:
        ld      a,(ix+O_VAL)
        xor     1
        ld      (ix+O_VAL),a
        jr      _gl_out
_gl_value:
        inc     (ix+O_VAL)
_gl_out:
        ld      a,(ix+O_KIND)
        cp      1
        jr      z,_gl_id
        push    ix
        pop     hl
        call    gdraw_obj
_gl_id:
        ld      a,(ix+O_ID)
        ret

;;=gi tick
;A frame of the pointer: the cursor keys and the mice move it, it hides in time. NZ when a
;button goes down (g_which = which: 1 COPY or left, 2 CONTROL and COPY or right, 3 middle);
;g_btn = 1 while one is held. Escape: a Break. CONTROL with a slot's number: that slot.
gi_tick:
        call    MC_WAIT_FLYBACK
_gt_drain:
        call    KM_READ_CHAR            ;(the keys typed meanwhile: not kept)
        jr      c,_gt_drain
        ld      a,66
        call    KM_TEST_KEY
        jr      z,_gt_slot
        call    gp_hide
        ld      hl,(g_base)
        ld      (hl),1                  ;(CONT, or MODE 9 typed, puts the screen back)
        call    sel_back
_gt_up:
        call    MC_WAIT_FLYBACK         ;Escape let go, and its Break event (the firmware made one) done with
        ld      a,66
        call    KM_TEST_KEY
        jr      nz,_gt_up
_gt_flush:
        call    KM_READ_CHAR
        jr      c,_gt_flush
        ld      hl,event_pending
        res     7,(hl)
        call    arm_break
        jp      break_now
_gt_slot:
        ld      a,(slot_k)              ;memory slots: CONTROL held may be a hot key
        dec     a
        jr      z,_gt_keys
        ld      a,23
        call    KM_TEST_KEY
        jr      z,_gt_keys
        ld      a,(g_shown)
        push    af
        call    gp_hide
        call    sel_back
        call    do_events               ;(another slot runs; back here when this one's chosen again)
        call    gm_open
        pop     af
        or      a
        call    nz,gp_show
_gt_keys:
        call    gm_poll                 ;the mice
        ld      a,d
        or      e
        call    nz,gm_move
        ld      de,0                    ;D = across, E = down
        ld      a,8
        call    KM_TEST_KEY
        jr      z,_gi_k1
        dec     d
_gi_k1:
        ld      a,1
        call    KM_TEST_KEY
        jr      z,_gi_k2
        inc     d
_gi_k2:
        xor     a
        call    KM_TEST_KEY
        jr      z,_gi_k3
        dec     e
_gi_k3:
        ld      a,2
        call    KM_TEST_KEY
        jr      z,_gi_k4
        inc     e
_gi_k4:
        ld      a,d
        or      e
        jr      nz,_gi_move
        ld      (g_hold),a
        ld      (g_wait),a
        ld      hl,(g_idle)             ;still: it hides in time
        ld      a,h
        or      l
        jr      z,_gt_copy
        dec     hl
        ld      (g_idle),hl
        ld      a,h
        or      l
        call    z,gp_hide
        jr      _gt_copy
_gi_move:
        ld      a,(g_shown)             ;hidden: this key only shows it
        or      a
        jr      nz,_gi_step
        call    gp_show
        ld      a,12
        ld      (g_wait),a
        jr      _gt_copy
_gi_step:
        ld      hl,250
        ld      (g_idle),hl
        ld      a,(g_wait)
        or      a
        jr      z,_gi_go
        dec     a
        ld      (g_wait),a
        jr      _gt_copy
_gi_go:
        ld      a,(g_hold)              ;the wait to the next step: 6 frames, 2, then none
        cp      255
        jr      z,_gi_held
        inc     a
        ld      (g_hold),a
_gi_held:
        ld      b,6
        cp      3
        jr      c,_gi_rate
        ld      b,1
        cp      14
        jr      c,_gi_rate
        ld      b,0
_gi_rate:
        ld      a,b
        ld      (g_wait),a
        push    de
        call    gp_xor
        pop     de
        ld      hl,(g_base)
        inc     hl
        ld      a,(hl)                  ;across: a cell (two half cells)
        add     a,d
        add     a,d
        cp      160
        jr      nc,_gi_down
        ld      (hl),a
_gi_down:
        inc     hl
        ld      a,e                     ;down: 4 lines
        add     a,a
        add     a,a
        add     a,(hl)
        cp      193
        jr      nc,_gi_drawn
        ld      (hl),a
_gi_drawn:
        call    gp_xor
_gt_copy:
        ld      a,9
        call    KM_TEST_KEY
        ld      hl,g_btn
        jr      nz,_gt_down
        ld      a,(g_mbtn)
        or      a
        jr      nz,_gt_down
        ld      (hl),a
        ret
_gt_down:
        ld      a,(hl)
        ld      (hl),1
        or      a
        jr      z,_gt_edge
        xor     a                       ;(still held)
        ret
_gt_edge:
        ld      a,(g_shown)
        or      a
        jr      nz,_gt_which
        call    gp_show                 ;hidden: the press only shows it
        xor     a
        ret
_gt_which:
        ld      a,23
        call    KM_TEST_KEY
        ld      a,2
        jr      nz,_gt_set
        ld      a,(g_mbtn)
        ld      c,a
        ld      a,2
        bit     1,c
        jr      nz,_gt_set
        inc     a
        bit     2,c
        jr      nz,_gt_set
        ld      a,1
_gt_set:
        ld      (g_which),a
        or      a
        ret

;;=gp cell
;D = the pointer's column, E = its row (from 1).
gp_cell:
        ld      hl,(g_base)
        inc     hl
        ld      a,(hl)
        srl     a
        inc     a
        ld      d,a
        inc     hl
        ld      a,(hl)
        rrca
        rrca
        rrca
        and     31
        inc     a
        ld      e,a
        ret

;;=gi hit
;What the pointer is on: A = 0 nothing; 1 a control, or a window's close gadget (IX = it);
;2 a window's title bar; 3 its inside (IX = the window). g_hwid = the window (0: none): the
;front one of those under the pointer. Only its controls count (the screen's own with none).
gi_hit:
        call    gp_cell
        ld      (g_cx),de               ;(row, then column)
        xor     a
        ld      (g_hwid),a
        ld      h,a
        ld      l,a
        ld      (g_org),hl
        call    gs_last
        ld      b,NOBJ
_gh_win:
        push    bc
        push    hl
        push    hl
        pop     ix
        ld      a,(ix+O_ID)
        or      a
        jr      z,_gh_wno
        ld      a,(ix+O_KIND)
        dec     a
        jr      nz,_gh_wno
        ld      a,(g_cx+1)
        sub     (ix+O_X)
        jr      c,_gh_wno
        cp      (ix+O_W)
        jr      nc,_gh_wno
        ld      a,(g_cx)
        sub     (ix+O_Y)
        jr      c,_gh_wno
        cp      (ix+O_H)
        jr      nc,_gh_wno
        pop     hl
        pop     bc
        ld      (g_hw),hl
        ld      a,(ix+O_ID)
        ld      (g_hwid),a
        ld      h,(ix+O_X)
        ld      l,(ix+O_Y)
        ld      (g_org),hl
        jr      _gh_ctls
_gh_wno:
        pop     hl
        ld      de,-OSZ
        add     hl,de
        pop     bc
        djnz    _gh_win
_gh_ctls:
        call    gs_first
_gh_ctl:
        push    bc
        push    hl
        push    hl
        pop     ix
        ld      a,(ix+O_ID)
        or      a
        jr      z,_gh_cno
        ld      a,(g_hwid)
        cp      (ix+O_PARENT)
        jr      nz,_gh_cno
        ld      a,(ix+O_KIND)
        cp      1
        jr      z,_gh_cno
        cp      4                       ;(a label isn't picked)
        jr      z,_gh_cno
        cp      12
        jr      z,_gh_cno
        ld      hl,(g_org)
        ld      a,(ix+O_Y)
        add     a,l
        ld      c,a
        ld      a,(g_cx)
        cp      c
        jr      nz,_gh_cno
        ld      a,(ix+O_X)
        add     a,h
        ld      c,a                     ;its first column
        ld      a,(g_cx+1)
        sub     c
        jr      c,_gh_cno
        ld      c,a                     ;how far along it the pointer is
        ld      a,(ix+O_KIND)
        cp      5
        ld      a,(ix+O_W)
        jr      z,_gh_wide
        ld      a,(ix+O_KIND)
        cp      11
        ld      a,(ix+O_LEN)
        jr      nz,_gh_four
        add     a,2
        jr      _gh_wide
_gh_four:
        add     a,4
_gh_wide:
        dec     a
        cp      c
        jr      c,_gh_cno
        pop     hl
        pop     bc
        ld      a,1
        ret
_gh_cno:
        pop     hl
        pop     bc
        ld      de,OSZ
        add     hl,de
        djnz    _gh_ctl
        ld      a,(g_hwid)
        or      a
        ret     z
        ld      ix,(g_hw)
        ld      a,(g_cx)
        cp      (ix+O_Y)
        ld      a,3
        ret     nz
        ld      a,(g_cx+1)
        dec     a
        cp      (ix+O_X)
        ld      a,1
        ret     z
        ld      a,2
        ret

;;========================================================================== moving a window
;;=gi drag
;IX = a window whose title bar is held: its outline follows the pointer (kept on the screen)
;until the button's let go; then the window is there, and the screen drawn again.
gi_drag:
        ld      hl,(g_cx)
        ld      (g_drow),hl             ;(the row, then the column)
        ld      a,(ix+O_X)
        dec     a
        ld      (g_mx),a
        ld      (g_ox),a
        ld      a,(ix+O_Y)
        dec     a
        ld      (g_my),a
        ld      (g_oy),a
        ld      a,(ix+O_W)
        ld      (g_mw),a
        ld      a,(ix+O_H)
        ld      (g_mh),a
        call    gx_outline
        call    gp_show
_gdg_frame:
        call    gi_tick
        call    gp_cell
        ld      a,(g_drow+1)            ;across: where it was + how far the pointer's gone
        ld      c,a
        ld      a,d
        sub     c
        ld      hl,g_mx
        add     a,(hl)
        ld      d,a
        ld      a,(g_mw)
        ld      c,a
        ld      a,80
        sub     c
        ld      c,a
        ld      a,d
        call    _gdg_clamp
        ld      d,a
        ld      a,(g_drow)              ;down
        ld      c,a
        ld      a,e
        sub     c
        ld      hl,g_my
        add     a,(hl)
        ld      e,a
        ld      a,(g_mh)
        ld      c,a
        ld      a,25
        sub     c
        ld      c,a
        ld      a,e
        call    _gdg_clamp
        ld      e,a
        ld      hl,(g_ox)               ;L = across, H = down
        ld      a,l
        cp      d
        jr      nz,_gdg_new
        ld      a,h
        cp      e
        jr      z,_gdg_held
_gdg_new:
        push    de
        call    gx_outline              ;(XOR: the old one goes, the new one comes)
        pop     de
        ld      a,d
        ld      (g_ox),a
        ld      a,e
        ld      (g_oy),a
        call    gx_outline
_gdg_held:
        ld      a,(g_btn)
        or      a
        jr      nz,_gdg_frame
        call    gp_hide
        call    gx_outline
        ld      a,(g_hwid)
        call    go_find
        ret     nz
        push    hl
        pop     ix
        ld      a,(g_ox)
        inc     a
        ld      d,a
        ld      a,(g_oy)
        inc     a
        ld      e,a
        cp      (ix+O_Y)
        jr      nz,_gdg_moved
        ld      a,d
        cp      (ix+O_X)
        ret     z
_gdg_moved:
        push    ix
        pop     hl
        call    gw_valid
        jr      nz,_gdg_slow
        push    de                      ;its background is kept: put back where it was, kept where
        call    gw_load                 ;it's going, and only the window drawn
        pop     de
        push    hl
        pop     ix
        ld      (ix+O_X),d
        ld      (ix+O_Y),e
        call    gw_save
        jp      gd_win
_gdg_slow:
        ld      (ix+O_X),d
        ld      (ix+O_Y),e
        jp      gd_redraw
;A (signed) kept in 0 to C (C under 0: 0)
_gdg_clamp:
        bit     7,c
        jr      nz,_gdg_zero
        bit     7,a
        jr      nz,_gdg_zero
        cp      c
        ret     c
        ld      a,c
        ret
_gdg_zero:
        xor     a
        ret

;;=gx outline
;A box's outline XORed onto the screen: g_ox, g_oy its top left (cells from 0), g_mw by g_mh.
gx_outline:
        ld      a,(g_oy)
        call    _gxo_at
        call    _gxo_run
        ld      a,(g_mh)
        dec     a
        ld      hl,g_oy
        add     a,(hl)
        call    _gxo_at
        ld      b,7
_gxo_down:
        push    bc
        call    SCR_NEXT_LINE
        pop     bc
        djnz    _gxo_down
        call    _gxo_run
        ld      a,(g_ox)
        ld      c,$80
        call    _gxo_side
        ld      a,(g_mw)
        dec     a
        ld      hl,g_ox
        add     a,(hl)
        ld      c,$01
_gxo_side:
        ld      h,a
        ld      a,(g_oy)
        ld      l,a
        push    bc
        call    SCR_CHAR_POSITION
        pop     bc
        ld      a,(g_mh)
        add     a,a
        add     a,a
        add     a,a
        ld      b,a
_gxo_line:
        call    _gxo_byte
        push    bc
        call    SCR_NEXT_LINE
        pop     bc
        djnz    _gxo_line
        ret
_gxo_at:
        ld      l,a
        ld      a,(g_ox)
        ld      h,a
        jp      SCR_CHAR_POSITION
_gxo_run:
        ld      a,(g_mw)
        ld      b,a
        ld      c,$ff
_gxo_next:
        call    _gxo_byte
        call    SCR_NEXT_BYTE
        djnz    _gxo_next
        ret
_gxo_byte:
        rst     $20
        xor     c
        ld      (hl),a
        ret

;;========================================================================== menus
;; A menu (kind 11) is its title, on the screen or in a window; its items (kind 12) have the
;; menu as their parent and their line in it as their y. Pressing the title drops the box
;; under it: what's under the box is kept in the data memory (R:GUISAVE) and put back when it
;; shuts. The line under the pointer is inverse; a press on a line shuts the menu and gives
;; that item (its value counts up); a press anywhere else just shuts it.

;;=gi menu
;IX = a menu: opened and worked. A = the item picked (0: none).
gi_menu:
        ld      a,(ix+O_ID)
        ld      (g_mopen),a
        ld      (g_mid),a
        push    ix
        pop     hl
        call    gdraw_obj               ;its title, inverse (g_cx = where)
        ld      hl,(g_cx)
        ld      a,h
        ld      (g_mx),a
        ld      a,l
        inc     a
        ld      (g_my),a
        ld      de,0                    ;D = the longest item, E = the last line
        call    gs_last
        ld      b,NOBJ
_gmn_size:
        push    hl
        pop     ix
        call    _gni_is
        jr      nz,_gmn_snext
        ld      a,(ix+O_LEN)
        cp      d
        jr      c,_gmn_slen
        ld      d,a
_gmn_slen:
        ld      a,(ix+O_Y)
        cp      e
        jr      c,_gmn_snext
        ld      e,a
_gmn_snext:
        push    de
        ld      de,-OSZ
        add     hl,de
        pop     de
        djnz    _gmn_size
        ld      a,d
        add     a,4
        ld      (g_mw),a
        ld      c,a                     ;kept on the screen
        ld      a,81
        sub     c
        ld      c,a
        ld      a,(g_mx)
        cp      c
        jr      c,_gmn_fits
        ld      a,c
        ld      (g_mx),a
_gmn_fits:
        ld      a,(g_my)
        ld      c,a
        ld      a,24
        sub     c                       ;lines there's room for
        jr      c,_gmn_shut
        jr      z,_gmn_shut
        cp      e
        jr      c,_gmn_lines
        ld      a,e
_gmn_lines:
        or      a
        jr      z,_gmn_shut
        add     a,2
        ld      (g_mh),a
        xor     a
        ld      (g_msel),a
        ld      c,a
        call    gu_walk_tag             ;what's under it kept
        call    gn_draw
        call    gp_show
_gmn_frame:
        call    gi_tick
        push    af
        call    gn_under
        ld      c,a
        ld      a,(g_msel)
        cp      c
        jr      z,_gmn_same
        push    bc
        call    gp_hide
        ld      a,(g_msel)
        ld      b,0
        call    gn_row
        pop     bc
        ld      a,c
        ld      (g_msel),a
        ld      b,1
        call    gn_row
        call    gp_show
_gmn_same:
        pop     af
        jr      z,_gmn_frame
        call    gp_hide
        ld      c,1
        call    gu_walk_tag             ;what was under it back
        call    _gmn_title
        ld      a,(g_msel)
        or      a
        ret     z
        call    gn_item
        ld      a,0
        ret     nz
        inc     (ix+O_VAL)
        ld      a,(ix+O_ID)
        ret
_gmn_shut:
        call    _gmn_title
        xor     a
        ret
_gmn_title:
        xor     a
        ld      (g_mopen),a
        ld      a,(g_mid)
        call    go_find
        call    z,gdraw_obj
        ret
;Z if IX is an item of the menu g_mid. HL, DE, BC kept.
_gni_is:
        ld      a,(ix+O_ID)
        or      a
        jr      z,_gni_not
        ld      a,(ix+O_KIND)
        cp      12
        ret     nz
        ld      a,(g_mid)
        cp      (ix+O_PARENT)
        ret
_gni_not:
        inc     a
        ret

;;=gn item
;A = a line of the menu g_mid: Z and IX = its item. NZ: it has none. DE kept (E = the line).
gn_item:
        ld      e,a
        call    gs_last
        ld      b,NOBJ
_gni_next:
        push    hl
        pop     ix
        call    _gni_is
        jr      nz,_gni_no
        ld      a,(ix+O_Y)
        cp      e
        ret     z
_gni_no:
        push    de
        ld      de,-OSZ
        add     hl,de
        pop     de
        djnz    _gni_next
        inc     b
        ret

;;=gn under
;A = the menu's line the pointer is on, if it has an item (else 0).
gn_under:
        call    gp_cell
        ld      a,(g_mx)
        ld      c,a
        ld      a,d
        sub     c
        jr      c,_gnu_none
        ld      hl,g_mw
        cp      (hl)
        jr      nc,_gnu_none
        ld      a,(g_my)
        ld      c,a
        ld      a,e
        sub     c
        jr      c,_gnu_none
        jr      z,_gnu_none
        ld      c,a
        ld      a,(g_mh)
        dec     a
        dec     a
        cp      c
        jr      c,_gnu_none
        ld      a,c
        call    gn_item
        ld      a,e
        ret     z
_gnu_none:
        xor     a
        ret

;;=gn row
;A = a line of the open menu (0: nothing done), B = 1 inverse: drawn.
gn_row:
        or      a
        ret     z
        ld      e,a
        push    bc
        ld      a,(g_my)
        add     a,e
        ld      l,a
        ld      a,(g_mx)
        ld      h,a
        push    de
        call    TXT_SET_CURSOR
        pop     de
        ld      a,$95
        call    t_chr
        pop     bc
        ld      a,b
        or      a
        push    de
        call    nz,t_inv
        pop     de
        ld      a,' '
        call    t_chr
        ld      a,e
        call    gn_item
        ld      b,0
        jr      nz,_gnr_pad
        ld      c,30
        call    t_str
_gnr_pad:
        ld      a,(g_mw)
        sub     3
        sub     b
        jr      z,_gnr_end
        jr      c,_gnr_end
        ld      b,a
        ld      a,' '
        call    t_rep
_gnr_end:
        call    t_norm
        ld      a,$95
        jp      t_chr

;;=gn draw
;The open menu's box and its lines.
gn_draw:
        ld      a,(g_my)
        ld      de,$969c
        call    _gnd_edge
        ld      a,(g_mh)
        sub     2
        ld      b,a
        ld      c,1
_gnd_row:
        push    bc
        ld      a,c
        ld      b,0
        call    gn_row
        pop     bc
        inc     c
        djnz    _gnd_row
        ld      a,(g_mh)
        dec     a
        ld      hl,g_my
        add     a,(hl)
        ld      de,$9399
;A = a row, D and E = its corners
_gnd_edge:
        ld      l,a
        ld      a,(g_mx)
        ld      h,a
        push    de
        call    TXT_SET_CURSOR
        pop     de
        ld      a,d
        call    t_chr
        ld      a,(g_mw)
        sub     2
        ld      b,a
        ld      a,$9a
        call    t_rep
        ld      a,e
        jp      t_chr

;;=gu walk tag
;C = 0: the screen under the open menu's box into the data memory's R:GUISAVE (one there
;already goes). C = 1: put back from it. The objects' block is in the window again after.
gu_walk_tag:
        push    bc
        ld      hl,gu_tag
        ld      de,G_DTAG
        ld      bc,12
        ldir
        ld      a,1
        call    ds_need
        ld      de,G_DTAG
        call    ds_find
        pop     bc
        push    af
        ld      a,c
        or      a
        jr      z,_guw_save
        pop     af
        jr      nz,_guw_done            ;(nothing kept: nothing put back)
        call    ds_read_start
        ld      c,1
        call    gu_walk
_guw_done:
        jp      gm_open
_guw_save:
        pop     af
        jr      nz,_guw_new
        ld      (hl),0
        ld      de,G_DE_FIRST
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        call    ds_free_chain
_guw_new:
        ld      de,G_DTAG
        call    ds_not_there
        push    hl
        ld      hl,G_DSTYPE
        ld      b,5
_guw_type:
        ld      (hl),0
        inc     hl
        djnz    _guw_type
        call    ds_write_start
        ld      c,0
        call    gu_walk
        pop     hl
        ld      de,G_DTAG
        call    ds_new_entry
        jp      gm_open
gu_tag:
        defb    "GUISAVE    ",1
;every byte of the box: C = 0 to the data memory, 1 from it
gu_walk:
        ld      a,(g_mh)
        add     a,a
        add     a,a
        add     a,a
        ld      b,a
        ld      a,(g_mx)
        dec     a
        ld      h,a
        ld      a,(g_my)
        dec     a
        ld      l,a
        push    bc
        call    SCR_CHAR_POSITION
        pop     bc
_gwk_line:
        push    bc
        push    hl
        ld      a,(g_mw)
        ld      b,a
_gwk_byte:
        ld      a,c
        or      a
        jr      nz,_gwk_load
        rst     $20
        call    ds_put
        jr      _gwk_next
_gwk_load:
        call    ds_get
        ld      (hl),a
_gwk_next:
        call    SCR_NEXT_BYTE
        djnz    _gwk_byte
        pop     hl
        call    SCR_NEXT_LINE
        pop     bc
        djnz    _gwk_line
        ret

;;=gi edit
;IX = a field: typed into until RETURN (or Escape). DEL takes a character off.
gi_edit:
        push    ix
        pop     hl
        call    gdraw_obj
        ld      a,(ix+O_LEN)            ;its cursor, if there's room
        cp      (ix+O_W)
        jr      nc,_ge_key
        ld      hl,(g_cx)
        add     a,h
        ld      h,a
        call    TXT_SET_CURSOR
        ld      a,'_'
        call    t_chr
_ge_key:
        call    KM_WAIT_CHAR
        cp      13
        ret     z
        cp      $fc
        ret     z
        cp      $7f
        jr      nz,_ge_char
        ld      a,(ix+O_LEN)
        or      a
        jr      z,gi_edit
        dec     (ix+O_LEN)
        jr      gi_edit
_ge_char:
        cp      32
        jr      c,gi_edit
        cp      127
        jr      nc,gi_edit
        ld      c,a
        ld      a,(ix+O_LEN)
        cp      30
        jr      nc,gi_edit
        cp      (ix+O_W)
        jr      nc,gi_edit
        ld      e,a
        ld      d,0
        push    ix
        pop     hl
        add     hl,de
        ld      de,O_TEXT
        add     hl,de
        ld      (hl),c
        inc     (ix+O_LEN)
        jr      gi_edit

;;========================================================================== the mice
;; Three are looked at every frame, and whichever moves or is pressed works the pointer:
;;  - a SYMBiFACE II's PS/2 mouse: port &FD10 is read until it gives 0. A byte's top two bits:
;;    01 across (6 bits, signed, right is +), 10 up (+), 11 the buttons (bit 5 clear: bit 0
;;    left, bit 1 right; set: the wheel, passed over);
;;  - a MultiPlay's port A and port B: &F990 / &F991 the buttons (bit 4 left or fire, bit 5
;;    right; bit 7 always 0), &F992,3 / &F994,5 the moves across and down since the last read
;;    (signed, -8 to 7).
;; With nothing fitted the ports don't answer like one (a SYMBiFACE byte stream with no end, a
;; MultiPlay button byte with bit 7 set or a move out of range), and that mouse is left out.
;; Two counts across are half a cell (the pointer's step); a count down is a line: the same
;; distance each way on the screen.

;;=gm in
;BC = a port: A = its byte.
gm_in:
        in      a,(c)
        ret

;;=gm poll
;D = half cells across, E = lines down (signed) the mice moved this frame; g_mbtn = their buttons.
gm_poll:
        ld      bc,$fd10
        ld      hl,32                   ;H = across, L = bytes at most
        ld      e,h                     ;E = down
_gmp_sf:
        call    gm_in
        or      a
        jr      z,_gmp_sfok
        ld      d,a
        and     $3f                     ;its 6 bits, signed
        bit     5,a
        jr      z,_gmp_val
        or      $c0
_gmp_val:
        bit     7,d
        jr      nz,_gmp_sf2
        add     a,h                     ;01: across
        ld      h,a
        jr      _gmp_sfnext
_gmp_sf2:
        bit     6,d
        jr      nz,_gmp_sf3
        neg                             ;10: up
        add     a,e
        ld      e,a
        jr      _gmp_sfnext
_gmp_sf3:
        bit     5,d                     ;11: the buttons (or the wheel)
        jr      nz,_gmp_sfnext
        ld      a,d
        and     7
        ld      (g_sbtn),a
_gmp_sfnext:
        dec     l
        jr      nz,_gmp_sf
        ld      h,l                     ;no end to it: there's no mouse there
        ld      e,l
        xor     a
        ld      (g_sbtn),a
_gmp_sfok:
        ld      a,(g_sbtn)
        ld      (g_mbtn),a
        ld      bc,$f990                ;MultiPlay port A
        call    _gmp_mp
        ld      bc,$f991                ;and port B
        call    _gmp_mp
        ld      a,(g_xacc)
        add     a,h
        ld      d,a
        and     1
        ld      (g_xacc),a
        sra     d
        ret
;BC = a MultiPlay port's buttons (its moves: at &F992 + twice the port)
_gmp_mp:
        call    gm_in
        bit     7,a
        ret     nz
        rrca
        rrca
        rrca
        rrca
        and     7
        ld      d,a
        ld      a,c
        sub     $90
        add     a,a
        add     a,$92
        ld      c,a
        call    gm_in                   ;across
        ld      l,a
        inc     c
        call    gm_in                   ;down
        call    _gmp_ok
        ret     nz
        push    af
        ld      a,l
        call    _gmp_ok
        jr      nz,_gmp_bad
        pop     af
        add     a,e
        ld      e,a
        ld      a,l
        add     a,h
        ld      h,a
        ld      a,(g_mbtn)
        or      d
        ld      (g_mbtn),a
        ret
_gmp_bad:
        pop     af
        ret
;Z if A is -8 to 7. A and BC kept.
_gmp_ok:
        push    bc
        ld      b,a
        and     $f8
        jr      z,_gmp_is
        cp      $f8
_gmp_is:
        ld      a,b
        pop     bc
        ret

;;=gm move
;The pointer moved D cells across and E lines down (signed), kept on the screen, and shown.
gm_move:
        push    de
        call    gp_hide
        pop     de
        ld      hl,(g_base)
        inc     hl
        ld      a,d
        ld      c,159
        call    _gmm_add
        inc     hl
        ld      a,e
        ld      c,192
        call    _gmm_add
        jp      gp_show
;(HL) = (HL) + A (signed), within 0 to C
_gmm_add:
        or      a
        jp      m,_gmm_neg
        add     a,(hl)
        jr      c,_gmm_max
        cp      c
        jr      c,_gmm_set
_gmm_max:
        ld      a,c
        jr      _gmm_set
_gmm_neg:
        add     a,(hl)
        jr      c,_gmm_set
        xor     a
_gmm_set:
        ld      (hl),a
        ret

;;=gp show / gp hide / gp xor
;The pointer: an arrow of one byte across (8 of mode 2's pixels) and 8 lines, XORed into the
;screen at its column (the block's +1) and line (+2). The screen is read with the firmware's
;RAM read (RST &20): this ROM is over it.
gp_show:
        ld      hl,250
        ld      (g_idle),hl
        ld      a,(g_shown)
        or      a
        ret     nz
        inc     a
        ld      (g_shown),a
        jr      gp_xor
gp_hide:
        ld      a,(g_shown)
        or      a
        ret     z
        xor     a
        ld      (g_shown),a
gp_xor:
        ld      hl,(g_base)
        inc     hl
        ld      a,(hl)                  ;across: half cells
        ld      d,a
        and     1
        ld      (g_half),a
        srl     d
        ld      a,d
        ld      (g_col),a
        inc     hl
        ld      a,(hl)
        push    af
        rrca
        rrca
        rrca
        and     31
        ld      l,a
        ld      h,d
        call    SCR_CHAR_POSITION
        pop     af
        and     7
        jr      z,_gp_rows
        ld      b,a
_gp_down:
        push    bc
        call    SCR_NEXT_LINE
        pop     bc
        djnz    _gp_down
_gp_rows:
        ld      de,gp_shape
        ld      b,8
_gp_row:
        push    bc
        ld      a,(de)
        ld      c,a                     ;the shape's row
        ld      a,(g_half)
        or      a
        ld      a,c
        jr      z,_gp_whole
        rrca                            ;half a cell along: over two bytes
        rrca
        rrca
        rrca
        and     $0f
        call    _gp_byte
        ld      a,(g_col)
        cp      79
        jr      z,_gp_next
        call    SCR_NEXT_BYTE
        ld      a,c
        rlca
        rlca
        rlca
        rlca
        and     $f0
        call    _gp_byte
        call    SCR_PREV_BYTE
        jr      _gp_next
_gp_whole:
        call    _gp_byte
_gp_next:
        inc     de
        push    de
        call    SCR_NEXT_LINE
        pop     de
        pop     bc
        djnz    _gp_row
        ret
_gp_byte:
        ld      b,a
        rst     $20
        xor     b
        ld      (hl),a
        ret
gp_shape:
        defb    $80,$c0,$e0,$f0,$f8,$e0,$b0,$10

;;========================================================================== TIME$
;;=fn times
;TIME$ (&E9 &80): the time of day from a SYMBiFACE II's clock (a DS12887: register select at
;&FD15, its value at &FD14), "HH:MM:SS" in 24 hours whichever way the clock is set (BCD or
;binary, 12 or 24 hours). An empty string when there's no clock, or what it gives isn't a
;time. HL (the text) kept.
fn_times:
        push    hl
        ld      e,0
_fts_wait:
        ld      a,$0a                   ;status A: bit 7 while the time is being updated
        call    rtc_in
        cp      $ff
        jr      z,_fts_none
        rla
        jr      nc,_fts_ready
        dec     e
        jr      nz,_fts_wait
        jr      _fts_none
_fts_ready:
        ld      a,$0b                   ;status B: bit 2 binary (else BCD), bit 1 24 hours (else 12)
        call    rtc_in
        ld      d,a
        ld      hl,ZBUF
        ld      a,4
        call    rtc_in
        bit     1,d
        jr      nz,_fts_h24
        ld      e,a                     ;12 hours: bit 7 is PM, and 12 is the hour 0
        and     $7f
        call    _fts_bin
        cp      12
        jr      nz,_fts_pm
        xor     a
_fts_pm:
        bit     7,e
        jr      z,_fts_hour
        add     a,12
        jr      _fts_hour
_fts_h24:
        call    _fts_bin
_fts_hour:
        cp      24
        jr      nc,_fts_none
        call    _fts_two
        ld      (hl),':'
        inc     hl
        ld      a,2
        call    rtc_in
        call    _fts_bin
        cp      60
        jr      nc,_fts_none
        call    _fts_two
        ld      (hl),':'
        inc     hl
        xor     a
        call    rtc_in
        call    _fts_bin
        cp      60
        jr      nc,_fts_none
        call    _fts_two
        ld      c,8
        jr      _fts_str
_fts_none:
        ld      c,0
_fts_str:
        push    bc
        call    new_str                 ;DE = its bytes
        pop     bc
        ld      a,c
        or      a
        jr      z,_fts_done
        ld      hl,ZBUF
        ld      b,0
        ldir
_fts_done:
        pop     hl
        ret
;A as the clock gives it: A = the number (D = status B). HL, DE kept.
_fts_bin:
        bit     2,d
        ret     nz
        ld      c,a
        and     $f0
        rrca
        ld      b,a                     ;8 x its tens
        rrca
        rrca
        add     a,b                     ;10 x
        ld      b,a
        ld      a,c
        and     15
        add     a,b
        ret
;A (0-99) as two digits at HL
_fts_two:
        ld      c,'0'-1
_fts_tens:
        inc     c
        sub     10
        jr      nc,_fts_tens
        add     a,10+'0'
        ld      (hl),c
        inc     hl
        ld      (hl),a
        inc     hl
        ret
;;=rtc in
;A = one of the clock's registers: A = its value. BC changed.
rtc_in:
        ld      bc,$fd15
        out     (c),a
        dec     c
        in      a,(c)
        ret

;;========================================================================== a window's background
;; What's under the front window is kept in the data memory (R:GUIWSAVE), a screen line at a
;; time, so moving or erasing that window puts it back with nothing drawn again. One is kept:
;; the front window's, taken just before it's drawn (a new window; the last one of a redraw).
;; The block's +3 is that window's id (0: none kept). It isn't kept when it would take over half
;; of R:, or more than R: has free: then, as when another window is in front, it's a redraw.

;;=gd pre
;HL = an object about to be drawn (kept). If it isn't in the front window and that window's
;background is kept, the background is put back first: the front window is off the screen, the
;object is drawn under where it was, and gd above draws the windows over it again, keeping the
;front one's background afresh (g_full). Without this the background kept would go stale.
gd_pre:
        xor     a
        ld      (g_full),a
        push    hl
        push    hl
        pop     ix
        call    gs_front                ;HL = the front window
        jr      z,_gpr_done
        ld      a,(hl)
        cp      (ix+O_ID)
        jr      z,_gpr_done             ;(it is the front window)
        ld      c,a
        ld      a,(ix+O_KIND)
        dec     a
        jr      z,_gpr_under            ;(another window)
        ld      a,(ix+O_PARENT)
        cp      c
        jr      z,_gpr_done             ;(it's in the front window)
_gpr_under:
        call    gw_valid
        jr      nz,_gpr_done
        call    gw_load
        ld      a,1
        ld      (g_full),a
_gpr_done:
        pop     hl
        ret

;;=gs front
;NZ and HL = the front window's place. Z: there's no window.
gs_front:
        call    gs_last
        ld      b,NOBJ
_gsf_next:
        ld      a,(hl)
        or      a
        jr      z,_gsf_no
        inc     hl
        ld      a,(hl)
        dec     hl
        dec     a
        jr      z,_gsf_yes
_gsf_no:
        ld      de,-OSZ
        add     hl,de
        djnz    _gsf_next
        xor     a
        ret
_gsf_yes:
        or      1
        ret

;;=gw valid / gw none
;HL = a window: Z if its background is the one kept. / None is kept. HL kept.
gw_valid:
        ld      a,(hl)
        push    hl
        ld      hl,(g_base)
        inc     hl
        inc     hl
        inc     hl
        cp      (hl)
        pop     hl
        ret
gw_none:
        push    hl
        ld      hl,(g_base)
        inc     hl
        inc     hl
        inc     hl
        ld      (hl),0
        pop     hl
        ret

;;=gw region
;HL = a window: g_sx, g_sy, g_sw, g_sl = the cells it and its shadow cover (kept on the
;screen), g_slpb, g_snb = how it goes into 1K blocks (whole lines in each). C if it can't be
;kept (off the screen, or under 8 columns).
gw_region:
        push    hl
        pop     ix
        ld      a,(ix+O_X)
        dec     a
        cp      80
        ccf
        ret     c
        ld      (g_sx),a
        ld      c,a
        ld      a,(ix+O_W)
        inc     a
        ld      b,a
        add     a,c
        cp      81
        jr      c,_gwr_wide
        ld      a,80
        sub     c
        ld      b,a
_gwr_wide:
        ld      a,b
        cp      8
        ret     c
        ld      (g_sw),a
        ld      a,(ix+O_Y)
        dec     a
        cp      25
        ccf
        ret     c
        ld      (g_sy),a
        ld      c,a
        ld      a,(ix+O_H)
        inc     a
        ld      b,a
        add     a,c
        cp      26
        jr      c,_gwr_high
        ld      a,25
        sub     c
        ld      b,a
_gwr_high:
        ld      a,b
        add     a,a
        add     a,a
        add     a,a
        ld      (g_sl),a
        ld      hl,1024                 ;lines a block
        ld      a,(g_sw)
        ld      e,a
        ld      d,0
        ld      b,d
_gwr_lpb:
        or      a
        sbc     hl,de
        jr      c,_gwr_lpbd
        inc     b
        jr      _gwr_lpb
_gwr_lpbd:
        ld      a,b
        ld      (g_slpb),a
        ld      a,(g_sl)                ;blocks
        ld      c,0
_gwr_nb:
        inc     c
        sub     b
        jr      z,_gwr_nbd
        jr      nc,_gwr_nb
_gwr_nbd:
        ld      a,c
        ld      (g_snb),a
        or      a
        ret

;;=gw save
;HL = the front window, about to be drawn: what's under it kept, if it fits. HL kept; the
;objects' block in the window after.
gw_save:
        push    hl
        call    gw_none
        ld      a,(hl)
        ld      (g_sid),a
        call    gw_region
        jp      c,_gws_out
        ld      a,(rd_pages)            ;half of R: (8 blocks a page of it) at most
        cp      4
        jr      nc,_gws_half
        add     a,a
        add     a,a
        add     a,a
        ld      c,a
        ld      a,(g_snb)
        dec     a
        cp      c
        jp      nc,_gws_out
_gws_half:
        ld      hl,gw_tag
        call    gu_del                  ;(the last one's blocks are free for this)
        ld      hl,(G_RD_FREE)
        ld      a,h
        or      a
        jr      nz,_gws_room
        ld      a,(g_snb)
        ld      c,a
        ld      a,l
        cp      c
        jp      c,_gws_out
_gws_room:
        ld      de,G_DTAG
        call    ds_not_there            ;HL = a free entry
        push    hl
        ld      hl,g_sblk
        ld      (g_sptr),hl
        ld      hl,0
        ld      (g_prev),hl
        ld      a,(g_snb)
        ld      b,a
_gws_take:
        push    bc
        call    ds_alloc                ;DE = a block, the end of a chain
        jr      nc,_gws_fail
        ld      hl,(g_sptr)
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ld      (g_sptr),hl
        ld      hl,(g_prev)
        ld      a,h
        or      l
        jr      z,_gws_first
        call    ds_fat                  ;the one before goes on to it
        ld      (hl),e
        inc     hl
        ld      (hl),d
_gws_first:
        ld      (g_prev),de
        pop     bc
        djnz    _gws_take
        ld      hl,(g_sblk)
        ld      (G_DSFIRST),hl
        ld      hl,G_DSLEN              ;its length: 1K a block
        ld      (hl),0
        inc     hl
        ld      a,(g_snb)
        add     a,a
        add     a,a
        ld      (hl),a
        inc     hl
        ld      (hl),0
        ld      hl,G_DSTYPE
        ld      b,5
_gws_type:
        ld      (hl),0
        inc     hl
        djnz    _gws_type
        pop     hl
        ld      de,G_DTAG
        call    ds_new_entry
        xor     a
        call    gw_copy
        call    gm_open
        ld      hl,(g_base)
        inc     hl
        inc     hl
        inc     hl
        ld      a,(g_sid)
        ld      (hl),a
        pop     hl
        ret
_gws_fail:                              ;no block: those taken go back
        pop     bc
        pop     hl
        ld      hl,(g_prev)
        ld      a,h
        or      l
        jr      z,_gws_out
        ld      de,(g_sblk)
        call    ds_free_chain
_gws_out:
        call    gm_open
        pop     hl
        ret
gw_tag:
        defb    "GUIWSAVE   ",1

;;=gw load
;HL = the window whose background is kept (where it was when it was): put back on the screen.
;HL kept; the objects' block in the window after.
gw_load:
        push    hl
        call    gw_region
        jr      c,_gwl_out
        ld      hl,gw_tag
        call    gu_find
        jr      nz,_gwl_out
        ld      de,G_DE_FIRST
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      hl,g_sblk               ;its chain's blocks
        ld      (g_sptr),hl
        ld      a,(g_snb)
        ld      b,a
_gwl_chain:
        push    bc
        ld      hl,(g_sptr)
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ld      (g_sptr),hl
        ex      de,hl
        call    ds_fat
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        pop     bc
        djnz    _gwl_chain
        ld      a,1
        call    gw_copy
_gwl_out:
        call    gm_open
        pop     hl
        ret

;;=gw copy
;A = 0: the screen's cells (g_sx ...) into the blocks of g_sblk; 1: back from them. A line at a
;time: KL LDIR reads the screen with this ROM out of the way; writing it needs nothing. A line
;that wraps round the screen's end (a scrolled screen) goes a byte at a time.
gw_copy:
        ld      (g_sdir),a
        ld      a,(g_sx)
        ld      h,a
        ld      a,(g_sy)
        ld      l,a
        call    SCR_CHAR_POSITION
        ld      (g_sscr),hl
        ld      a,(g_sl)
        ld      (g_sleft),a
        ld      hl,g_sblk
        ld      (g_sptr),hl
_gwc_block:
        ld      hl,(g_sptr)
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      (g_sptr),hl
        call    ds_blk_addr             ;A = its page, HL = its address in the window
        call    rd_sel
        ex      de,hl                   ;DE = the block
        ld      a,(g_slpb)
        ld      b,a
_gwc_line:
        push    bc
        ld      a,(g_sw)
        ld      c,a
        ld      b,0
        ld      hl,(g_sscr)
        push    hl
        dec     bc
        add     hl,bc
        inc     bc
        pop     hl
        jr      c,_gwc_wrap
        ld      a,(g_sdir)
        or      a
        jr      nz,_gwc_back
        call    KL_LDIR
        jr      _gwc_next
_gwc_back:
        ex      de,hl
        ldir
        ex      de,hl
        jr      _gwc_next
_gwc_wrap:
        ld      b,c
_gwc_byte:
        ld      a,(g_sdir)
        or      a
        jr      nz,_gwc_bback
        rst     $20
        ld      (de),a
        jr      _gwc_bnext
_gwc_bback:
        ld      a,(de)
        ld      (hl),a
_gwc_bnext:
        inc     de
        call    SCR_NEXT_BYTE
        djnz    _gwc_byte
_gwc_next:
        push    de
        ld      hl,(g_sscr)
        call    SCR_NEXT_LINE
        ld      (g_sscr),hl
        pop     de
        pop     bc
        ld      hl,g_sleft
        dec     (hl)
        ret     z
        djnz    _gwc_line
        jr      _gwc_block

;;=gu find / gu del
;HL = a tag (11 characters and R:'s 1): Z and HL = its entry, NZ if there's none (the data
;memory's system page in the window). / The entry goes, if it's there.
gu_find:
        ld      de,G_DTAG
        ld      bc,12
        ldir
        ld      a,1
        call    ds_need
        ld      de,G_DTAG
        jp      ds_find
gu_del:
        call    gu_find
        ret     nz
        ld      (hl),0
        ld      de,G_DE_FIRST
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        jp      ds_free_chain

;;=gui leave
;(MODE 0, 1 or 2 after MODE 9.) The GUI's entries in the data memory go - unless a Break in
;WINDOW INPUT is waiting for CONT, which draws the windows again from them. All registers kept.
gui_leave:
        push    af
        push    bc
        push    de
        push    hl
        ld      a,(rd_pages)
        or      a
        jr      z,_gle_done
        ld      hl,gm_tag
        call    gu_find
        jr      nz,_gle_rest
        ld      de,G_DE_FIRST
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        call    ds_blk_addr
        call    rd_sel
        ld      a,(hl)
        or      a
        jr      nz,_gle_done
        ld      hl,gm_tag
        call    gu_del
_gle_rest:
        ld      hl,gu_tag
        call    gu_del
        ld      hl,gw_tag
        call    gu_del
_gle_done:
        call    sel_back
        pop     hl
        pop     de
        pop     bc
        pop     af
        ret
