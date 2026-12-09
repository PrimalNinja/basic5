;; vdp.asm - BASIC5's own VDP for the CPC's screen and the Plus's ASIC sprites (ROM C).
;; GRAPHICS "cpc" / "asic" / "asic soft" opens it; the SPRITE keywords' opcode bytes (the same
;; bytes the Pi's VDP takes through Streamer) then come here instead, a byte at a time
;; (vdp_byte), and each opcode is done when its last byte comes.
;;
;; Where things are:
;;  - S: (the compiled sprites' drive: page 3 of banks 1-7, or block 7 on a 128K machine) holds
;;    the VDP's table (S:VDP.TAB: every sprite ID, the images, the hit rules) and an entry for
;;    each image in use (S:NAME.SPR: its header, its pixels, and its compiled code). GRAPHICS
;;    "cpc" empties S: first.
;;  - An image's code draws one frame at one pixel offset in the byte by XOR (drawn twice it's
;;    gone again): it runs where it is, at &4000 (its page in the window, drawing on the &C000
;;    screen) or at &C000 (the &C1-type config, drawing on the &4000 screen), with both ROMs
;;    off: a small runner in MOVEBUF (VSTUB) calls it; its rows step down the screen inline, and
;;    past a character row through VWRAP (also there).
;;  - A sprite's record keeps what's drawn of it on each screen (the code and the address), so
;;    it's taken off (drawn again) before it's drawn anew.
;;  - On the ASIC (GRAPHICS "asic"), a sprite whose image is 16 x 16 or less is one of the 16
;;    hardware sprites while there's one free; the rest are drawn as above. "asic soft": none.
;;  - Autonomous sprites (SPRITE AUTO on) move (SPRITE SPEED) and animate by themselves: a frame
;;    flyback event (synchronous: it runs between statements) steps them by the frames gone by,
;;    then draws.
;;  - With GRAPHICS START on (GRAPHICS USING 1), drawing is on the screen not shown, which is
;;    then shown (as GRAPHICS SWAP): double buffered. Otherwise on the one screen.
;;  - Coordinates: the screen mode's pixels (x across, y down from the top); positions are kept
;;    in 16ths (12.4), as the Pi's.
;;  - An image (a .SPR file in R:) must be 1, 4 or 8 bits a pixel (pens; 0 is clear), up to 64
;;    pixels wide and 64 high, and is made for the screen mode at its USE.

VSTUB           equ     MOVEBUF         ;the runner (copied there to draw)
VWRAP           equ     VSTUB + _stub_wrap - _stub  ;its row step past a character row (the
                                                    ;compiled code calls it)
VHW             equ     VSTUB + _stub_hw - _stub    ;a hardware sprite's frame into the ASIC
VSTAMP          equ     VSTUB + _stub_stamp - _stub ;a stamp
VLIST           equ     VSTUB + _stub_end - _stub   ;the draw list after it: cfg, code, screen
VLIST_N         equ     (MOVEBUF + MOVEBUF_LEN - VLIST - 1) / 5
VTAG            equ     SPILLBUF + 272  ;a tag (11) and its drive (1)

NSPR            equ     64              ;sprite IDs 0-63
NIMG            equ     16
NRUL            equ     16
SE_LEN          equ     52
IE_LEN          equ     20
T_SPR           equ     0
T_IMG           equ     T_SPR + NSPR * SE_LEN
T_RUL           equ     T_IMG + NIMG * IE_LEN
T_HW            equ     T_RUL + NRUL * 10
T_TEND          equ     T_HW + 16       ;when the last flyback step ended (300ths): the next isn't
                                        ;before 3/300 s after (the flybacks that came meanwhile)
T_AREA          equ     T_TEND + 2      ;AREA (16ths): the least X, Y; the margins right, bottom
T_LEN           equ     T_AREA + 8
        assert  T_LEN <= 4096

