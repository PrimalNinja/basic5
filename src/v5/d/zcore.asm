;; zcore.asm - ROM D: the Pi and M4 routines that ROM D itself uses (the clocks, the tables, the GUI) and
;; that the BASIC5X.ZOSCII ROM calls (src/v5/z: KEY's words and DATA READ / DATA WRITE, moved out of ROM D).
;; © 2026 Cyborg Unicorn Pty Ltd
;;
;; From what were d/zos.asm (the errors, the files), d/zpi.asm (the Pi's service through cyborgpi's
;; ZSC: device) and d/znet.asm (the M4: its commands, its ROM read from RAM, a socket taken and closed).

;;=z enter
;A word starts: nothing open, no socket. HL past the word (and spaces). A kept.
z_enter:
        push    af
        xor     a
        ld      (z_sock),a
        ld      (z_flag),a
        ld      (z_qp),a
        ld      (z_qp+1),a
        call    nextc
        pop     af
        ret

;;=name rom
;DE = a name in this ROM (0-ended): B, HL = it in FNAME_BUF (a file's name must be in RAM: the
;disc ROM reads it with this ROM out).
name_rom:
        ld      hl,FNAME_BUF
        ld      b,0
_nr_copy:
        ld      a,(de)
        or      a
        jr      z,_nr_end
        ld      (hl),a
        inc     hl
        inc     de
        inc     b
        jr      _nr_copy
_nr_end:
        ld      hl,FNAME_BUF
        ret

;;========================================================================== files
;;=z files free
;OPENIN's and OPENOUT's files must be closed: the commands use both buffers.
z_files_free:
        push    hl
        ld      a,(file_in_open)
        ld      hl,file_out_open
        or      (hl)
        pop     hl
        ret     z
        ld      a,E_OPEN
        jp      error

;;=f open in / f open out
;B, HL = a name: opened (z_flag notes it, for an error's tidying up).
f_open_in:
        ld      de,FILE_IN_BUF
        call    CAS_IN_OPEN
        call    sel_back
        jr      nc,f_fail
        ld      hl,z_flag
        set     0,(hl)
        ret
f_fail:
z_ferr:                                 ;A = the disc ROM's error
        push    af
        call    z_cleanup
        pop     af
        jp      file_error
;;========================================================================== errors
;;=z error
;A = a text's number (z_texts): everything let go, then the error (E_KEY: its text is ZMSG).
z_error:
        ld      hl,z_texts
        or      a
        jr      z,z_error_hl
        ld      b,a
_ze_skip:
        ld      a,(hl)
        inc     hl
        or      a
        jr      nz,_ze_skip
        djnz    _ze_skip
;;=z error hl
;HL = the error's text (0-ended; 39 characters are kept; its first letter made a capital).
z_error_hl:
        ld      de,ZMSG
        ld      b,39
_ze_copy:
        ld      a,(hl)
        or      a
        jr      z,_ze_done
        ld      (de),a
        inc     hl
        inc     de
        djnz    _ze_copy
_ze_done:
        xor     a
        ld      (de),a
        ld      a,(ZMSG)
        cp      'a'
        jr      c,_ze_go
        cp      'z'+1
        jr      nc,_ze_go
        sub     $20
        ld      (ZMSG),a
_ze_go:
        call    z_cleanup
        ld      a,E_KEY
        jp      error
;;=z cleanup
;The socket closed, our files let go.
z_cleanup:
        call    net_close
        ld      a,(z_flag)
        rra
        push    af
        call    c,CAS_IN_ABANDON
        pop     af
        rra
        call    c,CAS_OUT_ABANDON
        xor     a
        ld      (z_flag),a
        jp      sel_back
z_texts:
        defb    "Pi not found",0
        defb    "No answer from the Pi",0
        defb    "M4 not found",0
        defb    "Network failed",0
        defb    "Connection lost",0
        defb    "Not what was expected",0
        defb    "Bad address",0
        defb    "A queue: DATA READ and WRITE only",0
        defb    "The queue refused it",0
        defb    "Nothing new in the queue",0

pi_begin:
        call    z_files_free
        ld      hl,z_flag
        set     3,(hl)
        ld      de,t_open
        ld      b,8
;;=pi send
;DE = B bytes: written to ZSC:CMD as one write. "Pi not found" if the device isn't there.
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
t_zcmd:         defb    "ZSC:CMD",0             ;(cyborgpi 20261211-2: the ZOSCII: device is ZSC:)
t_zin:          defb    "ZSC:A",0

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

;;=net begin
;The M4 found, its ROM's reader put in RAM, a socket taken.
net_begin:
        ld      hl,_m4f_code
        ld      de,ZBUF
        ld      bc,_m4f_end - _m4f_code
        ldir
        call    ZBUF
        ld      a,(z_rom)
        or      a
        ld      a,M_NOM4
        jp      z,z_error
        ld      hl,_zrd_code
        ld      de,ZCODE
        ld      bc,_zrd_end - _zrd_code
        ldir
        ld      a,(z_rom)
        ld      (zrd_rom),a
;;=net socket
;A socket taken: z_sock.
net_socket:
        ld      hl,_pk_socket
        call    m4_cmd
        call    m4_r1
        cp      $ff
        jr      z,net_fail
        or      a
        jr      z,net_fail
        ld      (z_sock),a
        ret
_pk_socket:
        defb    5,$31,$43,0,0,6         ;C_NETSOCKET: domain, type, protocol (TCP)
net_fail:
        ld      a,M_NET
        jp      z_error
net_lost:
        ld      a,M_LOST
        jp      z_error

;(the M4's ROM found: run in RAM, every ROM selected in turn - a background ROM whose first
;command name is "M4 BOARD". z_rom = its number, 0 if there is none)
_m4f_code:
        disp    ZBUF
        call    KL_CURR_SELECTION
        ld      c,a
        push    bc
        ld      a,1
_m4f_loop:
        push    af
        ld      c,a
        call    KL_ROM_SELECT
        ld      a,($c000)
        dec     a
        jr      nz,_m4f_next
        ld      hl,($c004)
        ld      de,_m4f_name
        ld      b,8
_m4f_cmp:
        ld      a,(de)
        cp      (hl)
        jr      nz,_m4f_next
        inc     de
        inc     hl
        djnz    _m4f_cmp
        pop     af
        jr      _m4f_done
_m4f_next:
        pop     af
        inc     a
        jr      nz,_m4f_loop
_m4f_done:
        ld      (z_rom),a
        pop     bc
        jp      KL_ROM_SELECT
_m4f_name:
        defb    "M4 BOAR","D"+$80
        ent
_m4f_end:

;(the reader: zrd_cnt bytes from the address at zrd_ptr in the M4's ROM, plus zrd_ofs, to zrd_dst)
_zrd_code:
        disp    ZCODE
zrd:
        defb    $0e                     ;ld c,n
zrd_rom:
        defb    0
        call    KL_ROM_SELECT
        push    bc
        defb    $2a                     ;ld hl,(nn)
zrd_ptr:
        defw    $ff02
        defb    $01                     ;ld bc,nn
zrd_ofs:
        defw    0
        add     hl,bc
        defb    $11                     ;ld de,nn
zrd_dst:
        defw    0
        defb    $01                     ;ld bc,nn
zrd_cnt:
        defw    0
        ldir
        pop     bc
        jp      KL_ROM_DESELECT
        ent
_zrd_end:
        assert  _zrd_end - _zrd_code <= 40

;;=m4 cmd
;HL = a command for the M4 (its first byte: how many follow). BC DE HL changed.
m4_cmd:
        ld      bc,M4_DATA
        ld      d,(hl)
        inc     d
_m4c_byte:
        inc     b
        outi
        dec     d
        jr      nz,_m4c_byte
        ld      bc,M4_ACK
        out     (c),c
        ret
;;=m4 r1
;A = the answer's first byte.
m4_r1:
        ld      bc,3
        ld      de,z_t
        ld      a,1
        call    m4_resp
        ld      a,(z_t)
        ret
;;=m4 resp
;A bytes of the M4's answer, from BC into it, to DE.
m4_resp:
        ld      hl,$ff02
m4_rd:
        ld      (zrd_ptr),hl
        ld      (zrd_ofs),bc
        ld      (zrd_dst),de
        ld      (zrd_cnt),a
        jp      zrd
;;=sock cmd
;A = a command's low byte (&33 close, &39 listen, &3A accept): sent, with the socket.
sock_cmd:
        ld      hl,ZBUF
        ld      (hl),3
        inc     hl
        ld      (hl),a
        inc     hl
        ld      (hl),$43
        inc     hl
        ld      a,(z_sock)
        ld      (hl),a
        ld      hl,ZBUF
        jp      m4_cmd
;;=net close
;The socket closed (if there is one). All registers but AF kept.
net_close:
        ld      a,(z_sock)
        or      a
        ret     z
        push    bc
        push    de
        push    hl
        ld      a,$33
        call    sock_cmd
        xor     a
        ld      (z_sock),a
        pop     hl
        pop     de
        pop     bc
        ret
