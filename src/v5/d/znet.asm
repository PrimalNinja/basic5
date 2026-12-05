;; znet.asm - ROM D: what's sent goes by the M4 (its TCP sockets; spinpoint.org/cpc/m4info.txt).
;; © 2026 Cyborg Unicorn Pty Ltd
;;
;; A command is bytes to port &FE00 (a count, the command's word, its data) and a kick at &FC00.
;; Its answer is in the M4's ROM: the word at &FF02 points at it (the answer's data from +3), the
;; word at &FF06 at the sockets' states (16 bytes each: status, last command, bytes waiting (2),
;; the caller's address (4)). That ROM is read by a routine in RAM (ZCODE).
;;
;; The two machines talk straight to each other on port NET_PORT: the one that sends (DATA WRITE,
;; KEY WRITE) calls, the one that receives (DATA READ, KEY READ) waits for the call and takes it
;; only from the address named. For KEY SWAP both give the same command: each waits a few seconds,
;; then calls, turn about, until they meet.
;; What's sent: chunks - a length byte (1 to 248) and that many bytes - then a 0 and the count of
;; all the bytes (3), which the receiver checks. The first byte is the kind: 'D' data, 'K' a key,
;; 'S' a swap's public values. A file sent is answered with 'A' when all of it is in.

NET_PORT        equ     6128
M4_DATA         equ     $fe00
M4_ACK          equ     $fc00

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
_m4_rd:
        ld      (zrd_ptr),hl
        ld      (zrd_ofs),bc
        ld      (zrd_dst),de
        ld      (zrd_cnt),a
        jp      zrd
;;=m4 info
;z_si = the socket's state (8 bytes); A = its status: 0 idle, 1 calling, 2 sending, 3 the other
;end has closed, 4 waiting for a call, 240 up an error. BC DE HL changed.
m4_info:
        ld      a,(z_sock)
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        ld      c,a
        ld      b,0
        ld      de,z_si
        ld      a,8
        ld      hl,$ff06
        call    _m4_rd
        ld      a,(z_si)
        ret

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
;;=addr cmd
;A = &32 connect (C = &FF: to z_ip) or &38 bind (C = 0: any address): sent, with the port.
;The address goes its last number first.
addr_cmd:
        ld      hl,ZBUF
        ld      (hl),9
        inc     hl
        ld      (hl),a
        inc     hl
        ld      (hl),$43
        inc     hl
        ld      a,(z_sock)
        ld      (hl),a
        inc     hl
        ld      de,z_ip+3
        ld      b,4
_adc_byte:
        ld      a,(de)
        and     c
        ld      (hl),a
        inc     hl
        dec     de
        djnz    _adc_byte
        ld      a,(z_port)
        ld      (hl),a
        inc     hl
        ld      a,(z_port+1)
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
;;=net hang up
;The other end closes first (2 seconds are given for it), then ours.
net_hang_up:
        ld      b,100
_nhu_wait:
        push    bc
        call    MC_WAIT_FLYBACK
        call    m4_info
        pop     bc
        cp      3
        jr      z,net_close
        djnz    _nhu_wait
        jr      net_close

;;=net try
;One call to z_ip: Z if it's through.
net_try:
        ld      a,$32
        ld      c,$ff
        call    addr_cmd
        call    m4_r1
        or      a
        ret     nz
_nt_wait:
        call    z_esc
        call    m4_info
        cp      1
        jr      z,_nt_wait
        or      a
        ret
;;=net dial
;Calls z_ip until it's through (twice a second; Escape stops it).
net_dial:
        call    net_try
        ret     z
        call    net_close
        ld      b,25
        call    z_pause
        call    net_socket
        jr      net_dial