;a sprite (IY)
SE_F            equ     0               ;b0 used, b1 shown, b2 auto, b3 frozen, b4 hardware
SE_IMG          equ     1
SE_X            equ     2               ;12.4
SE_Y            equ     4
SE_PX           equ     6               ;where it was at the last ANIMATE (BACK)
SE_PY           equ     8
SE_VX           equ     10              ;16ths a frame
SE_VY           equ     12
SE_EDGE         equ     14              ;0 none, 1 wrap, 2 hide, 3 stop, 5 bounce
SE_ST           equ     15              ;its sequence's step (0 up)
SE_FR           equ     16              ;its frame (1 up)
SE_AT           equ     17              ;frames to its next step
SE_HB           equ     18              ;its hit box: x, y, w, h (w 0: none)
SE_SLOT         equ     22              ;its hardware sprite, &FF none
SE_HWFR         equ     23              ;the frame that's in it (0 none)
SE_D0           equ     24              ;drawn on the &C000 screen: cfg (0 none), code, address
SE_D1           equ     29              ;drawn on the &4000 screen
;...what drawing it needs, kept here so it's done without its image's page: set at USE
SE_KFR          equ     34              ;the frame the next three are for (0: none yet)
SE_KT           equ     35              ;its code offsets (a word each shift) in the image's page
SE_KB           equ     37              ;the image's base (the offsets are from it)
SE_KCFG         equ     39              ;the image's page's config (&C4-type)
SE_SHM          equ     40              ;pixels a byte - 1 (x AND it: the shift)
SE_SHN          equ     41              ;x shifted right this many: the byte
SE_MODE         equ     42              ;the mode it's made for
SE_XMAX         equ     43              ;the most X, Y on the screen (16ths): (width - w) x 16,
SE_YMAX         equ     45              ;(200 - h) x 16
SE_DELAY        equ     47              ;its sequence's delay (frames a step)
SE_HOME         equ     48              ;HOME: the sprite it heads for (0: none), and at what speed
SE_HSP          equ     49              ;(16ths of a pixel a frame on each axis)

;an image's table entry (IX)
IE_USERS        equ     0               ;0: a free entry
IE_TAG          equ     1               ;11
IE_CFG          equ     12              ;its page's config (&C4-type)
IE_BASE         equ     13              ;its address in the window
IE_FIRST        equ     15              ;its S: entry's first block

;an image's header (in S:, at its base: a compiled sprite's file, made by SPRCOMP; docs/SPRITES.md)
IH_W            equ     0
IH_H            equ     1
IH_N            equ     2
IH_WB           equ     3               ;bytes across in its code
IH_SH           equ     4               ;pixels a byte (the shifts)
IH_MODE         equ     5
IH_DELAY        equ     6
IH_SEQN         equ     7
IH_SEQ          equ     8               ;16 steps
IH_HB           equ     24              ;4
IH_RAW          equ     28              ;the pixels' offset (a byte a pixel, frame after frame)
IH_MAGIC        equ     30              ;"SC"
IH_VER          equ     32              ;the layout (IH_VERSION)
IH_METHOD       equ     33              ;0: XOR (off = on)
IH_VWRAP        equ     34              ;the runner's VWRAP its code calls
IH_SAVE         equ     36              ;bytes kept for each sprite and screen (0 for XOR)
IH_OFS          equ     38              ;each frame's and shift's code offset (a word each)
IH_VERSION      equ     1

;;=vdp id
;What ROM B checks before it calls in (KL PROBE ROM: the mark and version in the header).

;;========================================================================== the entries
;;=vdp open
;A = 1 "cpc", 2 "asic", +&80 "soft": the VDP opened (closed first if it was), its sprites none.
vdp_open:
        push    ix
        push    iy
        push    af
        call    vdp_close
        pop     af
        ld      (vdp_kind),a
        xor     a
        ld      (vdp_cn),a
        ld      (vdp_hi),a
        ld      (vdp_calls),a
        call    SCR_GET_MODE
        ld      (vdp_mode),a
        ld      a,2                     ;S: must be there: the table made in it (an old one
        call    ds_need                 ;gone; the compiled sprites there are kept)
        ld      hl,_vt_tag
        call    v_tag_rom
        call    v_tab_gone
        ld      de,VTAG
        call    ds_not_there
        push    hl
        ld      hl,T_LEN
        xor     a
        call    ds_write_start_s
        ld      de,(ROMA.ds_first)
        call    ds_blk_addr
        call    rd_page_cfg             ;C = its config
        ld      a,c
        ld      (vdp_cfg),a
        ld      (vdp_tab),hl
        ld      hl,T_LEN
        ld      (ROMA.ds_len),hl
        xor     a
        ld      (ROMA.ds_len+2),a
        ld      (ROMA.ds_type),a
        pop     hl
        ld      de,VTAG
        call    ds_new_entry
        call    v_tab_in                ;the table: all 0, no hardware sprite used
        ld      hl,(vdp_tab)
        ld      d,h
        ld      e,l
        inc     de
        ld      (hl),0
        ld      bc,T_LEN-1
        ldir
        ld      hl,(vdp_tab)
        ld      de,T_HW
        add     hl,de
        ld      b,16
_vo_hw:
        ld      (hl),$ff
        inc     hl
        djnz    _vo_hw
        call    v_back
        ld      a,(vdp_kind)            ;the ASIC: unlocked, its sprites off, their pens set
        and     $7f
        cp      2
        call    z,v_asic_open
        call    KL_TIME_PLEASE          ;the flyback event
        ld      (vdp_time),hl
        call    KL_CURR_SELECTION
        ld      c,a
        ld      b,%00000010             ;synchronous, priority 1, a far address (this ROM)
        ld      hl,vdp_ff
        ld      de,vdp_tick
        call    KL_NEW_FRAME_FLY
        pop     iy
        pop     ix
        ret
