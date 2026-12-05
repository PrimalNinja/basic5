;; zos.asm - ROM D: ZOSCII from BASIC (docs/ZOSCII.md). KEY's words and DATA READ / DATA WRITE.
;; © 2026 Cyborg Unicorn Pty Ltd
;;
;;   KEY CHAIN "scheme","in","out","key"[,"key"...]     a scheme run over a file (on the Pi)
;;   KEY RESTORE "scheme","in","out","key"[,"key"...]   the scheme backwards
;;   KEY LIST                                           the keys on the Pi
;;   KEY DELETE "name"                                  a key on the Pi overwritten, then removed
;;   KEY LOAD "name" / KEY SAVE "file"                  a key from the Pi to the current drive / onto the Pi
;;   KEY SWAP "address","name"                          Diffie-Hellman with the other end: the same key at both
;;   KEY WRITE "address","name" / KEY READ ...          a key sent / received, under the swap key of that address
;;   DATA WRITE "address","file" / DATA READ ...        any file sent / received
;;
;; The Pi (Cyborg Pi's zoscii service, through cyborgpi's ZOSCII: device) holds the keys and does
;; the work; the M4 carries what is sent (znet.asm). Nothing is sent by the Pi's own network.
;; ROM B checks the word and that this ROM is fitted, then calls in: HL at the word, A = it.
;; The working bytes are in MOVEBUF (inc/ram.asm: ZBUF, ZMSG, ZV) - free while a statement runs.

M_NOPI          equ     0
M_NOANS         equ     1
M_NOM4          equ     2
M_NET           equ     3
M_LOST          equ     4
M_KIND          equ     5
M_ADDR          equ     6
M_QUEUE         equ     7
M_MQ            equ     8
M_EMPTY         equ     9

;;=key cmd
key_cmd:
        call    z_enter
        cp      $a7                     ;LIST
        jp      z,key_list
        cp      $92                     ;DELETE
        jp      z,key_delete
        cp      $85                     ;CHAIN
        jp      z,key_chain
        cp      $c7                     ;RESTORE
        jp      z,key_restore
        cp      $a8                     ;LOAD
        jp      z,key_load
        cp      $cb                     ;SAVE
        jp      z,key_save
        cp      $e7                     ;SWAP
        jp      z,key_swap
        cp      $c3                     ;READ
        jp      z,key_read
        jp      key_write               ;WRITE

;;=data rw
;DATA READ / DATA WRITE "address","file": HL at the word, A = it.
data_rw:
        call    z_enter
        push    af
        ld      a,'D'
        ld      (z_kind),a
        call    net_args
        pop     af
        push    hl
        cp      $c3
        jr      z,_drw_read
        call    z_files_free
        call    net_begin
        ld      ix,name_user
        call    f_open_named
        call    q_given
        jp      nz,mq_put               ;(a queue: published to ZOSCII MQ)
        call    net_dial                ;(tries until the other end is there: Escape stops it)
        call    send_file
        call    wait_ack
        call    net_close
        pop     hl
        ret
_drw_read:
        call    z_files_free
        call    net_begin
        call    q_given
        jp      nz,mq_get               ;(a queue: the next message fetched from ZOSCII MQ)
        call    net_answer              ;(waits for the address named to call: Escape stops it)
        call    name_user
        call    recv_file
        call    send_ack
        call    net_hang_up
        pop     hl
        ret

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

;;=KEY LIST
key_list:
        call    end_or_error
        push    hl
        call    pi_begin
        ld      de,w_keys
        call    req_start
        call    pi_ask                  ;"OK n", then a line a key: its name and size
_kl_line:
        call    pi_line
        jr      nc,_kl_end
        ld      hl,ZBUF
        call    out_str
        call    out_newline
        jr      _kl_line
_kl_end:
        call    pi_end
        pop     hl
        ret

;;=KEY DELETE "name"
key_delete:
        ld      de,w_wipe
        call    req_start
        call    req_arg
        jr      _kc_go

;;=KEY CHAIN / KEY RESTORE "scheme","in","out","key"[,"key"...]
key_chain:
        ld      de,w_chain
        jr      _kc
key_restore:
        ld      de,w_restore
_kc:
        call    req_start
        call    req_arg                 ;the scheme
        call    comma
        call    req_tag                 ;in
        call    comma
        call    req_tag                 ;out
        call    comma
        call    req_arg                 ;a key
_kc_more:
        call    skipsp
        cp      ','
        jr      nz,_kc_go
        call    nextc
        call    req_arg
        jr      _kc_more
_kc_go:
        call    end_or_error
        push    hl
        call    pi_begin
        call    pi_ask
        call    pi_end
        pop     hl
        ret

