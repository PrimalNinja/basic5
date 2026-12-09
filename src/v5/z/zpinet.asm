;; zpinet.asm - the BASIC5X.ZOSCII ROM: what's sent goes by the Pi (DATA READ USING 1), not the M4.
;; © 2026 Cyborg Unicorn Pty Ltd
;;
;;   DATA READ USING n  (or DATA WRITE USING n)    what carries the network words: 0 the M4 (as
;;                      BASIC5 starts), 1 the Pi. Other numbers: Improper argument (for later).
;;
;; With the Pi, DATA READ / DATA WRITE (to a machine, or a queue) and KEY SWAP / KEY WRITE / KEY
;; READ ask Cyborg Pi's net service (its svc/net.js; cosd must be started with --net, or the
;; answer is "The Pi's network is off"). The Pi does the whole transfer, with the same bytes on
;; the wire as znet.asm sends through an M4, so the other end may be on either. The file is in
;; the Pi's store while it moves:
;;   a file named with PI: is sent from, or received into, where it is;
;;   any other file is copied to PI:TMP/NET.OUT first, or from PI:TMP/NET.IN after.
;; A request is a line to cyborgpi's ZOSCII: device, its channel opened to "net" (the zoscii
;; service's requests open it to "zoscii" again: z_flag's bit 3 says which it is). The job is
;; started (SEND, RECV, SWAP, PUT, GET), then STATE is asked twice a second until it is no longer
;; "busy"; an error there is the command's error. Escape: STOP, and a Break.

;;=net using
;DATA READ USING n / DATA WRITE USING n (HL at USING).
net_using:
        call    nextc
        call    eval_byte
        cp      2
        jp      nc,improper
        ld      (net_dev),a
        jp      end_or_error

;;=pin open
;The device's channel opened to the Pi's net service.
pin_open:
        ld      hl,z_flag
        res     3,(hl)
        ld      hl,ZBUF
        ld      (hl),$80
        inc     hl
        ld      (hl),3
        inc     hl
        ld      (hl),'n'
        inc     hl
        ld      (hl),'e'
        inc     hl
        ld      (hl),'t'
        ld      de,ZBUF
        ld      b,5
        jp      pi_send
;;=pin kreq
;DE = a request's word: "word kind address" begun.
pin_kreq:
        call    req_start
        ld      a,' '
        call    req_put
        ld      a,(z_kind)
        call    req_put
        jp      req_ip
;;=pin tag
;The file onto the request: the command's own if it is on PI:, else DE (" TMP/...").
pin_tag:
        call    user_on_pi
        jp      nz,req_text
        ld      hl,(z_fnp)
        jp      req_tag
