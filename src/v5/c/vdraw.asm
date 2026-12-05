;; vdraw.asm - drawing: the compiled sprites (through the runner in MOVEBUF), the ASIC's
;; hardware sprites, stamps, and the double-buffered swap.

HWBUF           equ     SPILLBUF + 64   ;a hardware sprite's 16 x 16 pixels, or a stamp's row (256)

;;=the runner (copied to VSTUB): HL = a list of cfg, code, screen address (cfg 0 ends it); each
;;is called with its page in and both ROMs off, HL = the address.
_stub:                                  ;(B = the memory slot's port, from v_list_run: its banks')
        nop                             ;(the same size as before: VWRAP is at the same place, and
        nop                             ;compiled sprites call it there)
_st_loop:
        ld      a,(hl)
        or      a
        ret     z
        inc     hl
        ld      c,a
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      (VSTUB + _st_call + 1 - _stub),de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        push    hl
        ex      de,hl
        di
        out     (c),c                   ;its page (B: the memory slot's port)
_st_off:
        ld      c,$8c                   ;both ROMs off (+ the mode)
        out     (c),c
_st_call:
        call    0
_st_on:
        ld      bc,$7f84                ;the upper ROM back (+ the mode)
        out     (c),c
        ei
        pop     hl
        jr      _st_loop
_stub_wrap:                             ;VWRAP: HL down past a character row (its 8th line):
        ld      a,l                     ;+&50, and H back to the block's first line (a screen at
        add     a,$50                   ;&4000 or &C000: H is &00-&07 or &80-&87 here)
        ld      l,a
        ld      a,h
        adc     a,$c0
        ld      h,a
        ret
_stub_hw:                               ;VHW: a hardware sprite's frame from S: into the ASIC.
        di                              ;HL = it in the page at &C000 (A = the &C1-type config),
        push    bc                      ;DE = the sprite's pixels (&4000 on), B rows of C
        ld      c,a
        ld      a,(slot_b)
        ld      b,a
        out     (c),c
_sh_off:
        ld      a,$8c                   ;both ROMs off (+ the mode)
        out     (c),a
        ld      a,$b8                   ;the ASIC's registers in
        out     (c),a
        pop     bc
_sh_row:
        push    bc
        push    de
        ld      b,0
        ldir
        pop     de
        ld      a,e
        add     a,16
        ld      e,a
        pop     bc
        djnz    _sh_row
        ld      bc,$7fa0                ;the ASIC out
        out     (c),c
_sh_on:
        ld      c,$84                   ;the upper ROM back (+ the mode)
        out     (c),c
        ei
        ret