;;=KEY LOAD "name" / KEY SAVE "file"
key_load:
        call    one_name
        push    hl
        ld      ix,name_key
        call    f_open_named            ;PI:KEYS/name...
        call    in_byte                 ;(its first byte read before the other file is opened: the
        push    af                      ;disc ROM holds a file's first record in a place of its own
        call    name_user               ;until then, and the second open would take that place)
        call    f_open_out              ;...to name on the current drive
        jr      _ks_first
key_save:
        call    one_name
        push    hl
        ld      ix,name_user
        call    f_open_named
        call    in_byte
        push    af
        call    name_key
        call    f_open_out
_ks_first:
        pop     af
        jr      _ks_have
_ks_copy:
        call    in_byte
_ks_have:
        jr      nc,_ks_end
        call    out_byte
        jr      _ks_copy
_ks_end:
        call    f_close_in
        call    f_close_out
        pop     hl
        ret
one_name:                               ;"name", and the statement's end: z_fnp. The files must be free
        ld      (z_fnp),hl
        call    eval_str
        call    end_or_error
        jp      z_files_free

;;=KEY SWAP "address","name"
;Diffie-Hellman (the Pi's powers; jsconnect's handshake): 4 public values each way over the M4,
;the 4 secrets XORed into the 256-byte key "name" on the Pi. Both ends give the command; the
;key's first and last 16 bytes are shown, to compare. The key is noted as that address's swap key.
key_swap:
        ld      a,'S'
        ld      (z_kind),a
        call    net_args
        push    hl
        call    pi_begin
        ld      de,w_dhnew
        call    req_start
        call    pi_ask
        call    pi_end
        call    net_begin
        ld      ix,name_dhmy
        call    f_open_named
        call    swap_link
        call    send_file
        ld      de,t_dhpeer
        call    name_rom
        call    recv_file
        ld      b,10
        call    z_pause
        call    net_close
        ld      de,w_dhdone
        call    req_start
        call    req_name
        ld      de,w_dhtag
        call    req_text
        call    pi_ask
        ld      hl,ZBUF+3
        call    out_str
        call    out_newline
        call    pi_end
        ld      de,w_peerset
        call    req_start
        call    req_ip
        call    req_name
        call    pi_ask
        call    pi_end
        pop     hl
        ret

;;=KEY WRITE "address","name"
;The key "name" on the Pi, encoded there (microBRICS2) under that address's swap key, sent.
key_write:
        ld      a,'K'
        ld      (z_kind),a
        call    net_args
        push    hl
        call    pi_begin
        ld      de,w_seal
        call    req_start
        call    req_ip
        call    req_name
        ld      de,w_keyout
        call    req_text
        call    pi_ask
        call    pi_end
        call    net_begin
        ld      ix,name_keyout
        call    f_open_named
        call    net_dial
        call    send_file
        call    wait_ack
        call    net_close
        pop     hl
        ret

;;=KEY READ "address","name"
;A key received and restored on the Pi under that address's swap key: "name" there.
key_read:
        ld      a,'K'
        ld      (z_kind),a
        call    net_args
        push    hl
        call    pi_begin
        ld      de,w_peerget            ;(no swap key for the address: said now, not after the wait)
        call    req_start
        call    req_ip
        call    pi_ask
        call    pi_end
        call    net_begin
        call    net_answer
        ld      de,t_keyin
        call    name_rom
        call    recv_file
        call    send_ack
        call    net_hang_up
        ld      de,w_unseal
        call    req_start
        call    req_ip
        ld      de,w_keyin
        call    req_text
        call    req_name
        call    pi_ask
        call    pi_end
        pop     hl
        ret

;;========================================================================== the arguments
;;=net args
;"address","file"[,"queue"] and the statement's end: z_ip, z_ipp, z_fnp. HL after.
net_args:
        ld      (z_ipp),hl
        call    eval_str
        push    hl
        ld      hl,(fac+1)
        ld      a,(fac)
        ld      b,a                     ;characters left
        ld      de,z_ip
        ld      c,4                     ;numbers to come
_ipa_num:
        push    de
        ld      de,0                    ;E = the number, D = its digits
_ipa_dig:
        ld      a,b
        or      a
        jr      z,_ipa_got
        ld      a,(hl)
        cp      '.'
        jr      z,_ipa_dot
        cp      ':'
        jr      z,_ipa_got              ;(the port, or the path, after the fourth number)
        cp      '/'
        jr      z,_ipa_got
        sub     '0'
        jp      c,bad_addr
        cp      10
        jp      nc,bad_addr
        push    af
        ld      a,e
        cp      26
        jp      nc,bad_addr
        add     a,a
        ld      e,a
        add     a,a
        add     a,a
        add     a,e
        ld      e,a                     ;x10
        pop     af
        add     a,e
        jp      c,bad_addr
        ld      e,a
        inc     d
        inc     hl
        dec     b
        jr      _ipa_dig