_vt_tag:
        defb    "VDP     TAB"

;;=vdp close
;The VDP closed (if it's open): its event off, the hardware sprites off. All registers kept.
vdp_close:
        push    af
        ld      a,(vdp_kind)
        or      a
        jr      z,_vc_done
        push    bc
        push    de
        push    hl
        ld      hl,vdp_ff
        call    KL_DEL_FRAME_FLY
        ld      hl,vdp_ff+2             ;(and out of the synchronous queue if it's waiting there: an
        call    KL_DEL_SYNCHRONOUS      ;open after would set its block up again while it's queued)
        ld      a,(vdp_kind)
        and     $7f
        cp      2
        call    z,v_asic_off
        xor     a
        ld      (vdp_kind),a
        pop     hl
        pop     de
        pop     bc
_vc_done:
        pop     af
        ret

;;=vdp byte
;A = a byte of a SPRITE opcode: held until its opcode's last, then it's done. All registers kept.
vdp_byte:
        push    af
        push    bc
        push    de
        push    hl
        ld      c,a
        ld      hl,vdp_cn
        ld      a,(hl)
        cp      VCMD_LEN
        jr      nc,_vb_done             ;(too long: dropped)
        inc     (hl)
        ld      e,a
        ld      d,0
        ld      hl,vdp_cmd
        add     hl,de
        ld      (hl),c
        ld      a,e                     ;its length: from the opcode (USE's from its len8)
        or      a
        jr      nz,_vb_more
        ld      a,c
        call    v_oplen
        ld      (vdp_need),a
        jr      _vb_check
_vb_more:
        cp      5
        jr      nz,_vb_check
        ld      a,(vdp_cmd)
        cp      $11
        jr      nz,_vb_check
        ld      a,c
        add     a,6
        ld      (vdp_need),a
_vb_check:
        ld      a,(vdp_need)
        ld      hl,vdp_cn
        cp      (hl)
        jr      nz,_vb_done
        xor     a
        ld      (hl),a
        push    ix
        push    iy
        call    v_exec
        pop     iy
        pop     ix
_vb_done:
        pop     hl
        pop     de
        pop     bc
        pop     af
        ret

;;=vdp run
;The opcode in vdp_cmd (whole: ROM B held it): done. AF BC DE HL changed.
vdp_run:
        push    ix
        push    iy
        call    v_exec
        pop     iy
        pop     ix
        ret

;;=v oplen
;A = an opcode: A = its length (0: not one: taken as 1, dropped).
v_oplen:
        cp      $0a
        ld      b,5
        jr      z,_vol_b
        cp      $0b
        ld      b,9
        jr      z,_vol_b
        cp      $22
        ld      b,8
        jr      z,_vol_b
        sub     $10
        jr      c,_vol_one
        cp      $10
        jr      nc,_vol_one
        ld      e,a
        ld      d,0
        ld      hl,_vol_tab
        add     hl,de
        ld      a,(hl)
        ret
_vol_b:
        ld      a,b
        ret
_vol_one:
        ld      a,1
        ret
_vol_tab:
        defb    7, 6, 5, 10, 5, 9, 7, 8          ;10 HITBOX, 11 USE (6 + len), 12 UNUSE, 13 SHOW, 14 HIDE, 15 MOVE, 16 NEXT, 17 FREEZE
        defb    11, 2, 1, 1, 5, 6, 5, 10         ;18 HIT, 19 UNHIT, 1A HITS, 1B ANIMATE, 1C BACK, 1D AUTO, 1E TOUCH, 1F SPEED

;;=v exec
;The opcode in vdp_cmd (IX at it): done.
v_exec:
        ld      ix,vdp_cmd
        ld      a,(ix+0)
        cp      $0a
        jp      z,op_stamp
        cp      $0b
        jp      z,op_area
        cp      $22
        jp      z,op_home
        sub     $10
        ret     c
        cp      $10
        ret     nc
        add     a,a
        ld      e,a
        ld      d,0
        ld      hl,_vx_tab
        add     hl,de
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        jp      (hl)
_vx_tab:
        defw    op_hitbox, op_use, op_unuse, op_show, op_hide, op_move, op_next, op_freeze
        defw    op_hitrule, op_unhit, op_hits, op_animate, op_back, op_auto, op_touch, op_speed

;;========================================================================== helpers
;;=v back
;The program's block back in the window. All registers kept.
v_back:
        push    af
        push    bc
        push    hl
        ld      a,(win_blk)
        ld      hl,prog_tab
        add     a,l
        ld      l,a
        jr      nc,_vbk
        inc     h
_vbk:
        ld      a,(slot_b)
        ld      b,a
        ld      c,BANK_LO
        ld      a,(hl)
        out     (c),a
        pop     hl
        pop     bc
        pop     af
        ret

;;=v tab in
;The table's page in the window. All registers kept.
v_tab_in:
        push    af
        push    bc
        ld      a,(slot_b)
        ld      b,a
        ld      c,BANK_LO
        ld      a,(vdp_cfg)
        out     (c),a
        pop     bc
        pop     af
        ret

;;=v spr
;A = a sprite ID (0-63): IY = its record (the table in the window). AF DE changed.
v_spr:
        push    hl
        push    bc
        ld      l,a
        ld      h,0
        add     hl,hl
        add     hl,hl                   ;x4
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,hl                   ;x16
        ld      b,h
        ld      c,l
        add     hl,hl                   ;x32
        add     hl,bc                   ;x48
        add     hl,de                   ;x52
        pop     bc
        ld      de,(vdp_tab)
        add     hl,de
        push    hl
        pop     iy
        pop     hl
        ret

;;=v first / v next
;Every sprite's record in turn: v_first: IY = sprite 0's (the table in the window), vdp_id 0;
;v_next: IY on to the next, vdp_id + 1: NC when there are no more. AF DE changed.
v_first:
        call    v_tab_in
        ld      iy,(vdp_tab)
        xor     a
        ld      (vdp_id),a
        scf
        ret
v_next:
        ld      de,SE_LEN
        add     iy,de
        ld      a,(vdp_hi)
        ld      e,a
        ld      a,(vdp_id)
        inc     a
        ld      (vdp_id),a
        dec     a
        cp      e                       ;(C while it was below the highest used)
        ld      a,(vdp_id)
        ret

;;=v img
;A = an image (0-15): IX = its table entry. AF DE changed.
v_img:
        push    hl
        ld      l,a
        ld      h,0
        add     hl,hl
        add     hl,hl                   ;x4
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,hl                   ;x16
        add     hl,de                   ;x20
        ld      de,(vdp_tab)
        add     hl,de
        ld      de,T_IMG
        add     hl,de
        push    hl
        pop     ix
        pop     hl
        ret

;;=v ids
;The opcode's first and last IDs (vdp_cmd+1, +3): the routine HL for each (0-63 of them), with
;IY its record and A its ID (the table in the window). It must keep vdp_id.
v_ids:
        ld      (vdp_rtn),hl
        ld      hl,(vdp_cmd+3)
        ld      de,NSPR-1
        or      a
        sbc     hl,de
        jr      c,_vi_last
        ld      hl,NSPR-1
        jr      _vi_set
_vi_last:
        ld      hl,(vdp_cmd+3)
_vi_set:
        ld      a,l
        ld      (vdp_last),a
        ld      hl,(vdp_cmd+1)
        ld      a,h
        or      a
        ret     nz
        ld      a,l
        cp      NSPR
        ret     nc
_vi_loop:
        ld      (vdp_id),a
        ld      hl,vdp_last
        cp      (hl)
        jr      z,_vi_one
        ret     nc
_vi_one:
        call    v_tab_in
        call    v_spr
        ld      a,(vdp_id)
        ld      hl,_vi_next
        push    hl
        ld      hl,(vdp_rtn)
        jp      (hl)
_vi_next:
        ld      a,(vdp_id)
        inc     a
        jr      _vi_loop

;;=v tag rom
;HL = 11 characters in this ROM: into VTAG, as an S: tag.
v_tag_rom:
        ld      de,VTAG
        ld      bc,11
        ldir
        ld      a,2
        ld      (de),a
        ret

;;=v tab gone
;VTAG (the table's S: tag): that entry gone if it's there (the system page in the window).
v_tab_gone:
        xor     a
        call    rd_sel
        ld      de,VTAG
        call    ds_find
        ret     nz
        ld      (hl),0
        ld      de,ROMA.DE_FIRST
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        jp      ds_free_chain

;;=v neg hl
v_neg_hl:
        xor     a
        sub     l
        ld      l,a
        sbc     a,a
        sub     h
        ld      h,a
        ret

;;=v hl4
;HL = HL / 16 (signed, a 12.4 position's whole pixels).
v_hl4:
        sra     h
        rr      l
        sra     h
        rr      l
        sra     h
        rr      l
        sra     h
        rr      l
        ret

;;=v width
;HL = the screen's width in pixels (the mode at the open).
v_width:
        ld      a,(vdp_mode)
        ld      hl,160
        or      a
        ret     z
        add     hl,hl
        dec     a
        ret     z
        add     hl,hl
        ret