_stub_stamp:                            ;VSTAMP: a stamp: the compiled XOR code at DE (A = its
        ld      (VSTUB + _ss_cfg + 1 - _stub),a ;page's config) read as data, each byte put in with
        di                              ;its pixels' mask (pen 0 left as it is), at HL
_ss_in:
        ld      a,(slot_b)
        ld      b,a
_ss_cfg:
        ld      a,0
        out     (c),a
_ss_off:
        ld      a,$8c                   ;both ROMs off (+ the mode)
        out     (c),a
_ss_loop:
        ld      a,(de)
        inc     de
        cp      $7e                     ;LD A,(HL) / XOR n / LD (HL),A
        jr      z,_ss_byte
        cp      $23                     ;INC HL
        jr      z,_ss_inc
        cp      $2b                     ;DEC HL
        jr      z,_ss_dec
        cp      $7c                     ;the step down a line (9 bytes)
        jr      z,_ss_line
_ss_on1:                                ;(RET: done)
        ld      bc,$7f84                ;the upper ROM back (+ the mode)
        out     (c),c
        ei
        ret
_ss_inc:
        inc     hl
        jr      _ss_loop
_ss_dec:
        dec     hl
        jr      _ss_loop
_ss_line:
        ld      a,h
        add     a,8
        ld      h,a
        and     $38
        call    z,VWRAP
        ld      a,e
        add     a,8
        ld      e,a
        jr      nc,_ss_on2
        inc     d
_ss_on2:                                ;(a row done: the interrupts let in)
        ld      bc,$7f84
        out     (c),c
        ei
        nop
        di
        jr      _ss_in
_ss_byte:
        inc     de
        ld      a,(de)                  ;n: the pixels' bits
        inc     de
        inc     de
        ld      c,a
_ss_mode:
        jp      0                       ;(the mode's: the mask of the pixels n has)
_ss_m0:
        and     $aa
        jr      z,_ss_m0a
        ld      a,$aa
_ss_m0a:
        ld      b,a
        ld      a,c
        and     $55
        jr      z,_ss_m0b
        ld      a,$55
_ss_m0b:
        or      b
        jr      _ss_put
_ss_m1:
        ld      b,0
        and     $88
        jr      z,_ss_m1a
        ld      b,$88
_ss_m1a:
        ld      a,c
        and     $44
        jr      z,_ss_m1b
        ld      a,b
        or      $44
        ld      b,a
_ss_m1b:
        ld      a,c
        and     $22
        jr      z,_ss_m1c
        ld      a,b
        or      $22
        ld      b,a
_ss_m1c:
        ld      a,c
        and     $11
        jr      z,_ss_m1d
        ld      a,b
        or      $11
        ld      b,a
_ss_m1d:
        ld      a,b
        jr      _ss_put
_ss_m2:
        ld      a,c
_ss_put:
        cpl
        and     (hl)
        or      c
        ld      (hl),a
        jr      _ss_loop
_stub_end:

;;=v list init
;The runner into VSTUB (for this mode), the list empty. All registers but AF kept.
v_list_init:
        push    bc
        push    de
        push    hl
        ld      hl,_stub                ;(copied when it isn't there: MOVEBUF's used for other
        ld      de,VSTUB                ;things between - VAL, |commands' parameters, DATA,
        ld      bc,_stub_end - _stub    ;line editing - and they all write from its start: its
        push    hl                      ;first 8 bytes looked at, and its last 8)
        push    de
        push    bc
        ld      b,8
_vli_cmp0:
        ld      a,(de)
        cp      (hl)
        jr      nz,_vli_copy
        inc     hl
        inc     de
        djnz    _vli_cmp0
        pop     bc
        pop     de
        pop     hl
        push    hl
        push    de
        push    bc
        add     hl,bc
        ex      de,hl
        add     hl,bc
        ld      b,8
_vli_cmp:
        dec     hl
        dec     de
        ld      a,(de)
        cp      (hl)
        jr      nz,_vli_copy
        djnz    _vli_cmp
        pop     bc
        pop     de
        pop     hl
        jr      _vli_mode
_vli_copy:
        pop     bc
        pop     de
        pop     hl
        ldir
_vli_mode:
        call    SCR_GET_MODE
        ld      (vdp_cm),a
        ld      c,a
        or      $8c
        ld      (VSTUB + _st_off + 1 - _stub),a
        ld      (VSTUB + _sh_off + 1 - _stub),a
        ld      (VSTUB + _ss_off + 1 - _stub),a
        ld      a,(slot_b)              ;(the port after a sprite: the memory slot's)
        ld      (VSTUB + _st_on + 2 - _stub),a
        ld      a,c
        or      $84
        ld      (VSTUB + _st_on + 1 - _stub),a
        ld      (VSTUB + _sh_on + 1 - _stub),a
        ld      (VSTUB + _ss_on1 + 1 - _stub),a
        ld      (VSTUB + _ss_on2 + 1 - _stub),a
        ld      hl,VSTUB + _ss_m0 - _stub   ;the stamp's mask for the mode
        ld      a,c
        or      a
        jr      z,_vli_m
        ld      hl,VSTUB + _ss_m1 - _stub
        dec     a
        jr      z,_vli_m
        ld      hl,VSTUB + _ss_m2 - _stub
_vli_m:
        ld      (VSTUB + _ss_mode + 1 - _stub),hl
        ld      hl,VLIST
        ld      (vdp_lp),hl
        ld      (hl),0
        xor     a
        ld      (vdp_ln),a
        pop     hl
        pop     de
        pop     bc
        ret

;;=v list add
;HL = a record (cfg, code, address): onto the list (run first if it's full). All registers but
;AF kept.
v_list_add:
        ld      a,(hl)
        or      a
        ret     z
        push    bc
        push    de
        push    hl
        ld      a,(vdp_ln)
        cp      VLIST_N
        call    nc,v_list_run
        ld      de,(vdp_lp)
        ld      bc,5
        ldir
        ld      (vdp_lp),de
        xor     a
        ld      (de),a
        ld      hl,vdp_ln
        inc     (hl)
        pop     hl
        pop     de
        pop     bc
        ret

;;=v list run
;The list drawn, then empty. All registers but AF kept (the window: whatever it was left).
v_list_run:
        push    bc
        push    de
        push    hl
        ld      a,(slot_b)              ;(the runner's port)
        ld      b,a
        ld      hl,VLIST
        call    VSTUB
        ld      hl,VLIST
        ld      (vdp_lp),hl
        ld      (hl),0
        xor     a
        ld      (vdp_ln),a
        call    v_tab_in                ;(the table back: a record may be written next)
        pop     hl
        pop     de
        pop     bc
        ret

;;=v erase
;IY = a sprite (the table in the window): taken off both screens (the table back after).
v_erase:
        call    v_list_init
        call    _ve_one
        call    v_list_run
        jp      v_tab_in
_ve_one:
        push    iy
        pop     hl
        ld      de,SE_D0
        add     hl,de
        call    v_list_add
        ld      (hl),0
        ld      de,SE_D1-SE_D0
        add     hl,de
        call    v_list_add
        ld      (hl),0
        ret

;;=v off all
;Every sprite drawn: taken off both screens.
v_off_all:
        call    v_list_init
        call    v_first
_voa_loop:
        call    _ve_one
        call    v_next
        jr      c,_voa_loop
        call    v_list_run
        jp      v_tab_in

;;=v draw
;Every sprite as it is now, on the screen being drawn on: each drawn sprite that changed taken
;off and drawn anew; the hardware sprites set; then (double buffered) that screen shown: v_draw
;at the next flyback (so the other can be drawn on at once), v_draw_now from the next frame (the
;flyback event: it doesn't draw again until after the next flyback).
v_draw:
        ld      a,1
        jr      _vd_go
v_draw_now:
        xor     a
_vd_go:
        ld      (vdp_dw),a
        xor     a
        ld      (vdp_wst),a             ;(not a stamp)
        call    v_list_init             ;(vdp_cm: the mode)
        call    v_scr
        call    v_first
_vd_loop:
        bit     0,(iy+SE_F)
        jr      z,_vd_next
        bit     4,(iy+SE_F)
        jr      nz,_vd_next             ;(a hardware sprite: below)
        call    v_want                  ;vdp_want = what should be drawn (cfg 0: nothing)
        push    iy                      ;HL = the record for this screen
        pop     hl
        ld      de,SE_D0
        add     hl,de
        ld      a,(vdp_d)
        or      a
        jr      z,_vd_rec
        ld      de,SE_D1-SE_D0
        add     hl,de
_vd_rec:
        push    hl
        ld      de,vdp_want
        ld      b,5
_vd_cmp:
        ld      a,(de)
        cp      (hl)
        jr      nz,_vd_diff
        inc     de
        inc     hl
        djnz    _vd_cmp
        pop     hl
        jr      _vd_next                ;(the same: as it is)
_vd_diff:
        pop     hl
        call    v_list_add              ;off
        ex      de,hl
        ld      hl,vdp_want
        push    de
        ld      bc,5
        ldir
        pop     hl
        call    v_list_add              ;on
_vd_next:
        call    v_next
        jr      c,_vd_loop
        call    v_list_run
        ld      a,(vdp_kind)
        cp      2
        call    z,v_hw_all
        call    v_back
        ld      a,(gfx_draw)            ;double buffered: the screen drawn on is shown
        or      a
        ret     z
        ld      a,(vdp_dw)
        or      a
        call    nz,MC_WAIT_FLYBACK
        ld      a,(gfx_draw)
        ld      c,a
        xor     $80
        ld      b,a
        ld      a,c
        ld      c,b
        jp      gfx_set

;;=v scr
;The screen drawn on: vdp_d 0 (&C000) or 1 (&4000), vdp_sbase, vdp_soff (the firmware's offset).
v_scr:
        call    SCR_GET_LOCATION        ;HL = the offset (scrolled)
        ld      (vdp_soff),hl
        ld      a,(gfx_draw)            ;the screen: 0 (&C000), 1 (&4000)
        ld      c,$c0
        cp      $40
        ld      a,0
        jr      nz,_vsc_s
        inc     a
        ld      c,$40
_vsc_s:
        ld      (vdp_d),a
        ld      a,c
        ld      (vdp_sbase),a
        ret

;;=v want
;IY = a used sprite (the table in the window): vdp_want = its cfg, code, address on this
;screen (vdp_d, vdp_sbase, vdp_soff), or cfg 0 if it isn't to be drawn (hidden, off the screen,
;or made for another mode). From its record (SE_KFR on): its image's page only when its frame
;changed, and then only for the offsets' place. The table in the window after.
v_want:
        xor     a
        ld      (vdp_want),a
        ld      a,(vdp_wst)             ;(a stamp: shown or not)
        or      a
        jr      nz,_vw_shown
        bit     1,(iy+SE_F)
        ret     z
_vw_shown:
        ld      a,(vdp_cm)
        cp      (iy+SE_MODE)
        ret     nz
        ld      l,(iy+SE_X)             ;on the screen: 0 <= X < XMAX + 16
        ld      h,(iy+SE_X+1)
        bit     7,h
        ret     nz
        ld      e,(iy+SE_XMAX)
        ld      d,(iy+SE_XMAX+1)
        push    hl
        or      a
        sbc     hl,de
        jr      c,_vw_xok
        ld      a,h
        or      a
        jp      nz,_vw_off
        ld      a,l
        cp      16
        jp      nc,_vw_off
_vw_xok:
        ld      l,(iy+SE_Y)             ;0 <= Y < YMAX + 16
        ld      h,(iy+SE_Y+1)
        bit     7,h
        jp      nz,_vw_off
        ld      e,(iy+SE_YMAX)
        ld      d,(iy+SE_YMAX+1)
        push    hl
        or      a
        sbc     hl,de
        jr      c,_vw_yok
        ld      a,h
        or      a
        jp      nz,_vw_off2
        ld      a,l
        cp      16
        jp      nc,_vw_off2
_vw_yok:
        pop     hl                      ;y = Y / 16 (0-199)
        ld      a,l
        srl     h
        rra
        srl     h
        rra
        srl     h
        rra
        srl     h
        rra
        ld      (vdp_py),a
        pop     hl                      ;x = X / 16
        ld      a,l
        srl     h
        rra
        srl     h
        rra
        srl     h
        rra
        srl     h
        rra
        ld      l,a
        and     (iy+SE_SHM)
        ld      c,a                     ;C = the shift
        jr      nz,_vw_sh               ;(a stamp at shift 0: its own code, vdp_wst 2)
        ld      a,(vdp_wst)
        or      a
        jr      z,_vw_sh
        ld      a,2
        ld      (vdp_wst),a
        ld      a,(iy+SE_SHM)
        inc     a
        ld      c,a
_vw_sh:
        ld      b,(iy+SE_SHN)           ;L = the byte across: x >> SHN (x < 640: H is 0-2)
        inc     b
        jr      _vw_xb
_vw_xs:
        srl     h
        rr      l
_vw_xb:
        djnz    _vw_xs
        ld      a,l
        ld      (vdp_px),a
        ld      a,(iy+SE_FR)            ;the frame's code offsets: kept, or found now
        cp      (iy+SE_KFR)
        call    nz,_vw_frame
        ld      l,(iy+SE_KT)            ;the code: base + [offsets + shift x 2]
        ld      h,(iy+SE_KT+1)
        ld      b,0
        sla     c
        add     hl,bc
        ld      a,(slot_b)
        ld      b,a
        ld      a,(iy+SE_KCFG)
        ld      e,(iy+SE_KB)
        ld      d,(iy+SE_KB+1)
        out     (c),a                   ;(its page: the offset read)
        ld      c,a
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        add     hl,de
        call    v_tab_in
        ld      a,(vdp_d)
        or      a
        ld      a,c
        jr      z,_vw_scr
        and     $f8                     ;the &4000 screen: the page at &C000 (&C1-type)
        or      1
        set     7,h
_vw_scr:
        ld      (vdp_want),a
        ld      (vdp_want+1),hl
        ld      a,(vdp_py)              ;the address: base + (y AND 7) x &800 +
        ld      b,a                     ;((y / 8) x 80 + offset + byte) AND &7FF
        and     $f8                     ;(y / 8) x 8
        ld      l,a
        ld      h,0
        add     hl,hl                   ;x 16
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,hl                   ;x 64
        add     hl,de                   ;x 80
        ld      de,(vdp_soff)
        add     hl,de
        ld      a,(vdp_px)
        ld      e,a
        ld      d,0
        add     hl,de
        ld      a,h
        and     $07
        ld      h,a
        ld      a,b
        and     $07
        add     a,a
        add     a,a
        add     a,a
        or      h
        ld      h,a
        ld      a,(vdp_sbase)
        or      h
        ld      h,a
        ld      (vdp_want+3),hl
        ret
_vw_off2:
        pop     hl
_vw_off:
        pop     hl
        ret
_vw_frame:                              ;A = its frame: SE_KT = base + IH_OFS + (fr - 1) x
        ld      (iy+SE_KFR),a           ;(sh + 1) x 2 (each frame's shifts, then its stamp)
        dec     a
        ld      l,a
        ld      h,0
        ld      d,h
        ld      e,l
        ld      b,(iy+SE_SHN)
        inc     b
        jr      _vwf_d
_vwf_s:
        add     hl,hl
_vwf_d:
        djnz    _vwf_s
        add     hl,de
        add     hl,hl
        ld      de,IH_OFS
        add     hl,de
        ld      e,(iy+SE_KB)
        ld      d,(iy+SE_KB+1)
        add     hl,de
        ld      (iy+SE_KT),l
        ld      (iy+SE_KT+1),h
        ret

;;=v hw all
;The ASIC's hardware sprites: each one's frame loaded if it changed, and its place (or off).
v_hw_all:
        call    v_first
_vha_loop:
        ld      a,(iy+SE_F)
        and     %00010001
        cp      %00010001
        call    z,v_hw_one
        call    v_next
        jr      c,_vha_loop
        ret

;;=v hw one
;IY = a hardware sprite (the table in the window).
v_hw_one:
        ld      a,(iy+SE_SLOT)
        ld      (vdp_slot),a
        xor     a                       ;off unless it's shown and on the screen
        ld      (vdp_mag),a
        bit     1,(iy+SE_F)
        jp      z,_vho_set
        ld      l,(iy+SE_X)
        ld      h,(iy+SE_X+1)
        call    v_hl4
        ld      (vdp_px),hl
        ld      l,(iy+SE_Y)
        ld      h,(iy+SE_Y+1)
        call    v_hl4
        ld      (vdp_py),hl
        ld      a,(vdp_px+1)
        or      a
        jp      m,_vho_set
        ld      a,(vdp_py+1)
        or      a
        jp      m,_vho_set
        ld      a,(iy+SE_FR)            ;its frame: loaded if it changed
        cp      (iy+SE_HWFR)
        jr      z,_vho_pos
        ld      (iy+SE_HWFR),a
        dec     a
        ld      (vdp_fr),a
        ld      a,(iy+SE_KCFG)          ;its page as the &C1-type (at &C000)
        and     $f8
        or      1
        ld      (vdp_sscfg),a
        call    v_ih_in                 ;(the table's gone from the window: IY not read now)
        push    hl
        pop     ix
        ld      l,(ix+IH_W)             ;the frame's pens: raw + (fr - 1) x w x h
        ld      h,0
        ld      a,(ix+IH_H)
        call    v_mul
        ld      a,(vdp_fr)
        call    v_mul
        ld      e,(ix+IH_RAW)
        ld      d,(ix+IH_RAW+1)
        add     hl,de
        push    ix
        pop     de
        add     hl,de
        set     7,h                     ;(at &C000)
        ld      c,(ix+IH_W)
        ld      b,(ix+IH_H)
        ld      a,(vdp_slot)
        add     a,$40
        ld      d,a
        ld      e,0
        ld      a,(vdp_sscfg)
        call    VHW                     ;straight into the ASIC
        call    v_tab_in
_vho_pos:
        ld      a,(vdp_cm)              ;its size: x 4, 2, 1 across (the mode's pixels), x 1 down
        ld      b,a
        ld      a,3
        sub     b
        add     a,a
        add     a,a
        or      1
        ld      (vdp_mag),a
        ld      hl,(vdp_px)             ;X in mode 2's pixels
        ld      a,b
_vho_x:
        cp      2
        jr      z,_vho_xd
        add     hl,hl
        inc     a
        jr      _vho_x
_vho_xd:
        ld      (vdp_px),hl
_vho_set:
        ld      a,(vdp_slot)
        add     a,a
        add     a,a
        add     a,a
        ld      l,a
        ld      h,$60
        call    v_asic_in
        ld      a,(vdp_mag)
        or      a
        jr      z,_vho_mag
        ld      de,(vdp_px)
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ld      de,(vdp_py)
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        jr      _vho_m
_vho_mag:
        inc     hl
        inc     hl
        inc     hl
        inc     hl
_vho_m:
        ld      (hl),a
        call    v_asic_out
        jp      v_tab_in

;;=v hw free
;IY = a sprite (the table in the window): its hardware sprite (if it has one) off and free.
v_hw_free:
        bit     4,(iy+SE_F)
        ret     z
        res     4,(iy+SE_F)
        ld      a,(iy+SE_SLOT)
        ld      (iy+SE_SLOT),$ff
        push    af
        ld      hl,(vdp_tab)
        ld      de,T_HW
        add     hl,de
        ld      e,a
        ld      d,0
        add     hl,de
        ld      (hl),$ff
        pop     af
        call    v_asic_in
        add     a,a
        add     a,a
        add     a,a
        add     a,4
        ld      l,a
        ld      h,$60
        ld      (hl),0
        call    v_asic_out
        jp      v_tab_in

;;=v asic in / out
;The ASIC's registers at &4000-&7FFF (RMR2), and gone again (the table's page back in the
;window). The main RAM's config (&C0) goes in first: with an expansion's page (or block 4-7) at
;&4000, a real Plus with an external expansion lets the expansion's RAM answer there instead
;of the ASIC. All registers kept.
v_asic_in:
        push    bc
        ld      bc,$7fc0
        out     (c),c
        ld      c,$b8
        out     (c),c
        pop     bc
        ret
v_asic_out:
        push    bc
        ld      bc,$7fa0
        out     (c),c
        pop     bc
        jp      v_tab_in

;;=v asic open
;The ASIC unlocked (Improper argument if it isn't a Plus), its sprites off, their pens set
;from the screen's inks.
v_asic_open:
        ld      bc,$bc00                ;the unlock sequence, to the CRTC's select port
        ld      hl,_vao_seq
        ld      e,17
_vao_unl:
        ld      a,(hl)
        out     (c),a
        inc     hl
        dec     e
        jr      nz,_vao_unl
        ld      hl,-40                  ;is it a Plus? A test run from the stack (RMR2 on a CPC
                                        ;would turn the upper ROM off)
        add     hl,sp
        ld      sp,hl
        ex      de,hl
        ld      hl,_vao_test
        ld      bc,_vao_end - _vao_test
        push    de
        ldir
        pop     hl
        push    hl
        ld      de,_vao_rmrat - _vao_test
        add     hl,de
        call    SCR_GET_MODE
        or      $84
        ld      (hl),a
        pop     hl
        ld      de,_vao_back
        push    de
        jp      (hl)
_vao_back:
        ld      hl,40
        add     hl,sp
        ld      sp,hl
        ld      a,e
        cp      $a5
        jr      nz,_vao_plus
        xor     a                       ;not a Plus
        ld      (vdp_kind),a
        call    v_back
        jp      improper
_vao_plus:
        call    v_asic_in
        ld      hl,$6004                ;the 16 sprites off
        ld      b,16
_vao_off:
        ld      (hl),0
        ld      a,l
        add     a,8
        ld      l,a
        djnz    _vao_off
        call    v_asic_out
        ld      a,1                     ;pens 1-15: the screen's inks, as 12 bits (&6422 on)
_vao_pen:
        push    af
        call    SCR_GET_INK             ;B = its colour (0-26: 9 green + 3 red + blue)
        ld      a,b
        ld      c,0
_vao_g:
        cp      9
        jr      c,_vao_gd
        sub     9
        inc     c
        jr      _vao_g
_vao_gd:
        ld      d,0
_vao_r:
        cp      3
        jr      c,_vao_rd
        sub     3
        inc     d
        jr      _vao_r
_vao_rd:                                ;C green, D red, A blue: 0-2 each
        call    _vao_lvl
        ld      e,a                     ;blue
        ld      a,d
        call    _vao_lvl
        rlca
        rlca
        rlca
        rlca
        or      e
        ld      e,a                     ;red, blue
        ld      a,c
        call    _vao_lvl
        ld      d,a                     ;green
        pop     af
        push    af
        dec     a
        add     a,a
        add     a,$22
        ld      l,a
        ld      h,$64
        call    v_asic_in
        ld      (hl),e
        inc     hl
        ld      (hl),d
        call    v_asic_out
        pop     af
        inc     a
        cp      16
        jr      c,_vao_pen
        jp      v_back
_vao_lvl:
        or      a
        ret     z
        dec     a
        ld      a,6
        ret     z
        ld      a,15
        ret
_vao_seq:
        defb    $ff, $00, $ff, $77, $b3, $51, $a8, $d4, $62, $39, $9c, $46, $2b, $15, $8a, $cd, $ee
_vao_test:                              ;(run from the stack) E = &A5 if it isn't a Plus
        di
        ld      bc,$7fc0                ;the main RAM (see v_asic_in)
        out     (c),c
        ld      c,$b8
        out     (c),c                   ;the ASIC in (a Plus); a CPC: its RMR
        ld      hl,$4000
        ld      d,(hl)
        ld      (hl),$a5
        ld      c,$a0
        out     (c),c                   ;the ASIC out
_vao_rmrat equ  $ + 1
        ld      c,$84
        out     (c),c                   ;the RMR as it was (both)
        ld      e,(hl)                  ;a Plus: RAM, as it was; a CPC: &A5
        ld      a,e
        cp      $a5
        jr      nz,_vao_tok
        ld      (hl),d
_vao_tok:
        ei
        ret
_vao_end:

;;=v asic off
;The hardware sprites all off.
v_asic_off:
        call    v_asic_in
        ld      hl,$6004
        ld      b,16
_vaf:
        ld      (hl),0
        ld      a,l
        add     a,8
        ld      l,a
        djnz    _vaf
        call    v_asic_out
        jp      v_back

;;=v stamp
;IY = a shown sprite (the table in the window), the runner and list ready (v_list_init, v_scr):
;its frame put into the screen (both, double buffered), pen 0 leaving what's there. At a byte's
;start, its stamp code goes on the list (v_list_run puts it in); elsewhere VSTAMP reads its XOR
;code as data (the list run first, so they go in in order). The table in the window after.
v_stamp:
        call    _vst_one
        ld      a,(gfx_draw)            ;double buffered: the other screen too
        or      a
        ret     z
        call    _vst_flip
        call    _vst_one
_vst_flip:
        ld      a,(vdp_d)
        xor     1
        ld      (vdp_d),a
        ld      a,(vdp_sbase)
        xor     $80
        ld      (vdp_sbase),a
        ret
_vst_one:
        ld      a,1
        ld      (vdp_wst),a
        call    v_want
        ld      a,(vdp_wst)
        ld      b,a
        xor     a
        ld      (vdp_wst),a
        ld      a,(vdp_want)
        or      a
        ret     z                       ;(off the screen, another mode)
        djnz    _vst_list
        call    v_list_run              ;(in order)
        ld      a,(vdp_want)
        ld      de,(vdp_want+1)
        ld      hl,(vdp_want+3)
        call    VSTAMP
        jp      v_tab_in
_vst_list:
        ld      hl,vdp_want
        jp      v_list_add