;;=net listen
;Waits for a call: Z when one is through (z_si: the caller's address); NZ after z_wait frames
;(0: no limit).
net_listen:
        ld      a,$38
        ld      c,0
        call    addr_cmd
        call    m4_r1
        or      a
        jp      nz,net_fail
        ld      a,$39
        call    sock_cmd
        call    m4_r1
        or      a
        jp      nz,net_fail
        ld      a,$3a
        call    sock_cmd
        call    m4_r1
        or      a
        jp      nz,net_fail
_nl_wait:
        call    z_esc
        call    MC_WAIT_FLYBACK
        call    m4_info
        or      a
        ret     z
        cp      4
        jp      nz,net_fail
        ld      hl,(z_wait)
        ld      a,h
        or      l
        jr      z,_nl_wait
        dec     hl
        ld      (z_wait),hl
        ld      a,h
        or      l
        jr      nz,_nl_wait
        inc     a                       ;NZ: time's up
        ret
;;=net answer
;Waits for a call from z_ip (any other caller is hung up on; Escape stops it).
net_answer:
        ld      hl,0
        ld      (z_wait),hl
        call    net_listen
        call    peer_ok
        ret     z
        call    net_close
        call    net_socket
        jr      net_answer
;;=swap link
;KEY SWAP: both ends do this - wait for the other's call for 2 to 4.5 seconds, then call it,
;turn about, until they meet.
swap_link:
        ld      a,r
        and     $7f
        add     a,100
        ld      l,a
        ld      h,0
        ld      (z_wait),hl
        call    net_listen
        jr      nz,_swl_call
        call    peer_ok
        ret     z
        jr      _swl_again
_swl_call:
        call    net_close
        call    net_socket
        call    net_try
        ret     z
_swl_again:
        call    net_close
        call    net_socket
        jr      swap_link
;;=peer ok
;Z if the caller (z_si + 4) is z_ip - in either byte order - or the M4 gave no address.
peer_ok:
        ld      hl,(z_si+4)
        ld      de,(z_si+6)
        ld      a,h
        or      l
        or      d
        or      e
        ret     z
        ld      hl,z_si+4
        ld      de,z_ip
        ld      b,4
_pok_same:
        ld      a,(de)
        cp      (hl)
        jr      nz,_pok_rev
        inc     hl
        inc     de
        djnz    _pok_same
        ret
_pok_rev:
        ld      hl,z_si+4
        ld      de,z_ip+3
        ld      b,4
_pok_back:
        ld      a,(de)
        cp      (hl)
        ret     nz
        inc     hl
        dec     de
        djnz    _pok_back
        ret

;;========================================================================== sending
;;=tx start / tx raw
;Chunks (a length byte each, the end marked), or the bytes as they are (to a queue's server).
tx_raw:
        ld      hl,z_flag
        set     4,(hl)
        jr      _txs_zero
tx_start:
        ld      hl,z_flag
        res     4,(hl)
_txs_zero:
        xor     a
        ld      (z_n),a
;(the count of what's moved: none)
tot_zero:
        ld      hl,0
        ld      (z_tot),hl
        ld      (z_tot+2),a
        ret
;;=tx byte
;A sent (when its chunk is full). BC DE HL kept.
tx_byte:
        push    hl
        push    de
        ld      e,a
        ld      a,(z_n)
        add     a,low (ZBUF + 7)
        ld      l,a
        ld      a,high (ZBUF + 7)
        adc     a,0
        ld      h,a
        ld      (hl),e
        call    tot_inc
        ld      hl,z_n
        inc     (hl)
        ld      a,(hl)
        cp      248
        call    nc,tx_flush
        pop     de
        pop     hl
        ret
tot_inc:
        ld      hl,z_tot
        inc     (hl)
        ret     nz
        inc     hl
        inc     (hl)
        ret     nz
        inc     hl
        inc     (hl)
        ret
;;=tx flush
;The chunk filled so far sent (if there's anything in it). BC DE HL kept.
tx_flush:
        ld      a,(z_n)
        or      a
        ret     z
        push    bc
        ld      c,a
        call    tx_send
        pop     bc
        ret
;;=tx end
;The last chunk, then the end: a 0 and the count.
tx_end:
        call    tx_flush
        ld      hl,(z_tot)
        ld      (ZBUF+7),hl
        ld      a,(z_tot+2)
        ld      (ZBUF+9),a
        xor     a
        ld      c,3
;(A = the chunk's length byte, C = the bytes after it at ZBUF + 7: sent; waits until it's gone.
;Raw: no length byte - the command starts a byte further on. BC DE HL kept)
tx_send:
        push    de
        push    hl
        push    bc
        ld      hl,z_flag
        bit     4,(hl)
        ld      hl,ZBUF+6
        jr      nz,_txs_raw
        ld      (hl),a
        dec     hl
        ld      (hl),0
        dec     hl
        ld      a,c
        inc     a
        ld      (hl),a                  ;the bytes to send: the length byte and C more
        dec     hl
        ld      a,c
        add     a,6
        jr      _txs_head
_txs_raw:
        ld      (hl),0
        dec     hl
        ld      (hl),c                  ;the bytes to send: C
        dec     hl
        ld      a,c
        add     a,5
_txs_head:                              ;HL at the socket's place, A = the command's count
        push    af
        ld      a,(z_sock)
        ld      (hl),a
        dec     hl
        ld      (hl),$43
        dec     hl
        ld      (hl),$34                ;C_NETSEND
        dec     hl
        pop     af
        ld      (hl),a
        xor     a
        ld      (z_n),a
        call    m4_cmd
        call    m4_r1
        or      a
        jp      nz,net_lost
_txs_wait:
        call    z_esc
        call    m4_info
        cp      2
        jr      z,_txs_wait
        cp      240
        jp      nc,net_lost
        pop     bc
        pop     hl
        pop     de
        ret
;;=send file
;The file open for reading (f_open_named: before the call is made, so a file that isn't there
;is said at once) is sent - the kind, its bytes, the end.
send_file:
        call    tx_start
        ld      a,(z_kind)
        call    tx_byte
_sf_byte:
        call    in_byte
        jr      nc,_sf_end
        call    tx_byte
        jr      _sf_byte
_sf_end:
        call    f_close_in
        jr      tx_end
;;=send ack
;'A': all of it is in.
send_ack:
        call    tx_start
        ld      a,'A'
        call    tx_byte
        jp      tx_end

;;========================================================================== receiving
;;=rx start
rx_start:
        xor     a
        ld      (rx_left),a
        ld      (ck_left),a
        jp      tot_zero
;;=rx byte
;The connection's next byte in A (waits for it; "Connection lost" if the other end has gone).
;BC DE HL kept.
rx_byte:
        call    rx_get
        ret     c
        jp      net_lost
;;=rx get
;As rx_byte: C and A; NC if the other end has closed and nothing is left.
rx_get:
        push    hl
        ld      a,(rx_left)
        or      a
        jr      nz,_rxg_have
        call    rx_fill
        jr      c,_rxg_have
        pop     hl
        ret
_rxg_have:
        ld      hl,rx_left
        dec     (hl)
        ld      a,(rx_pos)
        inc     a
        ld      (rx_pos),a
        add     a,low (ZBUF - 1)
        ld      l,a
        ld      a,high (ZBUF - 1)
        adc     a,0
        ld      h,a
        ld      a,(hl)
        pop     hl
        scf
        ret
;(up to 250 waiting bytes from the M4 into ZBUF: rx_pos, rx_left; C. NC: the other end has closed)
rx_fill:
        push    bc
        push    de
_rxf_wait:
        call    z_esc
        call    m4_info
        ld      hl,(z_si+2)
        ld      a,h
        or      l
        jr      nz,_rxf_get
        ld      a,(z_si)
        cp      240
        jp      nc,net_lost
        cp      3
        jr      nz,_rxf_wait
        pop     de
        pop     bc
        or      a                       ;(NC)
        ret
_rxf_get:
        ld      a,h
        or      a
        jr      nz,_rxf_cap
        ld      a,l
        cp      251
        jr      c,_rxf_n
_rxf_cap:
        ld      a,250
_rxf_n:
        ld      hl,ZBUF+5
        ld      (hl),0
        dec     hl
        ld      (hl),a                  ;how many are wanted
        dec     hl
        ld      a,(z_sock)
        ld      (hl),a
        dec     hl
        ld      (hl),$43
        dec     hl
        ld      (hl),$35                ;C_NETRECV
        dec     hl
        ld      (hl),5
        call    m4_cmd
        call    m4_r1
        or      a
        jp      nz,net_lost
        ld      bc,4
        ld      de,z_t
        ld      a,2
        call    m4_resp                 ;how many came
        ld      a,(z_t)
        or      a
        jr      z,_rxf_wait
        ld      (rx_left),a
        ld      bc,6
        ld      de,ZBUF
        call    m4_resp
        xor     a
        ld      (rx_pos),a
        pop     de
        pop     bc
        scf
        ret
;;=rx data
;The next byte of what's sent: C and A. NC at its end (the count checked). BC DE HL kept.
rx_data:
        ld      a,(ck_left)
        or      a
        jr      nz,_rxd_in
        call    rx_byte                 ;a chunk's length
        or      a
        jr      z,_rxd_end
        ld      (ck_left),a
_rxd_in:
        push    hl
        ld      hl,ck_left
        dec     (hl)
        call    tot_inc
        pop     hl
        call    rx_byte
        scf
        ret
_rxd_end:
        push    hl
        ld      hl,z_tot
        call    rx_byte
        cp      (hl)
        jp      nz,net_lost
        inc     hl
        call    rx_byte
        cp      (hl)
        jp      nz,net_lost
        inc     hl
        call    rx_byte
        cp      (hl)
        jp      nz,net_lost
        pop     hl
        or      a
        ret
;;=recv file
;B, HL = a file's name: what's sent goes into it (the kind must be ours).
recv_file:
        push    hl
        push    bc
        call    rx_start
        call    rx_data
        jr      nc,_rf_bad
        ld      hl,z_kind
        cp      (hl)
        jr      nz,_rf_bad
        pop     bc
        pop     hl
        call    f_open_out
_rf_byte:
        call    rx_data
        jp      nc,f_close_out
        call    out_byte
        jr      _rf_byte
_rf_bad:
        ld      a,M_KIND
        jp      z_error
;;=wait ack
;The receiver's 'A'.
wait_ack:
        call    rx_start
        call    rx_data
        jp      nc,net_lost
        cp      'A'
        jp      nz,net_lost
        call    rx_data
        jp      c,net_lost
        ret

;;========================================================================== ZOSCII MQ
;; A queue's server is a web page (the address: a.b.c.d[:port][/path]). As the C# client does it:
;;   publish: POST, multipart/form-data: action=publish, q=the queue, r=days kept (4 digits),
;;            msg=the bytes (a file part). The answer: JSON with "error":"" when it's taken.
;;   fetch:   POST, form-urlencoded: action=fetch&q=the queue&after=the pointer. The answer: the
;;            next message's bytes, its name in Content-Disposition's filename="..." - which is
;;            the new pointer; no such header: nothing new.
;; The pointer (the last message read) is kept by the reader, a file a queue on the current
;; drive: the queue name's first 8 letters and digits, .MQP. A message is the file's bytes as
;; they are - what any other ZOSCII MQ client publishes or fetches.

;;=mq put
;DATA WRITE with a queue: the open file published. (The stack: the text pointer.)
mq_put:
        call    f_count
        call    net_try
        jp      nz,net_fail
        call    tx_raw
        call    mq_head
        ld      de,h_mpart
        call    tx_text
        call    q_len                   ;the body's length: its fixed text, the queue's name, the file
        add     a,low MQ_FIXED
        ld      l,a
        ld      a,high MQ_FIXED
        adc     a,0
        ld      h,a
        ld      de,(z_cnt)
        add     hl,de
        ld      a,(z_cnt+2)
        adc     a,0
        ld      c,a
        call    tx_dec24
        ld      de,h_body1
        call    tx_text
        call    tx_queue
        ld      de,h_body2
        call    tx_text
_mqp_byte:
        call    in_byte
        jr      nc,_mqp_end
        call    tx_byte
        jr      _mqp_byte
_mqp_end:
        call    f_close_in
        ld      de,h_body3
        call    tx_text
        call    tx_flush
        call    rx_start
        call    http_head
;the answer's body: "error":"" is yes; "error":"why" is the error
        ld      c,0                     ;how much of the pattern has matched
_mqp_scan:
        call    rx_get
        jr      nc,_mqp_refused
        ld      b,a
        ld      a,c
        add     a,low h_error
        ld      l,a
        ld      a,high h_error
        adc     a,0
        ld      h,a
        ld      a,(hl)
        cp      b
        jr      z,_mqp_hit
        ld      c,0
        ld      a,b
        cp      '"'
        jr      nz,_mqp_scan
        inc     c
        jr      _mqp_scan
_mqp_hit:
        inc     c
        ld      a,c
        cp      h_error_end - h_error
        jr      nz,_mqp_scan
_mqp_open:
        call    rx_get                  ;(spaces), the opening quote
        jr      nc,_mqp_refused
        cp      '"'
        jr      nz,_mqp_open
        ld      hl,FILE_OUT_BUF         ;its text (nothing: taken)
        ld      b,39
_mqp_text:
        call    rx_get
        jr      nc,_mqp_got
        cp      '"'
        jr      z,_mqp_got
        ld      (hl),a
        inc     hl
        djnz    _mqp_text
_mqp_got:
        ld      (hl),0
        ld      a,(FILE_OUT_BUF)
        or      a
        ld      hl,FILE_OUT_BUF
        jp      nz,z_error_hl
        call    net_close
        pop     hl
        ret
_mqp_refused:
        ld      a,M_MQ
        jp      z_error

;;=mq get
;DATA READ with a queue: the next message after the pointer into the file; the pointer moved on.
mq_get:
        call    ptr_load
        call    net_try
        jp      nz,net_fail
        call    tx_raw
        call    mq_head
        ld      de,h_form
        call    tx_text
        call    q_len
        add     a,(h_after_end - h_after) + (h_fq_end - h_fq)
        ld      l,a
        ld      h,0
        ld      a,(z_plen)
        ld      e,a
        ld      d,h
        add     hl,de
        ld      c,d
        call    tx_dec24
        ld      de,h_fetch
        call    tx_text
        call    tx_queue
        ld      de,h_after
        call    tx_text
        ld      a,(z_plen)
        or      a
        jr      z,_mqg_sent
        ld      b,a
        ld      hl,FILE_OUT_BUF
_mqg_ptr:
        ld      a,(hl)
        inc     hl
        call    tx_byte
        djnz    _mqg_ptr
_mqg_sent:
        call    tx_flush
        call    rx_start
        call    http_head
        ld      a,(z_nlen)
        or      a
        ld      a,M_EMPTY
        jp      z,z_error
        call    name_user
        call    f_open_out
_mqg_byte:
        call    rx_get
        jr      nc,_mqg_end
        call    out_byte
        jr      _mqg_byte
_mqg_end:
        call    f_close_out
        call    net_close
        call    name_ptr                ;the pointer's file: the new one
        call    f_open_out
        ld      a,(z_nlen)
        ld      b,a
        ld      hl,FILE_IN_BUF
_mqg_save:
        ld      a,(hl)
        inc     hl
        call    out_byte
        djnz    _mqg_save
        call    f_close_out
        pop     hl
        ret

;;=mq head
;"POST path HTTP/1.0", "Host: address".
mq_head:
        ld      de,h_post
        call    tx_text
        ld      c,'/'                   ;the address from its first / (none: /)
        call    addr_part
        ld      de,h_host
        call    tx_text
        ld      c,0                     ;the address up to its first /
        call    addr_part
        ret
;(C = 0: the address's text before its first '/' sent; C = '/': from it on, a '/' if there's none)
addr_part:
        push    bc
        ld      hl,(z_ipp)
        call    eval_str
        pop     bc
        ld      hl,(fac+1)
        ld      a,(fac)
        ld      b,a
_adp_char:
        ld      a,(hl)
        cp      '/'
        jr      z,_adp_slash
        ld      a,c
        or      a
        ld      a,(hl)
        call    z,tx_byte
        inc     hl
        djnz    _adp_char
        ld      a,c
        or      a
        ret     z
        jp      tx_byte                 ;(no path: "/")
_adp_slash:
        ld      a,c
        or      a
        ret     z
_adp_rest:
        ld      a,(hl)
        inc     hl
        call    tx_byte
        djnz    _adp_rest
        ret
;;=q len / tx queue
;The queue's name: A = its length / it's sent.
q_len:
        ld      hl,(z_qp)
        call    eval_str
        ld      a,(fac)
        ret
tx_queue:
        call    q_len
        ld      b,a
        ld      hl,(fac+1)
_txq_char:
        ld      a,(hl)
        inc     hl
        call    tx_byte
        djnz    _txq_char
        ret
;;=tx text
;DE = text (0-ended): sent.
tx_text:
        ld      a,(de)
        or      a
        ret     z
        call    tx_byte
        inc     de
        jr      tx_text
;;=tx dec24
;C:HL (a number) sent, in decimal.
tx_dec24:
        xor     a
        ld      (z_t),a                 ;no digit yet
        ld      de,_td_tens
_td_digit:
        ld      a,(de)
        or      a
        jr      z,_td_units
        ld      b,'0' - 1
_td_sub:                                ;C:HL less the three bytes at DE, until it won't go
        inc     b
        push    de
        ld      a,(de)
        ld      ixl,a
        inc     de
        ld      a,(de)
        ld      ixh,a
        inc     de
        ld      a,(de)                  ;A:IX = the ten
        push    ix
        pop     de
        or      a
        sbc     hl,de
        ld      d,a
        ld      a,c
        sbc     a,d
        ld      c,a
        pop     de
        jr      nc,_td_sub
        push    de                      ;too far: one back
        ld      a,(de)
        ld      ixl,a
        inc     de
        ld      a,(de)
        ld      ixh,a
        inc     de
        ld      a,(de)
        push    ix
        pop     de
        add     hl,de
        adc     a,c
        ld      c,a
        pop     de
        ld      a,b
        cp      '0'
        jr      nz,_td_out
        ld      a,(z_t)
        or      a
        jr      z,_td_next              ;(a leading 0)
        ld      a,b
_td_out:
        call    tx_byte
        ld      a,1
        ld      (z_t),a
_td_next:
        inc     de
        inc     de
        inc     de
        jr      _td_digit
_td_units:
        ld      a,l
        add     a,'0'
        jp      tx_byte
_td_tens:
        defb    $80,$96,$98             ;10000000
        defb    $40,$42,$0f             ;1000000
        defb    $a0,$86,$01             ;100000
        defb    $10,$27,$00             ;10000
        defb    $e8,$03,$00             ;1000
        defb    $64,$00,$00             ;100
        defb    $0a,$00,$00             ;10
        defb    0

;;=http head
;The answer's first line (its code must be 2xx: "The queue refused it" if not) and its headers,
;to the empty line. A Content-Disposition's filename="..." is kept: FILE_IN_BUF, z_nlen (0: none).
http_head:
        xor     a
        ld      (z_nlen),a
_hh_sp:
        call    rx_byte                 ;"HTTP/1.x 2.."
        cp      ' '
        jr      nz,_hh_sp
        call    rx_byte
        cp      '2'
        ld      a,M_MQ
        jp      nz,z_error
        ld      b,3                     ;the state: 3 the line is passed over
_hh_char:
        call    rx_byte
        cp      13
        jr      z,_hh_char
        cp      10
        jr      nz,_hh_in
        ld      a,b
        or      a
        ret     z                       ;(an empty line: the headers' end)
        ld      bc,0                    ;a new line: state 0 (nothing on it yet), no match yet
        jr      _hh_char
_hh_in:
        ld      e,a
        ld      a,b
        or      a
        jr      nz,_hh_st1
        inc     b                       ;state 1: is it Content-Disposition?
_hh_st1:
        ld      a,b
        dec     a
        jr      nz,_hh_st2
        ld      hl,h_cdisp
        call    _hh_match
        jr      nz,_hh_pass             ;(not that header)
        ld      a,c
        cp      h_cdisp_end - h_cdisp
        jr      nz,_hh_char
        ld      bc,$0200                ;state 2: its filename="
        jr      _hh_char
_hh_st2:
        dec     a
        jr      nz,_hh_st4
        ld      hl,h_fname
        call    _hh_match
        jr      nz,_hh_again
        ld      a,c
        cp      h_fname_end - h_fname
        jr      nz,_hh_char
        ld      b,4                     ;state 4: the name, to its closing quote
        jr      _hh_char
_hh_again:
        ld      c,0
        jr      _hh_char
_hh_st4:
        dec     a
        dec     a
        jr      nz,_hh_char             ;(state 3: passed over)
        ld      a,e
        cp      '"'
        jr      z,_hh_pass
        ld      a,(z_nlen)
        cp      255
        jr      z,_hh_char
        inc     a
        ld      (z_nlen),a
        add     a,low (FILE_IN_BUF - 1)
        ld      l,a
        ld      a,high (FILE_IN_BUF - 1)
        adc     a,0
        ld      h,a
        ld      (hl),e
        jr      _hh_char
_hh_pass:
        ld      b,3
        jr      _hh_char
;(E = a character, HL = a pattern in small letters, C = how far it has matched: Z and C moved on
;if E - a capital taken as its small letter - is the next; NZ if not)
_hh_match:
        ld      a,c
        add     a,l
        ld      l,a
        jr      nc,_hhm_at
        inc     h
_hhm_at:
        ld      a,e
        cp      'A'
        jr      c,_hhm_cp
        cp      'Z'+1
        jr      nc,_hhm_cp
        or      $20
_hhm_cp:
        cp      (hl)
        ret     nz
        inc     c
        cp      a                       ;(Z)
        ret

;;=f count
;The open file's length into z_cnt: as the Pi said, or counted - read through, and opened again.
f_count:
        ld      a,(z_flag)
        bit     2,a
        ret     nz
        call    tot_zero
_fc_byte:
        call    in_byte
        jr      nc,_fc_end
        call    tot_inc
        jr      _fc_byte
_fc_end:
        call    f_close_in
        ld      hl,(z_tot)
        push    hl
        ld      a,(z_tot+2)
        push    af
        call    name_user
        call    f_open_in
        pop     af
        ld      (z_cnt+2),a
        pop     hl
        ld      (z_cnt),hl
        ld      hl,z_flag
        set     2,(hl)
        ret

;;=name ptr
;The queue's pointer file: B, HL = its name (the queue name's first 8 letters and digits, .MQP).
name_ptr:
        call    q_len
        ld      c,a
        ld      hl,(fac+1)
        ld      de,FNAME_BUF
        ld      b,0
_np_char:
        ld      a,(hl)
        inc     hl
        cp      '0'
        jr      c,_np_next
        cp      '9'+1
        jr      c,_np_put
        and     $df
        cp      'A'
        jr      c,_np_next
        cp      'Z'+1
        jr      nc,_np_next
_np_put:
        ld      (de),a
        inc     de
        inc     b
        ld      a,b
        cp      8
        jr      z,_np_ext
_np_next:
        dec     c
        jr      nz,_np_char
        ld      a,b
        or      a
        jp      z,improper
_np_ext:
        ld      hl,_np_mqp
        ld      a,b
        ld      bc,4
        ldir
        add     a,4
        ld      b,a
        ld      hl,FNAME_BUF
        ret
_np_mqp:
        defb    ".MQP"
;;=ptr load
;The queue's pointer (the last message read) from its file into FILE_OUT_BUF: z_plen (no file
;yet: 0). The disc ROM's "not found" isn't shown (the screen is off while it looks).
ptr_load:
        xor     a
        ld      (z_plen),a
        call    name_ptr
        push    hl
        push    bc
        call    TXT_VDU_DISABLE         ;(nothing shown while it's looked for)
        pop     bc
        pop     hl
        ld      de,FILE_IN_BUF
        call    CAS_IN_OPEN
        call    sel_back
        push    af
        call    TXT_VDU_ENABLE
        pop     af
        ret     nc
        ld      hl,z_flag
        set     0,(hl)
        res     2,(hl)
        ld      hl,FILE_OUT_BUF
_ptl_byte:
        call    in_byte
        jr      nc,_ptl_end
        cp      ' '+1
        jr      c,_ptl_end              ;(its end: a disc's last record is padded after it)
        ld      (hl),a
        inc     hl
        ld      a,(z_plen)
        inc     a
        ld      (z_plen),a
        cp      255
        jr      nz,_ptl_byte
_ptl_end:
        jp      f_close_in

h_post:         defb    "POST ",0
h_host:         defb    " HTTP/1.0",13,10,"Host: ",0
h_mpart:        defb    13,10,"Content-Type: multipart/form-data; boundary=----ZosciiB5cpc6128x",13,10
                defb    "Content-Length: ",0
h_body1:        defb    13,10,13,10
h_b1:           defb    "------ZosciiB5cpc6128x",13,10,"Content-Disposition: form-data; name=",'"',"action",'"',13,10,13,10
                defb    "publish",13,10
                defb    "------ZosciiB5cpc6128x",13,10,"Content-Disposition: form-data; name=",'"',"q",'"',13,10,13,10
h_b1_end:       defb    0
h_body2:        defb    13,10,"------ZosciiB5cpc6128x",13,10,"Content-Disposition: form-data; name=",'"',"r",'"',13,10,13,10
                defb    "0007",13,10
                defb    "------ZosciiB5cpc6128x",13,10,"Content-Disposition: form-data; name=",'"',"msg",'"'
                defb    "; filename=",'"',"msg.bin",'"',13,10,"Content-Type: application/octet-stream",13,10,13,10
h_b2_end:       defb    0
h_body3:        defb    13,10,"------ZosciiB5cpc6128x--",13,10
h_b3_end:       defb    0
MQ_FIXED        equ     (h_b1_end - h_b1) + (h_b2_end - h_body2) + (h_b3_end - h_body3)
h_form:         defb    13,10,"Content-Type: application/x-www-form-urlencoded",13,10,"Content-Length: ",0
h_fetch:        defb    13,10,13,10
h_fq:           defb    "action=fetch&q="
h_fq_end:       defb    0
h_after:        defb    "&after="
h_after_end:    defb    0
h_error:        defb    '"',"error",'"',":"
h_error_end:
h_cdisp:        defb    "content-disposition:"
h_cdisp_end:
h_fname:        defb    "filename=",'"'
h_fname_end:
