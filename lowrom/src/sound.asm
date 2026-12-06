;; sound.asm - the sound manager: three channels, each a queue of four sounds; holds and
;; rendezvous; amplitude and tone envelopes (15 of each, 5 sections); events when a queue
;; has room. It runs 100 times a second (from the interrupt).
;;
;; A sound (SOUND QUEUE's 9 bytes): +0 status (bits 0-2 the channels, 3-5 rendezvous with A, B,
;; C, 6 hold, 7 flush), +1 amplitude envelope, +2 tone envelope, +3 tone period, +5 noise
;; period, +6 volume, +7 duration (1/100 s; 0 the envelope's length; negative: the envelope
;; that many times).

SQ_N            equ     4               ;sounds a queue holds
SND_CH_SIZE     equ     80
CH_COUNT        equ     0               ;sounds waiting
CH_HEAD         equ     2               ;the first's index
CH_PLAY         equ     1               ;playing (next to the count: one look for both)
CH_VOL          equ     3
CH_PER          equ     4               ;(2)
CH_APTR         equ     6               ;(2) the amplitude envelope's next section
CH_ASECT        equ     8               ;sections left
CH_ASTEPS       equ     9
CH_APAUSE       equ     10
CH_ASIZE        equ     11
CH_APTIME       equ     12              ;the section's pause
CH_TPTR         equ     13              ;(2)
CH_TSECT        equ     15
CH_TSTEPS       equ     16
CH_TPAUSE       equ     17
CH_TSIZE        equ     18
CH_TPTIME       equ     19
CH_DUR          equ     20              ;(2) ticks left (duration > 0)
CH_MODE         equ     22              ;0: the envelope's length, 1: duration, 2: repeats
CH_REP          equ     23              ;(2) repeats left
CH_ABASE        equ     25              ;(2) the amplitude envelope (to repeat it)
CH_TBASE        equ     27              ;(2) the tone envelope (bit 7 of its count: repeats)
CH_EVENT        equ     29              ;(2) the event to kick when there's room
CH_ADONE        equ     31
CH_REL          equ     32              ;released (its held sound may go)
CH_Q            equ     40              ;the queue: 4 sounds of 9 bytes (40..75)

;;=SOUND RESET: all quiet, the queues emptied (the envelopes kept).
sound_reset:
        di
        ld      hl,snd_ch
        ld      de,snd_ch + 1
        ld      bc,3 * SND_CH_SIZE - 1
        ld      (hl),0
        ldir
        xor     a
        ld      (snd_held),a
        ld      (snd_any),a
        ld      (snd_noise),a
        inc     a
        ld      (snd_new),a
        call    snd_quiet
        ei
        ret

;;=snd quiet: the chip silent (volumes 0, tones and noise off).
snd_quiet:
        ld      a,$3f
        ld      (snd_mixer),a
        ld      a,7
        ld      c,$3f
        call    mc_sound_register
        ld      a,8
        ld      c,0
        call    mc_sound_register
        inc     a
        call    mc_sound_register
        inc     a
        jp      mc_sound_register

;;=snd ch: A = a channel (0-2): IX -> its block.
snd_ch_ix:
        push    de
        push    af
        ld      ix,snd_ch
        ld      de,SND_CH_SIZE
        or      a
        jr      z,_sci
_sncl:  add     ix,de
        dec     a
        jr      nz,_sncl
_sci:   pop     af
        pop     de
        ret

;;=snd start all: each channel's next sound started, if it can be (not while held).
snd_start_all:
        ld      a,(snd_held)
        or      a
        ret     nz
_ssa:   push    af
        call    snd_ch_ix
        call    snd_try_start
        pop     af
        inc     a
        cp      3
        jr      c,_ssa
        ret

;;=SOUND QUEUE
;HL -> a sound: added to the queue of each of its channels. C if done; NC if a queue was full
;(nothing added).
sound_queue:
        push    ix
        ld      a,i
        push    af
        di
        ld      a,(hl)
        bit     7,a                     ;flush first
        jr      z,_sq_noflush
        and     7
        call    snd_flush
        ld      a,(hl)
_sq_noflush:
        and     7
        ld      c,a                     ;the channels
        ld      b,0                     ;room in all?
        xor     a