_ipa_dot:
        inc     hl
        dec     b
        ld      a,c
        dec     a
        jp      z,bad_addr              ;(a dot after the fourth)
_ipa_got:
        ld      a,d
        or      a
        jp      z,bad_addr              ;(no digits)
        ld      a,e
        pop     de
        ld      (de),a
        inc     de
        dec     c
        jr      nz,_ipa_num
        ld      de,0                    ;the port: 0 = none given
        ld      a,b
        or      a
        jr      z,_ipa_end
        ld      a,(hl)
        cp      '/'
        jr      z,_ipa_end              ;(a path: the queue server's page)
        cp      ':'
        jp      nz,bad_addr
_ipa_port:
        inc     hl
        dec     b
        jr      z,_ipa_end
        ld      a,(hl)
        cp      '/'
        jr      z,_ipa_end
        sub     '0'
        jp      c,bad_addr
        cp      10
        jp      nc,bad_addr
        push    hl
        ld      h,d
        ld      l,e
        add     hl,hl
        add     hl,hl
        add     hl,de
        add     hl,hl                   ;x10
        ld      e,a
        ld      d,0
        add     hl,de
        ex      de,hl
        pop     hl
        jr      _ipa_port
_ipa_end:
        ld      (z_port),de
        pop     hl
        call    comma
        ld      (z_fnp),hl
        call    eval_str
        ld      a,(fac)
        or      a
        jp      z,improper
        call    skipsp
        cp      ','
        ld      de,NET_PORT
        jr      nz,_ipa_dflt
        call    nextc                   ;a queue: ZOSCII MQ at the address (its port 80 if none is given)
        ld      (z_qp),hl
        call    eval_str
        ld      a,(fac)
        or      a
        jp      z,improper
        cp      65
        jp      nc,improper
        ld      de,80
_ipa_dflt:
        push    hl
        ld      hl,(z_port)
        ld      a,h
        or      l
        jr      nz,_ipa_have
        ld      (z_port),de
_ipa_have:
        pop     hl
        call    end_or_error
        ld      a,(z_kind)
        cp      'D'
        ret     z
;(KEY SWAP / READ / WRITE with a queue: not yet)
        call    q_given
        ret     z
        ld      a,M_QUEUE
        jp      z_error
;;=q given
;NZ if the command names a queue. HL kept.
q_given:
        push    hl
        ld      hl,(z_qp)
        ld      a,h
        or      l
        pop     hl
        ret
bad_addr:
        ld      a,M_ADDR
        jp      z_error

;;=name user
;The file named in the command (z_fnp): B, HL = its name, in FNAME_BUF (20 characters at most).
name_user:
        ld      hl,(z_fnp)
        call    eval_str
        ld      a,(fac)
        or      a
        jp      z,improper
        cp      21
        jp      nc,improper
        ld      de,FNAME_BUF
        ld      b,0
_nu_copy:
        ld      c,a
        ld      hl,(fac+1)
        push    bc
        ld      b,0
        ldir
        pop     bc
        ld      a,b
        add     a,c
        ld      b,a
        ld      hl,FNAME_BUF
        ret
;;=name key
;The key named in the command, on the Pi: "PI:KEYS/name" (the name 12 characters at most).
name_key:
        ld      de,t_pikeys
        call    name_rom                ;B = 8
        push    bc
        ld      hl,(z_fnp)
        call    eval_str
        pop     bc
        ld      a,(fac)
        or      a
        jp      z,improper
        cp      13
        jp      nc,improper
        ld      de,FNAME_BUF+8
        jr      _nu_copy
name_dhmy:
        ld      de,t_dhmy
        jr      name_rom
name_keyout:
        ld      de,t_keyout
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

;;=f open named
;IX = the routine that names a file (B, HL: in FNAME_BUF): opened for reading. A file on PI:
;with no header would come from the disc ROM padded to a whole 128-byte record (as AMSDOS does
;it), so the Pi is asked how long it is and that many bytes are read (z_cnt).
f_open_named:
        ld      hl,z_flag
        res     2,(hl)
        call    _fon_name
        ld      a,b
        cp      4
        jr      c,_fon_open
        ld      a,(hl)
        and     $df
        cp      'P'
        jr      nz,_fon_open
        inc     hl
        ld      a,(hl)
        and     $df
        cp      'I'
        jr      nz,_fon_open
        inc     hl
        ld      a,(hl)
        cp      ':'
        jr      nz,_fon_open
        push    bc
        ld      de,w_size
        call    req_start
        pop     bc
        ld      a,' '
        call    req_put
        ld      hl,FNAME_BUF+3
        dec     b
        dec     b
        dec     b
_fon_tag:
        ld      a,(hl)
        inc     hl
        call    req_put
        djnz    _fon_tag
        ld      a,(z_flag)
        bit     3,a
        call    z,pi_begin
        call    pi_ask                  ;"OK n"
        call    pi_end
        ld      de,ZBUF+3
        ld      hl,0
        ld      c,0                     ;C:HL = n
_fon_digit:
        ld      a,(de)
        sub     '0'
        jr      c,_fon_got
        cp      10
        jr      nc,_fon_got
        push    de
        push    af
        add     hl,hl
        rl      c
        ld      d,h
        ld      e,l
        ld      b,c
        add     hl,hl
        rl      c
        add     hl,hl
        rl      c
        add     hl,de
        ld      a,c
        adc     a,b
        ld      c,a                     ;x10
        pop     af
        ld      e,a
        ld      d,0
        add     hl,de
        jr      nc,_fon_next
        inc     c
_fon_next:
        pop     de
        inc     de
        jr      _fon_digit
_fon_got:
        ld      (z_cnt),hl
        ld      a,c
        ld      (z_cnt+2),a
        call    _fon_name
        call    f_open_in
        ld      hl,z_flag
        set     2,(hl)
        ret
_fon_open:
        call    _fon_name
        jr      f_open_in
_fon_name:
        jp      (ix)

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
f_open_out:
        ld      de,FILE_OUT_BUF
        call    CAS_OUT_OPEN
        call    sel_back
        jr      nc,f_fail
        ld      hl,z_flag
        set     1,(hl)
        ret
f_fail:
z_ferr:                                 ;A = the disc ROM's error
        push    af
        call    z_cleanup
        pop     af
        jp      file_error
f_close_in:
        ld      hl,z_flag
        res     0,(hl)
        res     2,(hl)
        call    CAS_IN_CLOSE
        jp      sel_back
f_close_out:
        call    CAS_OUT_CLOSE
        call    sel_back
        jr      nc,f_fail
        ld      hl,z_flag
        res     1,(hl)
        ret

;;=in byte
;The file's next byte: C and A; NC at its end. (A file's own &1A is a byte like any other.)
;BC DE HL kept.
in_byte:
        push    hl
        ld      a,(z_flag)
        bit     2,a
        jr      z,_ib_read
        ld      hl,(z_cnt)              ;(a counted file: the Pi said how long it is)
        ld      a,(z_cnt+2)
        or      h
        or      l
        jr      nz,_ib_count
        pop     hl
        ret                             ;(NC: its end)
