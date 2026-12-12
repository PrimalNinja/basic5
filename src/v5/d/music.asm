;; music.asm - MUSIC PLAY "R:name": a tune or a sample from the data memory, played by ROM D
;; for BASIC5X.MUSIC (src/x/music.asm; it far-calls x_music at &C01F). tools/mkmusic.js makes
;; the files from a .MID or a .WAV; DATA LOAD puts one in the data memory.
;;
;; A tune:   "B5M", 1, 0, 0, then records: wait (2 bytes: 300ths of a second since the record
;;           before), n, n MIDI bytes. Sent to Willy's MIDI (&FEAC, &FEAD), a LambdaSpeak's
;;           serial out (&FBEE at 31,250 baud) or the Music Machine's 6850 (&F8EC-&F8EF). The
;;           program waits while it plays; ESC stops it (every note told to stop).
;; A sample: "B5S", 1, period (2 bytes: microseconds a sample), then 8-bit unsigned samples.
;;           Sent to the Music Machine's DAC (&F8F0), an Amdrum (&FFxx) or the CPC's own sound
;;           chip (channel B's volume). Interrupts are off from its start to its end, and no
;;           key is looked at: the processor has no time for either.
;;           With bit 6 of the device set (BASIC5X.SPEECH's SAY) the sound chip plays it on all  ; <--- NEW
;;           three channels, a sample every 128 microseconds whatever its period: each channel's ; <--- NEW
;;           volume for a sample comes from the caller's tables at &0800 (C's), &0900 (A's) and   ; <--- NEW
;;           &0A00 (B's), which are in the input file's buffer (File already open if one is).    ; <--- NEW
;;
;; While one plays, the output file's buffer is used (File already open if a file is being
;; written): a tune's record, or a sample's blocks (3 bytes each: what selects its page, and
;; where it is in the window).

MU_BUF          equ     FILE_OUT_BUF            ;a record's bytes (255); a sample's blocks
MU_MAXBLK       equ     640                     ;(a sample: 640K at most)
MU_V            equ     FILE_OUT_BUF+2024
MU_DEV          equ     MU_V                    ;the device (3-7), bit 7: over and over
MU_HDR          equ     MU_V+1                  ;the file's first 6 bytes
MU_LEN          equ     MU_V+7                  ;its length (3)...
MU_FIRST        equ     MU_V+10                 ;  ...and first block (as the entry has them)
MU_NEXT         equ     MU_V+12                 ;a tune: when the next record is due
MU_N            equ     MU_V+14                 ;a sample: blocks left
MU_LAST         equ     MU_V+16                 ;  bytes in the last block
MU_1ST          equ     MU_V+18                 ;  not 0: the first block is next
MU_DLY          equ     MU_V+19                 ;  the wait between samples
MU_AY           equ     MU_V+20                 ;  the sound chip's registers 7 and 9 before (three channels: 7, 8, 9, 10)  ; <--- CHANGED
MU_TAB3         equ     $09                     ;three channels: A's table's page (C's the page before, B's the one after)  ; <--- NEW

;;=x music
;A = the device (3 Willy's MIDI, 4 a LambdaSpeak's serial out, 5 the Music Machine, 6 an Amdrum,
;7 the CPC's sound chip; bit 7: a tune over and over), HL = a string's descriptor ("R:name").
x_music:
        ld      c,a
        ld      a,(file_out_open)
        or      a
        ld      a,E_OPEN
        jp      nz,error
        ld      a,(hl)
        ld      (fac),a
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      (fac+1),de
        ld      a,c
        ld      (MU_DEV),a
        ld      de,ROMA.DS_TAG
        call    ds_tag_fac
        call    _mu_start
        ld      a,(MU_DEV)
        and     7
        ld      c,a
        ld      a,(MU_HDR+2)
        cp      'S'
        jp      z,_mu_samp
        ld      a,c                     ;a tune: devices 3 to 5
        cp      6
        jp      nc,improper
        call    _mu_open
        ret     nc                      ;(no LambdaSpeak: nothing)
        call    KL_TIME_PLEASE
        ld      (MU_NEXT),hl
_mu_rec:
        call    ds_get
        jr      nc,_mu_tend
        ld      e,a
        call    ds_get
        jr      nc,_mu_tend
        ld      d,a
        call    ds_get
        jr      nc,_mu_tend
        ld      c,a
        or      a
        jr      z,_mu_got
        ld      b,a
        ld      hl,MU_BUF
_mu_rd:
        call    ds_get
        jr      nc,_mu_tend
        ld      (hl),a
        inc     hl
        djnz    _mu_rd
_mu_got:
        push    bc
        push    de
        call    sel_back
        pop     de
        pop     bc
        ld      hl,(MU_NEXT)
        add     hl,de
        ld      (MU_NEXT),hl
_mu_wait:
        push    bc
        ld      a,$42
        call    KM_TEST_KEY
        jr      nz,_mu_esc
        call    KL_TIME_PLEASE
        pop     bc
        ld      de,(MU_NEXT)
        or      a
        sbc     hl,de
        bit     7,h
        jr      nz,_mu_wait
        ld      a,c
        or      a
        jr      z,_mu_rec
        ld      b,c
        ld      hl,MU_BUF
_mu_out:
        ld      a,(hl)
        call    _mu_send
        inc     hl
        djnz    _mu_out
        jr      _mu_rec
_mu_tend:                               ;its end: again, or done
        call    sel_back
        ld      a,(MU_DEV)
        rla
        jp      nc,_mu_shut
        ld      a,$42
        call    KM_TEST_KEY
        jr      nz,_mu_esc2
        call    _mu_start
        jr      _mu_rec
_mu_esc:
        pop     bc
_mu_esc2:
        ld      b,16                    ;every channel: all notes off, all sound off
_mu_off:
        ld      c,123
        call    _mu_cc
        ld      c,120
        call    _mu_cc
        djnz    _mu_off
_mu_up:                                 ;(ESC let go, and none left waiting: the program goes on)
        ld      a,$42
        call    KM_TEST_KEY
        jr      nz,_mu_up
        call    flush_escape
        ld      a,(event_pending)       ;(and its Break event: taken here)
        and     $7f
        ld      (event_pending),a
        call    arm_break
;the device done with
_mu_shut:
        ld      a,(MU_DEV)
        and     7
        cp      4
        ret     nz
        ld      de,12000                ;(a LambdaSpeak: the last bytes out, then its serial mode left)
_mu_sd:
        dec     de
        ld      a,d
        or      e
        jr      nz,_mu_sd
        ld      a,$ff
        call    _mu_ls
        ld      a,20
        jp      _mu_ls
_mu_cc:                                 ;controller C = 0 on channel B-1
        ld      a,b
        dec     a
        or      $b0
        call    _mu_send
        ld      a,c
        call    _mu_send
        xor     a
        jp      _mu_send

;The file found and its first 6 bytes read (they must be a tune's or a sample's): reading is
;at its first record or sample. The window: the program's block.
_mu_start:
        ld      a,(ROMA.DS_DRV)
        call    ds_need
        ld      de,ROMA.DS_TAG
        call    ds_find_or_fail
        push    hl
        ld      de,ROMA.DE_LEN
        add     hl,de
        ld      de,MU_LEN
        ld      bc,5
        ldir
        pop     hl
        call    ds_read_start
        ld      hl,MU_HDR
        ld      b,6
_mu_hd:
        call    ds_get
        jr      nc,_mu_bad
        ld      (hl),a
        inc     hl
        djnz    _mu_hd
        call    sel_back
        ld      hl,(MU_HDR)
        ld      de,$3542                ;"B5"
        or      a
        sbc     hl,de
        jr      nz,_mu_bad2
        ld      hl,(MU_HDR+2)
        ld      a,h
        dec     a
        jr      nz,_mu_bad2
        ld      a,l
        cp      'M'
        ret     z
        cp      'S'
        ret     z
        jr      _mu_bad2
_mu_bad:
        call    sel_back
_mu_bad2:
        jp      improper

;The tune's device made ready. NC: a LambdaSpeak that doesn't answer.
_mu_open:
        ld      a,(MU_DEV)
        and     7
        cp      4
        jr      z,_mu_o_ls
        jr      nc,_mu_o_mm
        ld      bc,$fead                ;Willy: "UART mode", and its answer taken if one comes
        ld      a,$3f
        out     (c),a
        ld      de,2000
_mu_o_w:
        in      a,(c)
        bit     6,a
        jr      nz,_mu_o_ack
        dec     de
        ld      a,d
        or      e
        jr      nz,_mu_o_w
        scf
        ret
_mu_o_ack:
        dec     c
        in      a,(c)
        scf
        ret
_mu_o_mm:                               ;the Music Machine's 6850: reset, then 8 bits, no parity, 1 stop, clock / 16
        ld      bc,$f8ec
        ld      a,3
        out     (c),a
        ld      a,$15
        out     (c),a
        scf
        ret
_mu_o_ls:                               ;a LambdaSpeak: its serial mode, 31,250 baud, each byte sent as it comes
        ld      bc,$fbee
        ld      a,$f1
        out     (c),a
        ld      de,0
_mu_o_l:
        in      a,(c)
        cp      16
        jr      z,_mu_o_in
        dec     de
        ld      a,d
        or      e
        jr      nz,_mu_o_l
        ret                             ;(NC)
_mu_o_in:
        ld      a,$ff
        call    _mu_ls
        ld      a,30
        call    _mu_ls
        ld      a,6
        call    _mu_ls
        ld      a,$ff
        call    _mu_ls
        ld      a,16
        call    _mu_ls
        scf
        ret

;A = a byte to the tune's device. BC DE HL kept.
_mu_send:
        push    bc
        push    de
        ld      e,a
        ld      a,(MU_DEV)
        and     7
        cp      4
        jr      z,_mu_s_ls
        jr      nc,_mu_s_mm
        ld      bc,$fead                ;Willy: when it's ready (bit 7), or after a while anyway
        ld      d,0
_mu_s_w:
        in      a,(c)
        rla
        jr      c,_mu_s_wr
        dec     d
        jr      nz,_mu_s_w
_mu_s_wr:
        dec     c
        out     (c),e
        jr      _mu_s_x
_mu_s_mm:                               ;the 6850: when its send register is empty (bit 1)
        ld      bc,$f8ee
        ld      d,0
_mu_s_m:
        in      a,(c)
        bit     1,a
        jr      nz,_mu_s_mw
        dec     d
        jr      nz,_mu_s_m
_mu_s_mw:
        dec     c
        out     (c),e
        jr      _mu_s_x
_mu_s_ls:
        ld      a,e
        call    _mu_ls
_mu_s_x:
        pop     de
        pop     bc
        ret
;A to the LambdaSpeak, then its "ready" (16) waited for a short while. HL kept.
_mu_ls:
        push    bc
        push    de
        ld      bc,$fbee
        out     (c),a
        ld      de,2000
_mu_ls_w:
        in      a,(c)
        cp      16
        jr      z,_mu_ls_x
        dec     de
        ld      a,d
        or      e
        jr      nz,_mu_ls_w
_mu_ls_x:
        pop     de
        pop     bc
        ret

;;---------------------------------------------------------------------------- a sample
MU_DAC_US       equ     16                      ;microseconds a sample with no wait: the DACs' loop...
MU_AY_US        equ     34                      ;  ...and the sound chip's
_mu_samp:
        ld      a,(MU_DEV)              ; <--- NEW: three channels: the tables are in the input file's buffer
        bit     6,a                     ; <--- NEW
        jr      z,_mu_s_one             ; <--- NEW
        ld      a,(file_in_open)        ; <--- NEW
        or      a                       ; <--- NEW
        ld      a,E_OPEN                ; <--- NEW
        jp      nz,error                ; <--- NEW
_mu_s_one:                              ; <--- NEW
        ld      a,c                     ;devices 5 to 7, and the data drive only (R:)
        cp      5
        jp      c,improper
        ld      a,(ROMA.DS_DRV)
        dec     a
        jp      nz,improper
        ld      de,MU_DAC_US
        ld      a,c
        cp      7
        jr      nz,_mu_s_ovh
        ld      e,MU_AY_US
_mu_s_ovh:
        ld      hl,(MU_HDR+4)           ;the wait: (period - the loop's own time) / 4, 1 to 255
        or      a
        sbc     hl,de
        jr      nc,_mu_s_pos
        ld      hl,0
_mu_s_pos:
        srl     h
        rr      l
        srl     h
        rr      l
        ld      a,h
        or      a
        ld      a,l
        jr      z,_mu_s_fit
        ld      a,255
_mu_s_fit:
        or      a
        jr      nz,_mu_s_dly
        inc     a
_mu_s_dly:
        ld      (MU_DLY),a
        ld      hl,(MU_LEN)             ;length - 1: its top 14 bits + 1 the blocks, its low 10 + 1 the last block's bytes
        ld      a,(MU_LEN+2)
        ld      c,a
        ld      de,7
        or      a
        sbc     hl,de
        ld      a,c
        sbc     a,0
        ret     c                       ;(no samples in it)
        ld      de,6
        add     hl,de
        adc     a,0                     ;A HL = length - 1
        ld      c,a
        ld      a,h
        and     3
        ld      d,a
        ld      e,l
        inc     de
        ld      (MU_LAST),de
        ld      l,h
        ld      h,c
        srl     h
        rr      l
        srl     h
        rr      l
        inc     hl
        ld      (MU_N),hl
        ld      de,MU_MAXBLK+1
        or      a
        sbc     hl,de
        jp      nc,improper
        ld      a,1                     ;where each block is, while there's time
        ld      (MU_1ST),a
        ld      a,1
        call    ds_need
        ld      de,(MU_FIRST)
        ld      ix,MU_BUF
        ld      bc,(MU_N)
_mu_tb:
        push    bc
        call    ds_blk_addr
        push    hl
        call    rd_page_cfg
        pop     hl
        ld      (ix+0),b
        ld      (ix+1),c
        ld      (ix+2),h
        inc     ix
        inc     ix
        inc     ix
        ex      de,hl
        call    ds_fat
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        pop     bc
        dec     bc
        ld      a,b
        or      c
        jr      nz,_mu_tb
        di
        push    iy
        exx
        push    bc
        push    de
        push    hl
        exx
        ld      a,(MU_DLY)
        ld      iyl,a
        ld      a,(MU_DEV)
        and     7
        cp      7
        call    z,_mu_ay_on
        ld      ix,MU_BUF
_mu_blk:
        ld      b,(ix+0)
        ld      a,(ix+1)
        ld      c,BANK_LO
        out     (c),a
        ld      h,(ix+2)
        ld      l,0
        inc     ix
        inc     ix
        inc     ix
        ld      de,1024
        ld      bc,(MU_N)
        dec     bc
        ld      (MU_N),bc
        ld      a,b
        or      c
        jr      nz,_mu_full
        ld      de,(MU_LAST)
_mu_full:
        ld      a,(MU_1ST)
        or      a
        jr      z,_mu_go
        xor     a
        ld      (MU_1ST),a
        ld      l,6                     ;(past the file's first 6 bytes)
        ld      a,e
        sub     6
        ld      e,a
        jr      nc,_mu_go
        dec     d
_mu_go:
        ld      a,(MU_DEV)
        and     7
        cp      6
        jr      z,_mu_amd
        jp      nc,_mu_ayx              ; <--- CHANGED: was jr nc,_mu_ay (one channel or three)
        ld      bc,$f8f0                ;the Music Machine's DAC
        jr      _mu_dac
_mu_amd:
        ld      bc,$ff00                ;an Amdrum
_mu_dac:                                ;16 + 4 x the wait microseconds a sample
        ld      a,(hl)
        out     (c),a
        inc     hl
        ld      a,iyl
_mu_dw:
        dec     a
        jr      nz,_mu_dw
        dec     de
        ld      a,d
        or      e
        jr      nz,_mu_dac
        jr      _mu_bend
_mu_ay:                                 ;34 + 4 x the wait microseconds a sample
        ld      a,(hl)
        exx
        ld      l,a
        ld      a,(hl)                  ;(its volume)
        ld      b,$f4
        out     (c),a
        ld      b,$f6
        out     (c),d                   ;(written: register 9 is selected already)
        out     (c),e
        exx
        inc     hl
        ld      a,iyl
_mu_aw:
        dec     a
        jr      nz,_mu_aw
        dec     de
        ld      a,d
        or      e
        jr      nz,_mu_ay
_mu_bend:
        ld      bc,(MU_N)
        ld      a,b
        or      c
        jp      nz,_mu_blk
        ld      a,(MU_DEV)
        and     7
        cp      7
        call    z,_mu_ay_off
        exx
        pop     hl
        pop     de
        pop     bc
        exx
        pop     iy
        call    sel_back
        ei
        ret

;The sound chip: one channel, or (bit 6 of the device) three.                           ; <--- NEW (to _mu_ay3_off's end)
_mu_ayx:
        ld      a,(MU_DEV)
        bit     6,a
        jp      z,_mu_ay
_mu_ay3:                                ;128 microseconds a sample exactly
        ld      a,(hl)                  ;2
        exx                             ;1
        ld      l,a                     ;1
        inc     h                       ;1  B's volume (register 9)
        ld      b,$f4
        ld      a,9
        out     (c),a
        ld      b,$f6
        out     (c),c
        out     (c),e
        ld      b,$f4
        ld      a,(hl)
        out     (c),a
        ld      b,$f6
        out     (c),d
        out     (c),e                   ;36
        dec     h                       ;1  A's (register 8)
        ld      b,$f4
        ld      a,8
        out     (c),a
        ld      b,$f6
        out     (c),c
        out     (c),e
        ld      b,$f4
        ld      a,(hl)
        out     (c),a
        ld      b,$f6
        out     (c),d
        out     (c),e                   ;36
        dec     h                       ;1  C's (register 10)
        ld      b,$f4
        ld      a,10
        out     (c),a
        ld      b,$f6
        out     (c),c
        out     (c),e
        ld      b,$f4
        ld      a,(hl)
        out     (c),a
        ld      b,$f6
        out     (c),d
        out     (c),e                   ;36
        inc     h                       ;1  back to A's
        exx                             ;1
        inc     hl                      ;2
        nop                             ;1
        dec     de                      ;2
        ld      a,d                     ;1
        or      e                       ;1
        jr      nz,_mu_ay3              ;3: 128
        jp      _mu_bend
;Three channels: registers 7 to 10 kept, every tone and noise off; the other set as the loop wants it.
_mu_ay3_on:
        ld      hl,MU_AY
        ld      d,7
_mu_a3r:
        ld      a,d
        call    _mu_ay_rd
        ld      (hl),a
        inc     hl
        inc     d
        ld      a,d
        cp      11
        jr      nz,_mu_a3r
        ld      a,(MU_AY)
        or      $3f
        ld      e,a
        ld      a,7
        call    _mu_ay_wr
        exx
        ld      h,MU_TAB3
        ld      c,$c0
        ld      de,$8000
        exx
        ret
_mu_ay3_off:
        ld      hl,MU_AY+3
        ld      d,10
_mu_a3w:
        ld      e,(hl)
        ld      a,d
        call    _mu_ay_wr
        dec     hl
        dec     d
        ld      a,d
        cp      6
        jr      nz,_mu_a3w
        ret

;The sound chip as a DAC: channel B with no tone and no noise is its volume's level. Registers
;7 and 9 are read first and put back after.
_mu_ay_on:
        ld      a,(MU_DEV)              ; <--- NEW: three channels
        bit     6,a                     ; <--- NEW
        jr      nz,_mu_ay3_on           ; <--- NEW
        ld      a,7
        call    _mu_ay_rd
        ld      (MU_AY),a
        ld      a,9
        call    _mu_ay_rd
        ld      (MU_AY+1),a
        ld      a,(MU_AY)
        or      $12
        ld      e,a
        ld      a,7
        call    _mu_ay_wr
        ld      a,9                     ;register 9 selected for the loop
        call    _mu_ay_sel
        exx
        ld      h,high mu_aytab
        ld      de,$8000
        exx
        ret
_mu_ay_off:
        ld      a,(MU_DEV)              ; <--- NEW: three channels
        bit     6,a                     ; <--- NEW
        jr      nz,_mu_ay3_off          ; <--- NEW
        ld      a,(MU_AY+1)
        ld      e,a
        ld      a,9
        call    _mu_ay_wr
        ld      a,(MU_AY)
        ld      e,a
        ld      a,7
_mu_ay_wr:                              ;register A = E
        call    _mu_ay_sel
        ld      b,$f4
        out     (c),e
        ld      bc,$f680
        out     (c),c
        ld      c,0
        out     (c),c
        ret
_mu_ay_sel:
        ld      b,$f4
        out     (c),a
        ld      bc,$f6c0
        out     (c),c
        ld      c,0
        out     (c),c
        ret
_mu_ay_rd:                              ;A = register A's value
        call    _mu_ay_sel
        ld      bc,$f792                ;(port A reads)
        out     (c),c
        ld      bc,$f640
        out     (c),c
        ld      b,$f4
        in      a,(c)
        ld      bc,$f600
        out     (c),c
        ld      bc,$f782                ;(and writes again)
        out     (c),c
        ret

        align   256
mu_aytab:
        include "d/aytab.asm"
