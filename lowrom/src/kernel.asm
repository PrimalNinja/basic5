;; kernel.asm - the boot, the interrupt's work, the ROMs (walk, background init, RSX commands),
;; the time, the bank switch.


;;=boot
;From RST 0 (a reset, or the power coming on).
boot:
        di
        im      1
        ld      sp,STACK_TOP
        ld      bc,$7f00 + $c0          ;the RAM as it is at power on
        out     (c),c
        ld      bc,$7f00 + GA_CFG0 + 1 + 8
        out     (c),c
        ld      bc,$df00
        out     (c),c
        ld      bc,$f782                ;the PPI: A out, B in, C out
        out     (c),c
        ld      bc,$f600
        out     (c),c
        ld      hl,crtc_regs            ;the CRTC (PAL)
        ld      bc,$bc00
_boot_crtc:
        out     (c),c
        ld      a,(hl)
        inc     b
        out     (c),a
        dec     b
        inc     hl
        inc     c
        ld      a,c
        cp      16
        jr      c,_boot_crtc
        ;the firmware's RAM: variables cleared, the high kernel, restarts and jumpblock copied
        ld      hl,FW_VARS
        ld      de,FW_VARS + 1
        ld      bc,FW_VARS_END - FW_VARS - 1
        ld      (hl),0
        ldir
        exx
        ld      bc,$7f00 + GA_CFG0 + 1 + 8      ;BC': the gate array's port, the mode/ROM byte
        exx                             ;(cur_rom 0: cleared)
        ld      hl,HK_IMAGE
        ld      de,HK_BASE
        ld      bc,HK_IMAGE_END - HK_IMAGE
        ldir
        ld      hl,0                    ;the restarts: RAM's own copy
        ld      d,h
        ld      e,l
        ld      bc,$40
        ldir                            ;(writes go to the RAM under the ROM)
        ld      a,$c9
        ld      ($0030),a               ;the user restart: RET until a program sets it
        call    jump_restore
        call    fw_reset_all            ;every pack to its start
        ;the foreground program: ROM 0 if it's one, else nothing to run
        ld      c,0
        call    kl_probe_rom
        and     $7f
        jr      nz,_boot_none
        ld      hl,$c006
        ld      c,0
        jr      mc_start_program
_boot_none:
        ld      hl,msg_noprog
        call    txt_out_str
        halt                            ;(interrupts off: stopped)
msg_noprog:
        defb    "No ROM",0

crtc_regs:
        defb    63, 40, 46, $8e, 38, 0, 25, 30, 0, 7, 0, 0, $30, 0, 0, 0

;;=txt out str
;HL = a string ending in 0: out through TXT OUTPUT.
txt_out_str:
        ld      a,(hl)
        or      a
        ret     z
        call    txt_output
        inc     hl
        jr      txt_out_str

;;=fw reset all
;Every pack to its start (MC START PROGRAM's, and the boot's).
fw_reset_all:
        call    kl_reset
        call    km_initialise
        call    scr_initialise
        call    txt_initialise
        call    gra_initialise
        call    sound_reset
        call    cas_initialise
        jp    mc_reset_printer

;;=MC START PROGRAM
;HL = the program's entry, C = its ROM byte. Everything reset, then the program entered with
;DE = &0040 (the first free byte), HL = &ABFF (the last).
mc_start_program:
        di
        ld      sp,STACK_TOP
        push    hl
        push    bc
        call    fw_reset_all
        pop     bc
        pop     hl
        jp      hk_start

;;=MC BOOT PROGRAM
;HL = a loader routine (in RAM or the lower ROM): everything quietened, the loader run; it
;returns C with HL = the program's entry (RAM, both ROMs off), or NC: then the foreground ROM
;starts again.
mc_boot_program:
        di
        ld      sp,STACK_TOP
        push    hl
        call    kl_reset
        call    sound_reset
        call    km_reset
        ei
        pop     hl
        call    _mbp_call
        jr      nc,_mbp_fail
        ld      c,$ff
        jr      mc_start_program
_mbp_fail:
        ld      a,(fg_rom)
        ld      c,a
        ld      hl,$c006
        jr      mc_start_program
_mbp_call:
        jp      (hl)

;;=KL CHOKE OFF
;All events, tickers and the sound stopped. Exit: B = the foreground ROM, C = its byte... DE =
;its entry (&C006).
kl_choke_off:
        call    kl_reset
        call    sound_reset
        ld      a,(fg_rom)
        ld      b,a
        ld      c,a
        ld      de,$c006
        ret

