;; events.asm - events: event blocks, the frame flyback / fast ticker / ticker lists, the
;; synchronous and asynchronous queues.
;;
;; An event block (7 bytes, then the user's): +0 chain (in a queue), +2 count (0 none waiting,
;; 1-127 kicks waiting, bit 7 set: disarmed), +3 class (bit 0 near address; bits 1-4 priority;
;; bit 6 express; bit 7 asynchronous), +4 the routine, +6 its ROM byte (a far address).
;; The routine is entered with HL = the block + 5.
;; A frame flyback or fast ticker block: +0 chain, +2 an event block. A ticker block: +0 chain,
;; +2 count, +4 reload, +6 an event block.

;;=KL INIT EVENT
;HL = an event block, B = its class, C = its ROM byte, DE = its routine: set up (count 0).
;Exit: HL = past it (+7).
kl_init_event:
        di
        ld      (hl),0
        inc     hl
        ld      (hl),0
        inc     hl
        ld      (hl),0
        inc     hl
        ld      (hl),b
        inc     hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ld      (hl),c
        inc     hl
        ei
        ret

;;=KL EVENT
;HL = an event block: kicked. (From an interrupt, or not: the queues are changed with
;interrupts off, and they're put back as they were.)
kl_event:
        push    af
        push    bc
        push    de
        push    hl
        ld      a,i
        push    af                      ;PV: interrupts were on
        di
        call    ev_kick
        pop     af
        jp      po,_ke_off
        ei
_ke_off:
        pop     hl
        pop     de
        pop     bc
        pop     af
        ret

;;=ev kick
;(Interrupts off.) HL = an event block: its count up; if it was 0, it's queued (or, express
;asynchronous, run now).
ev_kick:
        push    hl
        inc     hl
        inc     hl
        ld      a,(hl)
        or      a
        jp      m,_ek_done              ;disarmed
        cp      127
        jr      z,_ek_done
        inc     (hl)
        or      a
        jr      nz,_ek_done             ;already waiting
        inc     hl
        ld      a,(hl)                  ;the class
        pop     hl
        add     a,a
        jr      nc,_ek_sync
        jp      m,ev_run_async          ;express: now
        ld      de,(async_head)         ;asynchronous: on to the waiting ones
        ld      (async_head),hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        dec     hl
        ret
_ek_sync:
        push    hl
        call    sync_add
_ek_done:
        pop     hl
        ret

;;=ev call
;HL = an event block: its routine. A far one (through its far address at +4) is entered with
;HL = block + 4; a near one (as the ROMs are now) with DE = block + 5 and HL = itself.
ev_call:
        inc     hl
        inc     hl
        inc     hl
        ld      a,(hl)                  ;class
        inc     hl
        rra
        jp      nc,hk_far_icall
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ex      de,hl
        jp      (hl)

;;=ev run async
;HL = an asynchronous event block: run as often as it was kicked (interrupts off).
ev_run_async:
        push    hl
        call    ev_call_keep
        pop     hl
        push    hl
        inc     hl
        inc     hl
        ld      a,(hl)
        or      a
        jp      m,_era_done
        dec     (hl)
        jr      z,_era_done
        pop     hl
        jr      ev_run_async
_era_done:
        pop     hl
        ret

;;=ev call keep
;ev_call with the registers it may lose kept (for the interrupt).
ev_call_keep:
        push    af
        push    bc
        push    de
        push    hl
        push    ix
        push    iy
        call    ev_call
        pop     iy
        pop     ix
        pop     hl
        pop     de
        pop     bc
        pop     af
        ret

;;=async run
;The waiting asynchronous (not express) events, each run as often as it was kicked: at the end
;of the interrupt (from im_do: every register is free).
async_run:
        ld      hl,(async_head)
        ld      a,h
        or      l
        ret     z
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        dec     hl
        ld      (async_head),de
_ar_go: push    hl
        call    ev_call
        pop     hl
        inc     hl
        inc     hl
        ld      a,(hl)
        or      a
        jp      m,async_run
        dec     (hl)
        jr      z,async_run
        dec     hl
        dec     hl
        jr      _ar_go

;;---------------------------------------------------------------------- the synchronous queue
;;=sync key
;HL = an event block: A = its order (express + priority bits).
sync_key:
        push    hl
        inc     hl
        inc     hl
        inc     hl
        ld      a,(hl)
        and     $5e
        pop     hl
        ret

