;; hist.asm - the typed lines' history (ROM C): at Ready, CONTROL + < puts the line typed before
;; into the line editor (again: the one before that), CONTROL + > the one after (past the newest:
;; an empty line). Direct commands only (a line with a line number is in the program anyway).
;; It's kept in front of the program, in block 0 (HIST_AT, 512 bytes): it goes with the slot
;; (swaps, MEMORY SAVE) and stays over a reset when the program does.
;;   "H5", then the lines (each with a 0 after), oldest first, then a 0 (an empty line: the end)
;; The firmware's line editor ends on Return (or Escape, with "*Break*"). While Ready reads a
;; line, CONTROL with , and . give expansion tokens &9E and &9D (KEY 30 and 29), whose
;; expansions are a mark (&DE, &DD) and Return: the line comes back with the mark in it, and
;; BASIC5 takes the mark out, rubs out the line on the screen (from where the editor started to
;; where the cursor is), puts the line from the history in INBUF and starts the editor again.
;; (A mark, not the keys held: a quick tap must never run the line.)
;; The memory slots' hot keys (CONTROL with 1 to 8) do the same while Ready reads a line: token
;; &9C (KEY 28), a mark (&DC) and Return. The line is rubbed out, the slot is changed, and when
;; this slot comes back the line is in the editor again as it was typed. (They used to be Escape
;; here, and the line editor's "*Break*" went on the screen before the swap.)

KEY_COMMA       equ     39
KEY_DOT         equ     31
HV              equ     us_digits + 30  ;(PRINT USING's buffer: its work)
hv_pos          equ     HV + 0          ;the line shown: 0 the one being typed, 1 the newest...
hv_row          equ     HV + 1          ;where the editor started (row, column: as TXT GET CURSOR's L, H)
hv_col          equ     HV + 2          ;  and the roll count
hv_roll         equ     HV + 3
hv_ctl          equ     HV + 4          ;CONTROL with , and . as they were (2)
TOK_OLD         equ     $9e             ;(KEY 30: MARK_OLD and Return; the firmware doesn't give
TOK_NEW         equ     $9d             ;  &9F's) (KEY 29: MARK_NEW and Return)
TOK_SLOT        equ     $9c             ;(KEY 28: MARK_SLOT and Return: a slot's hot key)
MARK_OLD        equ     $de
MARK_NEW        equ     $dd
MARK_SLOT       equ     $dc
HIST_END        equ     HIST_AT + HIST_LEN
HIST_LIM        equ     HIST_END & $ff00 ;(the lines and their end stay below this: &4200)

;;=hist input
;HL = INBUF (with a line in it, or empty): the firmware's line editor with the history.
;C = Return (the line goes in the history), NC = Escape.
hist_input:
        push    hl
        call    _hi_keys_on
        xor     a
        ld      (hv_pos),a
_hi_edit:
        call    TXT_GET_CURSOR          ;H = column, L = row, A = the roll count
        ld      (hv_row),hl
        ld      (hv_roll),a
        pop     hl
        push    hl
        call    TEXT_INPUT
        jr      c,_hi_return
        call    _hi_keys_off            ;Escape
        pop     hl
        or      a
        ret
_hi_return:
        ld      hl,INBUF                ;a mark in it: a history key
_hi_mark:
        ld      a,(hl)
        or      a
        jr      z,_hi_line
        ld      c,1
        cp      MARK_OLD
        jr      z,_hi_unmark
        ld      c,$ff
        cp      MARK_NEW
        jr      z,_hi_unmark
        ld      c,0
        cp      MARK_SLOT
        jr      z,_hi_unmark
        inc     hl
        jr      _hi_mark
_hi_unmark:                             ;(the mark out of the line)
        ld      d,h
        ld      e,l
        inc     hl
_hi_um:
        ld      a,(hl)
        ld      (de),a
        inc     hl
        inc     de
        or      a
        jr      nz,_hi_um
        jr      _hi_move
_hi_line:                               ;Return: the line goes in the history
        call    _hi_keys_off
        pop     hl
        push    hl
        call    hist_add
        pop     hl
        scf
        ret
_hi_move:                               ;C = 1 an older line, -1 a newer, 0 a slot's hot key
        ld      a,c
        or      a
        jr      nz,_hi_step
        call    _hi_rubout              ;the line off the screen, then the swap (if the keys are
        call    slot_key                ;held still: C, A = the slot). This slot back: the line
        jr      nc,_hi_again            ;in the editor again
        inc     a
        ld      (slot_req),a
        call    slot_poll
_hi_again:
        ld      a,$fb                   ;(CONTROL+right first: the cursor to its end)
        call    KM_CHAR_RETURN
        jp      _hi_edit
_hi_step:
        ld      a,(hv_pos)
        add     a,c
        jp      m,_hi_same              ;(past the newest: stays at the line being typed)
        ld      b,a
        call    hist_count              ;(A = how many)
        cp      b
        jr      c,_hi_same              ;(past the oldest)
        ld      a,b
        ld      (hv_pos),a
        call    _hi_rubout
        ld      a,(hv_pos)
        call    hist_get                ;INBUF = it (or empty for 0)
        ld      a,$fb                   ;(CONTROL+right first: the cursor to its end)
        call    KM_CHAR_RETURN
        jp      _hi_edit
_hi_same:
        call    _hi_rubout
        jp      _hi_edit
_hi_rubout:                             ;the line on the screen rubbed out (INBUF's text and the mark
        call    TXT_GET_CURSOR          ;that was in it), the cursor at its start (the window may have
        ld      c,a                     ;rolled up: the roll count went down, the start moved up as
        ld      a,(hv_roll)             ;many rows)
        sub     c
        ld      c,a
        ld      a,(hv_row)
        sub     c
        jr      z,_hr_top
        jr      nc,_hr_row
_hr_top:
        ld      a,1                     ;(its start went off the top: from the top)
        ld      (hv_col),a
_hr_row:
        ld      (hv_row),a
        ld      hl,(hv_row)
        push    hl
        call    TXT_SET_CURSOR
        ld      hl,INBUF                ;its length and one
        ld      bc,1
_hr_len:
        ld      a,(hl)
        inc     hl
        or      a
        jr      z,_hr_sp
        inc     bc
        jr      _hr_len
_hr_sp:
        push    bc
        ld      a,' '
        call    TXT_OUTPUT
        pop     bc
        dec     bc
        ld      a,b
        or      c
        jr      nz,_hr_sp
        pop     hl
        jp      TXT_SET_CURSOR

_hi_keys_on:                            ;CONTROL with , and . give TOK_OLD, TOK_NEW (as they were:
        ld      hl,MARK_OLD+13*256      ;kept)
        ld      b,TOK_OLD
        call    _hk_exp
        ld      hl,MARK_NEW+13*256
        ld      b,TOK_NEW
        call    _hk_exp
        ld      a,KEY_COMMA
        ld      hl,hv_ctl
        ld      c,TOK_OLD
        call    _hk_on
        ld      a,KEY_DOT
        ld      hl,hv_ctl+1
        ld      c,TOK_NEW
        call    _hk_on
        ld      hl,MARK_SLOT+13*256     ;the slots' hot keys: TOK_SLOT here (Escape elsewhere)
        ld      b,TOK_SLOT
        call    _hk_exp
        ld      b,TOK_SLOT
        jp      slot_ctl_set
_hk_on:                                 ;A = a key, C = its token with CONTROL, HL = where its own goes
        push    bc
        push    af
        push    hl
        call    KM_GET_CONTROL
        pop     hl
        cp      TOK_OLD
        jr      z,_hk_had
        cp      TOK_NEW
        jr      z,_hk_had
        ld      (hl),a
_hk_had:
        pop     af
        pop     bc
        ld      b,c
        jp      KM_SET_CONTROL
_hk_exp:                                ;B = a token, HL = its two characters: its expansion
        ld      (HV+7),hl
        ld      hl,HV+7
        ld      a,b
        sub     $80
        ld      b,a                     ;(KM SET EXPAND takes its number: 0-31)
        ld      c,2
        jp      KM_SET_EXPAND
_hi_keys_off:                           ;CONTROL with , and . as they were
        push    af
        ld      a,KEY_COMMA
        ld      hl,hv_ctl
        ld      b,(hl)
        call    KM_SET_CONTROL
        ld      a,KEY_DOT
        ld      hl,hv_ctl+1
        ld      b,(hl)
        call    KM_SET_CONTROL
        ld      b,$fc                   ;the slots' hot keys: Escape again
        call    slot_ctl_set
        pop     af
        ret

;;=hist in / hist out
;Block 0 in the window (the history), the block that was back after. All registers kept.
hist_in:
        push    af
        ld      a,(win_blk)
        ld      (HV+6),a
        xor     a
        call    sel_blk
        pop     af
        ret
hist_out:
        push    af
        ld      a,(HV+6)
        call    sel_blk
        pop     af
        ret

;;=hist check
;(Block 0 in.) The history made empty if it isn't one (no "H5", or its lines run past its end).
;HL at its end's 0 (where a line is added).
hist_check:
        ld      hl,HIST_AT
        ld      a,(hl)
        cp      'H'
        jr      nz,hist_empty
        inc     hl
        ld      a,(hl)
        cp      '5'
        jr      nz,hist_empty
        inc     hl
_hc_line:
        ld      a,(hl)
        or      a
        ret     z
_hc_char:
        inc     hl
        ld      a,h
        cp      HIST_LIM >> 8
        jr      nc,hist_empty
        ld      a,(hl)
        or      a
        jr      nz,_hc_char
        inc     hl
        jr      _hc_line
;;=hist empty
;(Block 0 in.) An empty history. HL at its end's 0.
hist_empty:
        ld      hl,HIST_AT
        ld      (hl),'H'
        inc     hl
        ld      (hl),'5'
        inc     hl
        ld      (hl),0
        ret

;;=hist clear
;An empty history (start-up, when the program isn't kept).
hist_clear:
        call    hist_in
        call    hist_empty
        jp      hist_out

;;=hist count
;A = the lines in the history. BC kept.
hist_count:
        push    bc
        call    hist_in
        call    hist_check
        ld      hl,HIST_AT+2
        ld      c,0
_hcn_line:
        ld      a,(hl)
        or      a
        jr      z,_hcn_end
        inc     c
_hcn_char:
        inc     hl
        ld      a,(hl)
        or      a
        jr      nz,_hcn_char
        inc     hl
        jr      _hcn_line
_hcn_end:
        ld      a,c
        call    hist_out
        pop     bc
        ret

;;=hist get
;A = a line (1 the newest; 0: none): it into INBUF (empty for 0).
hist_get:
        ld      de,INBUF
        or      a
        jr      z,_hg_none
        ld      b,a
        call    hist_count
        sub     b                       ;(the lines before it, from the oldest)
        ld      b,a
        call    hist_in
        ld      hl,HIST_AT+2
        inc     b
        jr      _hg_next
_hg_skip:
        ld      a,(hl)
        inc     hl
        or      a
        jr      nz,_hg_skip
_hg_next:
        djnz    _hg_skip
_hg_copy:
        ld      a,(hl)
        ld      (de),a
        inc     hl
        inc     de
        or      a
        jr      nz,_hg_copy
        jp      hist_out
_hg_none:
        xor     a
        ld      (de),a
        ret

;;=hist add
;INBUF: into the history as the newest line, if it's a direct command (not empty, no line
;number) and not the newest already. The oldest go to make room.
hist_add:
        ld      hl,INBUF
_ha_sp:
        ld      a,(hl)
        cp      ' '
        jr      nz,_ha_first
        inc     hl
        jr      _ha_sp
_ha_first:
        or      a
        ret     z                       ;(empty)
        cp      '0'
        jr      c,_ha_cmd
        cp      '9'+1
        ret     c                       ;(a program line)
_ha_cmd:
        ld      hl,INBUF                ;its length with its 0: C (255 at most)
        ld      c,0
_ha_len:
        ld      a,(hl)
        inc     hl
        inc     c
        or      a
        jr      nz,_ha_len
        ld      a,c                     ;(256 with its 0: too long)
        or      a
        ret     z
        ld      a,1                     ;the newest already?
        call    hist_get_cmp
        ret     z
        call    hist_in
_ha_room:
        call    hist_check              ;HL at the end's 0
        push    hl
        ld      b,0
        add     hl,bc
        ld      de,HIST_LIM-1           ;(room for it and the end's 0)
        ex      de,hl
        or      a
        sbc     hl,de
        pop     de
        jr      nc,_ha_put
        call    _ha_drop                ;(the oldest goes)
        jr      _ha_room
_ha_put:                                ;DE at the end's 0
        ld      hl,INBUF
        ldir
        xor     a
        ld      (de),a
        jp      hist_out
_ha_drop:                               ;the oldest line out: the rest down over it
        push    bc
        ld      hl,HIST_AT+2
_had_skip:
        ld      a,(hl)
        inc     hl
        or      a
        jr      nz,_had_skip
        push    hl                      ;(the second line)
        ex      de,hl
        ld      hl,HIST_LIM
        or      a
        sbc     hl,de
        ld      b,h
        ld      c,l
        pop     hl
        ld      de,HIST_AT+2
        ldir
        pop     bc
        ret

;;=hist get cmp
;A = a line (1 the newest): Z if it's INBUF's text. (No such line: NZ.)
hist_get_cmp:
        ld      b,a
        call    hist_count
        cp      b
        jr      c,_hgc_no
        sub     b
        ld      b,a
        call    hist_in
        ld      hl,HIST_AT+2
        inc     b
        jr      _hgc_next
_hgc_skip:
        ld      a,(hl)
        inc     hl
        or      a
        jr      nz,_hgc_skip
_hgc_next:
        djnz    _hgc_skip
        ld      de,INBUF
_hgc_cmp:
        ld      a,(de)
        cp      (hl)
        jr      nz,_hgc_out
        inc     hl
        inc     de
        or      a
        jr      nz,_hgc_cmp
_hgc_out:
        jp      hist_out                ;(Z: the same)
_hgc_no:
        or      1
        ret
