;; snd.asm - (ROM D) SOUND USING: sound on the chips beyond the CPC's own.
;;
;;   SOUND USING n          the chip SOUND, SQ, ON SQ and RELEASE use: 0 the CPC's own (as BASIC 1.1),
;;                          1 and 2 a PlayCity's two (left, right), 3 a Speak&SID's SID. The channel
;;                          number is as BASIC 1.1's: 1, 2, 4 and their sums, +8 +16 +32 rendezvous,
;;                          +64 hold, +128 flush.
;;   SOUND USING a,b[,c[,d]] the chips listed are one run of plain channel numbers, three a chip
;;                          in the order given (1-3 on a, 4-6 on b...); +64 hold and +128 flush can
;;                          still be added. RELEASE 0 lets every held channel go at once.
;;
;; The CPC's own chip stays the firmware's. Chips 1 to 3 are played from here: a queue of four
;; sounds a channel, stepped 100 times a second (a fast ticker in RAM kicks an event in this
;; ROM every third time; it is only in the kernel's list while a sound is playing or waiting,
;; so it costs nothing otherwise), with the firmware's own ENV and ENT tables. A chip that isn't
;; fitted is ignored. The RAM is taken from the top of memory at start-up, for the chips found.
;;
;; Entries at fixed addresses (this ROM selected; a chip is 0-3, a channel 0-2):
;;   &C013 SND QUEUE    A = chip, C = channel, HL = a sound's 9 bytes as SOUND QUEUE's (the first
;;                      byte's bits 3-5 rendezvous, 6 hold, 7 flush). Carry: queued. NC: no room
;;   &C016 SND CHECK    A = chip, C = channel: A = its state as SOUND CHECK's
;;   &C019 SND RELEASE  A = chip, C = the channels (bit 0-2) to let go
;;   &C01C SND RESET    every queue on chips 1-3 emptied, the chips silent

sx_chip         equ     $b09c           ;the channel being worked on: its chip (1-3)...
sx_ch           equ     $b09d           ;  ...and number (0-2)
sx_t            equ     $b09e

;the header (at snd_base)
H_STUB          equ     0               ;the fast ticker's routine (13 bytes)
H_DIV           equ     13              ;  its count of 3
H_FT            equ     14              ;the fast ticker's block (9)
H_EV            equ     23              ;the 100-a-second event (7)
H_SY            equ     30              ;ON SQ's event (7)
H_FIRED         equ     37              ;ON SQ: the channels whose event has come (2)
H_CHIP          equ     39              ;chips 1-3: their three channels' address (0: not fitted) (6)
H_MIX           equ     45              ;chips 1-3: the mixer as last written (3)
H_SID           equ     48              ;1: the SID is switched on
H_BUSY          equ     49              ;1: a channel has a sound playing or waiting
H_SIZE          equ     50
;a channel
C_FLAGS         equ     0               ;bit 7: a sound is playing; bit 5: ON SQ is armed
C_QN            equ     1               ;sounds waiting (0-4)
C_QH            equ     2               ;the first one's place (0-3)
C_Q             equ     3               ;4 of 8 bytes: flags, envelopes, period (2), noise, volume, duration (2)
C_DUR           equ     35              ;the sound playing: ticks left (2)
C_REP           equ     37              ;  the envelope's runs left
C_DMODE         equ     38              ;  0 by time, 1 until the envelope ends, 2 by its runs
C_PER           equ     39              ;  tone period (2)
C_VOL           equ     41              ;  volume (bit 4: the chip's own envelope)
C_NOISE         equ     42
C_ENV           equ     43              ;  the envelope's address (0: none) (2)
C_ESEC          equ     45              ;  its sections left
C_EPTR          equ     46              ;  the next section (2)
C_ESTEP         equ     48              ;  steps left in this one
C_EWAIT         equ     49              ;  ticks to the next step
C_ENT           equ     50              ;  the tone envelope's address (0: none) (2)
C_TSEC          equ     52
C_TPTR          equ     53
C_TSTEP         equ     55
C_TWAIT         equ     56
C_POS           equ     57              ;ON SQ's line (3)
C_CHG           equ     60              ;1: the chip wants writing
CH_SIZE         equ     61
CHIP_SIZE       equ     3 * CH_SIZE

;;=snd init
;Start-up: HL = the top of memory. The chips are looked for and their RAM taken: HL = the new top.
snd_init:
        push    hl
        ld      bc,$fbde                ;a Speak&SID answers 0 or 1 here
        in      a,(c)
        cp      2
        ld      e,0
        jr      nc,_si_nosid
        ld      e,%00001000
_si_nosid:
        ld      bc,$fbee                ;another speech board (an SSA-1 answers at the PlayCity's
        in      a,(c)                   ;ports too): the PlayCity isn't written to to find it
        inc     a
        jr      z,_si_probe
        bit     3,e
        jr      nz,_si_probe
        dec     a                       ;what the speech board answered: the same byte at the PlayCity's
        ld      d,a                     ;port is the speech board again (an SSA-1 decodes only A10, A4
        ld      bc,$f882                ;and A0, and would speak whatever is written there): then there
        in      a,(c)                   ;is no PlayCity, and nothing is written. Anything else: the
        cp      d                       ;board decodes its own address, and the PlayCity is looked for
        jr      nz,_si_probe
        xor     a
        jr      _si_have
_si_probe:
        push    de
        call    pc_probe
        pop     de
_si_have:
        or      e
        ld      (snd_have),a
        pop     hl
        ret     z
        ld      e,a                     ;the room: the header and each chip's
        ld      bc,H_SIZE
        ld      d,3
_si_room:
        rr      e
        bit     0,e
        jr      z,_si_room_next
        push    hl
        ld      hl,CHIP_SIZE
        add     hl,bc
        ld      b,h
        ld      c,l
        pop     hl
_si_room_next:
        dec     d
        jr      nz,_si_room
        or      a
        sbc     hl,bc
        push    hl                      ;the new top
        inc     hl
        ld      (snd_base),hl
        ld      d,h                     ;all of it 0
        ld      e,l
        inc     de
        dec     bc
        ld      (hl),0
        ldir
        ld      hl,(snd_base)           ;the chips' addresses
        ld      de,H_SIZE
        add     hl,de
        ex      de,hl                   ;DE = the next chip's room
        ld      a,H_CHIP
        call    hdr
        ld      a,(snd_have)
        ld      c,a
        ld      b,3
_si_chips:
        rr      c
        bit     0,c
        jr      z,_si_chip_next
        ld      (hl),e
        inc     hl
        ld      (hl),d
        dec     hl
        push    hl
        ld      hl,CHIP_SIZE
        add     hl,de
        ex      de,hl
        pop     hl
_si_chip_next:
        inc     hl
        inc     hl
        djnz    _si_chips
        ld      hl,(snd_base)           ;the fast ticker's routine
        ex      de,hl
        ld      hl,_si_stub
        ld      bc,13
        ldir
        ld      hl,(snd_base)
        push    hl
        ld      de,H_DIV
        add     hl,de
        ld      (hl),3
        ex      de,hl
        pop     hl
        inc     hl                      ;(ld hl,div)
        ld      (hl),e
        inc     hl
        ld      (hl),d
        ld      a,H_EV
        call    hdr
        ex      de,hl
        ld      hl,(snd_base)
        ld      bc,8                    ;(ld hl,event)
        add     hl,bc
        ld      (hl),e
        inc     hl
        ld      (hl),d
        ex      de,hl                   ;the events
        call    KL_CURR_SELECTION
        ld      c,a
        push    bc
        ld      b,%10000000             ;asynchronous, in this ROM
        ld      de,sx_tick
        call    KL_INIT_EVENT
        ld      a,H_SY
        call    hdr
        pop     bc
        ld      b,%00001010             ;synchronous, as ON SQ's own
        ld      de,sx_sync
        call    KL_INIT_EVENT
        ld      a,H_FT + 2
        call    hdr
        ld      de,(snd_base)
        ld      bc,$8100                ;asynchronous, a near address
        call    KL_INIT_EVENT
        call    chips_reset             ;(the fast ticker goes on when the first sound is queued)
        pop     hl
        ret
_si_stub:                               ;(copied to RAM: the two addresses are put in)
        ld      hl,0
        dec     (hl)
        ret     nz
        ld      (hl),3
        ld      hl,0
        jp      KL_EVENT

;;=pc probe
;A = %110 if a PlayCity's CTC counts (its channel 2 started, read twice and stopped), else 0.
pc_probe:
        ld      bc,$f882
        ld      a,%00000111             ;a timer, /16, a constant follows
        out     (c),a
        xor     a
        out     (c),a
        in      e,(c)
        nop                             ;(it counts every 16 clocks: a few go by)
        nop
        nop
        nop
        nop
        nop
        in      d,(c)
        ld      a,%00000011             ;stopped
        out     (c),a
        ld      a,d
        sub     e
        ret     z
        ld      a,%00000110
        ret

;;=hdr
;HL = the header's byte A.
hdr:
        ld      hl,(snd_base)
        add     a,l
        ld      l,a
        ret     nc
        inc     h
        ret

;;=ch ptr
;A = a chip (1-3), C = a channel (0-2): IX = the channel, and sx_chip / sx_ch set. Z: the chip isn't fitted.
ch_ptr:
        ld      (sx_chip),a
        push    hl
        push    de
        push    af
        ld      a,c
        ld      (sx_ch),a
        ld      hl,(snd_base)
        ld      a,h
        or      l
        jr      z,_cp_none
        pop     af
        push    af
        add     a,a
        add     a,H_CHIP - 2
        call    hdr
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      a,d
        or      e
        jr      z,_cp_none
        push    de
        pop     ix
        ld      a,c
        or      a
        jr      z,_cp_got
        ld      de,CH_SIZE
_cp_add:
        add     ix,de
        dec     a
        jr      nz,_cp_add
_cp_got:
        pop     af
        pop     de
        pop     hl
        or      a                       ;(NZ: a chip is 1-3)
        ret
_cp_none:
        pop     af
        pop     de
        pop     hl
        cp      a
        ret

;;=chips reset
;The chips made ready and silent: the PlayCity's clock as the CPC's (1MHz), every register 0, mixers off.
chips_reset:
        ld      a,(snd_have)
        and     %00000110
        jr      z,_cr_sid
        ld      bc,$f880
        ld      a,$7f                   ;the clock's generator...
        out     (c),a
        ld      a,1                     ;...at the CPC's rate
        out     (c),a
        ld      a,1
        call    _cr_ay
        ld      a,2
        call    _cr_ay
_cr_sid:
        ld      a,H_SID
        call    hdr
        ld      a,(hl)
        or      a
        ret     z
        jp      sid_clear
_cr_ay:
        ld      (sx_chip),a
        add     a,H_MIX - 1
        call    hdr
        ld      (hl),$3f
        ld      e,13
_cr_ay_reg:
        ld      a,e
        ld      c,0
        cp      7
        jr      nz,_cr_ay_put
        ld      c,$3f
_cr_ay_put:
        call    ay_put
        dec     e
        jp      p,_cr_ay_reg
        ret

;;=ay put
;Register A of the PlayCity chip sx_chip (1 left, 2 right) = C. DE, HL kept.
ay_put:
        push    de
        ld      e,c
        ld      d,a
        ld      a,(sx_chip)
        dec     a
        ld      c,$88
        jr      z,_ap_go
        ld      c,$84
_ap_go:
        ld      b,$f9
        out     (c),d
        dec     b
        out     (c),e
        pop     de
        ret

;;=sid on
;The Speak&SID's SID switched on (255, 4), its registers cleared and its volume full.
sid_on:
        ld      a,(snd_have)
        bit     3,a
        ret     z
        ld      a,H_SID
        call    hdr
        ld      a,(hl)
        or      a
        ret     nz
        ld      (hl),1
        ld      bc,$fbee
        ld      a,255
        out     (c),a
        call    _sid_pause
        ld      a,4
        out     (c),a
        call    _sid_pause
sid_clear:
        ld      bc,$fac0 + 24
        xor     a
_sc_reg:
        out     (c),a
        dec     c
        bit     6,c                     ;(&FAC0 down to &FABF)
        jr      nz,_sc_reg
        ld      bc,$fac0 + 24
        ld      a,15                    ;volume 15, no filter
        out     (c),a
        ld      a,8                     ;each voice's pulse half and half
        ld      c,$c0 + 3
        out     (c),a
        ld      c,$c0 + 10
        out     (c),a
        ld      c,$c0 + 17
        out     (c),a
        ret
_sid_pause:                             ;about 4ms: the board's own processor takes the byte
        push    bc
        ld      bc,$0005
_sid_pause_loop:
        djnz    _sid_pause_loop
        dec     c
        jr      nz,_sid_pause_loop
        pop     bc
        ret

;;=sid off
;The Speak&SID back to its speech (a 255 ends its SID mode).
sid_off:
        ld      a,H_SID
        call    hdr
        ld      a,(hl)
        or      a
        ret     z
        ld      (hl),0
        call    sid_clear
        ld      bc,$fbee
        ld      a,255
        out     (c),a
        ret

;;========================================================================== the tick
;;=sx tick
;100 times a second (the kernel's event, this ROM in): every channel stepped.
sx_tick:
        ld      a,H_BUSY
        call    hdr
        ld      a,(hl)
        or      a
        ret     z                       ;nothing playing or waiting
        ld      (hl),0
        push    ix
        ld      a,1
_st_chip:
        ld      (sx_chip),a
        add     a,a
        add     a,H_CHIP - 2
        call    hdr
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      a,d
        or      e
        jr      z,_st_next
        push    de
        pop     ix
        xor     a
_st_ch:
        ld      (sx_ch),a
        ld      a,(ix+C_FLAGS)
        and     $80
        or      (ix+C_QN)
        jr      z,_st_idle
        call    ch_step
        ld      a,H_BUSY
        call    hdr
        ld      (hl),1
_st_idle:
        ld      de,CH_SIZE
        add     ix,de
        ld      a,(sx_ch)
        inc     a
        cp      3
        jr      c,_st_ch
_st_next:
        ld      a,(sx_chip)
        inc     a
        cp      4
        jr      c,_st_chip
        ld      a,H_BUSY                ;nothing left playing or waiting: the ticker off
        call    hdr
        ld      a,(hl)
        or      a
        jr      nz,_st_x
        ld      a,H_FT
        call    hdr
        call    KL_DEL_FAST_TICKER
_st_x:
        pop     ix
        ret

;;=ch step
;IX = a channel: a tick of it.
ch_step:
        bit     7,(ix+C_FLAGS)
        jr      z,ch_start
        ld      a,(ix+C_ENV+1)          ;its volume envelope
        or      a
        jr      z,_cs_tone
        dec     (ix+C_EWAIT)
        call    z,env_step
        bit     7,(ix+C_FLAGS)
        jr      z,ch_start              ;(the envelope ended the sound: the next one now)
_cs_tone:
        ld      a,(ix+C_ENT+1)
        or      a
        jr      z,_cs_time
        dec     (ix+C_TWAIT)
        call    z,ent_step
_cs_time:
        ld      a,(ix+C_DMODE)
        or      a
        jr      nz,_cs_out
        ld      l,(ix+C_DUR)
        ld      h,(ix+C_DUR+1)
        dec     hl
        ld      (ix+C_DUR),l
        ld      (ix+C_DUR+1),h
        ld      a,h
        or      l
        jr      nz,_cs_out
        call    ch_end
        jr      ch_start
_cs_out:
        ld      a,(ix+C_CHG)
        or      a
        ret     z
        jp      ch_apply

;;=ch end
;The sound playing is over: the channel silent.
ch_end:
        res     7,(ix+C_FLAGS)
        xor     a
        ld      (ix+C_VOL),a
        ld      (ix+C_PER),a
        ld      (ix+C_PER+1),a
        ld      (ix+C_NOISE),a
        ld      (ix+C_ENV+1),a
        ld      (ix+C_ENT+1),a
        jp      ch_apply

;;=ch start
;IX = a channel with nothing playing: its next sound started, unless it's held or its
;rendezvous isn't ready.
ch_start:
        ld      a,(ix+C_QN)
        or      a
        ret     z
        call    q_head                  ;HL = the first one
        ld      a,(hl)
        bit     6,a
        ret     nz                      ;held
        and     %00111000
        jr      z,_ch_go
        push    hl
        call    rv_ready
        pop     hl
        ret     nz
_ch_go:
        ld      a,(ix+C_QH)             ;out of the queue
        inc     a
        and     3
        ld      (ix+C_QH),a
        dec     (ix+C_QN)
        res     6,(ix+C_FLAGS)
        inc     hl
        ld      c,(hl)                  ;C = the envelopes
        inc     hl
        ld      a,(hl)
        ld      (ix+C_PER),a
        inc     hl
        ld      a,(hl)
        and     $0f
        ld      (ix+C_PER+1),a
        inc     hl
        ld      a,(hl)
        and     $1f
        ld      (ix+C_NOISE),a
        inc     hl
        ld      a,(hl)
        and     $0f
        ld      (ix+C_VOL),a
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)                  ;DE = the duration
        xor     a
        ld      (ix+C_ENV+1),a
        ld      (ix+C_ENT+1),a
        ld      (ix+C_REP),1
        ld      b,0                     ;B = the mode
        bit     7,d
        jr      z,_ch_pos
        ld      a,e                     ;negative: that many runs of the envelope
        neg
        ld      (ix+C_REP),a
        ld      b,2
        jr      _ch_mode
_ch_pos:
        ld      a,d
        or      e
        jr      nz,_ch_mode
        inc     b                       ;0: until the envelope ends
_ch_mode:
        ld      (ix+C_DMODE),b
        ld      (ix+C_DUR),e
        ld      (ix+C_DUR+1),d
        push    bc
        ld      a,c                     ;the volume envelope
        and     $0f
        jr      z,_ch_noenv
        call    SOUND_A_ADDRESS         ;HL = it (C: there is one)
        jr      nc,_ch_noenv
        ld      a,(hl)
        and     $7f
        jr      z,_ch_noenv
        ld      (ix+C_ENV),l
        ld      (ix+C_ENV+1),h
        jr      _ch_ent
_ch_noenv:
        ld      a,(ix+C_DMODE)          ;none: a sound with no time of its own lasts 2 seconds a run
        or      a
        jr      z,_ch_ent
        ld      hl,0
        ld      de,200
        ld      b,(ix+C_REP)
_ch_2s:
        add     hl,de
        djnz    _ch_2s
        ld      (ix+C_DUR),l
        ld      (ix+C_DUR+1),h
        ld      (ix+C_DMODE),0
_ch_ent:
        pop     bc
        ld      a,c                     ;the tone envelope
        rrca
        rrca
        rrca
        rrca
        and     $0f
        jr      z,_ch_play
        call    SOUND_T_ADDRESS
        jr      nc,_ch_play
        ld      a,(hl)
        and     $7f
        jr      z,_ch_play
        ld      (ix+C_ENT),l
        ld      (ix+C_ENT+1),h
        call    ent_first
_ch_play:
        set     7,(ix+C_FLAGS)
        ld      (ix+C_CHG),1
        ld      a,(ix+C_ENV+1)
        or      a
        call    nz,env_first
        ld      a,(ix+C_ENT+1)
        or      a
        call    nz,ent_step
        call    ch_apply
        bit     5,(ix+C_FLAGS)          ;there's room now: ON SQ's event
        ret     z
        jp      sq_fire

;;=q head
;HL = the channel's first waiting sound.
q_head:
        ld      a,(ix+C_QH)
q_at:
        add     a,a
        add     a,a
        add     a,a
        add     a,C_Q
        push    ix
        pop     hl
        add     a,l
        ld      l,a
        ret     nc
        inc     h
        ret

;;=rv ready
;IX = a channel whose first sound (A = its flags' bits 3-5) is to start with others': Z if each
;of them has nothing playing and a sound waiting, not held, that names this one - and then
;theirs are free to start too (this tick: a lower channel has had its turn already and found
;the same). IX, sx_ch kept.
rv_ready:
        ld      e,a                     ;E = the channels wanted
        ld      a,(sx_ch)
        ld      d,a                     ;D = this one
        push    ix
        ld      c,0
_rv_see:
        call    rv_partner
        jr      z,_rv_see_next
        bit     7,(ix+C_FLAGS)
        jr      nz,_rv_no
        ld      a,(ix+C_QN)
        or      a
        jr      z,_rv_no
        call    q_head
        bit     6,(hl)
        jr      nz,_rv_no
        ld      a,d
        call    rv_mask
        and     (hl)
        jr      z,_rv_no
_rv_see_next:
        inc     c
        ld      a,c
        cp      3
        jr      c,_rv_see
        ld      c,0
_rv_free:
        call    rv_partner
        jr      z,_rv_free_next
        call    q_head
        ld      a,(hl)
        and     %11000111
        ld      (hl),a
_rv_free_next:
        inc     c
        ld      a,c
        cp      3
        jr      c,_rv_free
        xor     a
        jr      _rv_x
_rv_no:
        or      1
_rv_x:
        pop     ix
        push    af
        ld      a,d
        ld      (sx_ch),a
        pop     af
        ret
;A = a channel (0-2): A = its rendezvous bit (8, 16, 32).
rv_mask:
        inc     a
        ld      b,a
        ld      a,%00000100
_rv_mask_bit:
        rlca
        djnz    _rv_mask_bit
        ret
;C = a channel: NZ, and IX = it, if it's one of those wanted (E; not D, this one).
rv_partner:
        ld      a,c
        cp      d
        ret     z
        call    rv_mask
        and     e
        ret     z
        push    de
        push    bc
        ld      a,(sx_chip)
        call    ch_ptr
        pop     bc
        pop     de
        ret

;;=env first / env step
;The volume envelope from its start; its next step (C_EWAIT has run out).
env_first:
        ld      l,(ix+C_ENV)
        ld      h,(ix+C_ENV+1)
        ld      a,(hl)
        and     $7f
        ld      (ix+C_ESEC),a
        inc     hl
        ld      (ix+C_EPTR),l
        ld      (ix+C_EPTR+1),h
        ld      (ix+C_ESTEP),0
env_step:
        ld      a,(ix+C_ESTEP)
        or      a
        jr      nz,_es_step
        ld      a,(ix+C_ESEC)           ;the next section
        or      a
        jr      z,_es_over
        dec     (ix+C_ESEC)
        ld      l,(ix+C_EPTR)
        ld      h,(ix+C_EPTR+1)
        ld      a,(hl)
        inc     hl
        inc     hl
        inc     hl
        ld      (ix+C_EPTR),l
        ld      (ix+C_EPTR+1),h
        dec     hl
        dec     hl
        bit     7,a
        jr      nz,_es_hard
        or      a
        jr      nz,_es_steps
        ld      a,(hl)                  ;0 steps: the volume set
        and     $0f
        ld      (ix+C_VOL),a
        inc     hl
        ld      a,(hl)
        ld      (ix+C_EWAIT),a
        ld      (ix+C_CHG),1
        ret
_es_steps:
        ld      (ix+C_ESTEP),a
_es_step:
        ld      l,(ix+C_EPTR)
        ld      h,(ix+C_EPTR+1)
        dec     hl
        ld      a,(hl)
        ld      (ix+C_EWAIT),a
        dec     hl
        ld      a,(ix+C_VOL)
        add     a,(hl)
        and     $0f
        ld      (ix+C_VOL),a
        dec     (ix+C_ESTEP)
        ld      (ix+C_CHG),1
        ret
_es_hard:                               ;the chip's own envelope: its shape and period (PlayCity only)
        and     $0f
        ld      d,a
        ld      a,(sx_chip)
        cp      3
        jr      z,env_step
        push    hl
        ld      c,(hl)
        ld      a,11
        call    ay_put
        pop     hl
        inc     hl
        ld      c,(hl)
        ld      a,12
        call    ay_put
        ld      c,d
        ld      a,13
        call    ay_put
        ld      (ix+C_VOL),16
        ld      (ix+C_CHG),1
        jp      env_step
_es_over:                               ;the envelope's end
        ld      a,(ix+C_DMODE)
        or      a
        jr      nz,_es_run
        ld      (ix+C_ENV+1),a          ;by time: the volume stays
        ret
_es_run:
        dec     (ix+C_REP)
        jp      nz,env_first
        jp      ch_end

;;=ent first / ent step
ent_first:
        ld      l,(ix+C_ENT)
        ld      h,(ix+C_ENT+1)
        ld      a,(hl)
        and     $7f
        ld      (ix+C_TSEC),a
        inc     hl
        ld      (ix+C_TPTR),l
        ld      (ix+C_TPTR+1),h
        ld      (ix+C_TSTEP),0
        ret
ent_step:
        ld      a,(ix+C_TSTEP)
        or      a
        jr      nz,_ts_step
        ld      a,(ix+C_TSEC)
        or      a
        jr      nz,_ts_sec
        ld      l,(ix+C_ENT)            ;its end: again if it repeats
        ld      h,(ix+C_ENT+1)
        bit     7,(hl)
        jr      nz,_ts_again
        ld      (ix+C_ENT+1),0
        ret
_ts_again:
        call    ent_first
_ts_sec:
        dec     (ix+C_TSEC)
        ld      l,(ix+C_TPTR)
        ld      h,(ix+C_TPTR+1)
        ld      a,(hl)
        inc     hl
        inc     hl
        inc     hl
        ld      (ix+C_TPTR),l
        ld      (ix+C_TPTR+1),h
        dec     hl
        dec     hl
        cp      $f0
        jr      c,_ts_steps
        and     $0f                     ;the period set
        ld      (ix+C_PER+1),a
        ld      a,(hl)
        ld      (ix+C_PER),a
        inc     hl
        ld      a,(hl)
        ld      (ix+C_TWAIT),a
        ld      (ix+C_CHG),1
        ret
_ts_steps:
        or      a
        jr      nz,_ts_n
        inc     a
_ts_n:
        ld      (ix+C_TSTEP),a
_ts_step:
        ld      l,(ix+C_TPTR)
        ld      h,(ix+C_TPTR+1)
        dec     hl
        ld      a,(hl)
        ld      (ix+C_TWAIT),a
        dec     hl
        ld      a,(hl)                  ;the step, signed
        ld      e,a
        add     a,a
        sbc     a,a
        ld      d,a
        ld      l,(ix+C_PER)
        ld      h,(ix+C_PER+1)
        add     hl,de
        ld      a,h
        and     $0f
        ld      (ix+C_PER),l
        ld      (ix+C_PER+1),a
        dec     (ix+C_TSTEP)
        ld      (ix+C_CHG),1
        ret

;;=ch apply
;IX = a channel (sx_chip, sx_ch): its tone, volume and noise written to the chip.
ch_apply:
        ld      (ix+C_CHG),0
        ld      a,(sx_chip)
        cp      3
        jr      z,sid_apply
        ld      a,(sx_ch)
        add     a,a
        ld      e,a
        ld      c,(ix+C_PER)
        call    ay_put
        ld      a,e
        inc     a
        ld      c,(ix+C_PER+1)
        call    ay_put
        ld      a,(ix+C_NOISE)
        or      a
        jr      z,_ca_mix
        ld      c,a
        ld      a,6
        call    ay_put
_ca_mix:
        ld      a,(sx_ch)               ;the mixer: this channel's tone and noise bits (0: on)
        inc     a
        ld      b,a
        ld      a,%10000000
_ca_bit:
        rlca
        djnz    _ca_bit
        ld      d,a                     ;D = the tone's bit
        rlca
        rlca
        rlca
        ld      e,a                     ;E = the noise's
        ld      a,(sx_chip)
        add     a,H_MIX - 1
        call    hdr
        ld      a,d
        or      e
        or      (hl)                    ;both off...
        ld      b,a
        ld      a,(ix+C_PER)
        or      (ix+C_PER+1)
        jr      z,_ca_notone
        ld      a,d
        cpl
        and     b
        ld      b,a
_ca_notone:
        ld      a,(ix+C_NOISE)
        or      a
        jr      z,_ca_nonoise
        ld      a,e
        cpl
        and     b
        ld      b,a
_ca_nonoise:
        ld      (hl),b
        ld      c,b
        ld      a,7
        call    ay_put
        ld      a,(sx_ch)
        add     a,8
        ld      c,(ix+C_VOL)
        jp      ay_put

;;=sid apply
;The SID's voice: its frequency from the period (1048576 / period: its clock is 1MHz), a pulse
;wave (noise when the sound has a noise period), and the volume as its sustain. A volume that
;goes up starts the voice again, as a held voice's level can't be raised.
sid_apply:
        ld      a,(sx_ch)               ;the voice's first register: &FAC0 + 7 x voice
        ld      b,a
        add     a,a
        add     a,a
        add     a,a
        sub     b
        add     a,$c0
        ld      (sx_t),a
        ld      l,(ix+C_PER)
        ld      h,(ix+C_PER+1)
        ld      a,h
        or      l
        jr      nz,_sa_freq
        ld      a,(ix+C_NOISE)          ;noise alone: its period x 16
        ld      l,a
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
_sa_freq:
        ld      a,h
        or      l
        ld      de,0
        call    nz,sid_div              ;DE = the frequency
        ld      a,(sx_t)
        ld      c,a
        ld      b,$fa
        out     (c),e
        inc     c
        out     (c),d
        ld      a,(sx_t)
        add     a,6                     ;sustain = the volume, release 0
        ld      c,a
        ld      a,(ix+C_VOL)
        and     $0f
        ld      d,a
        rlca
        rlca
        rlca
        rlca
        ld      e,a
        ld      a,(ix+C_FLAGS)          ;(the volume last written: its low 4 bits)
        and     $0f
        cp      d
        push    af
        ld      a,(ix+C_FLAGS)
        and     $f0
        or      d
        ld      (ix+C_FLAGS),a
        out     (c),e
        dec     c
        xor     a                       ;attack 0, decay 0
        out     (c),a
        dec     c                       ;the control register
        ld      a,(ix+C_NOISE)
        or      a
        ld      e,$41                   ;a pulse, the gate on
        jr      z,_sa_wave
        ld      e,$81                   ;noise
_sa_wave:
        ld      a,d
        or      a
        jr      nz,_sa_on
        res     0,e                     ;volume 0: the gate off
_sa_on:
        pop     af
        jr      nc,_sa_gate
        ld      a,e                     ;up from what it was: the gate off first
        and     $fe
        out     (c),a
_sa_gate:
        out     (c),e
        ret

;;=sid div
;HL = a period (not 0): DE = 1048576 / HL (65535 if it doesn't fit).
sid_div:
        ld      a,h
        or      a
        jr      nz,_sd_go
        ld      a,l
        cp      17
        jr      nc,_sd_go
        ld      de,$ffff
        ret
_sd_go:
        ld      b,h
        ld      c,l                     ;BC = the divisor
        ld      hl,0                    ;HL = the remainder
        ld      de,0                    ;DE = the quotient
        ld      a,21                    ;the dividend's bits: 1 then twenty 0s
        scf
_sd_bit:
        adc     hl,hl                   ;the next bit in
        or      a
        sbc     hl,bc
        jr      nc,_sd_one
        add     hl,bc
        or      a
        jr      _sd_q
_sd_one:
        scf
_sd_q:
        rl      e
        rl      d
        dec     a
        ret     z
        or      a                       ;(the dividend's other bits are 0)
        jr      _sd_bit

;;=sq fire
;IX = a channel (sx_chip, sx_ch) whose ON SQ event has come: noted, and the event kicked.
sq_fire:
        res     5,(ix+C_FLAGS)
        ld      a,(sx_chip)             ;its bit: 3 x (chip - 1) + channel
        dec     a
        ld      b,a
        add     a,a
        add     a,b
        ld      b,a
        ld      a,(sx_ch)
        add     a,b
        ld      b,a
        inc     b
        ld      de,0
        scf
_sf_bit:
        rl      e
        rl      d
        djnz    _sf_bit
        ld      a,H_FIRED
        call    hdr
        ld      a,(hl)
        or      e
        ld      (hl),a
        inc     hl
        ld      a,(hl)
        or      d
        ld      (hl),a
        ld      a,H_SY
        call    hdr
        jp      KL_EVENT

;;=sx sync
;ON SQ's event (the kernel's, as BASIC polls): the channels noted go into sq_mask (3 up: the
;firmware's three are its first bits), and BASIC is told.
sx_sync:
        ld      a,H_FIRED
        call    hdr
        di
        ld      e,(hl)
        ld      (hl),0
        inc     hl
        ld      d,(hl)
        ld      (hl),0
        ei
        ex      de,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ex      de,hl
        ld      hl,sq_mask
        ld      a,(hl)
        or      e
        ld      (hl),a
        inc     hl
        ld      a,(hl)
        or      d
        ld      (hl),a
        ld      hl,event_pending
        set     4,(hl)
        ret

;;========================================================================== the entries
;;=e queue
;A = a chip (0-3), C = a channel (0-2), HL = a sound's 9 bytes. Carry: queued (or the chip isn't
;fitted); NC: the channel has no room.
e_queue:
        or      a
        jr      nz,_eq_ours
        push    hl                      ;the CPC's own: the firmware's, with this channel's bit
        ld      a,(hl)
        push    af
        and     %11111000
        ld      b,a
        call    ch_bit
        or      b
        ld      (hl),a
        call    SOUND_QUEUE
        pop     bc
        pop     hl
        ld      (hl),b
        ret
_eq_ours:
        push    ix
        di
        call    ch_ptr
        jr      z,_eq_ok
        bit     7,(hl)
        call    nz,ch_flush
        ld      a,(ix+C_QN)
        cp      4
        jr      nc,_eq_full
        add     a,(ix+C_QH)
        and     3
        push    hl
        call    q_at
        ex      de,hl
        pop     hl
        ld      a,(hl)                  ;its flags (not the flush, nor its own rendezvous bit)
        and     %01111000
        ld      (de),a
        inc     hl
        inc     de
        ld      a,(hl)                  ;the two envelopes in a byte
        and     $0f
        ld      b,a
        inc     hl
        ld      a,(hl)
        rlca
        rlca
        rlca
        rlca
        and     $f0
        or      b
        ld      (de),a
        inc     hl
        inc     de
        ld      bc,6                    ;period, noise, volume, duration
        ldir
        inc     (ix+C_QN)
        res     5,(ix+C_FLAGS)          ;(as SOUND QUEUE: ON SQ's event is off)
        ld      a,H_BUSY                ;the first sound waiting or playing: the ticker on
        call    hdr
        ld      a,(hl)
        or      a
        jr      nz,_eq_ok
        ld      (hl),1
        ld      a,H_DIV
        call    hdr
        ld      (hl),3
        ld      a,H_FT
        call    hdr
        call    KL_ADD_FAST_TICKER
_eq_ok:
        ei
        pop     ix
        scf
        ret
_eq_full:
        ei
        pop     ix
        or      a
        ret

;;=ch bit
;C = a channel (0-2): A = its bit (1, 2, 4).
ch_bit:
        ld      a,c
        or      a
        ld      a,1
        ret     z
        add     a,a
        dec     c
        inc     c
        bit     0,c
        ret     nz
        add     a,a
        ret

;;=ch flush
;IX = a channel (interrupts off): its queue emptied and its sound stopped. HL kept.
ch_flush:
        push    hl
        xor     a
        ld      (ix+C_QN),a
        ld      (ix+C_QH),a
        call    ch_end
        pop     hl
        ret

;;=e check
;A = a chip, C = a channel: A = its state as SOUND CHECK's (bits 0-2 the room, 3-5 the first
;waiting sound's rendezvous, 6 it's held, 7 a sound is playing). A chip not fitted: 4.
e_check:
        or      a
        jr      nz,_ec_ours
        call    ch_bit
        jp      SOUND_CHECK
_ec_ours:
        push    ix
        di
        call    ch_ptr
        ld      a,4
        jr      z,_ec_x
        res     5,(ix+C_FLAGS)
        ld      a,(ix+C_QN)
        or      a
        ld      b,0
        jr      z,_ec_none
        call    q_head
        ld      a,(hl)
        and     %01111000
        ld      b,a
_ec_none:
        ld      a,4
        sub     (ix+C_QN)
        or      b
        bit     7,(ix+C_FLAGS)
        jr      z,_ec_x
        or      $80
_ec_x:
        ei
        pop     ix
        ret

;;=e release
;A = a chip, C = the channels (bits 0-2): their held sounds let go.
e_release:
        or      a
        jr      nz,_er_ours
        ld      a,c
        jp      SOUND_RELEASE
_er_ours:
        push    ix
        ld      b,a
        ld      e,c
        ld      c,0
_er_ch:
        rr      e
        jr      nc,_er_next
        push    bc
        push    de
        ld      a,b
        call    ch_ptr
        jr      z,_er_none
        ld      a,(ix+C_QN)
        or      a
        jr      z,_er_none
        call    q_head
        res     6,(hl)
_er_none:
        pop     de
        pop     bc
_er_next:
        inc     c
        ld      a,c
        cp      3
        jr      c,_er_ch
        pop     ix
        ret

;;=e reset
;Every queue on chips 1-3 emptied and the chips silent; ON SQ's events off.
e_reset:
        ld      hl,(snd_base)
        ld      a,h
        or      l
        ret     z
        push    ix
        di
        ld      a,1
_ers_chip:
        ld      c,0
_ers_ch:
        push    af
        push    bc
        call    ch_ptr
        jr      z,_ers_none
        push    ix                      ;the channel 0 again (ON SQ's line too)
        pop     hl
        ld      b,CH_SIZE
_ers_zero:
        ld      (hl),0
        inc     hl
        djnz    _ers_zero
_ers_none:
        pop     bc
        pop     af
        inc     c
        bit     0,c
        jr      z,_ers_ch
        bit     1,c
        jr      z,_ers_ch
        inc     a
        cp      4
        jr      c,_ers_chip
        ld      a,H_FIRED
        call    hdr
        ld      (hl),0
        inc     hl
        ld      (hl),0
        call    chips_reset
        call    sid_off
        ei
        pop     ix
        ret

;;========================================================================== BASIC's side
;;=snd using
;SOUND USING chip[, chip...] (HL at USING).
snd_using:
        call    nextc
        ld      bc,0                    ;B = how many, C = the list (2 bits each, the first lowest)
_su_chip:
        push    bc
        call    eval_byte
        pop     bc
        cp      4
        jp      nc,improper
        push    af
        cp      3
        jr      nz,_su_put
        push    hl
        push    bc
        call    sid_on
        pop     bc
        pop     hl
_su_put:
        ld      a,b
        cp      4
        jp      nc,improper
        pop     af
        inc     b
        push    bc
        dec     b
        jr      z,_su_or
_su_shift:
        add     a,a
        add     a,a
        djnz    _su_shift
_su_or:
        pop     bc
        or      c
        ld      c,a
        call    skipsp
        cp      ','
        jr      nz,_su_done
        call    nextc
        jr      _su_chip
_su_done:
        ld      a,b
        dec     a
        jr      nz,_su_list
        ld      a,c                     ;one chip: 0 is BASIC 1.1's own way
        or      a
        jr      z,_su_set
        ld      a,1
        jr      _su_set
_su_list:
        ld      a,b
        or      $80
_su_set:
        ld      (snd_mode),a
        ld      a,c
        ld      (snd_list),a
        ret

;;=list chip
;A = 0-3 (a place in the list): A = the chip there.
list_chip:
        ld      b,a
        ld      a,(snd_list)
        inc     b
        jr      _lc_in
_lc_shift:
        rrca
        rrca
_lc_in:
        djnz    _lc_shift
        and     3
        ret

;;=plain ch
;A = a plain channel number (1 up, with its +64 / +128 taken off): A = its chip, C = its
;channel. Improper argument if the list doesn't have it.
plain_ch:
        dec     a
        ld      c,0
_pc_div:
        cp      3
        jr      c,_pc_got
        sub     3
        inc     c
        jr      _pc_div
_pc_got:
        ld      b,a                     ;B = the channel, C = the place in the list
        ld      a,(snd_mode)
        and     $7f
        dec     a
        cp      c
        jp      c,improper
        push    bc
        ld      a,c
        call    list_chip
        pop     bc
        ld      c,b
        ret

;;=snd send
;SOUND's sound (sound_par) to the chip or chips SOUND USING named. HL kept.
snd_send:
        push    hl
        ld      a,(snd_mode)
        rlca
        jr      c,_ss_plain
        ld      a,(sound_par)           ;one chip: each channel named
        and     7
        jp      z,improper
        ld      e,a
        ld      c,0
_ss_each:
        rr      e
        jr      nc,_ss_next
        push    bc
        push    de
        ld      a,(snd_list)
        call    _ss_one
        pop     de
        pop     bc
_ss_next:
        inc     c
        ld      a,c
        cp      3
        jr      c,_ss_each
        pop     hl
        ret
_ss_plain:
        ld      a,(sound_par)
        and     %00111111
        jp      z,improper
        call    plain_ch
        push    af
        ld      a,(sound_par)           ;(only hold and flush go with a plain number)
        and     %11000000
        ld      (sound_par),a
        pop     af
        call    _ss_one
        pop     hl
        ret
_ss_one:                                ;A = the chip, C = the channel: queued, waiting while there's no room
        ld      d,a
        ld      e,c
_ss_wait:
        ld      a,d
        ld      c,e
        ld      hl,sound_par
        push    de
        call    e_queue
        pop     de
        ret     c
        ld      a,$42                   ;(Escape stops the wait)
        call    KM_TEST_KEY
        jp      nz,break_now
        jr      _ss_wait

;;=snd arg
;A = a channel as SQ, ON SQ and RELEASE take it: A = its chip, C = its channel. Improper
;argument if it isn't one channel.
snd_arg:
        ld      b,a
        ld      a,(snd_mode)
        rlca
        ld      a,b
        jr      nc,_sa_one
        and     %00111111
        jp      z,improper
        jp      plain_ch
_sa_one:
        ld      c,0
        cp      1
        jr      z,_sa_got
        inc     c
        cp      2
        jr      z,_sa_got
        inc     c
        cp      4
        jp      nz,improper
_sa_got:
        ld      a,(snd_list)
        ret

;;=snd sq
;SQ(channel).
snd_sq:
        call    fac_byte
        push    hl
        call    snd_arg
        call    e_check
        ld      l,a
        ld      h,0
        call    fac_set_int
        pop     hl
        ret

;;=snd release
;RELEASE channels (a plain number, or 0 for every held channel of the chips listed).
snd_release:
        call    eval_byte
        push    hl
        ld      b,a
        ld      a,(snd_mode)
        rlca
        jr      c,_sr_plain
        ld      a,(snd_list)
        ld      c,b
        di
        call    e_release
        ei
        pop     hl
        ret
_sr_plain:
        ld      a,b
        or      a
        jr      z,_sr_all
        call    plain_ch
        push    af
        call    ch_bit
        ld      c,a
        pop     af
        call    e_release
        pop     hl
        ret
_sr_all:
        ld      a,(snd_mode)
        and     $7f
        ld      b,a
        ld      e,0
        di
_sr_all_chip:
        push    bc
        push    de
        ld      a,e
        call    list_chip
        ld      c,7
        call    e_release
        pop     de
        pop     bc
        inc     e
        djnz    _sr_all_chip
        ei
        pop     hl
        ret

;;=snd on sq
;ON SQ(channel) GOSUB line.
snd_on_sq:
        call    open_bracket
        call    eval_byte
        call    close_bracket
        push    hl
        call    snd_arg
        pop     hl
        ld      b,a
        push    bc                      ;B = the chip, C = the channel
        call    skipsp
        cp      $9f
        jp      nz,syntax_error
        call    nextc
        pop     bc
        ld      a,b
        or      a
        jr      nz,_so_ours
        push    bc                      ;the CPC's own: as ON SQ does it
        ld      a,c
        add     a,a
        add     a,c
        add     a,sq_pos & 255
        ld      e,a
        ld      d,sq_pos >> 8
        call    line_ref_to_pos
        pop     bc
        push    hl
        ld      a,c
        add     a,a
        add     a,a
        add     a,a
        sub     c
        add     a,sq_blocks & 255
        ld      l,a
        ld      h,sq_blocks >> 8
        push    hl
        push    bc
        call    rom_A_number
        pop     de
        ld      c,a
        push    de
        ld      b,%00001010
        ld      de,ROMA.sq_event
        call    KL_INIT_EVENT
        pop     bc
        call    ch_bit
        pop     hl
        call    SOUND_ARM_EVENT
        pop     hl
        ret
_so_ours:
        push    ix
        call    ch_ptr
        jr      nz,_so_fitted
        ld      de,sound_par            ;(not fitted: the line read, and nothing kept)
        call    line_ref_to_pos
        pop     ix
        ret
_so_fitted:
        push    ix
        pop     de
        push    hl
        ld      hl,C_POS
        add     hl,de
        ex      de,hl
        pop     hl
        ld      a,(sx_chip)
        ld      b,a
        ld      a,(sx_ch)
        ld      c,a
        push    bc
        call    line_ref_to_pos
        pop     bc
        push    hl
        di
        ld      a,b
        call    ch_ptr
        set     5,(ix+C_FLAGS)
        ld      a,(ix+C_QN)
        cp      4
        call    c,sq_fire               ;room already: the event at once
        ei
        pop     hl
        pop     ix
        ret

;;=snd sqpos
;A = one of chips 1-3's channels (0-8, as sq_mask's bits 3 up): HL = its ON SQ line's place.
snd_sqpos:
        push    ix
        push    bc
        ld      c,0
_sp_div:
        cp      3
        jr      c,_sp_got
        sub     3
        inc     c
        jr      _sp_div
_sp_got:
        ld      b,a
        ld      a,c
        inc     a
        ld      c,b
        call    ch_ptr
        push    ix
        pop     hl
        ld      bc,C_POS
        add     hl,bc
        pop     bc
        pop     ix
        ret

;;=snd swap out / in
;A memory slot's swap: the chips silent as it goes (the SID's board back to its speech), and its
;sounds' registers written again as it comes back.
snd_swap_out:
        ld      hl,(snd_base)
        ld      a,h
        or      l
        ret     z
        di
        call    chips_reset
        ld      a,H_SID
        call    hdr
        ld      a,(hl)
        or      a
        jr      z,_swo_x
        call    sid_off
        ld      a,H_SID
        call    hdr
        ld      (hl),2                  ;(on again as the slot comes back)
_swo_x:
        ei
        ret
snd_swap_in:
        ld      hl,(snd_base)
        ld      a,h
        or      l
        ret     z
        di
        ld      a,H_SID
        call    hdr
        ld      a,(hl)
        cp      2
        jr      nz,_swi_go
        ld      (hl),0
        call    sid_on
_swi_go:
        call    chips_reset
        push    ix
        ld      a,1
_swi_chip:
        ld      c,0
_swi_ch:
        push    af
        push    bc
        call    ch_ptr
        jr      z,_swi_none
        bit     7,(ix+C_FLAGS)
        call    nz,ch_apply
_swi_none:
        pop     bc
        pop     af
        inc     c
        bit     0,c
        jr      z,_swi_ch
        bit     1,c
        jr      z,_swi_ch
        inc     a
        cp      4
        jr      c,_swi_chip
        pop     ix
        ei
        ret
