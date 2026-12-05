;; zpi.asm - ROM D: the Pi's zoscii service (Cyborg Pi's docs/zoscii.md), through cyborgpi's
;; ZOSCII: device. A request is a line written to ZOSCII:CMD; its answer is lines read from
;; ZOSCII:A: "OK ..." (more lines may follow), or "ERR why".
;; © 2026 Cyborg Unicorn Pty Ltd

;;=pi begin
;The files must be free; the device's channel opened to the service (the node's opcode &80).
pi_begin:
        call    z_files_free
        ld      hl,z_flag
        set     3,(hl)
        ld      de,t_open
        ld      b,8
;;=pi send
;DE = B bytes: written to ZOSCII:CMD as one write. "Pi not found" if the device isn't there.
pi_send:
        push    de
        push    bc
        ld      de,t_zcmd
        call    name_rom
        push    hl
        push    bc
        call    TXT_VDU_DISABLE         ;(a disc ROM that doesn't know the device says so itself:
        pop     bc                      ;not shown - "Pi not found" is the error)
        pop     hl
        ld      de,FILE_OUT_BUF
        call    CAS_OUT_OPEN
        call    sel_back
        push    af
        call    TXT_VDU_ENABLE
        pop     af
        pop     bc
        pop     de
        jr      nc,_ps_none
        ld      hl,z_flag
        set     1,(hl)
_ps_byte:
        ld      a,(de)
        inc     de
        push    de
        push    bc
        call    CAS_OUT_CHAR
        call    sel_back
        pop     bc
        pop     de
        jr      nc,_ps_none
        djnz    _ps_byte
        call    CAS_OUT_CLOSE
        call    sel_back
        jr      nc,_ps_none
        ld      hl,z_flag
        res     1,(hl)
        ret
_ps_none:
        ld      a,M_NOPI
        jp      z_error
t_open:         defb    $80,6,"zoscii"
t_zcmd:         defb    "ZOSCII:CMD",0
t_zin:          defb    "ZOSCII:A",0

;;=pi ask
;The request in ZBUF (z_n characters) sent; its answer's first line into ZBUF. "OK...": back
;(more lines: pi_line; then pi_end). Anything else is the error (after "ERR ").
pi_ask:
        ld      a,(z_n)
        ld      b,a
        ld      de,ZBUF
        call    pi_send
        ld      de,t_zin
        call    name_rom
        ld      de,FILE_IN_BUF
        call    CAS_IN_OPEN
        call    sel_back
        jr      nc,_pa_none
        ld      hl,z_flag
        set     0,(hl)
        call    pi_line
        jr      nc,_pa_none
        ld      hl,(ZBUF)
        ld      de,'O' + 'K' * 256
        or      a
        sbc     hl,de
        ret     z
        ld      hl,ZBUF
        ld      a,(hl)
        cp      'E'
        jp      nz,z_error_hl
        ld      hl,ZBUF+4
        jp      z_error_hl
_pa_none:
        ld      a,M_NOANS
        jp      z_error

;;=pi line
;The answer's next line into ZBUF (0-ended; 250 characters kept): C. NC: there are no more.
pi_line:
        ld      hl,ZBUF
        ld      b,0
_pl_char:
        push    hl
        push    bc
        call    CAS_IN_CHAR
        call    sel_back
        pop     bc
        pop     hl
        jr      nc,_pl_end
        cp      10
        jr      z,_pl_nl
        cp      13
        jr      z,_pl_nl
        ld      c,a
        ld      a,b
        cp      250
        jr      nc,_pl_char
        ld      (hl),c
        inc     hl
        inc     b
        jr      _pl_char
_pl_nl:
        ld      a,b
        or      a
        jr      z,_pl_char              ;(an empty line: a CR's LF)
_pl_got:
        ld      (hl),0
        scf
        ret
_pl_end:
        ld      a,b
        or      a
        ret     z                       ;(NC)
        jr      _pl_got

;;=pi end
;The answer's file closed.
pi_end:
        ld      hl,z_flag
        res     0,(hl)
        call    CAS_IN_CLOSE
        jp      sel_back

;;========================================================================== a request's text
;;=req start
;DE = the request's word (0-ended): ZBUF = it.
req_start:
        xor     a
        ld      (z_n),a
;;=req text
;DE = text (0-ended) onto the request.
req_text:
        ld      a,(de)
        or      a
        ret     z
        call    req_put
        inc     de
        jr      req_text
;;=req put
;A onto the request (250 characters at most: String too long). All registers kept.
req_put:
        push    hl
        push    af
        ld      a,(z_n)
        cp      250
        jp      nc,str_too_long
        inc     a
        ld      (z_n),a
        add     a,low (ZBUF - 1)
        ld      l,a
        ld      a,high (ZBUF - 1)
        adc     a,0
        ld      h,a
        pop     af
        ld      (hl),a
        pop     hl
        ret
;;=req arg / req tag
;A string at HL: a space and it onto the request (it can't be empty, or hold a space or a
;control character). req_tag: a store tag - a "PI:" in front is dropped. HL after it.
req_tag:
        ld      c,1
        jr      _ra
req_arg:
        ld      c,0
_ra:
        push    bc
        call    eval_str
        pop     bc
        push    hl
        ld      a,' '
        call    req_put
        ld      hl,(fac+1)
        ld      a,(fac)
        ld      b,a
        dec     c
        jr      nz,_ra_copy
        cp      4
        jr      c,_ra_copy
        ld      a,(hl)
        and     $df
        cp      'P'
        jr      nz,_ra_copy
        inc     hl
        ld      a,(hl)
        and     $df
        cp      'I'
        dec     hl
        jr      nz,_ra_copy
        inc     hl
        inc     hl
        ld      a,(hl)
        dec     hl
        dec     hl
        cp      ':'
        jr      nz,_ra_copy
        inc     hl
        inc     hl
        inc     hl
        dec     b
        dec     b
        dec     b
_ra_copy:
        ld      a,b
        or      a
        jp      z,improper
_ra_char:
        ld      a,(hl)
        inc     hl
        cp      '!'
        jp      c,improper
        call    req_put
        djnz    _ra_char
        pop     hl
        ret
;;=req name / req ip
;The command's file name (z_fnp) / address (z_ipp) onto the request.
req_name:
        ld      hl,(z_fnp)
        jr      req_arg
req_ip:
        ld      hl,(z_ipp)
        jr      req_arg