;;=kl reset
;The event lists, queues and the RSX chain emptied (and the time kept).
kl_reset:
        di
        ld      hl,0
        ld      (ff_head),hl
        ld      (fast_head),hl
        ld      (tick_head),hl
        ld      (sync_head),hl
        ld      (async_head),hl
        ld      (rsx_head),hl
        xor     a
        ld      (sync_cur),a
        ld      (ev_off),a
        ld      (sync_floor),a
        ld      (int_phase),a
        ld      hl,rom_iy
        ld      b,32
_klr_iy:
        ld      (hl),0
        inc     hl
        djnz    _klr_iy
        ei
        ret

;;---------------------------------------------------------------------- the interrupt's work
;;=int main
;(From hk_int, the lower ROM on, in the other register set: HL', DE' and A are free there, C'
;is the ROM state.) The time; the frame flyback's list when the vsync is on (once a frame);
;the fast tickers; then by the count since the flyback: the sound at 100 a second, the keys
;and tickers at 50; then the waiting asynchronous events. A tick with none of that to do
;touches nothing else: the program's own registers are only brought back (and kept) round a
;piece of real work (im_do), which then sees the tick out.
int_main:
        ld      hl,time                 ;the time, in 1/300ths
        inc     (hl)
        jr      z,_im_carry
_im_t:  ld      a,PORT_PPI_B
        in      a,(0)
        rra
        jr      c,_im_vs
        ld      hl,(fast_head)
        ld      a,h
        or      l
        jr      nz,_im_fast
        ld      hl,int_phase
        inc     (hl)
        ld      a,(hl)                  ;1-6
        dec     a
        jr      z,_im_snd
        dec     a
        jr      z,_im_50
        cp      2
        jr      z,_im_snd               ;(4)
        cp      4
        jr      c,_im_ev
        ld      (hl),0                  ;(6: round again)
_im_ev: ld      hl,(async_head)
        ld      a,h
        or      l
        ret     z
        ld      hl,async_run