;;=sync add
;(Interrupts off.) HL = an event block: into the queue, after those of its order or above.
sync_add:
        push    hl
        call    sync_key
        ld      b,a
        ld      de,sync_head            ;DE -> the link
_sa_loop:
        ld      a,(de)
        ld      l,a
        inc     de
        ld      a,(de)
        ld      h,a
        dec     de                      ;HL = the next
        or      l
        jr      z,_sa_ins
        call    sync_key
        cp      b
        jr      c,_sa_ins               ;below ours: ours goes first
        ex      de,hl
        jr      _sa_loop
_sa_ins:
        ex      (sp),hl                 ;HL = ours, (sp) = the next
        ld      a,l
        ld      (de),a
        inc     de
        ld      a,h
        ld      (de),a
        pop     de
        ld      (hl),e
        inc     hl
        ld      (hl),d
        dec     hl
        ret

;;=sync del
;(Interrupts off.) HL = an event block: out of the queue if it's in it.
sync_del:
        ex      de,hl                   ;DE = the block
        ld      hl,sync_head
_sd:    ld      a,(hl)
        inc     hl
        ld      b,(hl)
        dec     hl
        ld      c,a                     ;BC = the next
        or      b
        ret     z
        ld      a,c
        cp      e
        jr      nz,_sd_n
        ld      a,b
        cp      d
        jr      nz,_sd_n
        ld      a,(de)
        ld      (hl),a
        inc     hl
        inc     de
        ld      a,(de)
        ld      (hl),a
        ret
_sd_n:  ld      h,b
        ld      l,c
        jr      _sd

;;=sync floor set
;sync_floor = the order an event must be above to run: the running one's, or (events
;disabled) the top of the normal ones.
sync_floor_set:
        ld      a,(ev_off)
        or      a
        ld      a,(sync_cur)
        jr      z,_sfs
        cp      $3f
        jr      nc,_sfs
        ld      a,$3f
_sfs:   ld      (sync_floor),a
        ret

;;=KL SYNC RESET
kl_sync_reset:
        di
        ld      hl,0
        ld      (sync_head),hl
        xor     a
        ld      (sync_cur),a
        call    sync_floor_set
        ei
        ret

;;=KL DEL SYNCHRONOUS
;HL = an event block: out of the queue, and disarmed.
kl_del_synchronous:
        push    bc
        push    hl
        ld      a,i
        push    af
        di
        call    sync_del
        pop     af
        pop     hl
        push    hl
        inc     hl
        inc     hl
        ld      (hl),$c0
        pop     hl
        pop     bc
        jp      po,_kds
        ei
_kds:   ret

;;=KL NEXT SYNC
;C if an event is waiting above the one running: it's taken out, HL = it, A = the order
;running before (for KL DONE SYNC); it's now the one running. NC if none.
kl_next_sync:
        di
        call    kl_poll_sync
        jr      nc,_kns_none
        push    bc
        ld      hl,(sync_head)
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        dec     hl
        ld      (sync_head),de
        call    sync_key
        ld      b,a
        ld      a,(sync_cur)
        push    af
        ld      a,b
        ld      (sync_cur),a
        call    sync_floor_set
        pop     af
        pop     bc
        ei
        scf
        ret
_kns_none:
        ei
        or      a
        ret

;;=KL DO SYNC: HL = the event block from KL NEXT SYNC: its routine run (ev_call).

;;=KL DONE SYNC
;A = the order from KL NEXT SYNC, HL = its block: that order running again; the block's
;count down, and queued again if it's still above 0.
kl_done_sync:
        di
        ld      (sync_cur),a
        push    hl
        call    sync_floor_set
        pop     hl
        push    hl
        inc     hl
        inc     hl
        ld      a,(hl)
        or      a
        jp      m,_kdn_done
        jr      z,_kdn_done
        dec     (hl)
        jr      z,_kdn_done
        pop     hl
        push    hl
        call    sync_add
_kdn_done:
        pop     hl
        ei
        ret

;;=KL EVENT DISABLE / ENABLE: normal synchronous events held back / let go (express ones run).
kl_event_disable:
        ld      a,1
        jr      _ked
kl_event_enable:
        xor     a
_ked:   di
        ld      (ev_off),a
        call    sync_floor_set
        ei
        ret

;;=KL DISARM EVENT
;HL = an event block: disarmed (its count negative: kicks are ignored).
kl_disarm_event:
        push    hl
        inc     hl
        inc     hl
        ld      (hl),$c0
        pop     hl
        ret

