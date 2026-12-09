;; vimg.asm - an image: a compiled sprite in S: (SPRCOMP makes it from a .SPR; docs/SPRITES.md),
;; found and checked: its header, its pixels (a byte a pixel: the pen), and its code (each frame
;; at each pixel offset in a byte, XOR, row by row; and each frame's stamp).

;;=v image
;USE's name (vdp_cmd+5: its length, then it): A = its image. The first USE of a name finds its
;compiled sprite in S: (DATA LOAD "S:name","NAME.SC0": made by SPRCOMP from the .SPR, for the
;screen's mode; docs/SPRITES.md) and checks its header: Tag not found if it isn't in S:, File
;type error if it isn't a compiled sprite this ROM can draw (another layout or method, another
;mode, another runner).
v_image:
        call    v_name_tag              ;VTAG = the name's tag
        call    v_tab_in                ;one there already?
        ld      b,0
_vim_look:
        ld      a,b
        call    v_img
        ld      a,(ix+IE_CFG)
        or      a
        jr      z,_vim_lnext
        push    ix
        pop     hl
        inc     hl
        ld      de,VTAG
        push    bc
        ld      b,11
_vim_cmp:
        ld      a,(de)
        cp      (hl)
        jr      nz,_vim_diff
        inc     hl
        inc     de
        djnz    _vim_cmp
_vim_diff:
        pop     bc
        ld      a,b
        jp      z,v_back
_vim_lnext:
        inc     b
        ld      a,b
        cp      NIMG
        jr      c,_vim_look
        ld      b,0                     ;a free entry
_vim_free:
        ld      a,b
        call    v_img
        ld      a,(ix+IE_CFG)
        or      a
        jr      z,_vim_new
        inc     b
        ld      a,b
        cp      NIMG
        jr      c,_vim_free
        call    v_back
        jp      mem_full
_vim_new:
        ld      a,b
        ld      (vdp_iu),a
        call    v_back
        ld      a,2                     ;its S: entry
        ld      (VTAG+11),a
        call    ds_need
        ld      de,VTAG
        call    ds_find_or_fail         ;HL = its directory entry (the system page in the window)
        ld      de,ROMA.DE_FIRST
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      (vdp_first),de
        call    ds_blk_addr             ;A = its page, HL = its address
        ld      (vdp_base),hl
        call    rd_page_cfg
        ld      a,c
        ld      (vdp_scfg),a
        call    v_s_in                  ;its header
        ld      ix,(vdp_base)
        ld      a,(ix+IH_MAGIC)
        cp      'S'
        jr      nz,_vim_bad
        ld      a,(ix+IH_MAGIC+1)
        cp      'C'
        jr      nz,_vim_bad
        ld      a,(ix+IH_VER)
        cp      IH_VERSION
        jr      nz,_vim_bad
        ld      a,(ix+IH_METHOD)        ;(0: XOR, the only one drawn yet)
        or      (ix+IH_SAVE)
        or      (ix+IH_SAVE+1)
        jr      nz,_vim_bad
        ld      a,(vdp_mode)
        cp      (ix+IH_MODE)
        jr      nz,_vim_bad
        ld      a,(ix+IH_VWRAP)
        cp      VWRAP & $ff
        jr      nz,_vim_bad
        ld      a,(ix+IH_VWRAP+1)
        cp      VWRAP >> 8
        jr      nz,_vim_bad
        call    v_tab_in                ;the image's entry: its tag, page, place, first block
        ld      a,(vdp_iu)
        call    v_img
        push    ix
        pop     hl
        inc     hl
        ex      de,hl
        ld      hl,VTAG
        ld      bc,11
        ldir
        ld      (ix+IE_USERS),0
        ld      a,(vdp_scfg)
        ld      (ix+IE_CFG),a
        ld      hl,(vdp_base)
        ld      (ix+IE_BASE),l
        ld      (ix+IE_BASE+1),h
        ld      hl,(vdp_first)
        ld      (ix+IE_FIRST),l
        ld      (ix+IE_FIRST+1),h
        call    v_back
        ld      a,(vdp_iu)
        ret
_vim_bad:
        call    v_back
        ld      a,E_FILETYPE
        jp      error

;;=v s in
;The image being made: its page in the window. All registers kept.
v_s_in:
        push    af
        push    bc
        ld      a,(slot_b)
        ld      b,a
        ld      c,BANK_LO
        ld      a,(vdp_scfg)
        out     (c),a
        pop     bc
        pop     af
        ret

;;=v mul
;A:HL = HL x A.
v_mul:
        push    bc
        push    de
        ex      de,hl
        ld      hl,0
        ld      c,0                     ;C:HL the sum
        ld      b,8
_vm_bit:
        add     hl,hl
        rl      c
        rlca
        jr      nc,_vm_no
        add     hl,de
        jr      nc,_vm_no
        inc     c
_vm_no:
        djnz    _vm_bit
        ld      a,c
        pop     de
        pop     bc
        ret

;;=v name tag
;USE's name (vdp_cmd+5: its length, then it): VTAG = its tag (8 + 3, upper case, padded with
;spaces; no extension if it has no dot).
v_name_tag:
        ld      hl,VTAG
        ld      b,11
_vnt_sp:
        ld      (hl),' '
        inc     hl
        djnz    _vnt_sp
        ld      hl,vdp_cmd+6
        ld      a,(vdp_cmd+5)
        ld      c,a
        ld      de,VTAG
        ld      b,8
_vnt_name:
        ld      a,c
        or      a
        jr      z,_vnt_noext
        ld      a,(hl)
        inc     hl
        dec     c
        cp      '.'
        jr      z,_vnt_ext
        call    v_upper
        ld      (de),a
        ld      a,b
        or      a
        jr      z,_vnt_name
        inc     de
        dec     b
        jr      _vnt_name
_vnt_ext:
        ld      de,VTAG+8
        ld      b,3
_vnt_e:
        ld      a,c
        or      a
        ret     z
        ld      a,(hl)
        inc     hl
        dec     c
        call    v_upper
        ld      (de),a
        inc     de
        djnz    _vnt_e
        ret
_vnt_noext:
        ret

v_upper:
        cp      'a'
        ret     c
        cp      'z'+1
        ret     nc
        sub     $20
        ret