_sq_room:
        bit     0,c
        jr      z,_sq_rn
        push    af
        call    snd_ch_ix
        ld      a,(ix + CH_COUNT)
        cp      SQ_N
        jr      c,_sq_rok
        inc     b
_sq_rok:
        pop     af
_sq_rn: rrc     c
        inc     a
        cp      3
        jr      c,_sq_room
        rrc     c                       ;(back: 3 rotates of 8 bits... put C right)
        rrc     c
        rrc     c
        rrc     c
        rrc     c
        ld      a,b
        or      a
        jr      nz,_sq_full
        xor     a
_sq_add:
        bit     0,c
        jr      z,_sq_an
        push    af
        push    bc
        push    hl
        call    snd_ch_ix
        ld      a,(ix + CH_HEAD)        ;the slot: (head + count) mod 4
        add     a,(ix + CH_COUNT)
        and     SQ_N - 1
        ld      b,a
        add     a,a
        add     a,a
        add     a,a
        add     a,b                     ;9 n
        push    ix
        pop     de
        add     a,CH_Q
        add     a,e
        ld      e,a
        jr      nc,_sq_a1
        inc     d
_sq_a1: ld      bc,9
        call    $b91b                   ;(KL LDIR: the sound can be anywhere in RAM)
        inc     (ix + CH_COUNT)
        ld      a,1                     ;(there's something for the interrupt's sound tick now)
        ld      (snd_any),a
        pop     hl
        pop     bc
        pop     af
_sq_an: rrc     c
        inc     a
        cp      3
        jr      c,_sq_add
        call    snd_start_all           ;(a channel that was quiet starts it now)
        pop     af
        jp      po,_sq_di
        ei
_sq_di: pop     ix
        scf
        ret
_sq_full:
        pop     af
        jp      po,_sq_di2
        ei
_sq_di2:
        pop     ix
        or      a
        ret

;;=snd flush: A = channels: their queues emptied and their sounds stopped.
snd_flush:
        push    hl
        ld      c,a
        xor     a
_sf:    bit     0,c
        jr      z,_sf_n
        push    af
        call    snd_ch_ix
        ld      (ix + CH_COUNT),0
        ld      (ix + CH_HEAD),0
        ld      (ix + CH_PLAY),0
        ld      (ix + CH_REL),0
        call    snd_off
        pop     af
_sf_n:  rrc     c
        inc     a
        cp      3
        jr      c,_sf
        pop     hl
        ret

;;=snd off: A = a channel (IX its block): its volume 0, its tone off.
snd_off:
        push    af
        push    bc
        ld      b,a
        add     a,8
        ld      c,0
        call    mc_sound_register
        ld      a,b
        call    snd_bit
        ld      c,a
        ld      a,(snd_mixer)
        or      c                       ;tone off
        sla     c
        sla     c
        sla     c
        or      c                       ;noise off
        ld      (snd_mixer),a
        ld      c,a
        ld      a,7
        call    mc_sound_register
        pop     bc
        pop     af
        ret
;;=snd bit: A = a channel: A = its bit (1, 2, 4).
snd_bit:
        inc     a
        cp      3
        ret     c                       ;(0 and 1: 1 and 2)
        inc     a
        ret

;;=SOUND CHECK
;A = a channel's bit: A = its state: bits 0-2 room in the queue, 3-5 the first sound's
;rendezvous, 6 it's held, 7 a sound is playing. (Its event is disarmed.)
sound_check:                            ;(BC kept)
        push    bc
        push    ix
        call    snd_bit_ch
        ld      (ix + CH_EVENT),0
        ld      (ix + CH_EVENT + 1),0
        ld      a,SQ_N
        sub     (ix + CH_COUNT)
        ld      b,a
        ld      a,(ix + CH_COUNT)
        or      a
        jr      z,_sc_nohead
        call    snd_head                ;HL -> it
        ld      a,(hl)
        and     $78
        or      b
        ld      b,a
_sc_nohead:
        ld      a,(ix + CH_PLAY)
        or      a
        ld      a,b
        jr      z,_sc_r
        or      $80
_sc_r:  pop     ix
        pop     bc
        ret
;;=snd bit ch: A = a channel's bit (1, 2, 4): IX -> its block, A = its number.
snd_bit_ch:
        ld      c,0
        rra
        jr      c,_sbc
        inc     c
        rra
        jr      c,_sbc
        inc     c
