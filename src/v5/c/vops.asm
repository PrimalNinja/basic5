;; vops.asm - the VDP's opcodes (vdp.asm): each with the opcode in vdp_cmd (IX at it).

;;=10 HITBOX id x y w h
op_hitbox:
        ld      hl,(vdp_cmd+1)
        ld      a,h
        or      a
        ret     nz
        ld      a,l
        cp      NSPR
        ret     nc
        call    v_tab_in
        call    v_spr
        ld      a,(ix+3)
        ld      (iy+SE_HB),a
        ld      a,(ix+4)
        ld      (iy+SE_HB+1),a
        ld      a,(ix+5)
        ld      (iy+SE_HB+2),a
        ld      a,(ix+6)
        ld      (iy+SE_HB+3),a
        jp      v_back

;;=11 USE first last len name
;The image (made in S: from R:'s file the first time), then each ID shows it, from its start.
op_use:
        call    v_image                 ;A = its image
        ld      (vdp_iu),a
        ld      hl,_ou_one
        call    v_ids
        jp      v_back
_ou_one:
        ld      a,(vdp_hi)              ;(the highest ID used)
        ld      e,a
        ld      a,(vdp_id)
        cp      e
        jr      c,_ou_hi
        ld      (vdp_hi),a
_ou_hi:
        call    v_unuse                 ;(what it had)
        ld      a,(vdp_iu)
        call    v_img
        inc     (ix+IE_USERS)
        ld      a,(vdp_iu)
        ld      (iy+SE_IMG),a
        ld      (iy+SE_F),1
        ld      (iy+SE_VX),0
        ld      (iy+SE_VX+1),0
        ld      (iy+SE_VY),0
        ld      (iy+SE_VY+1),0
        ld      (iy+SE_EDGE),0
        ld      (iy+SE_ST),0
        ld      (iy+SE_SLOT),$ff
        ld      (iy+SE_HWFR),0
        ld      (iy+SE_D0),0
        ld      (iy+SE_D1),0
        ld      a,(iy+SE_X)
        ld      (iy+SE_PX),a
        ld      a,(iy+SE_X+1)
        ld      (iy+SE_PX+1),a
        ld      a,(iy+SE_Y)
        ld      (iy+SE_PY),a
        ld      a,(iy+SE_Y+1)
        ld      (iy+SE_PY+1),a
        call    v_ih_in                 ;its header (its page in the window): the delay, the first
        push    hl                      ;step, the hit box (IY's record isn't written until the
        ld      de,IH_DELAY             ;table's back in the window)
        add     hl,de
        ld      a,(hl)
        ld      (vdp_st),a
        pop     hl
        push    hl
        ld      de,IH_SEQ
        add     hl,de
        ld      a,(hl)
        or      a
        jp      p,_ou_fr
        ld      a,1
_ou_fr:
        or      a
        jr      nz,_ou_fr1
        inc     a
_ou_fr1:
        pop     hl
        push    hl
        ld      de,IH_HB
        add     hl,de
        ld      c,(hl)
        inc     hl
        ld      b,(hl)
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        pop     hl
        call    v_tab_in
        ld      (iy+SE_FR),a
        ld      a,(vdp_st)
        ld      (iy+SE_AT),a
        ld      (iy+SE_HB),c
        ld      (iy+SE_HB+1),b
        ld      (iy+SE_HB+2),e
        ld      (iy+SE_HB+3),d
        call    v_cache
        ld      a,(vdp_kind)            ;the ASIC's: a hardware sprite if it's one's size
        cp      2
        ret     nz
        push    hl
        call    v_ih_in
        ld      a,(hl)                  ;IH_W
        inc     hl
        ld      c,(hl)                  ;IH_H
        call    v_tab_in
        pop     hl
        cp      17
        ret     nc
        ld      a,c
        cp      17
        ret     nc
        ld      hl,(vdp_tab)            ;a free one
        ld      de,T_HW
        add     hl,de
        ld      b,0
_ou_hw:
        ld      a,(hl)
        cp      $ff
        jr      z,_ou_hwgot
        inc     hl
        inc     b
        ld      a,b
        cp      16
        jr      c,_ou_hw
        ret
_ou_hwgot:
        ld      a,(vdp_id)
        ld      (hl),a
        ld      (iy+SE_SLOT),b
        set     4,(iy+SE_F)
        ld      a,b                     ;its pixels clear (an image under 16 x 16 leaves the rest)
        add     a,$40
        ld      h,a
        ld      l,0
        ld      b,l
        call    v_asic_in
_ou_hwclr:
        ld      (hl),0
        inc     hl
        djnz    _ou_hwclr
        jp      v_asic_out

;;=v cache
;IY = a used sprite (the table in the window): what drawing and moving it need from its image
;(SE_KB on), kept in its record. The table in the window after.
v_cache:
        push    bc
        push    ix
        ld      a,(iy+SE_IMG)
        call    v_img
        ld      a,(ix+IE_CFG)
        ld      (iy+SE_KCFG),a
        ld      a,(ix+IE_BASE)
        ld      (iy+SE_KB),a
        ld      a,(ix+IE_BASE+1)
        ld      (iy+SE_KB+1),a
        ld      (iy+SE_KFR),0
        ld      (iy+SE_HOME),0
        pop     ix
        call    v_ih_in                 ;the header: w, h, shifts, mode
        ld      c,(hl)                  ;IH_W
        inc     hl
        ld      b,(hl)                  ;IH_H
        ld      de,IH_SH-IH_H
        add     hl,de
        ld      a,(hl)                  ;IH_SH
        inc     hl
        ld      e,(hl)                  ;IH_MODE
        inc     hl
        ld      d,(hl)                  ;IH_DELAY
        call    v_tab_in
        ld      (iy+SE_DELAY),d
        ld      (iy+SE_MODE),e
        ld      d,a
        dec     a
        ld      (iy+SE_SHM),a
        ld      e,0                     ;the shifts: 1 0, 2 1, 4 2, 8 3
        ld      a,d
_vca_n:
        srl     a
        jr      z,_vca_nd
        inc     e
        jr      _vca_n
_vca_nd:
        ld      (iy+SE_SHN),e
        push    bc                      ;(width - w) x 16
        call    v_width
        ld      b,0
        or      a
        sbc     hl,bc
        call    v_hl16
        ld      (iy+SE_XMAX),l
        ld      (iy+SE_XMAX+1),h
        pop     bc                      ;(200 - h) x 16
        ld      c,b
        ld      b,0
        ld      hl,200
        or      a
        sbc     hl,bc
        call    v_hl16
        ld      (iy+SE_YMAX),l
        ld      (iy+SE_YMAX+1),h
        pop     bc
        ret

;;=v ih in
;IY = a used sprite: HL = its image's header, its page in the window. AF DE changed.
v_ih_in:
        push    ix
        ld      a,(iy+SE_IMG)
        call    v_img
        ld      l,(ix+IE_BASE)
        ld      h,(ix+IE_BASE+1)
        ld      a,(ix+IE_CFG)
        pop     ix
        push    bc
        ld      c,a
        ld      a,(slot_b)
        ld      b,a
        ld      a,c
        ld      c,BANK_LO
        out     (c),a
        pop     bc
        ret

;;=12 UNUSE first last
op_unuse:
        ld      hl,v_unuse
        call    v_ids
        jp      v_back

;;=v unuse
;IY = a sprite (the table in the window): it's taken off the screens and lets go of its image
;(an image no sprite uses leaves the table; its compiled sprite stays in S:).
v_unuse:
        bit     0,(iy+SE_F)
        ret     z
        call    v_erase
        call    v_hw_free
        ld      (iy+SE_F),0
        ld      a,(iy+SE_IMG)
        call    v_img
        dec     (ix+IE_USERS)
        ret     nz
        ld      (ix+IE_CFG),0           ;(a free entry)
        ret

;;=13 SHOW first last flags x y
op_show:
        ld      hl,_osh_one
        call    v_ids
        jp      v_back
_osh_one:
        bit     0,(iy+SE_F)
        ret     z
        set     1,(iy+SE_F)
        bit     0,(ix+5)
        ret     z
        ld      l,(ix+6)
        ld      h,(ix+7)
        call    v_hl16
        ld      (iy+SE_X),l
        ld      (iy+SE_X+1),h
        ld      l,(ix+8)
        ld      h,(ix+9)
        call    v_hl16
        ld      (iy+SE_Y),l
        ld      (iy+SE_Y+1),h
        ret

;;=v hl16
;HL = HL x 16.
v_hl16:
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ret

;;=14 HIDE first last
op_hide:
        ld      hl,_ohi_one
        call    v_ids
        jp      v_back
_ohi_one:
        res     1,(iy+SE_F)
        ret

;;=15 MOVE first last dx dy
op_move:
        ld      hl,_om_one
        call    v_ids
        jp      v_back
_om_one:
        ld      l,(ix+5)
        ld      h,(ix+6)
        call    v_hl16
        ld      e,(iy+SE_X)
        ld      d,(iy+SE_X+1)
        add     hl,de
        ld      (iy+SE_X),l
        ld      (iy+SE_X+1),h
        ld      l,(ix+7)
        ld      h,(ix+8)
        call    v_hl16
        ld      e,(iy+SE_Y)
        ld      d,(iy+SE_Y+1)
        add     hl,de
        ld      (iy+SE_Y),l
        ld      (iy+SE_Y+1),h
        ret

;;=16 NEXT first last step
;Its sequence from that step (1 up), if that's a frame.
op_next:
        ld      hl,_on_one
        call    v_ids
        jp      v_back
_on_one:
        bit     0,(iy+SE_F)
        ret     z
        ld      a,(ix+6)
        or      a
        ret     nz
        ld      a,(ix+5)
        or      a
        ret     z
        cp      17
        ret     nc
        dec     a
        ld      c,a                     ;the step (0 up)
        call    v_ih_in
        push    hl
        ld      de,IH_SEQN
        add     hl,de
        ld      a,c
        cp      (hl)
        pop     hl
        jr      nc,_on_no
        push    hl
        ld      de,IH_DELAY
        add     hl,de
        ld      b,(hl)
        pop     hl
        ld      de,IH_SEQ
        add     hl,de
        ld      e,c
        ld      d,0
        add     hl,de
        ld      a,(hl)
        call    v_tab_in
        or      a
        ret     z
        ret     m
        ld      (iy+SE_FR),a
        ld      (iy+SE_ST),c
        ld      (iy+SE_AT),b
        res     3,(iy+SE_F)
        ret
_on_no:
        jp      v_tab_in

;;=17 FREEZE first last flag frame
op_freeze:
        ld      hl,_of_one
        call    v_ids
        jp      v_back
_of_one:
        bit     0,(iy+SE_F)
        ret     z
        set     3,(iy+SE_F)
        bit     0,(ix+5)
        ret     z
        ld      a,(ix+7)
        or      a
        ret     nz
        ld      a,(ix+6)
        or      a
        ret     z
        ld      c,a
        call    v_ih_in
        ld      de,IH_N
        add     hl,de
        ld      a,(hl)
        call    v_tab_in
        cp      c
        ret     c
        ld      (iy+SE_FR),c
        ret

;;=18 HIT n f0 f1 t0 t1 method
op_hitrule:
        ld      a,(ix+1)
        or      a
        ret     z
        cp      NRUL+1
        ret     nc
        call    v_rule                  ;HL = its entry
        ld      a,(ix+10)
        inc     a                       ;(0: a free entry: the method + 1, bit 7 does not pass)
        ld      (hl),a
        inc     hl
        ex      de,hl
        ld      hl,vdp_cmd+2
        ld      bc,8
        ldir
        jp      v_back

;;=v rule
;A = a rule (1-16): HL = its entry, the table in the window. AF DE changed.
v_rule:
        call    v_tab_in
        dec     a
        ld      l,a
        ld      h,0
        add     hl,hl
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,hl
        add     hl,de                   ;x10
        ld      de,(vdp_tab)
        add     hl,de
        ld      de,T_RUL
        add     hl,de
        ret

;;=19 UNHIT n (0: every rule)
op_unhit:
        ld      a,(ix+1)
        or      a
        jr      z,_ou_all
        cp      NRUL+1
        ret     nc
        call    v_rule
        ld      (hl),0
        jp      v_back
_ou_all:
        ld      b,NRUL
_ou_alll:
        ld      a,b
        call    v_rule
        ld      (hl),0
        djnz    _ou_alll
        jp      v_back

;;=1C BACK first last
op_back:
        ld      hl,_ob_one
        call    v_ids
        jp      v_back
_ob_one:
        ld      a,(iy+SE_PX)
        ld      (iy+SE_X),a
        ld      a,(iy+SE_PX+1)
        ld      (iy+SE_X+1),a
        ld      a,(iy+SE_PY)
        ld      (iy+SE_Y),a
        ld      a,(iy+SE_PY+1)
        ld      (iy+SE_Y+1),a
        ret

;;=1D AUTO first last on
op_auto:
        ld      hl,_oa_one
        call    v_ids
        jp      v_back
_oa_one:
        bit     0,(iy+SE_F)
        ret     z
        res     2,(iy+SE_F)
        ld      a,(ix+5)
        or      a
        ret     z
        set     2,(iy+SE_F)
        call    v_ih_in
        ld      de,IH_DELAY
        add     hl,de
        ld      a,(hl)
        call    v_tab_in
        ld      (iy+SE_AT),a
        ret

;;=1F SPEED first last vx vy edge
op_speed:
        ld      hl,_osp_one
        call    v_ids
        jp      v_back
_osp_one:
        ld      a,(ix+5)
        ld      (iy+SE_VX),a
        ld      a,(ix+6)
        ld      (iy+SE_VX+1),a
        ld      a,(ix+7)
        ld      (iy+SE_VY),a
        ld      a,(ix+8)
        ld      (iy+SE_VY+1),a
        ld      a,(ix+9)
        ld      (iy+SE_EDGE),a
        ret

;;=1B ANIMATE
;Each used sprite that isn't autonomous: its sequence a step on; every sprite's place noted
;(BACK); then it's all drawn.
op_animate:
        call    v_first
_oan_loop:
        bit     0,(iy+SE_F)
        jr      z,_oan_next
        bit     2,(iy+SE_F)
        call    z,v_step
        call    v_tab_in
        ld      a,(iy+SE_X)
        ld      (iy+SE_PX),a
        ld      a,(iy+SE_X+1)
        ld      (iy+SE_PX+1),a
        ld      a,(iy+SE_Y)
        ld      (iy+SE_PY),a
        ld      a,(iy+SE_Y+1)
        ld      (iy+SE_PY+1),a
_oan_next:
        call    v_next
        jr      c,_oan_loop
        call    v_draw
        jp      v_back

;;=v step
;IY = a used sprite (the table in the window): its sequence a step on (not when frozen): a
;frame shows it; 0 (or the end) stops it there (frozen); -n goes to step n.
v_step:
        bit     3,(iy+SE_F)
        ret     nz
        ld      a,(iy+SE_ST)
        ld      (vdp_st),a
        call    v_ih_in
        push    hl
        ld      de,IH_SEQN
        add     hl,de
        ld      b,(hl)                  ;the steps
        pop     hl
        ld      de,IH_SEQ
        add     hl,de                   ;HL = the steps
        ld      a,(vdp_st)
        inc     a
        cp      b
        ld      c,0
        jr      nc,_vs_val
        ld      e,a
        ld      d,0
        push    hl
        add     hl,de
        ld      c,(hl)
        pop     hl
_vs_val:                                ;C = the value, A = the step it's at
        bit     7,c
        jr      z,_vs_pos
        ld      a,c                     ;-n: step n
        neg
        dec     a
        cp      b
        jr      nc,_vs_stop
        ld      e,a
        ld      d,0
        push    hl
        add     hl,de
        ld      c,(hl)
        pop     hl
_vs_pos:
        ld      d,a
        ld      a,c
        or      a
        jr      z,_vs_stop
        call    v_tab_in
        ld      (iy+SE_ST),d
        ld      (iy+SE_FR),c
        ret
_vs_stop:
        call    v_tab_in
        set     3,(iy+SE_F)
        ret

;;=0A STAMP first last
;Each used sprite's frame (shown or not) drawn into the screen where it is (both, double
;buffered): it's part of the picture now. The sprites drawn come off first, and are drawn again
;at the next ANIMATE or flyback step.
op_stamp:
        call    v_off_all               ;(they're drawn again at the next ANIMATE or flyback step)
        call    v_list_init
        call    v_scr
        ld      hl,_ost_one
        call    v_ids
        call    v_list_run
        jp      v_back
_ost_one:
        bit     0,(iy+SE_F)             ;(used: shown or not)
        ret     z
        jp      v_stamp

;;=22 HOME first last target speed8
;The sprites head for sprite target (0: no more) at speed (16ths of a pixel a frame on each
;axis), autonomous ones by themselves: their SPEED's set from where it is at each flyback step.
op_home:
        ld      hl,_oh_one
        call    v_ids
        jp      v_back
_oh_one:
        ld      a,(ix+5)
        ld      (iy+SE_HOME),a
        ld      a,(ix+7)
        ld      (iy+SE_HSP),a
        ret

;;=0B AREA
;AREA x0 y0 x1 y1 (pixels; x1, y1 the first outside; all 0: the screen): where the edge rules
;keep the autonomous sprites. T_AREA: x0, y0 x 16, then (width - x1), (200 - y1) x 16.
op_area:
        call    v_tab_in
        ld      hl,(vdp_tab)
        ld      de,T_AREA
        add     hl,de
        push    hl
        ld      l,(ix+5)                ;x1, y1 0: the screen (all 0)
        ld      h,(ix+6)
        ld      a,h
        or      l
        or      (ix+7)
        or      (ix+8)
        pop     de
        jr      nz,_oa_set
        ld      b,8
_oa_zero:
        ld      (de),a
        inc     de
        djnz    _oa_zero
        jp      v_back
_oa_set:
        ld      l,(ix+1)                ;x0 x 16
        ld      h,(ix+2)
        call    _oa_put16
        ld      l,(ix+3)                ;y0 x 16
        ld      h,(ix+4)
        call    _oa_put16
        call    v_width                 ;(width - x1) x 16
        ld      c,(ix+5)
        ld      b,(ix+6)
        or      a
        sbc     hl,bc
        call    _oa_put16
        ld      hl,200                  ;(200 - y1) x 16
        ld      c,(ix+7)
        ld      b,(ix+8)
        or      a
        sbc     hl,bc
        call    _oa_put16
        jp      v_back
_oa_put16:
        call    v_hl16
        ex      de,hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ex      de,hl
        ret

;;=1A HITS
;The rules tested now: VRES = the count, then rule, a, b for each (40 at most).
op_hits:
        call    v_hits
        jp      v_back

;;=1E TOUCH a b
;VRES: a, b, 1 if they touch (their hit boxes), else 0.
op_touch:
        ld      hl,VRES
        ld      (hl),3
        inc     hl
        ex      de,hl
        ld      hl,vdp_cmd+1
        ld      bc,4
        ldir
        ex      de,hl
        ld      (hl),0
        inc     hl
        ld      (hl),0
        ld      hl,(vdp_cmd+1)
        ld      de,(vdp_cmd+3)
        or      a
        sbc     hl,de
        jp      z,v_back
        ld      a,(vdp_cmd+2)
        ld      hl,vdp_cmd+4
        or      (hl)
        jp      nz,v_back
        ld      a,(vdp_cmd+1)
        cp      NSPR
        jp      nc,v_back
        ld      a,(vdp_cmd+3)
        cp      NSPR
        jp      nc,v_back
        call    v_tab_in
        ld      a,(vdp_cmd+1)
        call    v_spr
        push    iy
        pop     hl
        ld      (vdp_rtn),hl
        ld      a,(vdp_cmd+3)
        call    v_spr
        ld      c,2
        call    v_touch
        jp      nc,v_back
        ld      a,1
        ld      (VRES+5),a
        jp      v_back

;;=v hits
v_hits:
        ld      hl,0
        ld      (VRES),hl               ;(the count: a byte holding words to come, then its word)
        ld      (VRES+2),hl
        ld      hl,VRES+3
        ld      (vdp_out),hl
        ld      a,1
_vh_rule:
        ld      (vdp_rule),a
        call    v_rule
        ld      a,(hl)
        or      a
        jp      z,_vh_next
        ld      (vdp_meth),a
        inc     hl
        ld      de,vdp_rb
        ld      bc,8
        ldir
        ld      hl,(vdp_rb)             ;from first ... last (0-63)
        ld      a,h
        or      a
        jp      nz,_vh_next
        ld      a,l
_vh_a:
        cp      NSPR
        jp      nc,_vh_next
        ld      (vdp_a),a
        ld      hl,(vdp_rb+2)
        ld      e,a
        ld      d,0
        or      a
        sbc     hl,de
        jp      c,_vh_next
        call    v_tab_in
        ld      a,(vdp_a)
        call    v_spr
        ld      a,(iy+SE_F)
        and     3
        cp      3
        jp      nz,_vh_anext
        push    iy
        pop     hl
        ld      (vdp_rtn),hl
        ld      hl,(vdp_rb+4)           ;against first ... last
        ld      a,h
        or      a
        jp      nz,_vh_anext
        ld      a,l
_vh_b:
        cp      NSPR
        jp      nc,_vh_anext
        ld      (vdp_b),a
        ld      hl,(vdp_rb+6)
        ld      e,a
        ld      d,0
        or      a
        sbc     hl,de
        jp      c,_vh_anext
        ld      a,(vdp_b)
        ld      hl,vdp_a
        cp      (hl)
        jp      z,_vh_bnext
        jr      nc,_vh_test             ;b < a: (b, a) was tested already if b's a from and a a to
        ld      hl,(vdp_rb)
        ld      d,0
        ld      e,a
        or      a
        sbc     hl,de
        jr      z,_vh_bwas
        jr      nc,_vh_test
_vh_bwas:
        ld      hl,(vdp_rb+2)
        or      a
        sbc     hl,de
        jr      c,_vh_test
        ld      a,(vdp_a)
        ld      e,a
        ld      hl,(vdp_rb+4)
        or      a
        sbc     hl,de
        jr      z,_vh_awas
        jr      nc,_vh_test
_vh_awas:
        ld      hl,(vdp_rb+6)
        or      a
        sbc     hl,de
        jr      nc,_vh_bnext
_vh_test:
        call    v_tab_in
        ld      a,(vdp_b)
        call    v_spr
        ld      a,(iy+SE_F)
        and     3
        cp      3
        jr      nz,_vh_bnext
        ld      a,(vdp_meth)
        dec     a
        and     $7f
        ld      c,a
        call    v_touch
        jr      nc,_vh_bnext
        ld      hl,(VRES+1)             ;one more
        inc     hl
        ld      (VRES+1),hl
        ld      a,(vdp_meth)            ;(does not pass: back where it was; autonomous ones bounce,
        bit     7,a                     ;both of them)
        jr      z,_vh_pass
        ld      iy,(vdp_rtn)
        bit     2,(iy+SE_F)
        jr      nz,_vh_abnc
        call    _ob_one
        jr      _vh_bb
_vh_abnc:
        call    v_rev
_vh_bb:
        ld      a,(vdp_b)
        call    v_spr
        bit     2,(iy+SE_F)
        call    nz,v_rev
_vh_pass:
        ld      hl,(VRES+1)
        ld      de,41
        or      a
        sbc     hl,de
        jr      nc,_vh_bnext            ;(40 kept)
        ld      hl,(vdp_out)
        ld      a,(vdp_rule)
        ld      (hl),a
        inc     hl
        ld      (hl),0
        inc     hl
        ld      a,(vdp_a)
        ld      (hl),a
        inc     hl
        ld      (hl),0
        inc     hl
        ld      a,(vdp_b)
        ld      (hl),a
        inc     hl
        ld      (hl),0
        inc     hl
        ld      (vdp_out),hl
        ld      hl,VRES
        ld      a,(hl)
        add     a,3
        ld      (hl),a
_vh_bnext:
        ld      a,(vdp_b)
        inc     a
        jp      _vh_b
_vh_anext:
        ld      a,(vdp_a)
        inc     a
        jp      _vh_a
_vh_next:
        ld      a,(vdp_rule)
        inc     a
        cp      NRUL+1
        jp      c,_vh_rule
        ld      hl,VRES                 ;the count word first
        inc     (hl)
        ret

;;=v touch
;(vdp_rtn) = sprite a's record, IY = b's, C = the method (1 whole, else their hit boxes if
;they have them): C if they touch. The table in the window.
v_touch:
        push    iy
        ld      iy,(vdp_rtn)
        call    v_box                   ;a's box: vdp_bx
        ld      hl,vdp_bx
        ld      de,vdp_by2
        ld      bc,8
        ldir
        pop     iy
        ld      a,(vdp_meth2)
        ld      c,a
        call    v_box                   ;b's: vdp_bx
        ;a.x < b.x + b.w and b.x < a.x + a.w (and the same down)
        ld      hl,(vdp_bx)             ;b.x + b.w - a.x > 0
        ld      de,(vdp_bx+4)
        add     hl,de
        ld      de,(vdp_by2)
        call    v_gt
        ret     nc
        ld      hl,(vdp_by2)            ;a.x + a.w - b.x > 0
        ld      de,(vdp_by2+4)
        add     hl,de
        ld      de,(vdp_bx)
        call    v_gt
        ret     nc
        ld      hl,(vdp_bx+2)
        ld      de,(vdp_bx+6)
        add     hl,de
        ld      de,(vdp_by2+2)
        call    v_gt
        ret     nc
        ld      hl,(vdp_by2+2)
        ld      de,(vdp_by2+6)
        add     hl,de
        ld      de,(vdp_bx+2)
        jp      v_gt

;;=v gt
;C if HL > DE (signed).
v_gt:
        ld      a,h
        xor     d
        jp      m,_vg_sign
        ex      de,hl
        or      a
        sbc     hl,de                   ;DE - HL: C if HL > DE
        ret
_vg_sign:
        bit     7,h                     ;signs differ: HL > DE if HL's positive
        scf
        ret     z
        or      a
        ret

;;=v box
;IY = a sprite, C = the method (1: whole): vdp_bx = x, y, w, h (pixels). The table in the
;window (and back in it).
v_box:
        ld      a,c
        ld      (vdp_meth2),a
        ld      l,(iy+SE_X)
        ld      h,(iy+SE_X+1)
        call    v_hl4
        ld      (vdp_bx),hl
        ld      l,(iy+SE_Y)
        ld      h,(iy+SE_Y+1)
        call    v_hl4
        ld      (vdp_bx+2),hl
        ld      a,c
        cp      1
        jr      z,_vbx_whole
        ld      a,(iy+SE_HB+2)
        or      a
        jr      z,_vbx_whole
        ld      e,(iy+SE_HB)
        ld      d,0
        ld      hl,(vdp_bx)
        add     hl,de
        ld      (vdp_bx),hl
        ld      e,(iy+SE_HB+1)
        ld      hl,(vdp_bx+2)
        add     hl,de
        ld      (vdp_bx+2),hl
        ld      l,a
        ld      h,0
        ld      (vdp_bx+4),hl
        ld      l,(iy+SE_HB+3)
        ld      (vdp_bx+6),hl
        ret
_vbx_whole:
        call    v_ih_in
        ld      e,(hl)
        inc     hl
        ld      c,(hl)
        call    v_tab_in
        ld      d,0
        ld      (vdp_bx+4),de
        ld      e,c
        ld      (vdp_bx+6),de
        ret

;;=vdp tick
;The frame flyback event (between statements, once for each flyback): the autonomous sprites
;stepped for each frame gone by since the steps counted last (8 at most: past that it starts
;again from now), so they move at their speed however long drawing takes; then all drawn (and,
;double buffered, that screen shown from the next frame). A flyback that came while the last
;one ran is let go (not within 3/300 s of its end): the statements get their turn, and the
;screen just drawn is being shown before the other's drawn on.
vdp_tick:
        ld      hl,vdp_calls
        inc     (hl)
        ld      a,(vdp_kind)
        or      a
        ret     z
        call    KL_TIME_PLEASE          ;HL = 300ths
        ld      (vdp_tnow),hl
        call    v_tab_in
        ld      hl,(vdp_tab)            ;3/300 s since the last ended? (a flyback that came while it
        ld      de,T_TEND               ;ran is let go)
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      hl,(vdp_tnow)
        or      a
        sbc     hl,de
        ld      de,3
        or      a
        sbc     hl,de
        jp      c,v_back
        ld      hl,(vdp_tnow)           ;frames gone = 300ths / 6
        ld      de,(vdp_time)
        or      a
        sbc     hl,de
        ld      b,0
        ld      de,6
_vt_div:
        or      a
        sbc     hl,de
        jr      c,_vt_got
        inc     b
        ld      a,b
        cp      9
        jr      c,_vt_div
        ld      b,8                     ;(too far behind: from now)
        ld      hl,(vdp_tnow)
        ld      (vdp_time),hl
        jr      _vt_go
_vt_got:
        ld      a,b
        or      a
        jp      z,v_back
        ld      hl,(vdp_time)           ;counted: on by those frames
_vt_add:
        add     hl,de
        djnz    _vt_add
        ld      (vdp_time),hl
        ld      b,a
_vt_go:
        ld      a,b
        ld      (vdp_nf),a
        ld      hl,(vdp_tab)            ;(the area, for the edge rules)
        ld      de,T_AREA
        add     hl,de
        ld      de,vdp_area
        ld      bc,8
        ldir
        push    ix
        push    iy
        ld      c,0                     ;C: any autonomous
        call    v_first
_vt_spr:
        ld      a,(iy+SE_F)
        and     %00000101
        cp      %00000101
        jr      nz,_vt_next
        ld      c,1
        push    bc
        ld      a,(iy+SE_HOME)          ;heading for a sprite: its speed set towards it
        or      a
        call    nz,v_homing
        call    v_mover                 ;moved, and its sequence on, by those frames
        pop     bc
_vt_next:
        call    v_next
        jr      c,_vt_spr
        ld      a,c
        or      a
        call    nz,v_draw_now
        call    KL_TIME_PLEASE          ;when it ended
        ex      de,hl
        call    v_tab_in
        ld      hl,(vdp_tab)
        ld      bc,T_TEND
        add     hl,bc
        ld      (hl),e
        inc     hl
        ld      (hl),d
        call    v_back
        pop     iy
        pop     ix
        ret

;;=v rev
;IY = a sprite: its SPEED the other way.
v_rev:
        ld      l,(iy+SE_VX)
        ld      h,(iy+SE_VX+1)
        call    v_neg_hl
        ld      (iy+SE_VX),l
        ld      (iy+SE_VX+1),h
        ld      l,(iy+SE_VY)
        ld      h,(iy+SE_VY+1)
        call    v_neg_hl
        ld      (iy+SE_VY),l
        ld      (iy+SE_VY+1),h
        ret

;;=v homing
;IY = a sprite heading for sprite A (the table in the window): its SPEED, each axis, its HSP
;towards the target's place (or the distance, if that's less). BC changed.
v_homing:
        push    iy
        call    v_spr
        ld      l,(iy+SE_X)
        ld      h,(iy+SE_X+1)
        ld      c,(iy+SE_Y)
        ld      b,(iy+SE_Y+1)
        pop     iy
        push    bc
        ld      e,(iy+SE_X)
        ld      d,(iy+SE_X+1)
        call    _vh_axis
        ld      (iy+SE_VX),l
        ld      (iy+SE_VX+1),h
        pop     hl
        ld      e,(iy+SE_Y)
        ld      d,(iy+SE_Y+1)
        call    _vh_axis
        ld      (iy+SE_VY),l
        ld      (iy+SE_VY+1),h
        ret
_vh_axis:                               ;HL = target - DE, kept to +-HSP
        or      a
        sbc     hl,de
        ld      c,(iy+SE_HSP)
        ld      b,0
        bit     7,h
        jr      nz,_vha_neg
        push    hl
        or      a
        sbc     hl,bc
        pop     hl
        ret     c
        ld      h,b
        ld      l,c
        ret
_vha_neg:
        add     hl,bc
        jr      c,_vha_in               ;(-HSP or more: the distance)
        ld      hl,0
        or      a
        sbc     hl,bc
        ret
_vha_in:
        or      a
        sbc     hl,bc
        ret

;;=v mover
;IY = an autonomous sprite (the table in the window), vdp_nf = frames: it moves by its speed x
;those frames (if it's shown), then its edge rule (the screen less its size: SE_XMAX, SE_YMAX);
;and its sequence steps on as its delay says (not when frozen).
v_mover:
        bit     1,(iy+SE_F)
        jp      z,_vm_anim
        ld      e,(iy+SE_VX)            ;across
        ld      d,(iy+SE_VX+1)
        call    _vm_times
        ld      l,(iy+SE_X)
        ld      h,(iy+SE_X+1)
        add     hl,de
        push    hl                      ;(the area: least X, most XMAX - its right margin)
        ld      hl,(vdp_area)
        ld      (vdp_emin),hl
        ld      l,(iy+SE_XMAX)
        ld      h,(iy+SE_XMAX+1)
        ld      de,(vdp_area+4)
        or      a
        sbc     hl,de
        ex      de,hl
        pop     hl
        call    _vm_edge
        ld      (iy+SE_X),l
        ld      (iy+SE_X+1),h
        jr      nc,_vm_y
        ld      l,(iy+SE_VX)            ;(bounced: the speed the other way)
        ld      h,(iy+SE_VX+1)
        call    v_neg_hl
        ld      (iy+SE_VX),l
        ld      (iy+SE_VX+1),h
_vm_y:
        ld      e,(iy+SE_VY)            ;down
        ld      d,(iy+SE_VY+1)
        call    _vm_times
        ld      l,(iy+SE_Y)
        ld      h,(iy+SE_Y+1)
        add     hl,de
        push    hl
        ld      hl,(vdp_area+2)
        ld      (vdp_emin),hl
        ld      l,(iy+SE_YMAX)
        ld      h,(iy+SE_YMAX+1)
        ld      de,(vdp_area+6)
        or      a
        sbc     hl,de
        ex      de,hl
        pop     hl
        call    _vm_edge
        ld      (iy+SE_Y),l
        ld      (iy+SE_Y+1),h
        jr      nc,_vm_anim
        ld      l,(iy+SE_VY)
        ld      h,(iy+SE_VY+1)
        call    v_neg_hl
        ld      (iy+SE_VY),l
        ld      (iy+SE_VY+1),h
_vm_anim:                               ;its sequence: on a step each time its delay runs out
        ld      a,(vdp_nf)
        ld      b,a
        ld      a,(iy+SE_AT)
_vm_at:
        dec     a
        jr      nz,_vm_atn
        push    bc
        call    v_step
        pop     bc
        ld      a,(iy+SE_DELAY)
_vm_atn:
        djnz    _vm_at
        ld      (iy+SE_AT),a
        ret
_vm_times:                              ;DE = DE x vdp_nf (1-8)
        ld      a,(vdp_nf)
        ld      h,d
        ld      l,e
_vmt:
        dec     a
        jr      z,_vmt_d
        add     hl,de
        jr      _vmt
_vmt_d:
        ex      de,hl
        ret
_vm_edge:                               ;HL = the place, DE = its most, vdp_emin its least: HL as
        ld      a,(iy+SE_EDGE)          ;the edge rule has it; C: bounced
        or      a
        ret     z
        push    hl
        ld      bc,(vdp_emin)
        or      a
        sbc     hl,bc
        pop     hl
        jp      m,_vme_low
        push    hl
        or      a
        sbc     hl,de
        pop     hl
        jr      c,_vme_in               ;(the least to the most: as it is)
        jr      z,_vme_in
        cp      1                       ;past the most
        jr      z,_vme_least            ;wrap: to the least
        cp      2
        jr      z,_vme_hide
        ex      de,hl                   ;stop, bounce: at the most
        jr      _vme_bnc
_vme_low:                               ;below the least
        cp      1
        jr      z,_vme_most             ;wrap: to the most
        cp      2
        jr      z,_vme_hide
        ld      hl,(vdp_emin)           ;stop, bounce: at the least
_vme_bnc:
        cp      5
        scf
        ret     z
_vme_in:
        or      a
        ret
_vme_least:
        ld      hl,(vdp_emin)
        or      a
        ret
_vme_most:
        ex      de,hl
        or      a
        ret
_vme_hide:                              ;hide: it goes
        res     1,(iy+SE_F)
        or      a
        ret
