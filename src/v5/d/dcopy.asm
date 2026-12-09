;; dcopy.asm - DATA COPY's bytes (for ROM A's data_copy: reading and writing are set up there)
;;=ds copy run
;The bytes go through a buffer, a buffer-full at a time: the two file buffers (side by side: 4K)
;when no file is open, the free one (2K) when one is, MOVEBUF (256) when both are. A block's
;first byte goes through ds_get / ds_put (they move on to the next block); the rest of what the
;block and the buffer have room for is one LDIR.
ds_copy_run:
        call    _dcp_buf                ;DE = the buffer, BC = its size
        push    de
_dcp_fill:
        call    ds_get
        jr      nc,_dcp_filled
        ld      (de),a
        inc     de
        dec     bc
        ld      hl,(ROMA.ds_rleft)
        call    _dcp_min
        ld      a,(ROMA.ds_count+2)
        or      a
        jr      nz,_dcp_fn
        push    bc
        ld      bc,(ROMA.ds_count)
        call    _dcp_min
        pop     bc
_dcp_fn:
        ld      a,h
        or      l
        jr      z,_dcp_fmore
        push    bc                      ;(the buffer's room)
        ld      b,h
        ld      c,l
        push    bc                      ;(this run)
        ld      a,(ROMA.ds_rpage)
        call    rd_sel
        ld      hl,(ROMA.ds_rptr)
        ldir
        ld      (ROMA.ds_rptr),hl
        pop     bc
        ld      hl,(ROMA.ds_rleft)
        or      a
        sbc     hl,bc
        ld      (ROMA.ds_rleft),hl
        ld      hl,(ROMA.ds_count)
        or      a
        sbc     hl,bc
        ld      (ROMA.ds_count),hl
        jr      nc,_dcp_fc
        ld      hl,ROMA.ds_count+2
        dec     (hl)
_dcp_fc:
        pop     hl
        or      a
        sbc     hl,bc
        ld      b,h
        ld      c,l
_dcp_fmore:
        ld      a,b
        or      c
        jr      nz,_dcp_fill
_dcp_filled:
        pop     hl                      ;HL = the buffer, BC = the bytes in it
        ex      de,hl
        or      a
        sbc     hl,de
        ld      b,h
        ld      c,l
        ex      de,hl
        ld      a,b
        or      c
        ret     z
_dcp_out:
        ld      a,(hl)
        call    ds_put
        inc     hl
        dec     bc
        push    hl
        ld      hl,(ROMA.ds_wleft)
        call    _dcp_min
        ex      de,hl                   ;DE = this run
        pop     hl
        ld      a,d
        or      e
        jr      z,_dcp_omore
        push    bc
        ld      b,d
        ld      c,e
        push    bc
        ld      a,(ROMA.ds_wpage)
        call    rd_sel
        ld      de,(ROMA.ds_wptr)
        ldir
        ld      (ROMA.ds_wptr),de
        pop     bc
        ex      de,hl                   ;(DE = the buffer's next byte)
        ld      hl,(ROMA.ds_wleft)
        or      a
        sbc     hl,bc
        ld      (ROMA.ds_wleft),hl
        ld      hl,(ROMA.ds_len)
        add     hl,bc
        ld      (ROMA.ds_len),hl
        jr      nc,_dcp_oc
        ld      hl,ROMA.ds_len+2
        inc     (hl)
_dcp_oc:
        pop     hl
        or      a
        sbc     hl,bc
        ld      b,h
        ld      c,l
        ex      de,hl
_dcp_omore:
        ld      a,b
        or      c
        jr      nz,_dcp_out
        ld      hl,ROMA.ds_count             ;more to come?
        ld      a,(hl)
        inc     hl
        or      (hl)
        inc     hl
        or      (hl)
        jp      nz,ds_copy_run
        ret
_dcp_min:                               ;HL = the lesser of HL and BC
        or      a
        sbc     hl,bc
        add     hl,bc
        ret     c
        ld      h,b
        ld      l,c
        ret
_dcp_buf:
        ld      a,(file_in_open)
        or      a
        jr      nz,_dcp_b_in
        ld      de,FILE_IN_BUF
        ld      bc,$1000
        ld      a,(file_out_open)
        or      a
        ret     z
        ld      bc,$0800
        ret
_dcp_b_in:
        ld      de,FILE_OUT_BUF
        ld      bc,$0800
        ld      a,(file_out_open)
        or      a
        ret     z
        ld      de,MOVEBUF
        ld      bc,256
        ret
