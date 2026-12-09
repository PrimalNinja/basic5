;; time.asm - (ROM C) TIME$ and DATE$, read and set, from the clock TIME USING names.
;;
;;   TIME USING n       the clock: 0 the firmware's timer (no clock fitted), 1 a SYMBiFACE II's,
;;                      2 a Nova's, 3 the M4's, 4 the Pi's, 5 a LambdaSpeak 3's
;;   TIME$              "HH:MM:SS", 24 hours ("" if the clock gives nothing that is a time)
;;   DATE$              "YYYY-MM-DD" ("" if there is no date)
;;   TIME$ = "HH:MM:SS"   DATE$ = "YYYY-MM-DD"    set the clock (0, 1 and 2; Improper argument
;;                      on the M4, the Pi and the LambdaSpeak, which can't be set from here)
;;
;; Without TIME USING the first TIME$ or DATE$ looks for a clock: a SYMBiFACE II, a Nova, the
;; M4, the Pi (cyborgpi.rom fitted), and then the firmware's timer. The LambdaSpeak isn't looked
;; for (that is a write to &FBEE, which makes other speech boards talk): TIME USING 5 says it.
;;
;; Clock 0 counts in the firmware's own timer (TIME, 300ths of a second: TIME$ = sets it, so
;; TIME jumps), and keeps the date it is given without moving it on.

T_F             equ     num_buf         ;hour, minute, second, year (0-99), month, day
T_S             equ     num_buf + 8     ;a string being made; a clock's bytes (10)
NOVA_MAP        equ     $fe82
NOVA_CTL        equ     $7ff8           ;the Nova's page 3 at &6000: its clock's 8 bytes

;;=fn times
;TIME$ (A = 0) or DATE$ (A = 1): FAC = the string. HL (the text) kept.
fn_times:
        push    hl
        push    af
        call    time_get
        pop     bc                      ;B = which
        ld      c,0
        jr      nc,_ft_str
        ld      hl,T_S
        ld      de,T_F
        dec     b
        jr      z,_ft_date
        ld      b,':'
        ld      c,8
        jr      _ft_three
_ft_date:
        ld      a,(T_F+4)
        or      a
        ld      c,0
        jr      z,_ft_str               ;(no date)
        ld      (hl),'2'
        inc     hl
        ld      (hl),'0'
        inc     hl
        ld      de,T_F+3
        ld      b,'-'
        ld      c,10
_ft_three:
        ld      a,(de)
        call    t_two
        ld      (hl),b
        inc     hl
        inc     de
        ld      a,(de)
        call    t_two
        ld      (hl),b
        inc     hl
        inc     de
        ld      a,(de)
        call    t_two
_ft_str:
        push    bc
        call    new_str                 ;DE = its bytes
        pop     bc
        ld      a,c
        or      a
        jr      z,_ft_done
        ld      hl,T_S
        ld      b,0
        ldir
_ft_done:
        pop     hl
        ret
;A (0-99) as two digits at HL. BC, DE kept.
t_two:
        push    bc
        ld      c,'0'-1
_tt_tens:
        inc     c
        sub     10
        jr      nc,_tt_tens
        add     a,10+'0'
        ld      (hl),c
        inc     hl
        ld      (hl),a
        inc     hl
        pop     bc
        ret

;;=time get
;T_F = the time and date from the clock: C if it is one (hour < 24, minute and second < 60,
;month to 12, day to 31, year to 99).
time_get:
        call    time_dev_a
        or      a
        jr      nz,_tg_1
        call    sw_read
        jr      _tg_check
_tg_1:
        dec     a
        jr      nz,_tg_2
        call    sf2_read
        jr      _tg_check
_tg_2:
        dec     a
        jr      nz,_tg_3
        call    nova_read
        jr      _tg_check
_tg_3:
        dec     a
        jr      nz,_tg_4
        call    m4_time
        ret     nc
        jr      _tg_text
_tg_4:
        dec     a
        jr      nz,_tg_5
        call    pi_time
_tg_text:
        call    text_read
        jr      _tg_check