;;---------------------------------------------------------------------- lists
;;=list add
;(Interrupts off.) HL = a block, DE -> the list's head: in it (at the front), unless it is.
list_add:
        push    de
        push    hl
        call    list_find
        pop     hl
        pop     de
        ret     c
        ld      a,(de)
        ld      (hl),a
        inc     de
        inc     hl
        ld      a,(de)
        ld      (hl),a
        dec     hl
        ld      a,h
        ld      (de),a
        dec     de
        ld      a,l
        ld      (de),a
        ret

;;=list find
;HL = a block, DE -> a head: C if it's in the list, HL -> the link pointing at it.
list_find:
        push    bc                      ;(BC kept)
        ld      b,h
        ld      c,l
        ex      de,hl                   ;HL -> link
_lf:    ld      e,(hl)
        inc     hl
        ld      d,(hl)
        dec     hl
        ld      a,d
        or      e
        jr      z,_lf_x                 ;NC
        ld      a,e
        cp      c
        jr      nz,_lf_n
        ld      a,d
        cp      b
        scf
        jr      z,_lf_x
_lf_n:  ex      de,hl
        jr      _lf
_lf_x:  pop     bc
        ret

;;=list del
;(Interrupts off.) HL = a block, DE -> the head: out of the list. C if it was in it.
list_del:
        push    hl
        call    list_find
        pop     de
        ret     nc
        ld      a,(de)
        ld      (hl),a
        inc     hl
        inc     de
        ld      a,(de)
        ld      (hl),a
        dec     de
        ex      de,hl
        scf
        ret

;;=KL NEW FRAME FLY / ADD / DEL
;HL = a frame flyback block (B, C, DE as KL INIT EVENT for its event block).
kl_new_frame_fly:
        call    _kn_init
kl_add_frame_fly:
        ld      de,ff_head
        jr      _list_add_di
kl_del_frame_fly:
        ld      de,ff_head
        jr      _list_del_di
kl_new_fast_ticker:
        call    _kn_init
kl_add_fast_ticker:
        ld      de,fast_head
        jr      _list_add_di
kl_del_fast_ticker:
        ld      de,fast_head
        jr      _list_del_di
_list_add_di:
        di
        call    list_add
        ei
        ret
_kn_init:                               ;HL -> a block: its event block (at +2) set up
        push    hl
        inc     hl
        inc     hl
        call    kl_init_event
        pop     hl
        ret
_list_del_di:
        push    hl
        di
        call    list_del
        ei
        pop     hl
        ret

;;=KL ADD TICKER
;HL = a ticker block, DE = the count to the first kick, BC = the reload (0: once).
kl_add_ticker:
        di
        push    hl
        inc     hl
        inc     hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ld      (hl),c
        inc     hl
        ld      (hl),b
        pop     hl
        ld      de,tick_head
        call    list_add
        ei
        ret

;;=KL DEL TICKER
;HL = a ticker block: out of the list. C if it was in it, DE = its count.
kl_del_ticker:
        di
        push    hl
        ld      de,tick_head
        call    list_del
        pop     hl
        push    af
        inc     hl
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        dec     hl
        dec     hl
        dec     hl
        pop     af
        ei
        ret

;;=frame fly / fast tick / tickers
;(From the interrupt.) Each block in the list kicked; tickers counted down first.
frame_fly:
        ld      hl,(ff_head)
_ff:    ld      a,h
        or      l
        ret     z
        push    hl
        inc     hl
        inc     hl
        call    ev_kick
        pop     hl
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        jr      _ff
fast_tick:
        ld      hl,(fast_head)
        jr      _ff
tickers:
        ld      hl,(tick_head)
_tk:    ld      a,h
        or      l
        ret     z
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl                      ;-> count
        push    de                      ;the next
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      a,d
        or      e
        jr      z,_tk_next              ;(stopped)
        dec     de
        ld      (hl),d
        dec     hl
        ld      (hl),e
        ld      a,d
        or      e
        jr      nz,_tk_next
        inc     hl
        inc     hl                      ;-> reload
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        dec     hl
        dec     hl
        ld      (hl),d                  ;count = reload
        dec     hl
        ld      (hl),e
        inc     hl
        inc     hl
        inc     hl
        inc     hl                      ;-> the event block
        push    de
        call    ev_kick
        pop     de
        ld      a,d
        or      e
        jr      nz,_tk_next
        ld      bc,-6                   ;once only: out of the list
        add     hl,bc
        ld      de,tick_head
        call    list_del
_tk_next:
        pop     hl
        jr      _tk
