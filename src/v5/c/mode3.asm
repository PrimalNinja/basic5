;; mode3.asm - MODE 3: mode 2's screen as a text mode. The characters are written straight
;; to the screen (8 bytes each: a mode 2 character is one byte wide), a row's place is read
;; from a table and the screen rolls by the hardware with no wait for the frame flyback.
;; There's no TAG, no transparent writing and no windows: with any of those set (and for the
;; control codes other than CR and LF) the text goes to the firmware as in MODE 2, so nothing
;; breaks: it's only slower. The firmware's cursor and screen offset are read at the start of
;; each run of text and the cursor is given back at its end, so the firmware's own text calls
;; (the line editor, LOCATE, POS, machine code) fit in. What else could stop the text being
;; written here is noted in m3_flags as BASIC5's own statements and the control codes set it
;; (asking the firmware each time costs more than writing the character).

;(the work, on the stack at IX)
M3_ROW          equ     0               ;the cursor's row (1-25)
M3_OFF          equ     1               ;the screen's offset (2)
M3_MASK         equ     3               ;0: pen 1 on paper 0; &FF: pen 0 on paper 1
M3_HASU         equ     4               ;1: there are user-defined characters...
M3_UFIRST       equ     5               ;  ...from this one...
M3_UT           equ     6               ;  ...their table, less 8 x that (2)
M3_ST           equ     8               ;0: the firmware's state isn't known; 1: this text is the
                                        ;  firmware's to write; 2: it's written here
M3_LR           equ     9               ;1: the lower ROM is held on (the firmware's characters are read
M3_LRS          equ     10              ;  from it); the ROMs' state from before
M3_SIZE         equ     12

;;=m3 boot
;Start-up (and a new memory slot): MODE 3.
m3_boot:
        ld      a,3
        ld      (gui_m),a
        xor     a
        ld      (m3_skip),a
        ld      (m3_flags),a
        ld      a,2
        jp      SCR_SET_MODE

;;=m3 outz
;HL = 0-terminated text (in RAM, or in this ROM): written. HL moved past the 0, A = 0.
m3_outz:
        push    hl
        ld      b,0
_m3z_scan:
        ld      a,(hl)
        or      a
        jr      z,_m3z_go
        inc     hl
        inc     b
        jr      nz,_m3z_scan
        dec     hl                      ;(255 at a time)
        dec     b
_m3z_go:
        pop     hl
        ld      a,b
        or      a
        call    nz,m3_out
        ld      a,(hl)
        or      a
        jr      nz,m3_outz
        inc     hl
        ret

;;=m3 out
;HL = text (in RAM, or in this ROM), B = its length (1-255): written. HL moved past it, B = 0; C, DE kept.
m3_out:
        push    ix
        push    de
        push    bc
        ld      ix,-M3_SIZE
        add     ix,sp
        ld      sp,ix
        ld      (ix+M3_ST),0
        ld      (ix+M3_LR),0
;In the loop: HL = the text, B = what's left of it; and while it's written here (state 2):
;C = the cursor's column (1-81: 81 is past the edge), bit 7 set while its row is 26 (below
;the bottom); DE = the screen address of the cursor's place (its top line). As the firmware
;has it, a place past the edge or below the bottom stays as it is until something is to be
;written there (or a CR or LF comes): then it becomes the start of the next row, and the
;screen rolls if that's below the bottom (m3_valid).
_m3_loop:
        inc     b
        dec     b
        jp      z,_m3_end
        dec     b
        bit     1,(ix+M3_ST)
        jp      z,_m3_other
_m3_mine:
        ld      a,(hl)
        inc     hl
        cp      ' '
        jr      c,_m3_ctl
        push    hl
        ld      l,a
        ld      a,c
        cp      81
        call    nc,m3_valid
        push    bc
        ld      a,l
        bit     0,(ix+M3_HASU)
        jr      z,_m3_rom
        cp      (ix+M3_UFIRST)
        jr      nc,_m3_user