;;=im do: HL' = a routine: run with the program's registers current (and kept: BC, DE, HL,
;;IX, IY; AF is hk_int's to keep). Back in the other set, interrupts off.
im_do:  push    hl
        exx
        ex      (sp),hl
        push    de
        push    bc
        push    ix
        push    iy
        call    _im_jp
        di
        pop     iy
        pop     ix
        pop     bc
        pop     de
        pop     hl
        exx
        ret
_im_jp: jp      (hl)
_im_carry:
        inc     hl
        inc     (hl)
        jr      nz,_im_t
        inc     hl
        inc     (hl)
        jr      nz,_im_t
        inc     hl
        inc     (hl)
        jr      _im_t
_im_vs: ld      hl,im_vs_work
        jr      im_do
_im_fast:
        ld      hl,im_fast_work
        jr      im_do
_im_50: ld      hl,tick_50
        jr      im_do
_im_snd:
        ld      a,(snd_any)             ;(nothing queued or playing: nothing to do)
        or      a
        jr      z,_im_ev
        ld      hl,im_snd_work
        jr      im_do
;;=the ticks with work in them (the program's registers current, from im_do)
;the frame flyback's: its list, the fast tickers, the count from here (1: the sound's)
im_vs_work:
        ld      a,1
        ld      (int_phase),a
        call    frame_fly
        call    fast_tick
        ld      a,(snd_any)
        or      a
        call    nz,sound_tick
        jp      async_run
;one with fast tickers: them, then the rest as int main's
im_fast_work:
        call    fast_tick
        ld      hl,int_phase
        inc     (hl)
        ld      a,(hl)
        dec     a
        jr      z,im_snd_work
        dec     a
        jr      z,tick_50
        cp      2
        jr      z,im_snd_work
        cp      4
        jp      c,async_run
        ld      (hl),0
        jp      async_run
im_snd_work:
        call    sound_tick
        jp      async_run
;;=tick 50
;The keyboard, then the tickers (50 a second), then the events.
tick_50:
        call    KM_SCAN_KEYS
        call    tickers
        jp      async_run

;;---------------------------------------------------------------------- ROMs
;;=KL ROM WALK
;DE = the first usable byte, HL = the last: each background ROM (15 down to 0) is started
;(KL INIT BACK); exit: DE and HL moved past what they took.
kl_rom_walk:
        ld      c,15
_krw_loop:
        push    bc
        call    kl_init_back
        pop     bc
        dec     c
        jp      p,_krw_loop
        ret

;;=KL INIT BACK
;C = a ROM, DE = the first usable byte, HL = the last. If it's a background ROM, its start
;(&C006) runs with the ROM selected, and takes RAM from HL down (and DE up); the area it took
;(HL+1 after) is kept for it, and it gets IY = that when it's far-called; 4 more bytes are
;taken below that (as the 6128's firmware does). Exit: DE, HL.
kl_init_back:
        ld      a,c
        cp      16
        ret     nc
        push    hl
        push    de
        call    kl_probe_rom
        pop     de
        pop     hl
        and     $7f
        cp      1
        ret     nz
        push    bc
        push    hl
        push    de
        call    hk_rom_select           ;(the routine runs with the lower ROM on: as from here)
        pop     de
        pop     hl
        push    bc                      ;the ROM and state before
        call    $c006                   ;DE, HL: the RAM it may use; exit: what's left
        pop     bc
        push    af
        call    hk_rom_deselect
        pop     af
        pop     bc                      ;C = the ROM
        ret     nc                      ;(NC from it: not wanted, nothing kept for it)
        push    hl
        push    de
        push    bc
        inc     hl                      ;its area: HL+1
        ex      de,hl
        ld      a,c
        add     a,a
        ld      l,a
        ld      h,0
        ld      bc,rom_iy
        add     hl,bc
        ld      (hl),e
        inc     hl
        ld      (hl),d
        pop     bc                      ;C = the ROM
        pop     de
        pop     hl
        dec     hl                      ;4 bytes more below it: the ROM's link in the commands'
        dec     hl                      ;chain (as the 6128's firmware: ROMs walk and change it)
        dec     hl
        push    bc
        ld      b,0                     ;(a ROM's link: its number, then 0)
        call    kl_log_ext
        pop     bc
        dec     hl
        ret

;;=KL LOG EXT
;BC = an RSX table (its name table's address, then its jumps), HL = 4 bytes of RAM for the
;chain: the table joins the RSXs that KL FIND COMMAND searches (first).
kl_log_ext:
        di
        push    de
        ld      de,(rsx_head)
        ld      (rsx_head),hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ld      (hl),c
        inc     hl
        ld      (hl),b
        dec     hl
        dec     hl
        dec     hl
        pop     de
        ei
        ret

;;=KL FIND COMMAND
;HL = a command's name (its last character with bit 7 set). Searched for in the logged RSX
;tables, then the ROMs (0-15) in turn: C if found, HL = its routine, C = its ROM byte. A
;foreground ROM's name starts that program (no return). NC if not found.
kl_find_command:
        ld      (fc_name),hl
        ld      hl,(rsx_head)
_kfc_rsx:
        ld      a,h
        or      l
        jr      z,_kfc_roms
        push    hl
        inc     hl
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)                  ;DE = the table, or a ROM's number (D = 0)
        ld      a,d
        or      a
        jr      z,_kfc_back
        ex      de,hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)                  ;DE = the names
        inc     hl                      ;HL = its jumps
        push    hl
        call    fc_names                ;C if found: A = its number
        pop     hl
        ld      c,$ff                   ;(in RAM: both ROMs off)
        jr      _kfc_link
_kfc_back:
        ld      c,e                     ;a background ROM: its names at (&C004), jumps at &C006
        call    fc_rom
        ld      hl,$c006
_kfc_link:
        jr      c,_kfc_found
        pop     hl
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        jr      _kfc_rsx
_kfc_found:
        pop     de
_kfc_entry:
        ld      e,a                     ;HL + 3A
        add     a,a
        add     a,e
        ld      e,a
        ld      d,0
        add     hl,de
        scf
        ret
;the foreground ROMs (0-15)
_kfc_roms:
        ld      c,0
_kfc_rom:
        push    bc
        call    kl_probe_rom
        pop     bc
        and     $7f
        jr      nz,_kfc_next
        call    fc_rom
        jr      nc,_kfc_next
        ld      hl,$c006
        call    _kfc_entry
        jp      mc_start_program        ;a foreground ROM: start it
_kfc_next:
        inc     c
        ld      a,c
        cp      16
        jr      c,_kfc_rom
        or      a
        ret

;;=fc rom
;C = a ROM: C if the name at (fc_name) is in its name table, A = its number. C kept.
fc_rom:
        push    bc
        call    hk_rom_select
        ld      de,($c004)
        push    bc
        call    fc_names
        pop     bc
        push    af
        call    hk_rom_restore
        pop     af
        pop     bc
        ret

;;=fc names
;DE = a name table (names with bit 7 on their last character, 0 after the last): C if the name
;at (fc_name) is in it, A = its number. (DE in a ROM: the ROM is selected.)
fc_names:
        ld      b,0
_fcn_name:
        ld      a,(de)
        or      a
        ret     z                       ;(NC)
        ld      hl,(fc_name)
_fcn_ch:
        ld      a,(de)
        ld      c,a
        rst     $20                     ;(RAM LAM: the name can be under the lower ROM)
        cp      c
        jr      nz,_fcn_skip
        inc     de
        inc     hl
        bit     7,c
        jr      z,_fcn_ch
        ld      a,b
        scf
        ret
_fcn_skip:
        ld      a,(de)
        inc     de
        bit     7,a
        jr      z,_fcn_skip
        inc     b
        jr      _fcn_name

;;=KL PROBE ROM
;C = a ROM: A = its class, L = its mark, H = its version. The selection is left as it was.
kl_probe_rom:
        push    bc
        call    hk_rom_select
        ld      hl,($c001)
        ld      a,($c000)
        push    af
        call    hk_rom_restore
        pop     af
        pop     bc
        ret

;;=KL POLL SYNCHRONOUS
;C if a synchronous event is waiting that is above the one running (and not held back by
;KL EVENT DISABLE). A corrupt.
kl_poll_sync:
        push    hl
        ld      hl,(sync_head)
        ld      a,h
        or      l
        jr      z,_hps_no
        inc     hl
        inc     hl
        inc     hl
        ld      a,(hl)                  ;its class
        and     $5e                     ;express and priority
        ld      hl,sync_floor
        cp      (hl)
        jr      z,_hps_no
        ccf                             ;C if above
_hps_no:
        pop     hl
        ret

kl_scan_needed:                         ;(the keys are scanned at the next interrupt: the count
        ld      a,1                     ;put to just before the 50 a second work)
        ld      (int_phase),a
        ret

;;---------------------------------------------------------------------- the time
;;=KL TIME PLEASE: DEHL = the time (1/300ths of a second since it was set).
kl_time_please:
        di
        ld      hl,(time)
        ld      de,(time + 2)
        ei
        ret
;;=KL TIME SET: DEHL = the time.
kl_time_set:
        di
        ld      (time),hl
        ld      (time + 2),de
        ei
        ret

;;=KL BANK SWITCH
;A = a RAM configuration (0-7, or &C0-&FF): set. Exit: A = the one before.
kl_bank_switch:
        push    bc
        and     $3f
        or      $c0
        ld      b,a
        ld      a,(ram_cfg)
        push    af
        ld      a,b
        ld      (ram_cfg),a
        ld      b,PORT_GA
        out     (c),a
        pop     af
        and     $07
        pop     bc
        ret

;;=JUMP RESTORE
;The main jumpblock and the indirections back as they were at the start.
jump_restore:
        push    bc
        push    de
        push    hl
        ld      hl,0
        ld      (jr_prev),hl
        ld      hl,JB_IMAGE
        ld      de,JB_BASE
        ld      bc,(JB_COUNT << 8) | $cf        ;RST 1, low address (upper ROM off)
        call    _jr_make
        ld      bc,(JBM_COUNT << 8) | $ef       ;RST 5, a lower ROM address (the maths)
        call    _jr_make
        ld      bc,(IND_COUNT << 8) | $c3       ;JP
        call    _jr_make
        pop     hl
        pop     de
        pop     bc
        ret
_jr_make:                               ;(the addresses packed: see jumpblock.asm)
        ld      a,c
        ld      (de),a
        inc     de
        push    de
        ld      de,(jr_prev)
        ld      a,(hl)
        inc     hl
        cp      $80
        jr      nz,_jr_d
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        jr      _jr_s
_jr_d:  push    hl                      ;DE + A (signed)
        ld      l,a
        rla
        sbc     a,a
        ld      h,a
        add     hl,de
        ex      de,hl
        pop     hl
_jr_s:  ld      (jr_prev),de
        ex      (sp),hl                 ;HL -> where it goes
        ld      (hl),e
        inc     hl
        ld      a,c
        cp      $cf                     ;(RST 1's: bit 15 set; not RST 5's or JP's)
        ld      a,d
        jr      nz,_jr_jp
        or      $80
_jr_jp: ld      (hl),a
        inc     hl
        ex      de,hl
        pop     hl
        djnz    _jr_make
        ret