;;=req q
;A space and the queue's name onto the request. A space or control character in it goes as '?'
;(the request's words are split at spaces): the queue's server refuses such a name, as it does
;when the M4 sends it.
req_q:
        ld      hl,(z_qp)
        call    eval_str
        ld      a,' '
        call    req_put
        ld      hl,(fac+1)
        ld      a,(fac)
        ld      b,a
_rq_char:
        ld      a,(hl)
        inc     hl
        cp      '!'
        jr      nc,_rq_put
        ld      a,'?'
_rq_put:
        call    req_put
        djnz    _rq_char
        ret
;;=user on pi
;Z if the command's file is named with PI: in front. DE kept.
user_on_pi:
        push    de
        call    name_user
        pop     de
        ld      a,b
        cp      4
        jr      c,_uop_no
        ld      a,(hl)
        and     $df
        cp      'P'
        ret     nz
        inc     hl
        ld      a,(hl)
        and     $df
        cp      'I'
        ret     nz
        inc     hl
        ld      a,(hl)
        cp      ':'
        ret
_uop_no:
        or      a                       ;(NZ: B isn't 0)
        ret
;;=pin go
;The request sent (its answer OK: the job has started), then waited for: STATE twice a second
;until it isn't busy (ZBUF: its answer, "OK done ..."). An error is the Pi's words. Escape stops
;the job and breaks.
pin_go:
        call    pi_ask
        call    pi_end
_png_wait:
        ld      b,25
_png_frame:
        push    bc
        call    MC_WAIT_FLYBACK
        call    pin_esc
        pop     bc
        jr      nz,_png_stop
        djnz    _png_frame
        ld      de,w_state
        call    req_start
        call    pi_ask
        call    pi_end
        call    pin_esc
        jr      nz,_png_stop
        ld      a,(ZBUF+3)
        cp      'b'
        jr      z,_png_wait
        ret
;(NZ: Escape is down, or was pressed and let go while the Pi was being asked: its character is
;the next one waiting. The character is left where it is, as it is when the M4 carries)
pin_esc:
        ld      a,$42
        call    KM_TEST_KEY
        ret     nz
        call    KM_READ_CHAR
        jr      nc,_pe_none
        call    KM_CHAR_RETURN
        cp      $fc
        jr      nz,_pe_none
        or      a
        ret
_pe_none:
        xor     a
        ret
_png_stop:
        ld      de,w_stop
        call    req_start
        call    pi_ask
        call    pi_end
        jp      z_break

;;=pin write
;DATA WRITE by the Pi (the stack: the text pointer).
pin_write:
        call    user_on_pi
        jr      z,_pnw_go
        ld      ix,name_user            ;the file onto the Pi first
        call    f_open_named
        call    in_byte
        push    af
        ld      de,t_netout
        call    name_rom
        call    f_open_out
        pop     af
        call    copy_rest
_pnw_go:
        call    pin_open
        call    q_given
        jr      nz,_pnw_queue
        ld      de,w_send
        call    pin_kreq
        jr      _pnw_tag
_pnw_queue:
        ld      de,w_put
        call    req_start
        call    req_ip
        call    req_q
_pnw_tag:
        ld      de,w_netout
        call    pin_tag
        call    pin_go
        pop     hl
        ret

;;=pin read
;DATA READ by the Pi (the stack: the text pointer).
pin_read:
        call    q_given
        jr      nz,_pnr_queue
        call    pin_open
        ld      de,w_recv
        call    pin_kreq
        ld      de,w_netin
        call    pin_tag
        call    pin_go
        call    pin_down
        pop     hl
        ret
_pnr_queue:
        call    ptr_load                ;the pointer: FILE_OUT_BUF, z_plen...
        ld      hl,FILE_OUT_BUF         ;...kept in the other buffer: the request to the Pi is
        ld      de,FILE_IN_BUF          ;written through this one
        ld      bc,256
        ldir
        call    pin_open
        ld      de,w_get
        call    req_start
        call    req_ip
        call    req_q
        ld      de,w_netin
        call    pin_tag
        ld      a,(z_plen)
        or      a
        jr      z,_pnr_ask
        ld      b,a
        ld      a,' '
        call    req_put
        ld      hl,FILE_IN_BUF
_pnr_ptr:
        ld      a,(hl)
        inc     hl
        call    req_put
        djnz    _pnr_ptr
_pnr_ask:
        call    pin_go
        call    pin_down
        call    pin_open                ;the new pointer: asked for again (the copy used the buffers)
        ld      de,w_state
        call    req_start
        call    pi_ask
        call    pi_end
        ld      hl,ZBUF+8               ;"OK done pointer"
        ld      de,FILE_IN_BUF
        ld      b,0
_pnr_name:
        ld      a,(hl)
        cp      '!'
        jr      c,_pnr_got
        ld      (de),a
        inc     hl
        inc     de
        inc     b
        jr      _pnr_name
_pnr_got:
        ld      a,b
        ld      (z_nlen),a
        or      a
        jp      z,net_lost
        jp      mq_ptr_save
;;=pin down
;What was received (PI:TMP/NET.IN) into the command's file, if that isn't on the Pi itself.
pin_down:
        call    user_on_pi
        ret     z
        ld      ix,name_netin
        call    f_open_named
        call    in_byte
        push    af
        call    name_user
        call    f_open_out
        pop     af
;(the file open for reading - its first byte read: A, C - into the file open for writing; both closed)
copy_rest:
        jr      nc,_cr_end
        call    out_byte
        call    in_byte
        jr      copy_rest
_cr_end:
        call    f_close_in
        jp      f_close_out
name_netin:
        ld      de,t_netin
        jp      name_rom

;;=pin swap / pin kwrite / pin kread
;KEY SWAP's, KEY WRITE's and KEY READ's network part by the Pi: the files are on the Pi already.
;The device's channel is back with the zoscii service after.
pin_swap:
        call    pin_open
        ld      de,w_swap
        call    req_start
        call    req_ip
        ld      de,w_swtags
        call    req_text
        call    pin_go
        jp      pi_begin
pin_kwrite:
        call    pin_open
        ld      de,w_send
        call    pin_kreq
        ld      de,w_keyout
        call    req_text
        jp      pin_go
pin_kread:
        call    pin_open
        ld      de,w_recv
        call    pin_kreq
        ld      de,w_keyin
        call    req_text
        call    pin_go
        jp      pi_begin

w_send:         defb    "SEND",0
w_recv:         defb    "RECV",0
w_swap:         defb    "SWAP",0
w_swtags:       defb    " TMP/DHMINE.BIN TMP/DHPEER.BIN",0
w_put:          defb    "PUT",0
w_get:          defb    "GET",0
w_state:        defb    "STATE",0
w_stop:         defb    "STOP",0
w_netout:       defb    " TMP/NET.OUT",0
w_netin:        defb    " TMP/NET.IN",0
t_netout:       defb    "PI:TMP/NET.OUT",0
t_netin:        defb    "PI:TMP/NET.IN",0