_m3_rom:
        ld      h,7                     ;the firmware's: &3800 + 8 x the character
        add     hl,hl
        add     hl,hl
        add     hl,hl
        bit     0,(ix+M3_LR)
        jr      z,_m3_rom_on
        call    m3_copy
        jr      _m3_next
_m3_rom_on:
        call    KL_L_ROM_ENABLE         ;A = the ROMs' state before
        push    af
        call    m3_copy
        pop     af
        call    KL_ROM_RESTORE
        jr      _m3_next
_m3_user:
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      c,(ix+M3_UT)
        ld      b,(ix+M3_UT+1)
        add     hl,bc
        call    m3_copy
_m3_next:
        pop     bc
        pop     hl
        inc     c
        inc     e                       ;the next place (a row may cross the screen memory's end)
        jp      nz,_m3_loop
        inc     d
        res     3,d
        jp      _m3_loop
_m3_ctl:                                ;(CR and LF: the place made valid first, as the firmware)
        cp      13
        jr      z,_m3_ctl_do
        cp      10
        jr      nz,_m3_ctl_fw
_m3_ctl_do:
        push    af
        ld      a,c
        cp      81
        call    nc,m3_valid
        pop     af
        cp      13
        jr      nz,_m3_ctl_lf
        ld      c,1
        jr      _m3_ctl_cell
_m3_ctl_lf:
        inc     (ix+M3_ROW)
        ld      a,(ix+M3_ROW)
        cp      26
        jr      c,_m3_ctl_cell
        set     7,c                     ;below the bottom: the screen rolls when something's written
_m3_ctl_cell:
        call    m3_cell
        jp      _m3_loop
_m3_ctl_fw:                             ;any other control code: the firmware's
        call    m3_free
        call    m3_sync
        call    m3_slow
        jp      _m3_loop
_m3_other:
        ld      a,(m3_skip)             ;(a control code's parameters are the firmware's too)
        or      a
        jr      nz,_m3_fw
        ld      a,(ix+M3_ST)
        or      a
        call    z,m3_begin              ;A = the state: 1 or 2
        cp      2
        jp      z,_m3_mine
_m3_fw:
        ld      a,(hl)
        inc     hl
        call    m3_slow
        jp      _m3_loop
_m3_end:
        call    m3_free
        bit     1,(ix+M3_ST)
        call    nz,m3_sync              ;the firmware's cursor: where this one got to
        ex      de,hl
        ld      hl,M3_SIZE
        add     hl,sp
        ld      sp,hl
        ex      de,hl
        pop     bc
        ld      b,0
        pop     de
        pop     ix
        ret

;;=m3 copy
;HL = a character's 8 bytes, DE = its place on the screen: written. DE kept.
m3_copy:
        push    de
        ex      de,hl
        ld      c,(ix+M3_MASK)
        ld      b,8                     ;(the next screen line is &800 on)
        dup     7
        ld      a,(de)
        xor     c
        ld      (hl),a
        inc     de
        ld      a,h
        add     a,b
        ld      h,a
        edup
        ld      a,(de)
        xor     c
        ld      (hl),a
        pop     de
        ret

;;=m3 valid
;The cursor's place (C, the row) made one on the screen: past the edge, the next row's start;
;below the bottom, the bottom row with the screen rolled up a row. DE = its screen address.
;B, HL kept.
m3_valid:
        res     7,c
        ld      a,c
        cp      81
        jr      c,_m3v_row
        ld      c,1
        inc     (ix+M3_ROW)
_m3v_row:
        ld      a,(ix+M3_ROW)
        cp      26
        jr      c,m3_cell
        ld      (ix+M3_ROW),25
        push    hl
        push    bc
        ld      l,(ix+M3_OFF)
        ld      h,(ix+M3_OFF+1)
        ld      de,80
        add     hl,de
        res     3,h
        ld      (ix+M3_OFF),l
        ld      (ix+M3_OFF+1),h
        call    SCR_SET_OFFSET          ;the hardware told (no wait for the flyback)
        ld      l,(ix+M3_OFF)           ;the new bottom row blanked: its 8 screen lines
        ld      h,(ix+M3_OFF+1)
        ld      de,24*80
        add     hl,de
        ld      a,h
        and     7
        or      $c0
        ld      h,a
        ld      b,8
_m3_blank:
        push    bc
        push    hl
        ld      a,h
        and     7
        cp      7
        jr      nz,_m3_blank_run
        ld      a,l
        cp      $b1
        jr      c,_m3_blank_run
        ld      b,80                    ;this row crosses the screen memory's end: byte by byte
        ld      c,(ix+M3_MASK)
_m3_blank_byte:
        ld      (hl),c
        inc     l
        jr      nz,_m3_blank_same
        ld      a,h
        sub     7
        ld      h,a
_m3_blank_same:
        djnz    _m3_blank_byte
        jr      _m3_blank_next
_m3_blank_run:                          ;(written only: a read here is this ROM's, not the screen's)
        ld      a,(ix+M3_MASK)
        ld      b,10
_m3_blank_8:
        dup     8
        ld      (hl),a
        inc     hl
        edup
        djnz    _m3_blank_8
_m3_blank_next:
        pop     hl
        ld      a,h
        add     a,8
        ld      h,a
        pop     bc
        djnz    _m3_blank
        pop     bc
        pop     hl
;;=m3 cell
;DE = the screen address of column C (its bit 7 is lost in the sum) of the cursor's row: the row's leftmost address from
;the table, the screen's offset (it moves when the screen rolls) and the column. BC, HL kept.
m3_cell:
        push    hl
        ld      a,(ix+M3_ROW)
        dec     a
        add     a,a
        ld      e,a
        ld      d,0
        ld      hl,m3_rows
        add     hl,de
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ld      e,(ix+M3_OFF)
        ld      d,(ix+M3_OFF+1)
        add     hl,de
        ld      e,c
        dec     e
        ld      d,0
        add     hl,de
        ld      a,h
        and     7
        or      $c0
        ld      d,a
        ld      e,l
        pop     hl
        ret
;the 25 rows' leftmost addresses (from the screen's start)
m3_rows:
        dup     26, row                 ;(and row 26's, never written at)
        defw    row * 80
        edup

;;=m3 begin
;The firmware's state read: is this text written here? A = the state (2: yes, with C the
;column and DE the place; 1: no). B, HL kept.
m3_begin:
        push    hl
        push    bc
        ld      a,(m3_flags)            ;TAG, transparent, the VDU off, the cursor showing, a window:
        ld      c,a                     ;the firmware's
        and     $1f
        jp      nz,_m3b_no
        call    SCR_GET_LOCATION        ;A = the screen drawn on, HL = its offset
        cp      $c0
        jp      nz,_m3b_no
        ld      (ix+M3_OFF),l
        ld      (ix+M3_OFF+1),h
        xor     a
        bit     5,c                     ;PEN or PAPER has been used: which are they now?
        jr      z,_m3b_mask
        call    TXT_GET_PEN
        and     1
        ld      c,a
        call    TXT_GET_PAPER
        and     1
        cp      c
        jp      z,_m3b_no               ;(pen and paper the same ink)
        neg