_sbc:   ld      a,c
        jp      snd_ch_ix
;;=snd head: IX -> a channel: HL -> its first sound.
snd_head:
        ld      a,(ix + CH_HEAD)
        ld      c,a
        add     a,a
        add     a,a
        add     a,a
        add     a,c
        add     a,CH_Q
        push    ix
        pop     hl
        add     a,l
        ld      l,a
        ret     nc
        inc     h
        ret

;;=SOUND ARM EVENT: A = a channel's bit, HL = an event block: kicked when its queue has room.
sound_arm_event:
        push    ix
        di
        call    snd_bit_ch
        ld      (ix + CH_EVENT),l
        ld      (ix + CH_EVENT + 1),h
        call    snd_room_event
        ei
        pop     ix
        ret
;;=snd room event: (IX a channel) if its queue has room and an event is armed: kicked, disarmed.
snd_room_event:
        ld      a,(ix + CH_COUNT)
        cp      SQ_N
        ret     nc
        ld      l,(ix + CH_EVENT)
        ld      h,(ix + CH_EVENT + 1)
        ld      a,h
        or      l
        ret     z
        ld      (ix + CH_EVENT),0
        ld      (ix + CH_EVENT + 1),0
        jp      ev_kick

;;=SOUND RELEASE: A = channels' bits: their held sounds let go.
sound_release:                          ;(BC kept)
        push    bc
        push    ix
        ld      c,a
        xor     a
_sr:    bit     0,c
        jr      z,_sr_n
        push    af
        call    snd_ch_ix
        ld      (ix + CH_REL),1
        pop     af
_sr_n:  rrc     c
        inc     a
        cp      3
        jr      c,_sr
        pop     ix
        pop     bc
        ret

;;=SOUND HOLD: every sound stopped where it is (until SOUND CONTINUE). C if any was playing.
sound_hold:                             ;(BC kept)
        push    bc
        di
        ld      a,1
        ld      (snd_held),a
        ld      a,8
        ld      c,0
        call    mc_sound_register
        inc     a
        call    mc_sound_register
        inc     a
        call    mc_sound_register
        ld      a,(snd_ch + CH_PLAY)
        ld      hl,snd_ch + SND_CH_SIZE + CH_PLAY
        or      (hl)
        ld      hl,snd_ch + 2 * SND_CH_SIZE + CH_PLAY
        or      (hl)
        ei
        pop     bc
        ret     z
        scf
        ret
;;=SOUND CONTINUE: the held sounds go on.
sound_continue:
        xor     a
        ld      (snd_held),a
        ret

;;=SOUND AMPL ENVELOPE / TONE ENVELOPE: A = an envelope (1-15), HL -> its data (a count of
;;sections, then 3 bytes each): kept. C if A was 1-15.
sound_ampl_envelope:
        ex      de,hl                   ;(DE -> the data)
        call    sound_a_address
        jr      _se_set
sound_tone_envelope:
        ex      de,hl
        call    sound_t_address
_se_set:
        ret     nc
        ex      de,hl
        call    $b91b                   ;(KL LDIR: the data can be anywhere in RAM)
        scf
        ret
;;=SOUND A ADDRESS / T ADDRESS: A = an envelope: HL -> where it's kept, BC = 16; C if 1-15.
;;(DE kept.)
sound_a_address:
        ld      bc,snd_aenv - 16
        jr      _sad
sound_t_address:
        ld      bc,snd_tenv - 16
_sad:   and     $0f
        ret     z                       ;(NC)
        ld      l,a
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,bc
        ld      bc,16
        scf
        ret

;;---------------------------------------------------------------------- the 100 a second
;;=sound tick
;(In the interrupt.) Waiting sounds started (holds and rendezvous allowing), playing ones'
;envelopes and durations stepped, the chip set.
sound_tick:
        ld      a,(snd_held)
        or      a
        ret     nz
        ld      ix,snd_ch               ;(nothing queued or playing: nothing to do)
        ld      de,SND_CH_SIZE
        ld      b,3
