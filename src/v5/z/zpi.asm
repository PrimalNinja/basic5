;; zpi.asm - the BASIC5X.ZOSCII ROM: the Pi's zoscii service (Cyborg Pi's docs/zoscii.md), through cyborgpi's
;; ZOSCII: device. A request is a line written to ZOSCII:CMD; its answer is lines read from
;; ZOSCII:A: "OK ..." (more lines may follow), or "ERR why".
;; © 2026 Cyborg Unicorn Pty Ltd

;;=pi begin
;The files must be free; the device's channel opened to the service (the node's opcode &80).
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