_m3b_mask:
        ld      (ix+M3_MASK),a
        ld      (ix+M3_HASU),0
        ld      hl,(sym_table)          ;SYMBOL AFTER's table (0: none) and its first character
        ld      a,h
        or      l
        jr      z,_m3b_cur
        ld      a,h
        and     $c0
        cp      $40
        jr      z,_m3b_no               ;(a table in the window: the firmware reads main RAM's)
        ld      a,(symbol_after)
        ld      (ix+M3_UFIRST),a
        ld      e,a
        ex      de,hl                   ;DE = the table, L = the first character
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ex      de,hl
        or      a
        sbc     hl,de
        ld      (ix+M3_UT),l
        ld      (ix+M3_UT+1),h
        ld      (ix+M3_HASU),1
_m3b_cur:
        call    TXT_GET_CURSOR          ;H = column, L = row
        ld      a,l
        dec     a
        cp      26                      ;(26: below the bottom, as a line feed leaves it)
        jr      nc,_m3b_no
        ld      a,h
        dec     a
        cp      81
        jr      nc,_m3b_no
        ld      (ix+M3_ROW),l
        pop     bc
        ld      c,h
        ld      a,l
        cp      26
        jr      c,_m3b_cell
        set     7,c
_m3b_cell:
        call    m3_cell
        pop     hl
        ld      a,h                     ;text from &4000 up (and a character table there, if any): the
        cp      $40                     ;lower ROM is held on while this run is written; otherwise it's
        jr      c,_m3b_yes              ;put on for each character (text below &4000 is under it)
        bit     0,(ix+M3_HASU)
        jr      z,_m3b_hold
        ld      a,(sym_table+1)
        cp      $40
        jr      c,_m3b_yes
_m3b_hold:
        call    KL_L_ROM_ENABLE
        ld      (ix+M3_LRS),a
        ld      (ix+M3_LR),1
_m3b_yes:
        ld      a,2
        ld      (ix+M3_ST),a
        ret

;;=m3 free
;The lower ROM as it was, if it's held on. All registers kept.
m3_free:
        bit     0,(ix+M3_LR)
        ret     z
        ld      (ix+M3_LR),0
        push    af
        ld      a,(ix+M3_LRS)
        call    KL_ROM_RESTORE
        pop     af
        ret
_m3b_no:
        pop     bc
        pop     hl
        ld      a,1
        ld      (ix+M3_ST),a
        ret

;;=m3 sync
;The firmware's cursor put where this one is (column C). All registers kept.
m3_sync:
        push    hl
        push    af
        ld      a,c
        and     $7f
        ld      h,a
        ld      l,(ix+M3_ROW)
        call    TXT_SET_CURSOR
        pop     af
        pop     hl
        ret

;;=m3 slow
;A = a character for the firmware to write. A control code's parameters are counted (they go
;to the firmware as well), and the VDU off / on and transparent codes noted. B, HL kept.
m3_slow:
        push    hl
        push    bc
        ld      e,a
        ld      bc,$7fc0                ;(main RAM at &4000, as out_char has it for the firmware)
        out     (c),c
        call    TXT_OUTPUT
        call    sel_back
        ld      hl,m3_skip
        ld      a,(hl)
        or      a
        jr      z,_m3s_new
        bit     7,a
        jr      z,_m3s_dec
        ld      (hl),0                  ;the transparent code's parameter: its bit 0
        ld      hl,m3_flags
        res     1,(hl)
        bit     0,e
        jr      z,_m3s_ask
        set     1,(hl)
        jr      _m3s_ask