_st_any:
        ld      a,(ix + CH_PLAY)
        or      (ix + CH_COUNT)
        jr      nz,_st_go
        add     ix,de
        djnz    _st_any
        xor     a                       ;(no ticks wanted until a sound's queued)
        ld      (snd_any),a
        ret
_st_go:
        ld      a,2                     ;(one started now: stepped from the next tick on)
        ld      (snd_new),a
        call    snd_start_all
        ld      a,1
        ld      (snd_new),a
        xor     a
_st_play:
        push    af
        call    snd_ch_ix
        ld      b,a
        ld      a,(ix + CH_PLAY)
        or      a
        jr      z,_st_pn
        dec     a
        ld      a,b
        jr      nz,_st_p2
        call    snd_step
        jr      _st_pn
_st_p2: ld      (ix + CH_PLAY),1
_st_pn: pop     af
        inc     a
        cp      3
        jr      c,_st_play
        ret

;;=snd try start: A = a channel (IX its block): its first sound started if it can.
snd_try_start:
        ld      b,a
        ld      a,(ix + CH_PLAY)
        or      a
        ret     nz
        ld      a,(ix + CH_COUNT)
        or      a
        ret     z
        push    bc
        call    snd_head
        pop     bc
        ld      a,(hl)
        bit     6,a                     ;held?
        jr      z,_sts_nohold
        ld      a,(ix + CH_REL)
        or      a
        ret     z
_sts_nohold:
        ld      a,(hl)
        and     $38                     ;rendezvous: each must be waiting for us too
        ld      (snd_rv),a
        ld      a,b
        ld      (snd_rvch),a
        ld      c,0
_sts_rv:
        ld      a,(snd_rv)
        bit     3,a
        jr      z,_sts_rvn
        ld      a,c
        cp      b
        jr      z,_sts_rvn
        push    ix
        push    bc
        call    snd_ch_ix
        ld      a,(ix + CH_PLAY)
        or      a
        jr      nz,_sts_rvno
        ld      a,(ix + CH_COUNT)
        or      a
        jr      z,_sts_rvno
        call    snd_head
        ld      a,(snd_rvch)
        call    snd_bit
        rlca
        rlca
        rlca
        and     (hl)
        jr      z,_sts_rvno
        pop     bc
        pop     ix
_sts_rvn:
        ld      a,(snd_rv)
        rrca
        ld      (snd_rv),a
        inc     c
        ld      a,c
        cp      3
        jr      c,_sts_rv
        ;start it and its partners
        ld      a,(hl)                  ;(HL may have moved: get our head again)
        call    snd_head
        ld      a,(hl)
        and     $38
        rrca
        rrca
        rrca
        ld      c,a
        ld      a,b
        call    snd_bit
        or      c
        ld      c,a
        xor     a
_sts_go:
        bit     0,c
        jr      z,_sts_gn
        push    af
        push    bc
        call    snd_ch_ix
        call    snd_start
        pop     bc
        pop     af
_sts_gn:
        rrc     c
        inc     a
        cp      3
        jr      c,_sts_go
        ret
_sts_rvno:
        pop     bc
        pop     ix
        ret

;;=snd start: A = a channel (IX): its first sound out of the queue and playing.
snd_start:
        ld      (snd_cur),a
        call    snd_head
        push    hl
        ld      a,(ix + CH_HEAD)
        inc     a
        and     SQ_N - 1
        ld      (ix + CH_HEAD),a
        dec     (ix + CH_COUNT)
        ld      (ix + CH_REL),0
        pop     hl
        inc     hl
        ld      a,(hl)                  ;the amplitude envelope
        inc     hl
        push    hl
        call    snd_aenv_addr
        ld      (ix + CH_ABASE),l
        ld      (ix + CH_ABASE + 1),h
        pop     hl
        ld      a,(hl)                  ;the tone envelope
        inc     hl
        push    hl
        call    snd_tenv_addr
        ld      (ix + CH_TBASE),l
        ld      (ix + CH_TBASE + 1),h
        pop     hl
        ld      a,(hl)
        ld      (ix + CH_PER),a
        inc     hl
        ld      a,(hl)
        and     $0f
        ld      (ix + CH_PER + 1),a
        inc     hl
        ld      a,(hl)                  ;noise
        inc     hl
        and     $1f
        ld      (ix + CH_REL + 1),a     ;(its noise, for the mixer)
        jr      z,_ss_nonoise
        ld      c,a
        ld      a,6
        call    mc_sound_register
_ss_nonoise:
        ld      a,(hl)
        and     $0f
        ld      (ix + CH_VOL),a
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      a,d
        or      e
        ld      a,0
        jr      z,_ss_mode
        bit     7,d
        ld      a,1
        jr      z,_ss_mode
        call    neg_de
        ld      a,2
_ss_mode:
        ld      (ix + CH_MODE),a
        ld      (ix + CH_DUR),e
        ld      (ix + CH_DUR + 1),d
        call    snd_aenv_start
        call    snd_tenv_start
        ld      a,(snd_new)
        ld      (ix + CH_PLAY),a
        ld      a,(snd_cur)             ;its period, then the mixer, then its volume
        call    snd_out_per
        ;the mixer: its tone on, its noise as it says
        ld      a,(snd_cur)
        call    snd_bit
        ld      c,a
        cpl
        ld      b,a
        ld      a,(snd_mixer)
        and     b                       ;tone on
        ld      b,a
        ld      a,c
        rlca
        rlca
        rlca
        ld      c,a
        ld      a,(ix + CH_REL + 1)
        or      a
        ld      a,b
        jr      z,_ss_nn
        ld      a,c
        cpl
        and     b                       ;noise on
        jr      _ss_mx
_ss_nn: or      c                       ;noise off
_ss_mx: ld      (snd_mixer),a
        ld      c,a
        ld      a,7
        call    mc_sound_register
        call    snd_room_event
        ld      a,(snd_cur)
        jp      snd_out_vol

;;=snd aenv addr / tenv addr: A = an envelope number: HL -> it (0: the default).
snd_aenv_addr:
        ld      hl,snd_aenv0
        and     $0f
        ret     z
        jp    sound_a_address
snd_tenv_addr:
        ld      hl,snd_tenv0
        and     $0f
        ret     z
        jp    sound_t_address
snd_aenv0:
        defb    1, 1, 0, 200            ;the default: the volume as it is, 2 seconds
snd_tenv0:
        defb    0

;;=snd aenv start / tenv start: (IX) the envelope from its first section.
snd_aenv_start:
        ld      l,(ix + CH_ABASE)
        ld      h,(ix + CH_ABASE + 1)
        ld      a,(hl)
        and     $07
        ld      (ix + CH_ASECT),a
        inc     hl
        ld      (ix + CH_ADONE),0
        or      a
        jr      nz,_sas
        ld      (ix + CH_ADONE),1
        ret
_sas:   jr      snd_asect
snd_tenv_start:
        ld      l,(ix + CH_TBASE)
        ld      h,(ix + CH_TBASE + 1)
        ld      a,(hl)
        and     $07
        ld      (ix + CH_TSECT),a
        inc     hl
        or      a
        ret     z
        jr      snd_tsect

;;=snd asect: HL -> an amplitude section: it starts (sections left counted down).
snd_asect:
        ld      a,(hl)
        ld      (ix + CH_ASTEPS),a
        inc     hl
        ld      a,(hl)
        ld      (ix + CH_ASIZE),a
        inc     hl
        ld      a,(hl)
        ld      (ix + CH_APTIME),a
        ld      (ix + CH_APAUSE),a
        inc     hl
        ld      (ix + CH_APTR),l
        ld      (ix + CH_APTR + 1),h
        dec     (ix + CH_ASECT)
        ld      a,(ix + CH_ASTEPS)      ;0 steps: the volume set to the size
        or      a
        ret     nz
        ld      a,(ix + CH_ASIZE)
        and     $0f
        ld      (ix + CH_VOL),a
        ret
snd_tsect:
        ld      a,(hl)
        ld      (ix + CH_TSTEPS),a
        inc     hl
        ld      a,(hl)
        ld      (ix + CH_TSIZE),a
        inc     hl
        ld      a,(hl)
        ld      (ix + CH_TPTIME),a
        ld      (ix + CH_TPAUSE),a
        inc     hl
        ld      (ix + CH_TPTR),l
        ld      (ix + CH_TPTR + 1),h
        dec     (ix + CH_TSECT)
        ret

;;=snd step: A = a playing channel (IX): its envelopes and duration a tick on.
snd_step:
        ld      (snd_cur),a
        ;the amplitude envelope
        ld      a,(ix + CH_ADONE)
        or      a
        jr      nz,_sst_tone
        dec     (ix + CH_APAUSE)
        jr      nz,_sst_tone
        ld      a,(ix + CH_APTIME)
        ld      (ix + CH_APAUSE),a
        ld      a,(ix + CH_ASTEPS)
        or      a
        jr      z,_sst_anext
        ld      a,(ix + CH_VOL)
        add     a,(ix + CH_ASIZE)
        and     $0f
        ld      (ix + CH_VOL),a
        dec     (ix + CH_ASTEPS)
        jr      nz,_sst_tone
_sst_anext:
        ld      a,(ix + CH_ASECT)
        or      a
        jr      z,_sst_adone
        ld      l,(ix + CH_APTR)
        ld      h,(ix + CH_APTR + 1)
        call    snd_asect
        jr      _sst_tone
_sst_adone:
        ld      (ix + CH_ADONE),1
_sst_tone:
        ld      a,(ix + CH_TSECT)
        or      (ix + CH_TSTEPS)
        jr      z,_sst_dur
        dec     (ix + CH_TPAUSE)
        jr      nz,_sst_dur
        ld      a,(ix + CH_TPTIME)
        ld      (ix + CH_TPAUSE),a
        ld      a,(ix + CH_TSTEPS)
        or      a
        jr      z,_sst_tnext
        ld      e,(ix + CH_TSIZE)
        ld      a,e
        rla
        sbc     a,a
        ld      d,a
        ld      l,(ix + CH_PER)
        ld      h,(ix + CH_PER + 1)
        add     hl,de
        ld      a,h
        and     $0f
        ld      (ix + CH_PER + 1),a
        ld      (ix + CH_PER),l
        dec     (ix + CH_TSTEPS)
        jr      nz,_sst_dur
_sst_tnext:
        ld      a,(ix + CH_TSECT)
        or      a
        jr      nz,_sst_tn2
        ld      l,(ix + CH_TBASE)       ;the end: again if it repeats
        ld      h,(ix + CH_TBASE + 1)
        bit     7,(hl)
        jr      z,_sst_dur
        call    snd_tenv_start
        jr      _sst_dur
_sst_tn2:
        ld      l,(ix + CH_TPTR)
        ld      h,(ix + CH_TPTR + 1)
        call    snd_tsect
_sst_dur:
        ld      a,(ix + CH_MODE)
        or      a
        jr      nz,_sst_d1
        ld      a,(ix + CH_ADONE)       ;the envelope's length
        or      a
        jr      nz,_sst_end
        jr      _sst_out
_sst_d1:
        dec     a
        jr      nz,_sst_rep
        ld      l,(ix + CH_DUR)
        ld      h,(ix + CH_DUR + 1)
        dec     hl
        ld      (ix + CH_DUR),l
        ld      (ix + CH_DUR + 1),h
        ld      a,h
        or      l
        jr      z,_sst_end
        jr      _sst_out
_sst_rep:
        ld      a,(ix + CH_ADONE)
        or      a
        jr      z,_sst_out
        ld      l,(ix + CH_DUR)
        ld      h,(ix + CH_DUR + 1)
        dec     hl
        ld      (ix + CH_DUR),l
        ld      (ix + CH_DUR + 1),h
        ld      a,h
        or      l
        jr      z,_sst_end
        call    snd_aenv_start
_sst_out:
        ld      a,(snd_cur)
        jr      snd_out
_sst_end:
        ld      (ix + CH_PLAY),0
        ld      a,(snd_cur)
        push    af
        call    snd_try_start           ;the next in its queue, if there is one and it can go
        pop     af
        call    snd_ch_ix
        ld      (snd_cur),a
        ld      b,a
        ld      a,(ix + CH_PLAY)
        or      a
        ret     nz                      ;(on with that, no gap)
        ld      a,b
        call    snd_off
        jp      snd_room_event

;;=snd out: A = a channel (IX): its period and volume to the chip.
;;=snd out per / snd out vol: just the one.
snd_out:
        call    snd_out_per
snd_out_vol:
        add     a,8
        ld      c,(ix + CH_VOL)
        jp      mc_sound_register
snd_out_per:                            ;(A kept)
        push    af
        add     a,a
        push    af
        ld      c,(ix + CH_PER)
        call    mc_sound_register
        pop     af
        inc     a
        ld      c,(ix + CH_PER + 1)
        call    mc_sound_register
        pop     af
        ret
