;; text.asm - the text VDU: eight streams (each a window, cursor, pens and flags), characters
;; and control codes, the cursor blob, the character matrices (the font and the user's).
;;
;; The current stream's state is in ts_* (STR_SIZE bytes); the others are kept in str_tab.
;; Positions in ts_* are physical (0-based, from the screen's corner); the jumpblock's are
;; logical (1-based, from the window's). The cursor position may be past the window's edges:
;; it's made valid (wrapping, scrolling) only when a character is written there.

F_CURDIS        equ     0               ;flags: the user's cursor disable (control 2)
F_CUROFF        equ     1               ;the system's cursor off
F_VDUOFF        equ     2
F_TRANS         equ     3               ;transparent paper
F_GRAPH         equ     4               ;characters at the graphics cursor

;;=TXT INITIALISE: the text VDU to its start: every stream, the control codes, no user matrices.
txt_initialise:
        xor     a
        ld      (mtab_on),a
        call    txt_reset
        xor     a
        ld      (cur_str),a
        ld      (cur_drawn),a
        call    txt_def_stream
        ld      hl,ts_state             ;every stream the same
        ld      de,str_tab
        ld      b,8
_ti:    push    bc
        push    hl
        ld      bc,STR_SIZE
        ldir
        pop     hl
        pop     bc
        djnz    _ti
        ret

;;=TXT RESET: the control codes' table back to its start (and none half-received).
txt_reset:
        ld      hl,ctl_image
        ld      de,ctl_table
        ld      bc,96
        ldir
        xor     a
        ld      (ctl_need),a
        ret

;;=txt def stream: ts_* to a stream's start: the whole screen, home, pen 1, paper 0.
txt_def_stream:
        ld      hl,0
        ld      (ts_left),hl            ;left, top
        call    scr_char_limits
        ld      a,b
        ld      (ts_right),a
        ld      a,c
        ld      (ts_bottom),a
        ld      hl,0
        ld      (ts_col),hl
        xor     a
        ld      (ts_roll),a
        ld      a,1 << F_CUROFF
        ld      (ts_flags),a
        ld      a,1
        ld      (ts_pen),a
        xor     a
        ld      (ts_paper),a

;;=txt encode: the pen and paper encoded for the mode.
txt_encode:
        ld      a,(ts_pen)
        call    scr_ink_encode
        ld      (ts_penenc),a
        ld      a,(ts_paper)
        call    scr_ink_encode
        ld      (ts_paperenc),a
        ret

;;=txt mode changed
;(SCR SET MODE.) Every stream: the whole screen, home, its pens encoded again.
txt_mode_changed:
        xor     a
        ld      (cur_drawn),a
        call    txt_save
        ld      b,8
        ld      hl,str_tab
_tmc:   push    bc
        push    hl
        ld      de,ts_state
        ld      bc,STR_SIZE
        ldir
        call    _tmc_one
        pop     de
        push    de
        ld      hl,ts_state
        ld      bc,STR_SIZE
        ldir
        pop     hl
        ld      bc,STR_SIZE
        add     hl,bc
        pop     bc
        djnz    _tmc
        jr      txt_load
_tmc_one:
        ld      a,(ts_flags)            ;the cursor off and the VDU enabled, as the 6128 leaves
        and     low ~(1 << F_VDUOFF)    ;every stream (it enables the cursor too: not done here
        or      1 << F_CUROFF           ;yet: three of BASIC5's tests come out different with it)
        ld      (ts_flags),a
        xor     a
        ld      (ts_left),a
        ld      (ts_top),a
        ld      (ts_col),a
        ld      (ts_row),a
        call    scr_char_limits
        ld      a,b
        ld      (ts_right),a
        ld      a,c
        ld      (ts_bottom),a
        jr      txt_encode

;;=txt save / txt load: ts_* to / from the current stream's record.
txt_save:
        call    txt_rec
        ex      de,hl
        ld      hl,ts_state
        ld      bc,STR_SIZE
        ldir
        ret
txt_load:
        call    txt_rec
        ld      de,ts_state
        ld      bc,STR_SIZE
        ldir
        ret
txt_rec:                                ;HL -> the current stream's record
        ld      a,(cur_str)
txt_rec_a:
        ld      l,a
        ld      h,0
        add     hl,hl
        add     hl,hl
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,de                   ;12 n
        ld      de,str_tab
        add     hl,de
        ret

;;=TXT STR SELECT: A = a stream (0-7): selected. Exit: A = the one before.
txt_str_select:                         ;(BC, DE kept)
        push    bc
        push    de
        and     7
        ld      b,a
        ld      a,(cur_str)
        cp      b
        jr      z,_tss_x
        push    af
        push    bc
        call    cur_off
        call    txt_save
        pop     bc
        ld      a,b
        ld      (cur_str),a
        call    txt_load
        call    cur_on
        pop     af
_tss_x: pop     de
        pop     bc
        ret

;;=TXT SWAP STREAMS: B, C = two streams: their states swapped.
txt_swap_streams:                       ;(BC kept)
        push    bc
        push    bc
        call    cur_off
        call    txt_save
        pop     bc
        ld      a,b
        and     7
        push    bc
        call    txt_rec_a
        pop     bc
        push    hl
        ld      a,c
        and     7
        call    txt_rec_a
        pop     de
        ld      b,STR_SIZE
_tss:   ld      a,(de)
        ld      c,(hl)
        ld      (hl),a
        ld      a,c
        ld      (de),a
        inc     de
        inc     hl
        djnz    _tss
        call    txt_load
        call    cur_on
        pop     bc
        ret

;;---------------------------------------------------------------------- output
;;=TXT OUTPUT: A = a character or control code: obeyed (all registers kept).
txt_output:
        push    af
        push    bc
        push    de
        push    hl
        call    TXT_OUT_ACTION
        pop     hl
        pop     de
        pop     bc
        pop     af
        ret

;;=txt out action (the indirection's routine)
txt_out_action:
        ld      c,a
        ld      a,(ts_flags)            ;TAG: everything is drawn at the graphics cursor (control
        bit     F_GRAPH,a               ;codes as their characters), VDU enabled or not
        ld      a,c
        jp      nz,gra_wr_char
        ld      a,(ctl_need)
        or      a
        jr      nz,_toa_param
        ld      a,c
        cp      32
        jr      nc,_toa_char
        ld      l,a                     ;a control code
        ld      h,0
        ld      e,l
        ld      d,h
        add     hl,hl
        add     hl,de
        ld      de,ctl_table
        add     hl,de
        ld      a,c
        ld      (ctl_code),a
        ld      a,(hl)
        and     $0f
        ld      a,c
        jr      z,ctl_run
        ld      a,(hl)
        and     $0f
        ld      (ctl_need),a
        ld      hl,ctl_buf
        ld      (ctl_ptr),hl
        ret
_toa_param:
        ld      hl,(ctl_ptr)
        ld      (hl),c
        inc     hl
        ld      (ctl_ptr),hl
        ld      hl,ctl_need
        dec     (hl)
        ret     nz
        ld      a,(ctl_code)
        jr      ctl_run
_toa_char:
        ld      a,c
        jp      txt_wr_char

;;=ctl run
;A = a control code, its parameters in ctl_buf: its routine (from ctl_table) run with HL ->
;the parameters, A = the first. (VDU disabled: only 6, ACK.)
ctl_run:
        ld      c,a
        ld      a,(ts_flags)
        bit     F_VDUOFF,a
        jr      z,_cr_on
        ld      a,c
        cp      6
        ret     nz
_cr_on: ld      l,c
        ld      h,0
        ld      e,l
        ld      d,h
        add     hl,hl
        add     hl,de
        ld      de,ctl_table + 1
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        push    de
        ld      hl,ctl_buf
        ld      a,(hl)
        ret

;;=the control codes: (count, routine) for 0-31
ctl_image:
        defb    0
        defw    ctl_nop                 ;0 NUL
        defb    1
        defw    txt_wr_char                 ;1 SOH: a character's symbol
        defb    0
        defw    txt_cur_disable         ;2
        defb    0
        defw    txt_cur_enable          ;3
        defb    1
        defw    scr_set_mode                ;4
        defb    1
        defw    gra_wr_char               ;5
        defb    0
        defw    txt_vdu_enable          ;6
        defb    0
        defw    ctl_bel                 ;7
        defb    0
        defw    ctl_left                ;8
        defb    0
        defw    ctl_right               ;9
        defb    0
        defw    ctl_down                ;10
        defb    0
        defw    ctl_up                  ;11
        defb    0
        defw    txt_clear_window        ;12
        defb    0
        defw    ctl_cr                  ;13
        defb    1
        defw    txt_set_paper               ;14
        defb    1
        defw    txt_set_pen                 ;15
        defb    0
        defw    ctl_del_char            ;16
        defb    0
        defw    ctl_clr_line_to         ;17
        defb    0
        defw    ctl_clr_line_from       ;18
        defb    0
        defw    ctl_clr_win_to          ;19
        defb    0
        defw    ctl_clr_win_from        ;20
        defb    0
        defw    txt_vdu_disable         ;21
        defb    1
        defw    txt_set_back               ;22
        defb    1
        defw    scr_access               ;23
        defb    0
        defw    txt_inverse             ;24
        defb    9
        defw    ctl_symbol              ;25
        defb    4
        defw    ctl_window              ;26
        defb    0
        defw    ctl_nop                 ;27
        defb    3
        defw    ctl_ink                 ;28
        defb    2
        defw    ctl_border              ;29
        defb    0
        defw    ctl_home                ;30
        defb    2
        defw    ctl_locate              ;31

;;=TXT GET CONTROLS: HL -> the control codes' table (in RAM: 32 of count, routine).
txt_get_controls:
        ld      hl,ctl_table
        ret

ctl_nop:
        ret
ctl_bel:
        ld      hl,bel_sound
        jp      sound_queue
bel_sound:
        defb    $01, 0, 0
        defw    80
        defb    0, 12
        defw    10
ctl_left:
        ld      hl,ts_col
        ld      b,$ff
        jr      _ctl_move
ctl_right:
        ld      hl,ts_col
        ld      b,1
        jr      _ctl_move
ctl_down:
        ld      hl,ts_row
        ld      b,1
        jr      _ctl_move
ctl_up:
        ld      hl,ts_row
        ld      b,$ff
_ctl_move:                              ;(the place made valid first: a line feed past the
        push    hl                      ;bottom rolls the window then, not later)
        push    bc
        call    cur_off_valid
        pop     bc
        pop     hl
        ld      a,(hl)
        add     a,b
        ld      (hl),a
        jp      cur_on
ctl_cr:                                 ;(the place made valid first, as for the moves)
        call    cur_off_valid
        ld      a,(ts_left)
        ld      (ts_col),a
        jp      cur_on
ctl_symbol:                             ;the character, then 8 rows
        inc     hl
        jp      txt_set_matrix
ctl_window:                             ;left, right, top, bottom (from 1)
        ld      a,(hl)
        dec     a
        ld      b,a
        inc     hl
        ld      a,(hl)
        dec     a
        ld      d,a
        inc     hl
        ld      a,(hl)
        dec     a
        ld      c,a
        inc     hl
        ld      a,(hl)
        dec     a
        ld      e,a
        ld      h,b
        ld      l,c
        jp      txt_win_enable
ctl_ink:
        ld      a,(hl)
        inc     hl
        ld      b,(hl)
        inc     hl
        ld      c,(hl)
        jp      scr_set_ink
ctl_border:
        ld      b,(hl)
        inc     hl
        ld      c,(hl)
        jp      scr_set_border
ctl_home:
        ld      hl,$0101
        jp      txt_set_cursor
ctl_locate:
        ld      a,(hl)
        inc     hl
        ld      l,(hl)
        ld      h,a
        jp      txt_set_cursor

;;=ctl clr ...: clearing parts of the line / window (with the paper)
ctl_del_char:
        call    cur_off_valid
        ld      d,h
        ld      e,l
        jr      _clr_box
ctl_clr_line_to:                        ;from the left edge to the cursor (both in)
        call    cur_off_valid
        ld      d,h
        ld      a,(ts_left)
        ld      h,a
        ld      e,l
        jr      _clr_box
ctl_clr_line_from:                      ;from the cursor to the right edge
        call    cur_off_valid
        ld      a,(ts_right)
        ld      d,a
        ld      e,l
        jr      _clr_box
ctl_clr_win_to:                         ;from the window's start to the cursor
        call    cur_off_valid
        push    hl
        ld      a,l
        ld      hl,ts_top
        cp      (hl)
        jr      z,_cwt_last
        dec     a
        ld      e,a
        ld      a,(ts_top)
        ld      l,a
        ld      a,(ts_left)
        ld      h,a
        ld      a,(ts_right)
        ld      d,a
        call    _clr_fill
_cwt_last:
        pop     hl
        jr      ctl_clr_line_to_v
ctl_clr_line_to_v:
        ld      d,h
        ld      a,(ts_left)
        ld      h,a
        ld      e,l
        jr      _clr_box
ctl_clr_win_from:                       ;from the cursor to the window's end
        call    cur_off_valid
        push    hl
        ld      a,(ts_right)
        ld      d,a
        ld      e,l
        call    _clr_fill
        pop     hl
        ld      a,(ts_bottom)
        cp      l
        jr      z,_clr_done
        inc     l
        ld      e,a
        ld      a,(ts_left)
        ld      h,a
        ld      a,(ts_right)
        ld      d,a
_clr_box:
        call    _clr_fill
_clr_done:
        jp      cur_on
_clr_fill:
        ld      a,(ts_paperenc)
        jp      scr_fill_box

;;=TXT WR CHAR: A = a character: written at the cursor (no control codes), the cursor on.
;;Nothing at all if the VDU is disabled. (TAG doesn't come into it: that's TXT OUTPUT's.)
txt_wr_char:
        ld      c,a
        ld      a,(ts_flags)
        bit     F_VDUOFF,a
        ret     nz
        ld      a,c
        push    af
        call    cur_off_valid
        pop     af
        push    hl
        call    TXT_WRITE_CHAR
        pop     hl
        inc     h
        ld      a,h
        ld      (ts_col),a
        jp      cur_on

;;=txt write char (the indirection's routine)
;A = a character, H = a physical column, L = a row: its matrix drawn there in the pen and
;paper (transparent: the paper's pixels left).
txt_write_char:
        push    hl
        call    txt_matrix
        ex      de,hl                   ;DE -> the matrix
        pop     hl
        call    scr_cell                ;HL, B = the width
        ld      a,(ts_flags)
        bit     F_TRANS,a
        jp      nz,_twc_slow            ;(transparent: the long way)
        call    scr_cell_split
        jr      c,_twc_slow             ;(the cell goes round the screen's ring)
        ex      de,hl                   ;HL -> the matrix, DE -> the screen
        ld      bc,(ts_paper + 1)       ;(penenc, paperenc)
        assert  ts_penenc == ts_paper + 1 && ts_paperenc == ts_paper + 2
        ld      a,c                     ;C = the pen xor the paper, B = the paper
        xor     b
        ld      c,a
        ld      a,(scr_mode)
        dec     a
        jr      z,_twc_m1
        jp      p,_twc_m2
        ;mode 0: a pair of the row's bits a byte, through the four bytes they can make
        push    hl
        ld      hl,exp_buf
        ld      (hl),b                  ;00: the paper
        inc     hl
        ld      a,c
        and     $55
        xor     b
        ld      (hl),a                  ;01
        inc     hl
        ld      a,c
        and     $aa
        xor     b
        ld      (hl),a                  ;10
        inc     hl
        ld      a,c
        xor     b
        ld      (hl),a                  ;11: the pen
_twc_0l:
        pop     hl
        ld      b,(hl)
        inc     hl
        push    hl
        ld      c,4
_twc_0b:
        xor     a
        rl      b
        rla
        rl      b
        rla
        add     a,low exp_buf
        ld      l,a
        ld      h,high exp_buf
        assert  high exp_buf == high (exp_buf + 3)
        ld      a,(hl)
        ld      (de),a
        inc     de
        dec     c
        jr      nz,_twc_0b
        dec     de
        dec     de
        dec     de
        dec     de
        ld      a,d
        add     a,8
        ld      d,a
        and     $38
        jr      nz,_twc_0l
        pop     hl
        ret
_twc_m1:                                ;mode 1: each half of the row's bits a byte
        ld      a,(hl)
        rrca
        rrca
        rrca
        rrca
        xor     (hl)
        and     $0f
        xor     (hl)                    ;the left four, twice
        and     c
        xor     b
        ld      (de),a
        inc     de
        ld      a,(hl)
        rlca
        rlca
        rlca
        rlca
        xor     (hl)
        and     $f0
        xor     (hl)                    ;the right four, twice
        and     c
        xor     b
        ld      (de),a
        dec     de
        inc     hl
        ld      a,d
        add     a,8
        ld      d,a
        and     $38
        jr      nz,_twc_m1
        ret
_twc_m2:                                ;mode 2: the row's bits are the byte
        ld      a,(hl)
        inc     hl
        and     c
        xor     b
        ld      (de),a
        ld      a,d
        add     a,8
        ld      d,a
        and     $38
        jr      nz,_twc_m2
        ret
_twc_slow:
        ld      c,8
_twc_line:
        push    bc
        push    hl
        ld      a,(de)
        inc     de
        push    de
        ld      de,exp_buf
        call    scr_expand
        ld      de,exp_buf
_twc_b: ld      a,(ts_flags)
        bit     F_TRANS,a
        ld      a,(de)                  ;the mask
        jr      nz,_twc_tr
        ld      c,a                     ;paper ^ ((pen ^ paper) & mask)
        ld      a,(ts_penenc)
        push    hl
        ld      hl,ts_paperenc
        xor     (hl)
        and     c
        xor     (hl)
        pop     hl
        jr      _twc_put
_twc_tr:
        ld      c,a
        cpl
        and     (hl)
        push    af
        ld      a,(ts_penenc)
        and     c
        ld      c,a
        pop     af
        or      c
_twc_put:
        ld      (hl),a
        inc     de
        inc     l                       ;(the next byte: its low byte, unless it carries)
        jr      nz,_twc_n
        dec     l
        call    scr_next_byte
_twc_n: djnz    _twc_b
        pop     de
        pop     hl
        call    scr_next_line
        pop     bc
        dec     c
        jr      nz,_twc_line
        ret

;;=TXT RD CHAR: A = the character at the cursor, C; NC if it isn't one. BC, DE, HL kept.
txt_rd_char:
        push    hl
        push    de
        push    bc
        call    cur_off_valid
        call    TXT_UNWRITE
        push    af
        call    cur_on
        pop     af
        pop     bc
        pop     de
        pop     hl
        ret

;;=txt unwrite (the indirection's routine)
;H = a column, L = a row: the cell read (pixels not the paper = 1) and looked for among the
;matrices (32-255, then 0-31; then the same with it inverted). C and A = the character.
txt_unwrite:                            ;(HL kept)
        push    hl
        call    _tuw
        pop     hl
        ret
_tuw:   ld      a,(ts_paper)
        ld      (rp_ink),a
        call    scr_cell
        ld      de,rd_buf
        ld      c,8
_tu_l:  push    bc
        push    hl
        push    de
        call    scr_row_bits            ;1s where the paper is
        pop     de
        cpl
        ld      (de),a
        inc     de
        pop     hl
        call    scr_next_line
        pop     bc
        dec     c
        jr      nz,_tu_l
        call    _tu_find
        ret     c
        ld      hl,rd_buf               ;inverted
        ld      b,8
_tu_inv:
        ld      a,(hl)
        cpl
        ld      (hl),a
        inc     hl
        djnz    _tu_inv
_tu_find:
        ld      c,32
_tu_c:  ld      a,c
        call    txt_matrix
        ld      de,rd_buf
        ld      b,8
_tu_cmp:
        ld      a,(de)
        cp      (hl)
        jr      nz,_tu_next
        inc     de
        inc     hl
        djnz    _tu_cmp
        ld      a,c
        scf
        ret
_tu_next:
        inc     c
        ld      a,c
        cp      32
        jr      nz,_tu_c
        or      a
        ret

;;=txt matrix: A = a character: HL -> its matrix (the user's table, or the font).
txt_matrix:
        push    de
        ld      e,a
        ld      a,(mtab_on)
        or      a
        jr      z,_tm_rom
        ld      a,(mtab_first)
        ld      d,a
        ld      a,e
        sub     d
        jr      c,_tm_rom
        ld      l,a
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      de,(mtab_addr)
        add     hl,de
        pop     de
        scf
        ret
_tm_rom:
        ld      l,e
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      de,FONT
        add     hl,de
        pop     de
        or      a
        ret

;;=TXT GET MATRIX: A = a character: HL -> its matrix, C if it's the user's (txt_matrix).

;;=TXT SET MATRIX: A = a character, HL -> 8 rows: its matrix set, C; NC if not the user's.
txt_set_matrix:
        ex      de,hl
        call    txt_matrix
        ret     nc
        ex      de,hl
        ld      bc,8
        call    $b91b                   ;(KL LDIR: the matrix can be anywhere in RAM)
        scf
        ret

;;=TXT SET M TABLE
;D = 0: E = the first user character, HL = its table (256 - E matrices); D not 0: none.
;The characters from E get their matrices as they are now. Exit: C if there was a table,
;A = its first character, HL = its address.
txt_set_m_table:
        ld      a,(mtab_on)
        push    af
        ld      a,(mtab_first)
        push    af
        ld      bc,(mtab_addr)
        push    bc
        ld      a,d
        or      a
        jr      nz,_tsm_none
        push    de
        ld      c,e                     ;copy the matrices now in use, E..255
        push    hl
_tsm_cp:
        push    hl
        ld      a,c
        call    txt_matrix
        pop     de
        push    bc
        ld      bc,8
        ldir
        ex      de,hl
        pop     bc
        inc     c
        jr      nz,_tsm_cp
        pop     hl
        ld      (mtab_addr),hl
        pop     de
        ld      a,e
        jr      _tsm_set
_tsm_none:
        xor     a
        ld      (mtab_on),a
        jr      _tsm_back
_tsm_set:
        ld      (mtab_first),a
        ld      a,1
        ld      (mtab_on),a
_tsm_back:
        pop     hl
        pop     af
        ld      b,a
        pop     af
        or      a
        ld      a,b
        ret     z
        scf
        ret

;;=TXT GET M TABLE: C if there's a user table: HL = it, A = its first character.
txt_get_m_table:
        ld      hl,(mtab_addr)
        ld      a,(mtab_on)
        or      a
        ld      a,(mtab_first)
        ret     z
        scf
        ret

;;---------------------------------------------------------------------- the cursor
;;=txt valid
;The cursor made valid: past the right edge (or left): the next (previous) line; below the
;bottom (above the top): the window rolled. Exit: H = the column, L = the row (physical).
txt_valid:
        ld      a,(ts_col)
        ld      hl,ts_right
        bit     7,a
        jr      nz,_tv_left
        cp      (hl)
        jr      z,_tv_col_ok
        jr      c,_tv_col_lr
        ld      a,(ts_left)             ;past the right
        ld      (ts_col),a
        ld      hl,ts_row
        inc     (hl)
        jr      _tv_rows
_tv_col_lr:
        ld      hl,ts_left
        cp      (hl)
        jr      nc,_tv_col_ok
_tv_left:
        ld      a,(ts_right)
        ld      (ts_col),a
        ld      hl,ts_row
        dec     (hl)
_tv_col_ok:
_tv_rows:
        ld      a,(ts_row)
        bit     7,a
        jr      nz,_tv_above
        ld      hl,ts_bottom
        cp      (hl)
        jr      z,_tv_ok
        jr      c,_tv_top
        ld      a,(ts_bottom)           ;below: roll up
        ld      (ts_row),a
        ld      hl,ts_roll
        dec     (hl)
        ld      b,1
        call    txt_roll
        jr      _tv_ok
_tv_top:
        ld      hl,ts_top
        cp      (hl)
        jr      nc,_tv_ok
_tv_above:
        ld      a,(ts_top)
        ld      (ts_row),a
        ld      hl,ts_roll
        inc     (hl)
        ld      b,0
        call    txt_roll
_tv_ok: ld      hl,(ts_col)             ;L = col, H = row: swapped
        ld      a,l
        ld      l,h
        ld      h,a
        ret

;;=txt roll
;B = 0 down, else up: the window's text rolled a line (the hardware's scroll when it's the
;whole screen), the new line in the paper.
txt_roll:
        ld      a,(ts_left)
        or      a
        jr      nz,_tr_sw
        ld      a,(ts_top)
        or      a
        jr      nz,_tr_sw
        push    bc
        call    scr_char_limits
        ld      a,(ts_right)
        cp      b
        jr      nz,_tr_sw_p
        ld      a,(ts_bottom)
        cp      c
        jr      nz,_tr_sw_p
        pop     bc
        ld      a,(ts_paperenc)
        jp      scr_hw_roll
_tr_sw_p:
        pop     bc
_tr_sw: ld      a,(ts_left)
        ld      h,a
        ld      a,(ts_right)
        ld      d,a
        ld      a,(ts_top)
        ld      l,a
        ld      a,(ts_bottom)
        ld      e,a
        ld      a,(ts_paperenc)
        jp      scr_sw_roll

;;=cur off: the cursor blob taken away if it's drawn.
cur_off:
        ld      a,(cur_drawn)
        or      a
        ret     z
        xor     a
        ld      (cur_drawn),a
        jp      TXT_UNDRAW_CURSOR

;;=cur on: the cursor blob drawn if it should be (enabled and on), at the valid position.
cur_on:
        ld      a,(ts_flags)
        and     (1 << F_CURDIS) | (1 << F_CUROFF) | (1 << F_VDUOFF)
        ret     nz
        ld      a,(cur_drawn)
        or      a
        ret     nz
        ld      a,1
        ld      (cur_drawn),a
        jp      TXT_DRAW_CURSOR

;;=txt draw cursor / txt undraw cursor (the indirections' routines): the cursor blob at the
;;cursor's place (made valid first): the cell inverted. All but AF kept.
txt_draw_cursor:
txt_undraw_cursor:
        push    bc
        push    de
        push    hl
        call    txt_valid
        call    cur_inv_at
        pop     hl
        pop     de
        pop     bc
        ret
;;=cur inv at: H = a column, L = a row: that cell inverted (the pen's and paper's pixels swapped).
cur_inv_at:
        ld      a,(ts_penenc)
        ld      b,a
        ld      a,(ts_paperenc)
        ld      c,a
        jp      scr_char_invert

;;=TXT PLACE CURSOR / TXT REMOVE CURSOR: a cursor blob put at / taken from the cursor's
;;place, whatever the cursor's state.
txt_place_cursor:
        jp      TXT_DRAW_CURSOR
txt_remove_cursor:
        jp      TXT_UNDRAW_CURSOR

txt_cur_enable:                         ;(these keep BC)
        ld      a,low ~(1 << F_CURDIS)
        jr      _tf_clr
txt_cur_disable:
        ld      a,1 << F_CURDIS
        jr      _tf_set
txt_cur_on:                             ;(AF kept too)
        push    af
        ld      a,low ~(1 << F_CUROFF)
        call    _tf_clr
        pop     af
        ret
txt_cur_off:
        push    af
        ld      a,1 << F_CUROFF
        call    _tf_set
        pop     af
        ret
txt_vdu_enable:
        ld      a,low ~(1 << F_VDUOFF)
        jr      _tf_clr
txt_vdu_disable:
        ld      a,1 << F_VDUOFF
_tf_set:
        push    bc
        ld      b,a
        call    cur_off                 ;(BC, DE, HL kept)
        ld      a,(ts_flags)
        or      b
        ld      (ts_flags),a
        pop     bc
        ret
_tf_clr:
        push    bc
        ld      b,a
        ld      a,(ts_flags)
        and     b
        ld      (ts_flags),a
        call    cur_on
        pop     bc
        ret

;;=TXT ASK STATE: A = the stream's state: bit 0 cursor disabled, bit 1 cursor off, bit 7 VDU
;;disabled.
txt_ask_state:                          ;(BC kept)
        ld      a,(ts_flags)
        and     7                       ;(VDU off is bit 2: to bit 7)
        cp      1 << F_VDUOFF
        ret     c
        xor     (1 << F_VDUOFF) | $80
        ret

;;---------------------------------------------------------------------- the cursor's place
;;=TXT SET CURSOR: H = a column, L = a row (logical).
txt_set_cursor:
        call    cur_off
        ld      a,(ts_left)
        add     a,h
        dec     a
        ld      (ts_col),a
        ld      a,(ts_top)
        add     a,l
        dec     a
        ld      (ts_row),a
        jp      cur_on
;;=TXT SET COLUMN: A = a column (logical).
txt_set_column:
        push    af
        call    cur_off
        pop     af
        ld      hl,ts_left
        add     a,(hl)
        dec     a
        ld      (ts_col),a
        jp      cur_on
;;=TXT SET ROW: A = a row (logical).
txt_set_row:
        push    af
        call    cur_off
        pop     af
        ld      hl,ts_top
        add     a,(hl)
        dec     a
        ld      (ts_row),a
        jp      cur_on

;;=TXT GET CURSOR: H = the column, L = the row (logical), A = the roll count.
txt_get_cursor:
        ld      a,(ts_col)
        ld      hl,ts_left
        sub     (hl)
        inc     a
        ld      h,a
        ld      a,(ts_row)
        push    hl
        ld      hl,ts_top
        sub     (hl)
        pop     hl
        inc     a
        ld      l,a
        ld      a,(ts_roll)
        ret

;;=TXT VALIDATE
;H = a column, L = a row (logical): where a character there would go: H, L (logical). C if
;the window needn't roll; NC: B = &FF it would roll up, 0 down.
txt_validate:
        ld      a,(ts_right)
        ld      b,a
        ld      a,(ts_left)
        ld      c,a
        ld      a,b
        sub     c
        inc     a
        ld      c,a                     ;C = the width
        ld      a,h
        dec     a
        bit     7,a
        jr      nz,_tval_left
        cp      c
        jr      c,_tval_col
        ld      h,1                     ;past the right: the next line
        inc     l
        jr      _tval_row
_tval_left:
        ld      h,c
        dec     l
_tval_col:
_tval_row:
        ld      a,(ts_bottom)
        ld      b,a
        ld      a,(ts_top)
        ld      c,a
        ld      a,b
        sub     c
        inc     a
        ld      c,a                     ;C = the height
        ld      a,l
        dec     a
        bit     7,a
        jr      nz,_tval_up
        cp      c
        jr      c,_tval_ok
        ld      l,c
        ld      b,$ff
        or      a
        ret
_tval_up:
        ld      l,1
        ld      b,0
        or      a
        ret
_tval_ok:
        scf
        ret

;;---------------------------------------------------------------------- the window
;;=TXT WIN ENABLE
;H, D = two columns, L, E = two rows (physical, either order): the window; the cursor home.
txt_win_enable:
        push    hl
        push    de
        call    cur_off
        pop     de
        pop     hl
        ld      a,h                     ;H <= D
        cp      d
        jr      c,_twe_c
        ld      a,d
        ld      d,h
        ld      h,a
_twe_c: ld      a,l
        cp      e
        jr      c,_twe_r
        ld      a,e
        ld      e,l
        ld      l,a
_twe_r: push    hl
        call    scr_char_limits         ;B, C
        pop     hl
        ld      a,d
        cp      b
        jr      c,_twe_d
        ld      d,b
_twe_d: ld      a,e
        cp      c
        jr      c,_twe_e
        ld      e,c
_twe_e: ld      a,h
        cp      d
        jr      c,_twe_h
        ld      h,d
_twe_h: ld      a,l
        cp      e
        jr      c,_twe_l
        ld      l,e
_twe_l: ld      a,h
        ld      (ts_left),a
        ld      (ts_col),a
        ld      a,l
        ld      (ts_top),a
        ld      (ts_row),a
        ld      a,d
        ld      (ts_right),a
        ld      a,e
        ld      (ts_bottom),a
        jp      cur_on

;;=TXT GET WINDOW: H, L = left, top; D, E = right, bottom (physical). NC if it's the whole
;;screen.
txt_get_window:
        push    bc
        call    scr_char_limits
        ld      a,(ts_left)
        ld      h,a
        ld      a,(ts_top)
        ld      l,a
        ld      a,(ts_right)
        ld      d,a
        ld      a,(ts_bottom)
        ld      e,a
        ld      a,h
        or      l
        jr      nz,_tgw_part
        ld      a,d
        cp      b
        jr      nz,_tgw_part
        ld      a,e
        cp      c
_tgw_part:                              ;(NZ: a part of the screen: C)
        pop     bc
        scf
        ret     nz
        ccf
        ret

;;=cur off valid: the cursor off, then the place made valid.
cur_off_valid:
        call    cur_off
        jp      txt_valid

;;=TXT CLEAR WINDOW: the window in the paper, the cursor home.
txt_clear_window:
        call    cur_off
        ld      a,(ts_left)
        ld      h,a
        ld      (ts_col),a
        ld      a,(ts_top)
        ld      l,a
        ld      (ts_row),a
        ld      a,(ts_right)
        ld      d,a
        ld      a,(ts_bottom)
        ld      e,a
        ld      a,(ts_paperenc)
        call    scr_fill_box
        jp      cur_on

;;---------------------------------------------------------------------- pens
;;=TXT SET PEN / SET PAPER: A = an ink.  GET PEN / GET PAPER: A.
txt_set_pen:
        push    af
        call    cur_off
        pop     af
        and     $0f
        ld      (ts_pen),a
        jr      _tsp
txt_set_paper:
        push    af
        call    cur_off
        pop     af
        and     $0f
        ld      (ts_paper),a
_tsp:   call    txt_encode
        jp      cur_on
txt_get_pen:
        ld      a,(ts_pen)
        ret
txt_get_paper:
        ld      a,(ts_paper)
        ret
;;=TXT INVERSE: the pen and paper swapped.
txt_inverse:
        call    cur_off
        ld      hl,(ts_pen)             ;L = pen, H = paper
        ld      a,l
        ld      l,h
        ld      h,a
        ld      (ts_pen),hl
        call    txt_encode
        jp      cur_on
;;=TXT SET BACK: A = 0 the paper written, else not (transparent).  GET BACK: A.
txt_set_back:
        ld      hl,ts_flags
        res     F_TRANS,(hl)
        or      a
        ret     z
        set     F_TRANS,(hl)
        ret
txt_get_back:
        ld      a,(ts_flags)
        and     1 << F_TRANS
        ret
;;=TXT SET GRAPHIC: A not 0: characters go to the graphics cursor.
txt_set_graphic:                        ;(HL kept)
        push    hl
        ld      hl,ts_flags
        res     F_GRAPH,(hl)
        or      a
        jr      z,_tsg
        set     F_GRAPH,(hl)
_tsg:   pop     hl
        ret
