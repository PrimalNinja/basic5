;; sound.asm - SOUND, ENV, ENT, RELEASE, SQ.

;;=SOUND channels, period[, duration[, volume[, envelope[, tone envelope[, noise]]]]]
;(ROM A's cmd_sound reads the sound with sound_parse, then gives it to the firmware with
;sound_fw, or to the chips SOUND USING named: d/snd.asm.)
sound_parse:
        call    eval_byte               ;the channels (and hold/rendezvous/flush bits)
        ld      (sound_par),a
        call    comma
        call    eval_int16              ;the tone period
        ld      (sound_par+3),de
        ld      de,20                   ;the defaults: duration 20, volume 12, no envelopes, no noise
        ld      (sound_par+7),de
        ld      a,12
        ld      (sound_par+6),a
        xor     a
        ld      (sound_par+1),a
        ld      (sound_par+2),a
        ld      (sound_par+5),a
        call    _sound_opt
        ret     nc
        call    eval_int                ;duration
        ld      (sound_par+7),de
        call    _sound_opt
        ret     nc
        call    eval_byte               ;volume
        ld      (sound_par+6),a
        call    _sound_opt
        ret     nc
        call    eval_byte               ;envelope
        ld      (sound_par+1),a
        call    _sound_opt
        ret     nc
        call    eval_byte               ;tone envelope
        ld      (sound_par+2),a
        call    _sound_opt
        ret     nc
        call    eval_byte               ;noise
        ld      (sound_par+5),a
        ret
sound_fw:
        push    hl
_sound_wait:
        ld      hl,sound_par
        call    SOUND_QUEUE             ;NC: the queue is full: wait
        jr      c,_sound_done
        ld      a,$42                   ;(Escape stops the wait)
        call    KM_TEST_KEY
        jp      nz,break_now
        jr      _sound_wait
_sound_done:
        pop     hl
        ret
_sound_opt:                             ;C: ", value" follows (a missing value keeps the default... not
        call    skipsp                  ;allowed here: a value must follow the comma)
        cp      ','
        scf
        ccf
        ret     nz
        call    nextc
        scf
        ret

;;=ENV n, sections... / ENT n, sections... (each section: steps, size, pause)
cmd_env:
        ld      c,0
        jr      _envelope
cmd_ent:
        ld      c,1
_envelope:
        push    bc
        call    eval_int                ;n (ENT: negative repeats)
        ld      a,e
        ld      (env_num),a
        ld      a,d
        ld      (env_neg),a
        ld      ix,env_par+1
        ld      b,0                     ;sections
_env_section:
        call    skipsp
        cp      ','
        jr      nz,_env_done
        ld      a,b
        cp      5
        jp      nc,syntax_error
        push    bc
        call    nextc
        call    eval_int
        ld      (ix+0),e
        call    comma
        call    eval_int
        ld      (ix+1),e
        call    comma
        call    eval_int
        ld      (ix+2),e
        pop     bc
        inc     ix
        inc     ix
        inc     ix
        inc     b
        jr      _env_section
_env_done:
        pop     de                      ;E = 0 ENV, 1 ENT
        push    hl
        ld      a,b
        ld      (env_par),a
        ld      a,(env_num)
        ld      c,a
        ld      hl,env_par
        dec     e
        jr      z,_env_ent
        ld      a,c
        call    SOUND_AMPL_ENVELOPE
        pop     hl
        ret
_env_ent:
        ld      a,(env_neg)
        bit     7,a
        ld      a,c
        jr      z,_env_ent_go
        neg
        ld      c,a
        ld      a,(env_par)
        or      $80                     ;repeating
        ld      (env_par),a
        ld      a,c
_env_ent_go:
        call    SOUND_TONE_ENVELOPE
        pop     hl
        ret

;;=RELEASE channels
cmd_release_fw:
        call    eval_byte
        push    hl
        call    SOUND_RELEASE
        pop     hl
        ret

;;=CODEMEM (BASIC5)
;The bytes free for the program in its five blocks (a real when it's over 32767).
fn_codemem:
        push    hl
        call    codemem_bytes
        ld      hl,fac
        xor     a
        call    BINARY_TO_REAL
        ld      a,T_REAL
        ld      (fac_t),a
        pop     hl
        ret

;;=BASIC
;Which BASIC this is: 5 (a real). BASIC 1.1 reads the word as a variable: 0. So b=BASIC tells a
;program typed (or MERGEd as text) into either which one runs it.
fn_basic:
        push    hl
        ld      hl,5
        ld      (fac),hl
        ld      hl,0
        ld      (fac+2),hl
        ld      hl,fac
        xor     a
        call    BINARY_TO_REAL
        ld      a,T_REAL
        ld      (fac_t),a
        pop     hl
        ret

;;=codemem bytes
;The free program space: its bytes (4) at fac, over the program's blocks (0 to prog_n-1).
codemem_bytes:
        ld      hl,0
        ld      (fac),hl
        ld      (fac+2),hl
        ld      a,(prog_n)
        ld      c,a
        dec     c                       ;(C: the last block counted; -1: none)
_codemem_all:
        ld      b,0
_codemem_blk:
        ld      a,c
        cp      b
        ret     c
        bit     7,c
        ret     nz
        ld      a,b
        call    get_blk_end
        ld      a,h
        or      l
        ld      de,WIN_HI-BLK_LO-2      ;(a block not in use: all of it)
        jr      z,_codemem_add
        ld      a,b
        call    blk_room
        ex      de,hl
_codemem_add:
        ld      hl,(fac)
        add     hl,de
        ld      (fac),hl
        jr      nc,_codemem_next
        ld      hl,(fac+2)
        inc     hl
        ld      (fac+2),hl
_codemem_next:
        inc     b
        jr      _codemem_blk

;;=SQ(channel)
fn_sq_fw:
        call    fac_byte
        call    SOUND_CHECK
        ld      l,a
        ld      h,0
        jp      fac_set_int