_ib_count:
        ld      a,h
        or      l
        dec     hl
        ld      (z_cnt),hl
        jr      nz,_ib_read
        ld      hl,z_cnt+2
        dec     (hl)
_ib_read:
        push    de
        push    bc
        call    CAS_IN_CHAR
        call    sel_back
        pop     bc
        pop     de
        pop     hl
        ret     c
        jr      z,z_ferr                ;(it failed; not at its end: A = why)
        cp      $1a
        scf
        ret     z
        cp      $0f                     ;the end
        jr      nz,z_ferr
        or      a
        ret
;;=out byte
;A into the file. BC DE HL kept.
out_byte:
        push    hl
        push    de
        push    bc
        call    CAS_OUT_CHAR
        call    sel_back
        pop     bc
        pop     de
        pop     hl
        ret     c
        jr      f_fail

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
;;=z esc
;Escape held: everything let go, and a Break. All registers kept.
z_esc:
        push    af
        push    bc
        push    hl
        ld      a,$42
        call    KM_TEST_KEY
        pop     hl
        pop     bc
        jr      nz,z_break
        pop     af
        ret
z_break:
        call    z_cleanup
        jp      break_now
;;=z pause
;B frames (Escape stops it).
z_pause:
        call    z_esc
        push    bc
        call    MC_WAIT_FLYBACK
        pop     bc
        djnz    z_pause
        ret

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

w_keys:         defb    "KEYS",0
w_size:         defb    "SIZE",0
w_wipe:         defb    "WIPE",0
w_chain:        defb    "CHAIN",0
w_restore:      defb    "RESTORE",0
w_dhnew:        defb    "DH NEW 4 TMP/DHMINE.BIN",0
w_dhdone:       defb    "DH DONE",0
w_dhtag:        defb    " TMP/DHPEER.BIN",0
w_peerset:      defb    "PEER SET",0
w_peerget:      defb    "PEER GET",0
w_seal:         defb    "PEER SEAL",0
w_keyout:       defb    " TMP/KEY.OUT",0
w_unseal:       defb    "PEER OPEN",0
w_keyin:        defb    " TMP/KEY.IN",0
t_pikeys:       defb    "PI:KEYS/",0
t_dhmy:         defb    "PI:TMP/DHMINE.BIN",0
t_dhpeer:       defb    "PI:TMP/DHPEER.BIN",0
t_keyout:       defb    "PI:TMP/KEY.OUT",0
t_keyin:        defb    "PI:TMP/KEY.IN",0