_tg_5:
        call    ls_read
_tg_check:
        ret     nc
;T_F a time and date? C if so
time_ok:
        ld      hl,T_F
        ld      de,_tg_limits
        ld      b,6
_tg_limit:
        ld      a,(de)
        ld      c,a
        ld      a,(hl)
        cp      c
        ret     nc                      ;(not below its limit: NC)
        inc     hl
        inc     de
        djnz    _tg_limit
        scf
        ret
_tg_limits:
        defb    24,60,60,100,13,32

;;=time dev a
;A = the clock (0-5): looked for the first time.
time_dev_a:
        ld      a,(time_dev)
        or      a
        jr      nz,_td_have
        call    sf2_read
        call    c,time_ok
        ld      b,1
        jr      c,_td_set
        call    nova_read
        call    c,time_ok
        ld      b,2
        jr      c,_td_set
        ld      b,0
        call    romd_probe              ;(the M4's and the Pi's are ROM D's)
        jr      nz,_td_set
        call    m4_time
        jr      nc,_td_pi
        call    text_read
        call    time_ok
        ld      b,3
        jr      c,_td_set
_td_pi:
        call    pi_there
        ld      b,4
        jr      c,_td_set
        ld      b,0
_td_set:
        ld      a,b
        or      $80
        ld      (time_dev),a
_td_have:
        and     $7f
        ret

;;=sw read
;The firmware's timer as a time of day, and the date kept: C.
sw_read:
        call    KL_TIME_PLEASE          ;DEHL = 300ths of a second
        ld      bc,300
        call    div32                   ;DEHL = seconds
        ld      bc,3600
        call    div32                   ;DEHL = hours, BC = the seconds over
        push    bc
        ld      bc,24
        call    div32                   ;BC = the hour of the day
        ld      a,c
        ld      (T_F),a
        pop     hl
        ld      de,0
        ld      bc,60
        call    div32
        ld      a,l
        ld      (T_F+1),a
        ld      a,c
        ld      (T_F+2),a
        ld      hl,sw_date
        ld      de,T_F+3
        ld      bc,3
        ldir
        scf
        ret
;DEHL / BC: DEHL = how many, BC = what is left (T_S's first word used).
div32:
        ld      (T_S),bc
        ld      bc,0
        ld      a,32
_d32_bit:
        add     hl,hl
        rl      e
        rl      d
        rl      c
        rl      b
        push    hl
        push    de
        ld      hl,(T_S)
        ex      de,hl                   ;DE = the divisor
        ld      h,b
        ld      l,c
        or      a
        sbc     hl,de
        jr      c,_d32_no
        ld      b,h
        ld      c,l
        pop     de
        pop     hl
        inc     l
        jr      _d32_next
_d32_no:
        pop     de
        pop     hl
_d32_next:
        dec     a
        jr      nz,_d32_bit
        ret

;;=sf2 read
;A SYMBiFACE II's clock (a DS12887: register number to &FD15, its value at &FD14), whichever
;way it is set (BCD or binary, 12 or 24 hours): T_F, C. NC: there is none.
sf2_read:
        ld      e,0
_sf_wait:
        ld      a,$0a                   ;status A: bit 7 while the time is being updated
        call    sf2_in
        cp      $ff
        jr      z,_sf_none
        rla
        jr      nc,_sf_ready
        dec     e
        jr      nz,_sf_wait
_sf_none:
        or      a
        ret
_sf_ready:
        ld      a,$0b                   ;status B: bit 2 binary (else BCD), bit 1 24 hours (else 12)
        call    sf2_in
        ld      d,a
        ld      a,4
        call    sf2_in
        bit     1,d
        jr      nz,_sf_h24
        ld      e,a                     ;12 hours: bit 7 is PM, and 12 is the hour 0
        and     $7f
        call    _sf_bin
        cp      12
        jr      nz,_sf_pm
        xor     a
_sf_pm:
        bit     7,e
        jr      z,_sf_hour
        add     a,12
        jr      _sf_hour
_sf_h24:
        call    _sf_bin
_sf_hour:
        ld      hl,T_F
        ld      (hl),a
        ld      e,5
        ld      bc,_sf_regs
_sf_reg:
        inc     hl
        ld      a,(bc)
        inc     bc
        push    bc
        call    sf2_in
        call    _sf_bin
        pop     bc
        ld      (hl),a
        dec     e
        jr      nz,_sf_reg
        scf
        ret
_sf_regs:
        defb    2,0,9,8,7               ;minutes, seconds, year, month, day
;A as the clock gives it: A = the number (D = status B). HL, DE kept.
_sf_bin:
        bit     2,d
        ret     nz
bcd_bin:
        push    bc
        ld      c,a
        and     $f0
        rrca
        ld      b,a                     ;8 x its tens
        rrca
        rrca
        add     a,b                     ;10 x
        ld      b,a
        ld      a,c
        and     15
        add     a,b
        pop     bc
        ret
;A = a number (0-99): A = it in BCD. BC kept.
bin_bcd:
        push    bc
        ld      b,0
_bb_tens:
        cp      10
        jr      c,_bb_got
        sub     10
        inc     b
        jr      _bb_tens
_bb_got:
        ld      c,a
        ld      a,b
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        or      c
        pop     bc
        ret
;A = one of the clock's registers: A = its value.
sf2_in:
        push    bc
        ld      bc,$fd15
        out     (c),a
        dec     c
        in      a,(c)
        pop     bc
        ret
;A = one of the clock's registers, E = its value.
sf2_out:
        push    bc
        ld      bc,$fd15
        out     (c),a
        dec     c
        out     (c),e
        pop     bc
        ret

;;=sf2 write
;B = 0 the time, 1 the date, from T_F: written the way the clock is set.
sf2_write:
        ld      a,$0b
        call    sf2_in
        ld      d,a                     ;D = status B
        or      $80                     ;the clock held
        ld      e,a
        ld      a,$0b
        call    sf2_out
        dec     b
        jr      z,_sfw_date
        ld      a,(T_F)
        bit     1,d
        jr      nz,_sfw_hour
        ld      c,0                     ;12 hours: 0 is 12, bit 7 PM
        cp      12
        jr      c,_sfw_am
        sub     12
        ld      c,$80
_sfw_am:
        or      a
        jr      nz,_sfw_h12
        ld      a,12
_sfw_h12:
        call    _sfw_fmt
        or      c
        jr      _sfw_hput
_sfw_hour:
        call    _sfw_fmt
_sfw_hput:
        ld      e,a
        ld      a,4
        call    sf2_out
        ld      a,(T_F+1)
        call    _sfw_fmt
        ld      e,a
        ld      a,2
        call    sf2_out
        ld      a,(T_F+2)
        call    _sfw_fmt
        ld      e,a
        xor     a
        call    sf2_out
        jr      _sfw_run
_sfw_date:
        ld      a,(T_F+3)
        call    _sfw_fmt
        ld      e,a
        ld      a,9
        call    sf2_out
        ld      a,(T_F+4)
        call    _sfw_fmt
        ld      e,a
        ld      a,8
        call    sf2_out
        ld      a,(T_F+5)
        call    _sfw_fmt
        ld      e,a
        ld      a,7
        call    sf2_out
_sfw_run:
        ld      e,d
        res     7,e
        ld      a,$0b
        jp      sf2_out
;A = a number: A = it as the clock keeps it (D = status B).
_sfw_fmt:
        bit     2,d
        ret     nz
        jp      bin_bcd

;;=nova read
;A Nova's clock: its page 3 over &6000-&7FFF, the registers held (bit 6 of its control byte),
;read (BCD) and let go. T_F, C. NC: no Nova (the 8 bytes there are the same with it mapped).
;Interrupts off: the program's memory is under it. The memory's byte at the control byte's
;address is put back after, in case a write goes through to it.
nova_read:
        di
        ld      hl,NOVA_CTL
        ld      de,T_S
        ld      bc,8
        ldir                            ;what the memory has there
        ld      bc,NOVA_MAP
        ld      a,$6b
        out     (c),a
        ld      a,(NOVA_CTL)
        and     $3f                     ;(its low bits are the clock's calibration: kept)
        or      $40
        ld      (NOVA_CTL),a
        ld      hl,NOVA_CTL + 1         ;seconds, minutes, hours, weekday, date, month, year
        ld      de,T_S
        ld      b,7
        ld      c,0                     ;C = 0 if they are all as the memory's
_nr_same:
        inc     de
        ld      a,(de)
        cp      (hl)
        jr      z,_nr_next
        inc     c
_nr_next:
        inc     hl
        djnz    _nr_same
        ld      a,(NOVA_CTL + 3)
        and     $3f
        call    bcd_bin
        ld      (T_F),a
        ld      a,(NOVA_CTL + 2)
        and     $7f
        call    bcd_bin
        ld      (T_F+1),a
        ld      a,(NOVA_CTL + 1)
        and     $7f
        call    bcd_bin
        ld      (T_F+2),a
        ld      a,(NOVA_CTL + 7)
        call    bcd_bin
        ld      (T_F+3),a
        ld      a,(NOVA_CTL + 6)
        and     $1f
        call    bcd_bin
        ld      (T_F+4),a
        ld      a,(NOVA_CTL + 5)
        and     $3f
        call    bcd_bin
        ld      (T_F+5),a
        ld      a,(NOVA_CTL)
        and     $3f
        ld      (NOVA_CTL),a
        ld      b,c
        call    nova_out
        ld      a,b
        or      a
        ret     z                       ;(NC)
        scf
        ret
;The Nova out of the memory, the memory's own 8 bytes there put back, interrupts on. B kept.
nova_out:
        push    bc
        ld      bc,NOVA_MAP
        xor     a
        out     (c),a
        ld      hl,T_S
        ld      de,NOVA_CTL
        ld      bc,8
        ldir
        pop     bc
        ei
        ret

;;=nova write
;B = 0 the time, 1 the date, from T_F: the registers loaded with the clock's write bit on.
nova_write:
        di
        push    bc
        ld      hl,NOVA_CTL
        ld      de,T_S
        ld      bc,8
        ldir
        ld      bc,NOVA_MAP
        ld      a,$6b
        out     (c),a
        pop     bc
        ld      a,(NOVA_CTL)
        and     $3f
        or      $80
        ld      (NOVA_CTL),a
        dec     b
        jr      z,_nw_date
        ld      a,(T_F)
        call    bin_bcd
        ld      (NOVA_CTL + 3),a
        ld      a,(T_F+1)
        call    bin_bcd
        ld      (NOVA_CTL + 2),a
        ld      a,(T_F+2)
        call    bin_bcd
        ld      (NOVA_CTL + 1),a        ;(bit 7 clear: the clock runs)
        jr      _nw_run
_nw_date:
        ld      a,(T_F+3)
        call    bin_bcd
        ld      (NOVA_CTL + 7),a
        ld      a,(T_F+4)
        call    bin_bcd
        ld      (NOVA_CTL + 6),a
        ld      a,(T_F+5)
        call    bin_bcd
        ld      (NOVA_CTL + 5),a
_nw_run:
        ld      a,(NOVA_CTL)
        and     $3f
        ld      (NOVA_CTL),a
        jp      nova_out

;;=ls read
;A LambdaSpeak 3's clock (in its Epson or DECtalk mode): &D3 to &D8 to &FBEE, and the hour,
;minute, second, year, month and date read back, each a moment after it is asked for. T_F, C.
ls_read:
        ld      hl,T_F
        ld      e,$d3
_ls_reg:
        ld      bc,$fbee
        out     (c),e
        ld      bc,1500                 ;(about 10ms: the board reads its clock)
_ls_wait:
        dec     bc
        ld      a,b
        or      c
        jr      nz,_ls_wait
        ld      bc,$fbee
        in      a,(c)
        ld      (hl),a
        inc     hl
        inc     e
        ld      a,e
        cp      $d9
        jr      c,_ls_reg
        scf
        ret

;;=text read
;ZBUF = "hh:mm:ss yyyy-mm-dd" (the M4's and the Pi's): T_F, C.
text_read:
        ld      hl,ZBUF
        ld      de,T_F
        call    _txr_two
        inc     hl
        call    _txr_two
        inc     hl
        call    _txr_two
        inc     hl
        inc     hl
        inc     hl
        call    _txr_two
        inc     hl
        call    _txr_two
        inc     hl
        call    _txr_two
        scf
        ret
;two digits at HL: the number to (DE). A value that isn't digits makes one too big to be a time.
_txr_two:
        call    _txr_digit
        ld      b,a
        add     a,a
        add     a,a
        add     a,b
        add     a,a
        ld      b,a
        call    _txr_digit
        add     a,b
        ld      (de),a
        inc     de
        ret
_txr_digit:
        ld      a,(hl)
        inc     hl
        sub     '0'
        cp      10
        ret     c
        ld      a,1                     ;(not a digit: noted)
        ld      (T_S+9),a
        xor     a
        ret

;;=time set
;TIME$ = string (B = 0) or DATE$ = string (B = 1): HL at the string.
time_set:
        push    bc
        call    eval_str
        pop     bc
        push    hl
        push    bc
        ld      hl,T_F                  ;(the half not given: 0)
        ld      de,T_F+1
        ld      (hl),0
        ld      bc,5
        ldir
        xor     a
        ld      (T_S+9),a
        pop     bc
        push    bc
        ld      hl,(fac+1)
        ld      a,(fac)
        dec     b
        jr      z,_tset_date
        cp      8
        jp      nz,improper
        ld      de,T_F
        ld      c,':'
        jr      _tset_three
_tset_date:
        cp      10
        jp      nz,improper
        inc     hl                      ;(the century isn't kept)
        inc     hl
        ld      de,T_F+3
        ld      c,'-'
_tset_three:
        call    _txr_two
        ld      a,(hl)
        cp      c
        jp      nz,improper
        inc     hl
        call    _txr_two
        ld      a,(hl)
        cp      c
        jp      nz,improper
        inc     hl
        call    _txr_two
        ld      a,(T_S+9)
        or      a
        jp      nz,improper
        pop     bc
        push    bc
        dec     b
        jr      nz,_tset_ok
        ld      hl,(T_F+4)              ;a date: its month and day aren't 0
        ld      a,l
        or      a
        jp      z,improper
        ld      a,h
        or      a
        jp      z,improper
_tset_ok:
        call    time_ok
        jp      nc,improper
        call    time_dev_a
        pop     bc
        or      a
        jr      nz,_tset_1
        dec     b                       ;no clock: the firmware's timer; the date kept
        jr      z,_tset_swd
        ld      hl,0                    ;DEHL = hours x 1080000 + minutes x 18000 + seconds x 300
        ld      d,h
        ld      e,l
        ld      bc,$0010
        ld      (T_S),bc
        ld      bc,$7ac0
        ld      a,(T_F)
        call    _tset_add
        ld      bc,0
        ld      (T_S),bc
        ld      bc,18000
        ld      a,(T_F+1)
        call    _tset_add
        ld      bc,300
        ld      a,(T_F+2)
        call    _tset_add
        call    KL_TIME_SET
        pop     hl
        ret
_tset_swd:
        ld      hl,T_F+3
        ld      de,sw_date
        ld      bc,3
        ldir
        pop     hl
        ret
_tset_1:
        dec     a
        jr      nz,_tset_2
        call    sf2_write
        pop     hl
        ret
_tset_2:
        dec     a
        jp      nz,improper             ;(the M4's, the Pi's and the LambdaSpeak's aren't set from here)
        call    nova_write
        pop     hl
        ret
;DEHL = DEHL + A x (T_S's word : BC)
_tset_add:
        or      a
        ret     z
        add     hl,bc
        push    hl
        ld      hl,(T_S)
        adc     hl,de
        ex      de,hl
        pop     hl
        dec     a
        jr      _tset_add