_m3s_dec:
        dec     (hl)
        jr      _m3s_ask
_m3s_new:
        ld      a,e
        cp      ' '
        jr      nc,_m3s_done
        ld      c,a
        ld      b,0
        ld      hl,m3_parms
        add     hl,bc
        ld      a,(hl)
        ld      (m3_skip),a
        ld      hl,m3_flags
        ld      a,e
        cp      21                      ;the VDU off...
        jr      nz,_m3s_on
        set     0,(hl)
_m3s_on:
        cp      6                       ;...and on
        jr      nz,_m3s_win
        res     0,(hl)
_m3s_win:
        cp      26                      ;a window
        jr      nz,_m3s_pen
        set     4,(hl)
_m3s_pen:
        cp      24                      ;the pen and paper swapped, the paper, the pen
        jr      z,_m3s_pens
        sub     14
        cp      2
        jr      nc,_m3s_ask
_m3s_pens:
        set     5,(hl)
_m3s_ask:
        ld      (ix+M3_ST),0            ;(the cursor, a window, the pen: any may have changed)
_m3s_done:
        pop     bc
        pop     hl
        ret
;the control codes' parameters: how many each has (&81: the transparent code's one)
m3_parms:
        defb    0,1,0,0,1,1,0,0,0,0,0,0,0,0,1,1
        defb    0,0,0,0,0,0,$81,1,0,9,4,0,3,2,0,2
