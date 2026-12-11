;; moved.asm - statements and functions that moved out of ROM A (not needed at full speed).
;; © 2026 Cyborg Unicorn Pty Ltd

;;=out str
;The 0-terminated text at HL (ROM B's own messages too: ROM A's out_str can't see them). It
;goes by way of 16 bytes on the stack to ROM A's out_bytes, 16 characters at a time: a trip to
;ROM A (and in MODE 3 on to ROM C's writer) for each lot, not for each character. HL moved
;past the 0, A = 0.
out_str:
        push    de
        push    bc
        ex      de,hl                   ;DE = the text
        ld      hl,-16
        add     hl,sp
        ld      sp,hl
        push    hl
        ld      b,0
_os_copy:
        ld      a,(de)
        or      a
        jr      z,_os_send
        ld      (hl),a
        inc     hl
        inc     de
        inc     b
        bit     4,b
        jr      z,_os_copy
_os_send:
        pop     hl
        push    de
        call    out_bytes               ;(none, if B = 0)
        pop     de
        ld      hl,16
        add     hl,sp
        ld      sp,hl
        ex      de,hl
        pop     bc
        pop     de
        ld      a,(hl)
        or      a
        jr      nz,out_str
        inc     hl
        ret

;;=out error text
;A = an error number: its message out.
out_error_text:
        call    error_text
        jr      out_str

;; ---- from misc.asm
;;=PEN [#n,] p / PAPER [#n,] p
cmd_pen:
        call    txt_stream
        call    eval_byte
        push    hl
        call    m3_pens
        call    TXT_SET_PEN
        pop     hl
        jp      txt_end
cmd_paper:
        call    txt_stream
        call    eval_byte
        push    hl
        call    m3_pens
        call    TXT_SET_PAPER
        pop     hl
        jp      txt_end

;;=window romd
_window_romd:
        pop     hl
        call    gt_romd
        jp      gui_window
_window_gui:
        defb    $b1,$a3,$9b,$d9,$c3

;;=WINDOW [#n,] left, right, top, bottom / WINDOW SWAP a[, b]
cmd_window:
        cp      $e7                     ;SWAP
        jr      z,_window_swap
        push    hl                      ;NEW, INPUT, ERASE, WRITE, READ: the GUI's (ROM D, d/gui.asm)
        ld      hl,_window_gui
        ld      b,5
_window_word:
        cp      (hl)
        jr      z,_window_romd
        inc     hl
        djnz    _window_word
        pop     hl
        call    txt_stream
        call    eval_byte
        push    af
        call    comma
        call    eval_byte
        push    af
        call    comma
        call    eval_byte
        push    af
        call    comma
        call    eval_byte
        ld      e,a                     ;bottom
        pop     af
        ld      c,a                     ;top
        pop     af
        ld      d,a                     ;right
        pop     af
        ld      b,a                     ;left
        push    hl
        ld      h,b
        ld      l,c
        dec     h
        dec     d
        dec     l
        dec     e
        call    m3_wins
        call    TXT_WIN_ENABLE
        pop     hl
        jp      txt_end
_window_swap:
        call    nextc
        call    eval_byte
        push    af
        ld      a,0
        push    af
        call    skipsp
        cp      ','
        jr      nz,_window_swap_go
        pop     af
        call    nextc
        call    eval_byte
        push    af
_window_swap_go:
        pop     af
        ld      c,a
        pop     af
        ld      b,a
        push    hl
        call    m3_wins
        call    TXT_SWAP_STREAMS
        pop     hl
        ret

;;=CURSOR [system][, user]
cmd_cursor:
        call    at_end
        jp      c,syntax_error
        cp      ','
        jr      z,_cursor_user
        call    eval_byte
        call    m3_curf
        push    hl
        or      a
        jr      z,_cursor_sys_off
        call    sel_main                ;(the cursor is drawn: main RAM at &4000)
        call    TXT_CUR_ENABLE
        jr      _cursor_sys_done
_cursor_sys_off:
        call    sel_main
        call    TXT_CUR_DISABLE
_cursor_sys_done:
        call    sel_back
        pop     hl
        call    skipsp
        cp      ','
        ret     nz
_cursor_user:
        call    nextc
        call    eval_byte
        push    hl
        or      a
        jr      z,_cursor_user_off
        call    sel_main
        call    TXT_CUR_ON
        jr      _cursor_user_done
_cursor_user_off:
        call    sel_main
        call    TXT_CUR_OFF
_cursor_user_done:
        call    sel_back
        pop     hl
        ret

;;=ZONE n / WIDTH n
cmd_zone:
        call    eval_byte
        or      a
        jp      z,improper
        ld      (zone),a
        ret
cmd_width:
        call    eval_byte
        ld      (width8),a
        ret

;;=CALL address[, parameters]
cmd_call:
        call    eval_int16
        push    de
        call    get_params              ;A = count, IX -> them
        pop     de
        push    hl
        ex      de,hl
        call    sel_main
        call    _call_hl
        call    sel_back
        pop     hl
        ret
_call_hl:
        jp      (hl)

;;=get params
;", p, p..." (up to 32): each an integer (a string gives the address of a copy of its
;descriptor). Stored the last lowest: A = how many, IX -> the last one.
PARAMS_END      equ     MOVEBUF+64
get_params:
        ld      b,0
_gp_loop:
        call    skipsp
        cp      ','
        jr      nz,_gp_done
        call    nextc
_gp_item:
        ld      a,b
        cp      32
        jp      nc,syntax_error
        push    bc
        call    eval
        pop     bc
        push    hl
        ld      a,(fac_t)
        cp      T_STR
        jr      nz,_gp_num
        ld      a,b                     ;a copy of the descriptor at PARAMS_END + 3n
        add     a,a
        add     a,b
        ld      e,a
        ld      d,0
        ld      hl,PARAMS_END
        add     hl,de
        ex      de,hl
        push    de
        push    bc
        ld      hl,fac
        ld      bc,3
        ldir
        pop     bc
        pop     de
        jr      _gp_have
_gp_num:
        push    bc
        call    fac_to_int16
        pop     bc
        ex      de,hl
_gp_have:
        ld      a,b                     ;its place: PARAMS_END - 2(n+1)
        inc     a
        add     a,a
        call    _gp_place
        ld      (hl),e
        inc     hl
        ld      (hl),d
        pop     hl
        inc     b
        jr      _gp_loop
_gp_done:
        push    hl
        ld      a,b
        add     a,a
        call    _gp_place
        push    hl
        pop     ix
        pop     hl
        ld      a,b
        ld      (bar_count),a
        ret
_gp_place:                              ;HL = PARAMS_END - A
        ld      hl,PARAMS_END
        neg
        add     a,l
        ld      l,a
        ret     c
        dec     h
        ret

;;=OUT port, value
cmd_out:
        call    eval_int16
        push    de
        call    comma
        call    eval_byte
        pop     bc
        out     (c),a
        ret

;;=WAIT port, mask[, invert]
cmd_wait:
        call    eval_int16
        push    de
        call    comma
        call    eval_byte
        push    af
        ld      a,0
        push    af
        call    skipsp
        cp      ','
        jr      nz,_wait_go
        pop     af
        call    nextc
        call    eval_byte
        push    af
_wait_go:
        pop     af
        ld      e,a                     ;invert
        pop     af
        ld      d,a                     ;mask
        pop     bc
_wait_loop:
        in      a,(c)
        xor     e
        and     d
        jr      z,_wait_loop
        ret

;;=MEMORY n / MEMORY (the memory's map) / MEMORY USING k / MEMORY SWAP n[, then] /
;;=MEMORY SAVE n[, v] (c/slots.asm)
cmd_memory:
        ld      de,ROMA.word_copy_a     ;MEMORY COPY source,destination (the word, as DATA COPY's)
        call    match_word
        jr      nz,_mem_ncopy
        call    romc_need
        jp      mem_copy
_mem_ncopy:
        call    at_end
        jr      c,_mem_c
        cp      $ed                     ;USING
        jr      z,_mem_c
        cp      $cb                     ;SAVE
        jr      z,_mem_c
        cp      $b1                     ;NEW
        jr      z,_mem_c
        cp      $86                     ;CLEAR
        jr      z,_mem_c
        cp      $e7                     ;SWAP
        jr      nz,_mem_n
_mem_c:
        call    romc_need               ;(they're ROM C's)
        call    at_end
        jp      c,mem_show
        cp      $ed
        jp      z,mem_using
        cp      $cb
        jp      z,mem_save
        cp      $b1
        jp      z,mem_new
        cp      $86
        jp      z,mem_clear
        jp      mem_swap
_mem_n:
        call    eval_int16
        push    hl
        ex      de,hl
        call    set_himem
        pop     hl
        ret

;;=set himem
;HL = a new HIMEM: the strings move to just below it. Memory full if it's too high or too low.
set_himem:
        ld      de,(mem_top)
        ex      de,hl
        or      a
        sbc     hl,de
        ex      de,hl
        jp      c,mem_full              ;above what's free
        push    hl
        call    garbage_collect
        pop     hl
        inc     hl                      ;the new str_end
        push    hl
        ld      de,(str_end)
        or      a
        sbc     hl,de                   ;HL = the move (signed)
        ld      (gc_new),hl             ;(kept for the descriptors)
        ld      de,(free_end)
        add     hl,de                   ;the new free_end
        ex      de,hl
        ld      hl,(hi_arr_end)
        ld      bc,64
        add     hl,bc
        or      a
        sbc     hl,de
        jp      nc,mem_full_pop
        ;move the strings: [free_end, str_end) by the move
        ld      hl,(str_end)
        ld      de,(free_end)
        or      a
        sbc     hl,de
        ld      b,h
        ld      c,l                     ;their size
        ld      a,b
        or      c
        jr      z,_set_himem_moved
        ld      hl,(gc_new)
        bit     7,h
        jr      nz,_set_himem_down
        ld      hl,(str_end)            ;up: from the top end down
        dec     hl
        push    hl
        ld      de,(gc_new)
        add     hl,de
        ex      de,hl
        pop     hl
        lddr
        jr      _set_himem_moved
_set_himem_down:
        ld      hl,(free_end)
        push    hl
        ld      de,(gc_new)
        add     hl,de
        ex      de,hl
        pop     hl
        ldir
_set_himem_moved:
        ld      hl,ROMA.set_himem_fix     ;(gc_roots calls it in ROM A, so it lives there)
        call    gc_roots
        ld      hl,(free_end)
        ld      de,(gc_new)
        add     hl,de
        ld      (free_end),hl
        pop     hl
        ld      (str_end),hl
        dec     hl
        ld      (HIMEM),hl
        ret
mem_full_pop:
        pop     hl
        jp      mem_full
;;=CLEAR / CLEAR INPUT
cmd_clear:
        cp      $a3                     ;INPUT
        jr      z,_clear_input
        push    hl
        call    clear_vars
        call    close_files
        call    reset_stacks_keep       ;(not the statement's own place)
        pop     hl
        ret
_clear_input:
        call    nextc
        push    hl
        call    KM_FLUSH
        pop     hl
        ret

;;=reset stacks keep
;CLEAR inside a program: no frames, DATA from the start, no ON ERROR.
reset_stacks_keep:
        ld      hl,XSTACK
        ld      (xstack_ptr),hl
        ld      hl,0
        ld      (data_pos+1),hl
        ld      (on_err_pos+1),hl
        xor     a
        ld      (in_handler),a
        ret

;;=DEG / RAD
cmd_deg:
        ld      a,$ff
        jr      _angle
cmd_rad:
        xor     a
_angle:
        ld      (deg_mode),a
        jp      SET_ANGLE_MODE

;;=RANDOMIZE [seed]
cmd_randomize:
        call    at_end
        jr      nc,_randomize_have
        push    hl                      ;no seed: ask for one
_randomize_ask:
        ld      hl,msg_seed
        call    out_str
        ld      hl,INBUF
        ld      (hl),0
        call    TEXT_INPUT
        jp      nc,break_now
        call    out_newline
        ld      hl,INBUF
        call    skipsp
        ld      c,0
        cp      '-'
        jr      nz,_randomize_num
        inc     c
        inc     hl
_randomize_num:
        push    bc
        call    parse_number
        pop     bc
        jr      nc,_randomize_ask
        dec     c
        call    z,fac_negate
        pop     hl
        jr      _randomize_seed
_randomize_have:
        call    eval_num
_randomize_seed:
        push    hl
        call    fac_to_real
        ld      hl,fac
        call    REAL_RANDOMIZE_seed
        pop     hl
        ret
msg_seed:
        defb    "Random number seed ? ",0

;;=TRON / TROFF
cmd_tron:
        ld      a,1
        ld      (trace),a
        ret
cmd_troff:
        xor     a
        ld      (trace),a
        ret

;;=AFTER t[, timer] GOSUB line / EVERY t[, timer] GOSUB line
cmd_after:
        ld      b,0
        jr      _after_every
cmd_every:
        ld      b,1
_after_every:
        push    bc
        call    eval_int16              ;DE = the time (fiftieths)
        push    de
        ld      a,0
        push    af
        call    skipsp
        cp      ','
        jr      nz,_ae_timer
        pop     af
        call    nextc
        call    eval_byte
        cp      4
        jp      nc,improper
        push    af
_ae_timer:
        call    skipsp
        cp      $9f                     ;GOSUB
        jp      nz,syntax_error
        call    nextc
        pop     af                      ;the timer
        push    af
        ld      c,a
        add     a,a
        add     a,c
        ld      e,a
        ld      d,0
        push    hl
        ld      hl,evt_pos
        add     hl,de
        ex      de,hl
        pop     hl
        call    line_ref_to_pos
        pop     af                      ;timer
        pop     de                      ;time
        pop     bc                      ;B = every
        push    hl
        push    de
        push    bc
        push    af
        call    timer_block             ;HL = its block
        push    hl
        call    KL_DEL_TICKER
        pop     hl
        push    hl
        ld      de,6
        add     hl,de
        pop     de
        pop     af                      ;timer: the event's priority
        push    de
        inc     a
        add     a,a
        ld      b,a                     ;synchronous, priority timer+1
        push    hl
        call    rom_A_number
        ld      c,a
        pop     hl
        ld      de,ROMA.timer_event
        call    KL_INIT_EVENT
        pop     hl                      ;the block
        pop     bc                      ;B = every
        pop     de                      ;the time
        ld      a,b
        ld      b,d
        ld      c,e                     ;the reload: the time for EVERY
        or      a
        jr      nz,_ae_add
        ld      bc,0
_ae_add:
        call    KL_ADD_TICKER
        pop     hl
        ret

;;=timer block
;A = a timer (0-3): HL = its ticker block.
timer_block:
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        ld      e,a
        ld      d,0
        ld      hl,evt_blocks
        add     hl,de
        ret

;;=stop timers
stop_timers:
        ld      b,4
_stop_timers_loop:
        push    bc
        ld      a,b
        dec     a
        call    timer_block
        call    KL_DEL_TICKER
        pop     bc
        djnz    _stop_timers_loop
        ret

;;=REMAIN(timer)
fn_remain:
        call    fac_byte
        cp      4
        jp      nc,improper
        call    timer_block
        call    KL_DEL_TICKER           ;DE = the count left (NC: it wasn't running)
        ex      de,hl
        jr      c,_remain_set
        ld      hl,0
_remain_set:
        jp      fac_set_int

;;=DI / EI
cmd_di:
        ld      a,1
        ld      (events_off),a
        ret
cmd_ei:
        xor     a
        ld      (events_off),a
        ret

;;=ON BREAK GOSUB line / STOP / CONT
cmd_on_break:
        cp      $9f                     ;GOSUB
        jr      z,_on_break_gosub
        ld      c,0
        cp      $ce                     ;STOP
        jr      z,_on_break_set
        inc     c
        cp      $8b                     ;CONT
        jp      nz,syntax_error
_on_break_set:
        ld      a,c
        ld      (break_on),a
        jp      nextc
_on_break_gosub:
        call    nextc
        ld      de,break_pos
        call    line_ref_to_pos
        ld      a,2
        ld      (break_on),a
        ret

;;=ON SQ(channel) GOSUB line
cmd_on_sq_fw:
        call    open_bracket
        call    eval_byte
        call    close_bracket
        ld      c,0
        cp      1
        jr      z,_on_sq_ch
        inc     c
        cp      2
        jr      z,_on_sq_ch
        inc     c
        cp      4
        jp      nz,improper
_on_sq_ch:
        push    af                      ;the channel's bit
        push    bc                      ;C = 0-2
        call    skipsp
        cp      $9f
        jp      nz,syntax_error
        call    nextc
        pop     bc
        push    bc
        ld      a,c
        add     a,a
        add     a,c
        ld      e,a
        ld      d,0
        push    hl
        ld      hl,sq_pos
        add     hl,de
        ex      de,hl
        pop     hl
        call    line_ref_to_pos
        pop     bc
        pop     af
        push    hl
        push    af
        ld      a,c                     ;its event block: sq_blocks + 7c
        add     a,a
        add     a,a
        add     a,a
        sub     c
        ld      e,a
        ld      d,0
        ld      hl,sq_blocks
        add     hl,de
        push    hl
        call    rom_A_number
        ld      c,a
        ld      b,%00001010             ;synchronous, priority 5
        ld      de,ROMA.sq_event
        call    KL_INIT_EVENT
        pop     hl
        pop     af
        call    SOUND_ARM_EVENT
        pop     hl
        ret

;;=SYMBOL n, rows... / SYMBOL AFTER n
cmd_symbol:
        cp      $80                     ;AFTER
        jr      z,_symbol_after
        call    eval_byte
        push    af
        ld      b,8                     ;the rows (missing ones are 0)
        push    hl
        ld      hl,num_buf              ;(above &3FFF: the firmware reads it)
_symbol_zero:
        ld      (hl),0
        inc     hl
        djnz    _symbol_zero
        pop     hl
        ld      de,num_buf
_symbol_rows:
        call    skipsp
        cp      ','
        jr      nz,_symbol_set
        push    de
        call    nextc
        call    eval_byte
        pop     de
        ld      (de),a
        inc     de
        jr      _symbol_rows
_symbol_set:
        pop     af
        push    hl
        ld      hl,num_buf
        call    TXT_SET_MATRIX          ;NC: not a user-defined character
        pop     hl
        ret     c
        jp      improper
_symbol_after:
        call    nextc
        call    eval_int
        push    hl
        call    symbol_after_de
        pop     hl
        ret

;;=symbol after de
;DE = the first user-defined character (256: none): its table below the top of memory, HIMEM
;just below it. Improper argument if HIMEM was moved since the last one (as BASIC 1.1).
symbol_after_de:
        ld      a,d
        cp      2
        jp      nc,improper
        dec     a
        jr      nz,_sa_ok
        ld      a,e
        or      a
        jp      nz,improper             ;(above 256)
_sa_ok:
        push    de
        ld      hl,(sym_table)          ;HIMEM must be where the last table left it
        ld      a,h
        or      l
        jr      nz,_sa_old
        ld      hl,(mem_top)
        inc     hl
_sa_old:
        dec     hl
        ld      de,(HIMEM)
        or      a
        sbc     hl,de
        jp      nz,improper
        pop     de
        ld      hl,256                  ;its size: (256-n)*8
        or      a
        sbc     hl,de
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ex      de,hl                   ;DE = size, HL = n... keep n
        push    hl
        ld      hl,(mem_top)
        inc     hl
        or      a
        sbc     hl,de                   ;the table's address
        push    hl
        ld      a,d
        or      e
        jr      nz,_sa_have
        ld      hl,0                    ;none
_sa_have:
        ld      (sym_table),hl
        pop     hl                      ;(its address, or the top+1)
        pop     de                      ;n
        ld      a,e
        ld      (symbol_after),a        ;(kept for MODE 3's writer)
        push    hl
        ld      a,d
        or      e
        jr      z,_sa_table
        call    TXT_SET_M_TABLE         ;DE = first character, HL = the table
        jr      _sa_himem
_sa_table:
        call    TXT_SET_M_TABLE
_sa_himem:
        pop     hl
        dec     hl
        jp      set_himem

;;=|name[, parameters]
cmd_bar:
        inc     hl
        inc     hl                      ;(the 0 after |)
        push    hl
        call    skip_name
        ex      (sp),hl                 ;HL = the name; stack: after it
        ld      de,num_buf              ;(a copy above &3FFF, for the firmware)
_bar_copy:
        ld      a,(hl)
        ld      (de),a
        inc     hl
        inc     de
        bit     7,a
        jr      z,_bar_copy
        ;(|R, the store's free K, is out for now: STOREMEM tells it)
        ;ld      a,(num_buf)             ;|R: BASIC5's own, when there's a store
        ;cp      'R'+$80
        ;jr      nz,_bar_find
        ;ld      a,(rd_pages)
        ;or      a
        ;jr      z,_bar_find
        ;pop     hl
        ;call    get_params
        ;push    hl
        ;ld      a,(bar_count)
        ;call    rsx_r
        ;pop     hl
        ;ret
_bar_find:
        call    own_cmd                 ;(one of BASIC5's own: |FIND and so on)
        jr      c,_bar_own
        ld      hl,num_buf
        call    KL_FIND_COMMAND         ;C: HL = the address, C = its ROM
        ld      a,E_UNKNOWN_CMD
        jp      nc,error
        ld      (bar_addr),hl
        ld      a,c
        ld      (bar_rom),a
_bar_own:
        pop     hl
        call    get_params
bar_call:                               ;the RSX at bar_addr, bar_rom: its parameters are ready
        ld      a,(bar_rom)             ;(&FF: BASIC5's own command bar_addr, in ROM C)
        inc     a
        jr      nz,_bc_rsx
        ld      a,(bar_addr)
        jp      tool_cmd
_bc_rsx:
        push    hl
        call    sel_main
        ld      hl,(bar_addr)
        ld      a,(bar_rom)
        ld      c,a
        ld      a,(bar_count)
        call    KL_FAR_PCHL
        call    sel_back
        pop     hl
        ret

;;=implied rsx
;HL at a plain name (a statement that isn't an assignment: BASIC 1.1's Syntax error): if
;there's an RSX of that name it's called, as |NAME would be. The first parameter needn't have
;a comma before it: FRED "x",1 is |FRED,"x",1 (FRED,"x",1 and FRED on its own work too).
;Syntax error if there's no such RSX.
implied_rsx:
        push    hl
        inc     hl
        inc     hl
        inc     hl                      ;the name, in capitals, into num_buf
        ld      de,num_buf
_ir_copy:
        ld      a,(hl)
        ld      c,a
        and     $7f
        cp      'a'
        jr      c,_ir_up
        cp      'z'+1
        jr      nc,_ir_up
        sub     $20
_ir_up:
        bit     7,c
        jr      z,_ir_put
        or      $80
_ir_put:
        ld      (de),a
        inc     hl
        inc     de
        bit     7,c
        jr      z,_ir_copy
        push    hl
        call    own_cmd                 ;(one of BASIC5's own: FIND and so on)
        jr      c,_ir_have
        ld      hl,num_buf
        call    KL_FIND_COMMAND         ;C: HL = the address, C = its ROM
        ld      (bar_addr),hl
        ld      a,c
        ld      (bar_rom),a
_ir_have:
        pop     hl                      ;HL after the name
        pop     de
        jr      nc,_ir_ext
ir_params:                              ;(d/ext.asm comes back here, a BASIC5X ROM's command found)
        call    skipsp
        cp      ','
        jr      z,_ir_params
        cp      $02
        jr      c,_ir_params            ;(none)
        ld      b,0                     ;the first, with no comma before it
        call    _gp_item
        jp      bar_call
_ir_params:
        call    get_params
        jp      bar_call
_ir_ext:                                ;no such RSX: a BASIC5X extension ROM's command? (ROM D looks)
        call    romd_probe
        jp      nz,syntax_error
        jp      ext_cmd

;;=own cmd
;num_buf = a name (capitals, its last character with bit 7): C if it's one of BASIC5's own
;commands (FIND, REPLACE, XREF, LMOVE, LCOPY, RSX: ROM C's tools), bar_rom = &FF and bar_addr =
;its number. They're found before the ROMs' RSXs, typed as an implied RSX (FIND "x") or with |.
own_cmd:
        ld      a,(romc_ok)             ;(not without ROM C: an RSX of the name is looked for)
        or      a
        ret     z
        ld      de,own_names
        ld      c,0
_oc_name:
        ld      a,(de)
        or      a
        ret     z                       ;(NC)
        ld      hl,num_buf
_oc_char:
        ld      a,(de)
        cp      (hl)
        jr      nz,_oc_skip
        inc     de
        inc     hl
        bit     7,a
        jr      z,_oc_char
        ld      a,$ff
        ld      (bar_rom),a
        ld      a,c
        ld      (bar_addr),a
        scf
        ret
_oc_skip:
        ld      a,(de)
        inc     de
        bit     7,a
        jr      z,_oc_skip
        inc     c
        jr      _oc_name
own_names:
        defb    "FIN","D"+$80,"REPLAC","E"+$80,"XRE","F"+$80,"LMOV","E"+$80
        defb    "LCOP","Y"+$80,"RS","X"+$80,0

;; ---- from func.asm
fn_joy:
        call    fac_byte
        cp      2
        jp      nc,improper
        push    af
        call    KM_GET_JOYSTICK         ;H = joystick 0, L = joystick 1
        pop     af
        or      a
        jr      nz,_fn_joy_1
        ld      l,h
_fn_joy_1:
        ld      h,0
        jp      fac_set_int

fn_inp:
        call    fac_to_int16
        ld      b,h
        ld      c,l
        in      a,(c)
        ld      l,a
        ld      h,0
        jp      fac_set_int

fn_space:
        call    fac_byte
        ld      c,a
        ld      b,' '
        jp      _fn_fill

fn_time:
        push    hl
        call    KL_TIME_PLEASE          ;DEHL
        ld      (fac),hl
        ld      (fac+2),de
        ld      hl,fac
        xor     a
        call    BINARY_TO_REAL
        ld      a,T_REAL
        ld      (fac_t),a
        pop     hl
        ret

fn_xpos:
        push    hl
        call    GRA_ASK_CURSOR          ;DE = x, HL = y
        ex      de,hl
        jr      _fn_ypos_set
fn_ypos:
        push    hl
        call    GRA_ASK_CURSOR
_fn_ypos_set:
        call    fac_set_int
        pop     hl
        ret

;;=BIN$(n[,digits]) / HEX$(n[,digits])
fn_bin:
        ld      c,1
        jr      _fn_radix
fn_hex:
        ld      c,4
_fn_radix:
        push    bc
        call    open_bracket
        call    eval_int16              ;DE
        pop     bc
        ld      b,0                     ;digits: 0 = as many as it needs
        push    de
        push    bc
        call    skipsp
        cp      ','
        jr      nz,_fn_radix_close
        call    nextc
        call    eval_byte
        cp      17
        jp      nc,improper
        pop     bc
        ld      b,a
        push    bc
_fn_radix_close:
        call    close_bracket
        pop     bc
        ex      (sp),hl                 ;HL = n
        ;the digits, last first, into num_buf (from its end)
        ld      de,num_buf+NUM_BUF_LEN
        push    bc
        ld      a,c
        cp      1
        ld      c,1
        jr      z,_fn_radix_mask
        ld      c,$0f
_fn_radix_mask:
        ld      a,c
        pop     bc
        ld      c,a                     ;C = the digit mask, B = digits wanted
        push    bc
        ld      b,0                     ;digits made
_fn_radix_digit:
        dec     de
        ld      a,l
        and     c
        add     a,'0'
        cp      '9'+1
        jr      c,_fn_radix_put
        add     a,'A'-'9'-1
_fn_radix_put:
        ld      (de),a
        inc     b
        ld      a,c                     ;shift HL right by the digit's bits
_fn_radix_shift:
        srl     h
        rr      l
        srl     a
        jr      nz,_fn_radix_shift
        ld      a,h
        or      l
        jr      nz,_fn_radix_digit
_fn_radix_pad_check:                    ;pad with zeros to the digits wanted
        pop     af
        push    af
        cp      b
        jr      z,_fn_radix_done
        jr      c,_fn_radix_done
        dec     de
        ld      a,'0'
        ld      (de),a
        inc     b
        jr      _fn_radix_pad_check
_fn_radix_done:
        pop     af
        ld      c,b
        push    de
        call    new_str                 ;DE = room
        pop     hl
        ld      b,0
        ldir
        pop     hl
        ret

;;=DEC$(n, format)
fn_dec:
        call    open_bracket
        call    eval_num
        call    push_fac
        call    comma
        call    eval_str
        call    close_bracket
        push    hl
        call    using_number_string     ;(print.asm) FAC = the number (on the value stack) in the format FAC
        pop     hl
        ret

;;=POS(#n) / VPOS(#n)
fn_pos:
        ld      c,0
        jr      _fn_posv
fn_vpos:
        ld      c,1
_fn_posv:
        push    bc
        call    open_bracket
        call    eval_stream_needed      ;A = the stream
        call    close_bracket
        pop     bc
        push    hl
        ld      b,a
        cp      8
        jr      nc,_fn_pos_other
        push    bc
        call    TXT_STR_SELECT          ;A = the old stream
        push    af
        call    TXT_GET_CURSOR          ;H = column, L = row
        call    TXT_VALIDATE            ;(where the next character would go)
        pop     af
        push    hl
        call    TXT_STR_SELECT
        pop     hl
        pop     bc
        ld      a,c
        or      a
        ld      a,h
        jr      z,_fn_pos_a
        ld      a,l
_fn_pos_a:
        ld      l,a
        ld      h,0
        call    fac_set_int
        pop     hl
        ret
_fn_pos_other:
        ld      a,c
        or      a
        jp      nz,improper             ;(VPOS of the printer or a file)
        ld      a,b
        cp      8
        ld      a,(pos8)
        jr      z,_fn_pos_got
        ld      a,(pos9)
_fn_pos_got:
        inc     a
        jr      _fn_pos_a

;;=ROUND(x[, places])
fn_round:
        call    open_bracket
        call    eval_num
        ld      a,0
        push    af
        call    skipsp
        cp      ','
        jr      nz,_fn_round_close
        pop     af
        call    push_fac
        call    nextc
        call    eval_int                ;DE
        ld      a,d                     ;-128..127
        inc     a
        cp      2
        jp      nc,improper
        push    de
        call    pop_arg
        call    arg_to_fac
        pop     de
        ld      a,e
        push    af
_fn_round_close:
        call    close_bracket
        pop     af
        push    hl
        ld      b,a
        ld      a,(fac_t)
        cp      T_INT
        jr      nz,_fn_round_real
        bit     7,b
        jr      z,_fn_round_done        ;an integer to 0 or more places: as it is
_fn_round_real:
        push    bc
        call    fac_to_real
        ld      a,(fac+3)
        and     $80
        push    af                      ;the sign
        ld      hl,fac+3
        res     7,(hl)
        pop     af
        pop     bc
        push    af
        push    bc
        ld      a,b
        ld      hl,fac
        call    REAL_10A
        ld      hl,real_half
        ld      de,arg
        ld      bc,5
        ldir
        ld      hl,fac
        ld      de,arg
        call    REAL_ADDITION
        ld      hl,REAL_INT
        call    fac_whole
        pop     bc
        ld      a,b
        neg
        ld      hl,fac
        call    REAL_10A
        pop     af
        ld      hl,fac+3
        or      (hl)
        ld      (hl),a
_fn_round_done:
        pop     hl
        ret
real_half:
        defb    $00,$00,$00,$00,$80     ;0.5

;;=STRING$(n, c or s$)
fn_string:
        call    open_bracket
        call    eval_byte
        push    af
        call    comma
        call    eval
        call    close_bracket
        ld      a,(fac_t)
        cp      T_STR
        jr      nz,_fn_string_code
        ld      a,(fac)
        or      a
        jp      z,improper
        push    hl
        ld      hl,(fac+1)
        ld      b,(hl)
        pop     hl
        jr      _fn_string_have
_fn_string_code:
        push    hl
        call    fac_byte
        pop     hl
        ld      b,a
_fn_string_have:
        pop     af
        ld      c,a
_fn_fill:                               ;FAC = C bytes of B (the text pointer is in HL)
        push    hl
        push    bc
        call    new_str
        pop     bc
        ld      a,c
        or      a
        jr      z,_fn_fill_done
        ld      a,b
        ld      b,c
        ex      de,hl
_fn_fill_loop:
        ld      (hl),a
        inc     hl
        djnz    _fn_fill_loop
_fn_fill_done:
        pop     hl
        ret

;; ---- from print.asm
;;========================================================================== WRITE
;;=WRITE [#n,] [items]: separated by commas, strings in quotes.
cmd_write:
        call    print_stream
        call    at_end
        jr      c,_write_end
_write_item:
        call    eval
        push    hl
        ld      a,(fac_t)
        cp      T_STR
        jr      z,_write_str
        call    fac_to_text
        ld      a,(hl)
        cp      ' '
        jr      nz,_write_num
        inc     hl
        dec     b
_write_num:
        call    out_bytes
        jr      _write_next
_write_str:
        ld      a,'"'
        call    out_char
        ld      a,(fac)
        ld      b,a
        ld      hl,(fac+1)
        call    out_bytes
        ld      a,'"'
        call    out_char
_write_next:
        pop     hl
        call    at_end
        jr      c,_write_end
        cp      ','
        jr      z,_write_sep
        cp      ';'
        jp      nz,syntax_error
_write_sep:
        ld      a,','
        call    out_char
        call    nextc
        jr      _write_item
_write_end:
        call    out_newline
        jp      select_stream_0

;;========================================================================== PRINT USING
;;=print using
;PRINT ... USING format; items: each item in the format's next field (the format is used
;again from its start when it runs out).
print_using:
        call    nextc
        call    eval_str
        call    push_fac                ;the format stays on the value stack
        call    skipsp
        cp      ';'
        jr      z,_using_sep
        cp      ','
        jp      nz,syntax_error
_using_sep:
        call    nextc
        xor     a
        ld      (using_pos),a           ;the format's next character
_using_item:
        call    eval
        push    hl
        call    using_field             ;the format up to and including a field, with FAC in it
        pop     hl
        call    at_end
        jr      c,_using_end
        cp      ';'
        jr      z,_using_more
        cp      ','
        jp      nz,syntax_error
_using_more:
        call    nextc
        call    at_end
        jr      nc,_using_item
        call    drop_vtop               ;(ends with ; or ,: no new line)
        jp      select_stream_0
_using_end:
        push    hl
        call    using_literals          ;what's left of the format before its next field
        pop     hl
        call    drop_vtop
        call    out_newline
        jp      select_stream_0

;;=using field
;The format (the value stack's top) from using_pos: literal characters out, then FAC in the
;next field. Improper argument if the format has no field.
using_field:
        ld      a,(using_pos)
        or      a
        jr      nz,_using_field_go
        call    using_has_field
        jp      nc,improper
        xor     a
        ld      (using_pos),a
_using_field_go:
        call    using_literals          ;HL -> the field, C = what's left
        jr      nz,_using_field_have
        xor     a                       ;the format's end: from its start again
        ld      (using_pos),a
        call    using_literals
_using_field_have:
        ld      a,(hl)
        cp      '!'
        jp      z,_using_bang
        cp      '&'
        jp      z,_using_amp
        cp      '\'
        jp      z,_using_backslash
        jp      using_number

;;=using fmt
;HL = the format's character at using_pos, C = the characters left (Z if none). A corrupt.
using_fmt:
        call    vtop
        ex      de,hl
        inc     hl
        ld      a,(using_pos)
        ld      b,a
        ld      a,(hl)                  ;its length
        sub     b
        ld      c,a
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ex      de,hl
        ld      e,b
        ld      d,0
        add     hl,de
        ld      a,c
        or      a
        ret

;;=using literals
;Out with the format's characters until a field starts (or it ends). Exit: HL -> the field,
;C = the characters left, NZ; or Z at the format's end.
using_literals:
        call    using_fmt
        ret     z
        call    is_field_start
        ret     nc                      ;(NZ from using_fmt... is_field_start keeps flags? see it)
        ld      a,(hl)
        cp      '_'
        jr      nz,_using_lit_out
        call    using_step              ;_x: x as it is
        call    using_fmt
        ret     z
        ld      a,(hl)
_using_lit_out:
        call    out_char
        call    using_step
        jr      using_literals

;;=using step
using_step:
        push    hl
        ld      hl,using_pos
        inc     (hl)
        pop     hl
        ret

;;=is field start
;HL -> the format, C = characters left: NC (and NZ) if a field starts here, else C.
is_field_start:
        ld      a,(hl)
        cp      '!'
        jr      z,_field_yes
        cp      '&'
        jr      z,_field_yes
        cp      '#'
        jr      z,_field_yes
        cp      '\'
        jr      z,_field_backslash
        cp      '.'
        jr      z,_field_point
        cp      '+'
        jr      z,_field_plus
        cp      '*'
        jr      z,_field_star
        cp      '$'
        jr      z,_field_dollar
        scf
        ret
_field_yes:
        or      a                       ;NC
        ld      a,1
        or      a                       ;NZ, NC
        ret
_field_point:                           ;.#
        call    _field_next
        cp      '#'
        jr      z,_field_yes
        scf
        ret
_field_plus:                            ;+# +. +** +$$
        call    _field_next
        cp      '#'
        jr      z,_field_yes
        cp      '.'
        jr      z,_field_yes
        cp      '*'
        jr      z,_field_yes
        cp      '$'
        jr      z,_field_yes
        scf
        ret
_field_star:                            ;**
        call    _field_next
        cp      '*'
        jr      z,_field_yes
        scf
        ret
_field_dollar:                          ;$$
        call    _field_next
        cp      '$'
        jr      z,_field_yes
        scf
        ret
_field_backslash:                       ;\ spaces \
        push    hl
        push    bc
_field_bs_loop:
        inc     hl
        dec     c
        jr      z,_field_bs_no
        ld      a,(hl)
        cp      '\'
        jr      z,_field_bs_yes
        cp      ' '
        jr      z,_field_bs_loop
_field_bs_no:
        pop     bc
        pop     hl
        scf
        ret
_field_bs_yes:
        pop     bc
        pop     hl
        jr      _field_yes
_field_next:                            ;A = the next character (0 if none)
        ld      a,c
        cp      2
        ld      a,0
        ret     c
        inc     hl
        ld      a,(hl)
        dec     hl
        ret

;;=using has field
;C if the format (from its start) has a field anywhere.
using_has_field:
        xor     a
        ld      (using_pos),a
_using_has_loop:
        call    using_fmt
        ret     z                       ;(NC)
        call    is_field_start
        ccf
        ret     c
        call    using_step
        jr      _using_has_loop

;;=using string fields: ! & \ \
_using_bang:
        call    using_step
        ld      c,1
        jr      _using_str_width
_using_amp:
        call    using_step
        call    need_string
        ld      a,(fac)
        ld      b,a
        ld      hl,(fac+1)
        jp      out_bytes
_using_backslash:
        ld      b,1
_using_bs_count:
        call    using_step
        inc     b
        inc     hl
        ld      a,(hl)
        cp      '\'
        jr      nz,_using_bs_count
        call    using_step
        ld      c,b
_using_str_width:                       ;C = the field's width
        call    need_string
        ld      a,(fac)
        ld      b,a
        cp      c
        jr      c,_using_str_short
        ld      b,c
_using_str_short:
        ld      a,c
        sub     b
        push    af                      ;the spaces after
        ld      hl,(fac+1)
        call    out_bytes
        pop     af
        ld      b,a
        jp      out_spaces

;;=using number
;A number field at HL (using_pos): FAC in it.
using_number:
        call    using_number_text
        ld      hl,num_buf
        jp      out_str

;;=using number text
;The same, the text left at num_buf.
using_number_text:
        call    need_number
        xor     a
        ld      (us_point),a
        ld      (us_flags),a            ;bit 0 lead +, 1 trail +, 2 trail -, 3 **, 4 $, 5 comma, 6 ^^^^
        ld      (us_int),a              ;the places before the point
        ld      (us_frac),a             ;after it
        ld      a,' '
        ld      (us_fill),a
        call    using_fmt
        ld      a,(hl)
        cp      '+'
        jr      nz,_un_lead
        call    _un_flag0
        call    _un_int_inc             ;(the sign's place)
        call    using_step
        call    using_fmt
_un_lead:
        ld      a,(hl)
        cp      '*'
        jr      nz,_un_dollar
        ld      a,'*'
        ld      (us_fill),a
        ld      a,(us_flags)
        or      %1000
        ld      (us_flags),a
        call    using_step
        call    using_step
        call    _un_int_inc
        call    _un_int_inc
        call    using_fmt
        jr      z,_un_body_done
        ld      a,(hl)
        cp      '$'
        jr      nz,_un_body
        ld      a,(us_flags)
        or      %10000
        ld      (us_flags),a
        call    _un_int_inc
        call    using_step
        jr      _un_body
_un_dollar:
        cp      '$'
        jr      nz,_un_body
        ld      a,(us_flags)
        or      %10000
        ld      (us_flags),a
        call    using_step
        call    using_step
        call    _un_int_inc
        call    _un_int_inc
_un_body:                               ;# and , before the point
        call    using_fmt
        jr      z,_un_body_done
        ld      a,(hl)
        cp      '#'
        jr      z,_un_body_digit
        cp      ','
        jr      nz,_un_body_point
        ld      a,(us_flags)
        or      %100000
        ld      (us_flags),a
_un_body_digit:
        call    _un_int_inc
        call    using_step
        jr      _un_body
_un_body_point:
        cp      '.'
        jr      nz,_un_body_done
        ld      a,1
        ld      (us_point),a
        call    using_step
_un_frac:
        call    using_fmt
        jr      z,_un_body_done
        ld      a,(hl)
        cp      '#'
        jr      nz,_un_body_done
        ld      a,(us_frac)
        inc     a
        ld      (us_frac),a
        call    using_step
        jr      _un_frac
_un_body_done:
        call    using_fmt               ;^^^^?
        jr      z,_un_trail
        ld      a,c
        cp      4
        jr      c,_un_trail
        push    hl
        ld      b,4
_un_hat:
        ld      a,(hl)
        cp      '^'
        jr      nz,_un_hat_no
        inc     hl
        djnz    _un_hat
        pop     hl
        ld      a,(us_flags)
        or      %1000000
        ld      (us_flags),a
        call    using_step
        call    using_step
        call    using_step
        call    using_step
        jr      _un_trail
_un_hat_no:
        pop     hl
_un_trail:
        call    using_fmt
        jr      z,_un_render
        ld      a,(us_flags)
        bit     0,a
        jr      nz,_un_render           ;(a leading + already)
        ld      a,(hl)
        cp      '+'
        jr      nz,_un_trail_minus
        ld      a,(us_flags)
        or      %10
        ld      (us_flags),a
        call    using_step
        jr      _un_render
_un_trail_minus:
        cp      '-'
        jr      nz,_un_render
        ld      a,(us_flags)
        or      %100
        ld      (us_flags),a
        call    using_step
_un_render:
        jp      using_render            ;the text at num_buf (0-terminated)

_un_flag0:
        ld      a,(us_flags)
        or      1
        ld      (us_flags),a
        ret
_un_int_inc:
        ld      a,(us_int)
        inc     a
        ld      (us_int),a
        ret

;;=using render
;FAC (a number) by us_flags, us_int, us_frac, us_fill: the text into num_buf.
using_render:
        call    fac_to_real
        ld      a,(fac+3)
        and     $80
        ld      (us_neg),a
        ld      hl,fac+3
        res     7,(hl)
        ld      a,(us_flags)
        bit     6,a
        jp      nz,_ur_exp
        ;round |x| to us_frac places: (x * 10^frac + 0.5) as a whole number, in digits
        ld      a,(us_frac)
        ld      hl,fac
        call    REAL_10A
        call    _ur_round_int           ;us_digits = its digits (no leading zeros), B = count
        ;at least frac+1 digits (zeros in front), so there's one before the point
        ld      a,(us_frac)
        inc     a
        sub     b                       ;the zeros wanted
        jr      c,_ur_enough
        jr      z,_ur_enough
        ld      c,a
        push    bc                      ;B = count, C = zeros
        ld      hl,us_digits-1
        ld      e,b
        ld      d,0
        add     hl,de                   ;the last digit
        push    hl
        ld      e,c
        add     hl,de
        ex      de,hl                   ;its new place
        pop     hl
        ld      c,b
        ld      b,0
        lddr
        pop     bc
        ld      hl,us_digits
        ld      a,b
        add     a,c
        ld      b,c
_ur_zeros:
        ld      (hl),'0'
        inc     hl
        djnz    _ur_zeros
        ld      b,a                     ;the count now
_ur_enough:
        ld      a,(us_frac)
        ld      c,a
        ld      a,b
        sub     c
_ur_int_have:                           ;A = the digits before the point
        ld      (us_intd),a
        ;the text: [fill...][sign][$][int digits with commas][.frac][trailing sign]
        ld      de,us_text
        ld      a,(us_flags)
        bit     0,a
        jr      z,_ur_sign_lead_no
        ld      a,(us_neg)
        or      a
        ld      a,'+'
        jr      z,_ur_put_sign
        ld      a,'-'
        jr      _ur_put_sign
_ur_sign_lead_no:
        and     %110
        jr      nz,_ur_no_sign          ;(a trailing sign instead)
        ld      a,(us_neg)
        or      a
        jr      z,_ur_no_sign
        ld      a,'-'
_ur_put_sign:
        ld      (de),a
        inc     de
_ur_no_sign:
        ld      a,(us_flags)
        bit     4,a
        jr      z,_ur_no_dollar
        ld      a,'$'
        ld      (de),a
        inc     de
_ur_no_dollar:
        ld      hl,us_digits
        ld      a,(us_intd)
        ld      b,a
        ld      c,a                     ;digits left before the point
_ur_int_digit:
        ld      a,(hl)
        ld      (de),a
        inc     hl
        inc     de
        dec     c
        jr      z,_ur_int_end
        ld      a,(us_flags)
        bit     5,a
        jr      z,_ur_int_digit
        ld      a,c                     ;a comma when the digits left are a multiple of 3
_ur_mod3:
        sub     3
        jr      z,_ur_comma
        jr      nc,_ur_mod3
        jr      _ur_int_digit
_ur_comma:
        ld      a,','
        ld      (de),a
        inc     de
        jr      _ur_int_digit
_ur_int_end:
        ;the text so far (sign, $, digits) must fit in us_int places
        push    hl
        ex      de,hl
        ld      de,us_text
        or      a
        sbc     hl,de
        ld      b,l                     ;its length
        ex      de,hl
        add     hl,de
        ex      de,hl                   ;(DE back at the text's end)
        pop     hl
        ld      a,(us_int)
        sub     b
        ld      c,a                     ;the fill before it (if it fits)
        ld      ix,num_buf
        jr      nc,_ur_fits
        ld      (ix+0),'%'              ;too big: % first, then all of it
        inc     ix
        ld      c,0
_ur_fits:
        ld      a,(us_fill)
_ur_fill:
        dec     c
        inc     c
        jr      z,_ur_fill_done
        ld      (ix+0),a
        inc     ix
        dec     c
        jr      _ur_fill
_ur_fill_done:
        push    hl
        ld      hl,us_text
_ur_copy:
        ld      a,(hl)
        ld      (ix+0),a
        inc     ix
        inc     hl
        djnz    _ur_copy
        pop     hl                      ;the fraction's digits
        ld      a,(us_point)
        ld      b,a
        ld      a,(us_frac)
        or      b
        jr      z,_ur_trailing
        ld      (ix+0),'.'
        inc     ix
        ld      a,(us_frac)
        or      a
        jr      z,_ur_trailing
        ld      b,a
_ur_frac_copy:
        ld      a,(hl)
        ld      (ix+0),a
        inc     ix
        inc     hl
        djnz    _ur_frac_copy
_ur_trailing:
        ld      a,(us_flags)
        bit     1,a
        jr      z,_ur_trail_minus
        ld      a,(us_neg)
        or      a
        ld      a,'+'
        jr      z,_ur_trail_put
        ld      a,'-'
        jr      _ur_trail_put
_ur_trail_minus:
        bit     2,a
        jr      z,_ur_end
        ld      a,(us_neg)
        or      a
        ld      a,' '
        jr      z,_ur_trail_put
        ld      a,'-'
_ur_trail_put:
        ld      (ix+0),a
        inc     ix
_ur_end:
        ld      (ix+0),0
        ret

_ur_exp:                                ;d...d.ddE+xx: (int places less any sign place) + frac digits
        ld      a,(us_int)
        ld      b,a
        ld      a,(us_flags)
        and     %110
        jr      nz,_ur_exp_signed       ;(a trailing sign: all the places are digits)
        dec     b                       ;(the first place is the sign's)
_ur_exp_signed:
        ld      a,b
        ld      (us_intd),a
        ld      hl,us_frac
        add     a,(hl)                  ;the significant digits wanted
        jr      nz,_ur_exp_sd
        inc     a
_ur_exp_sd:
        cp      10
        jr      c,_ur_exp_sd_ok
        ld      a,9
_ur_exp_sd_ok:
        ld      (us_count),a
        ld      a,(fac+4)
        or      a
        jr      nz,_ur_exp_nonzero
        ld      hl,dig_buf              ;0: all zeros, the point's place where the field puts it
        ld      b,9
_ur_exp_zeros:
        ld      (hl),'0'
        inc     hl
        djnz    _ur_exp_zeros
        ld      a,(us_intd)
        ld      c,a
        jr      _ur_exp_have
_ur_exp_nonzero:
        call    real_digits             ;dig_buf, C = the point's place
        ld      a,(us_count)            ;round at that many digits
        ld      e,a
        ld      d,0
        ld      hl,dig_buf
        add     hl,de
        ld      a,(hl)
        cp      '5'
        jr      c,_ur_exp_rounded
        ld      b,e
_ur_exp_round:
        dec     hl
        inc     (hl)
        ld      a,(hl)
        cp      '9'+1
        jr      c,_ur_exp_rounded
        ld      (hl),'0'
        djnz    _ur_exp_round
        ld      (hl),'1'
        inc     c
_ur_exp_rounded:
_ur_exp_have:                           ;the exponent: C - us_intd
        ld      a,c
        ld      hl,us_intd
        sub     (hl)
        ld      (us_expv),a
        ;digits: us_intd of them, '.', us_frac of them (from dig_buf)
        ld      hl,dig_buf
        ld      de,us_digits
        ld      bc,9
        ldir
        ld      a,(us_intd)
        ld      (us_count),a            ;(as the plain render wants: count = int + frac)
        ld      b,a
        ld      a,(us_frac)
        add     a,b
        ld      b,a
        ld      a,(us_intd)
        jr      _ur_exp_text
_ur_exp_text:
        call    _ur_int_have            ;(the same text making, then the exponent)
        ;num_buf ends with a 0: put E+xx before it (and before any trailing sign... simply after)
        push    ix
        pop     hl
        ld      a,'E'
        ld      (hl),a
        inc     hl
        ld      a,(us_expv)
        ld      c,'+'
        bit     7,a
        jr      z,_ur_exp_pos
        neg
        ld      c,'-'
_ur_exp_pos:
        ld      (hl),c
        inc     hl
        ld      c,'0'-1
_ur_exp_tens:
        inc     c
        sub     10
        jr      nc,_ur_exp_tens
        add     a,'0'+10
        ld      (hl),c
        inc     hl
        ld      (hl),a
        inc     hl
        ld      (hl),0
        ret

;;=ur round int
;FAC (>= 0): rounded to a whole number, its digits into us_digits (no leading zeros; "0" for 0).
;B = how many (us_count too).
_ur_round_int:
        ld      hl,real_half
        ld      de,arg
        ld      bc,5
        ldir
        ld      hl,fac
        ld      de,arg
        call    REAL_ADDITION
        ld      hl,REAL_INT
        call    fac_whole
        ld      a,(fac+4)
        or      a
        jr      nz,_ur_ri_nonzero
        ld      a,'0'
        ld      (us_digits),a
        ld      b,1
        jr      _ur_ri_end
_ur_ri_nonzero:
        call    real_digits             ;dig_buf, C = digits before the point
        ld      a,c
        cp      17
        jr      c,_ur_ri_ok
        ld      c,16                    ;(far too big for any field)
_ur_ri_ok:
        ld      b,c
        ld      hl,dig_buf
        ld      de,us_digits
        ld      c,0
_ur_ri_copy:
        ld      a,c
        cp      9
        ld      a,'0'
        jr      nc,_ur_ri_put
        ld      a,(hl)
        inc     hl
_ur_ri_put:
        ld      (de),a
        inc     de
        inc     c
        djnz    _ur_ri_copy
        ld      b,c
_ur_ri_end:
        ld      a,b
        ld      (us_count),a
        ret

;;=using number string
;DEC$: the number on the value stack in the format FAC: FAC = the text.
using_number_string:
        call    push_fac                ;the format on top
        xor     a
        ld      (using_pos),a
        call    using_has_field
        jp      nc,improper
        xor     a
        ld      (using_pos),a
        ld      hl,(vsp)                ;the number (under the format) into FAC
        ld      de,-12
        add     hl,de
        ld      de,fac_t
        ld      bc,6
        ldir
        call    using_fmt
        ld      a,(hl)
        cp      '!'
        jp      z,improper
        cp      '&'
        jp      z,improper
        cp      '\'
        jp      z,improper
        call    using_number_quiet      ;the text at num_buf
        call    drop_vtop
        call    drop_vtop
        ld      hl,num_buf
        ld      c,0
_uns_len:
        ld      a,(hl)
        or      a
        jr      z,_uns_have
        inc     hl
        inc     c
        jr      _uns_len
_uns_have:
        call    new_str
        ld      hl,num_buf
        ld      a,c
        or      a
        ret     z
        ld      b,0
        ldir
        ret

using_number_quiet      equ     using_number_text

;; ---- from input.asm
;;=INPUT [#n,] ["prompt"{;|,}] var[, var...]
cmd_input:
        xor     a
        jr      _input_go
;;=LINE INPUT ...
cmd_line:
        cp      $a3                     ;LINE must be followed by INPUT
        jp      nz,syntax_error
        call    nextc
        ld      a,1
_input_go:
        ld      (in_line),a
        call    opt_stream              ;A = the stream
        ld      (in_stream),a
        ld      a,(in_stream)
        cp      9
        jp      z,_input_file
        call    set_out_stream
        ld      (in_text),hl            ;the prompt and variables, for a redo
_input_redo:
        ld      hl,(in_text)
        call    skipsp
        cp      ';'                     ;(INPUT ; keeps the cursor on the line: as BASIC 1.1)
        jr      nz,_input_prompt
        call    nextc
_input_prompt:
        ld      c,1                     ;"? " wanted
        cp      '"'
        jr      nz,_input_ask
        call    string_literal          ;the prompt
        push    hl
        ld      a,(fac)
        ld      b,a
        ld      hl,(fac+1)
        call    out_bytes
        pop     hl
        call    skipsp
        ld      c,1
        cp      ';'
        jr      z,_input_prompt_sep
        cp      ','
        jp      nz,syntax_error
        ld      c,0
_input_prompt_sep:
        call    nextc
_input_ask:
        ld      (in_vars),hl
        ld      a,(in_line)
        or      a
        jr      nz,_input_ask_done      ;(LINE INPUT: no "?")
        dec     c
        jr      nz,_input_ask_done
        ld      a,'?'
        call    out_char
        call    out_space
_input_ask_done:
        ld      hl,INBUF
        ld      (hl),0
        call    TEXT_INPUT              ;C = Return, NC = Escape
        jp      nc,break_now
        call    out_newline
        ld      a,(in_line)
        or      a
        jr      nz,_input_line_assign
        ;check the line first (the right number of items, numbers where they should be)
        ld      a,1
        call    input_fields            ;NC: the line doesn't fit the variables
        jr      c,_input_ok
        ld      hl,msg_redo
        call    out_str
        jr      _input_redo
_input_ok:
        xor     a
        call    input_fields            ;now into the variables
        jp      select_stream_0
_input_line_assign:
        ld      hl,(in_vars)
        call    input_line_var
        jp      select_stream_0
msg_redo:
        defb    "?Redo from start",13,10,0

;;=input line var
;HL at a string variable: INBUF's whole line into it. HL after it.
input_line_var:
        call    skipsp
        cp      $02
        jp      c,syntax_error
        cp      $0e
        jp      nc,syntax_error
        call    get_var_ref
        cp      T_STR
        jp      nz,type_mismatch
        push    hl
        push    de
        ld      hl,INBUF
        ld      c,0
_ilv_len:
        ld      a,(hl)
        or      a
        jr      z,_ilv_have
        inc     hl
        inc     c
        jr      _ilv_len
_ilv_have:
        call    new_str
        ld      hl,INBUF
        ld      a,c
        or      a
        jr      z,_ilv_copied
        ld      b,0
        ldir
_ilv_copied:
        pop     de
        ld      a,T_STR
        call    assign
        pop     hl
        ret

;;=input fields
;INBUF against the variables at in_vars: A = 1 just checks (C if it fits), A = 0 assigns.
;Exit: HL after the variables.
input_fields:
        ld      (in_check),a
        ld      hl,INBUF
        ld      (in_src),hl
        ld      hl,(in_vars)
_if_var:
        call    skipsp
        cp      $02
        jp      c,syntax_error
        cp      $0e
        jp      nc,syntax_error
        call    get_var_ref             ;DE = the value, A = its type
        ld      (in_cur),hl
        ld      (in_type),a
        call    ref_save
        push    de
        push    bc
        ld      hl,(in_src)
        call    input_field             ;FAC = the field; NC: it isn't one
        ld      (in_src),hl
        pop     bc
        pop     de
        jr      nc,_if_bad
        call    ref_restore
        ld      a,(in_check)
        or      a
        jr      nz,_if_checked
        ld      a,(in_type)
        call    assign
_if_checked:
        ld      hl,(in_cur)
        call    skipsp
        cp      ','
        jr      nz,_if_last
        inc     hl
        push    hl
        ld      hl,(in_src)             ;the line must have a comma here too
        call    skipsp
        cp      ','
        jr      nz,_if_bad_pop
        inc     hl
        ld      (in_src),hl
        pop     hl
        jr      _if_var
_if_last:
        ld      hl,(in_src)             ;and nothing more
        call    skipsp
        or      a
        jr      nz,_if_bad
        ld      hl,(in_cur)
        call    skipsp
        scf
        ret
_if_bad_pop:
        pop     hl
_if_bad:
        or      a
        ret

;;=input field
;HL in a line of typed (or file) text: the next field into FAC as type in_type. NC if it
;isn't one. HL after it.
input_field:
        call    skipsp
        ld      a,(in_type)
        cp      T_STR
        jr      z,_ifld_str
        ;a number: [sign] number, then spaces, then ',' or the end
        call    skipsp
        ld      c,0
        cp      '-'
        jr      nz,_ifld_plus
        inc     c
        jr      _ifld_sign
_ifld_plus:
        cp      '+'
        jr      nz,_ifld_num
_ifld_sign:
        inc     hl
_ifld_num:
        push    bc
        call    parse_number
        pop     bc
        ret     nc
        dec     c
        call    z,fac_negate
        call    skipsp
        or      a
        scf
        ret     z
        cp      ','
        scf
        ret     z
        or      a
        ret
_ifld_str:
        call    skipsp
        cp      '"'
        jr      nz,_ifld_plain
        call    string_literal          ;(quoted: up to the next quote)
        call    skipsp
        or      a
        scf
        ret     z
        cp      ','
        scf
        ret     z
        or      a
        ret
_ifld_plain:                            ;up to a comma or the end, less spaces at its end
        push    hl
        ld      c,0
        ld      b,0                     ;the length less trailing spaces
_ifld_plain_len:
        ld      a,(hl)
        or      a
        jr      z,_ifld_plain_end
        cp      ','
        jr      z,_ifld_plain_end
        inc     hl
        inc     c
        ld      b,c                     ;(spaces at its end are kept, as BASIC 1.1)
        jr      _ifld_plain_len
_ifld_plain_end:
        ex      (sp),hl                 ;HL = its start; stack: its end
        push    hl
        ld      c,b
        call    new_str
        pop     hl
        ld      a,c
        or      a
        jr      z,_ifld_plain_done
        ld      b,0
        ldir
_ifld_plain_done:
        pop     hl
        scf
        ret

;;========================================================================== file input
;;=input file
;INPUT #9 / LINE INPUT #9: fields (or a whole line) from the file being read.
_input_file:
        ld      a,(file_in_open)
        or      a
        ld      a,E_NOT_OPEN
        jp      z,error
        ld      a,(in_line)
        or      a
        jr      nz,_input_file_line
_input_file_var:
        call    skipsp
        cp      $02
        jp      c,syntax_error
        cp      $0e
        jp      nc,syntax_error
        call    get_var_ref
        push    hl
        push    af
        call    ref_save
        push    de
        push    bc
        call    file_read_field         ;INBUF = the field
        pop     bc
        pop     de
        call    ref_restore
        pop     af
        push    af
        push    de
        ld      (in_type),a
        ld      hl,INBUF
        call    input_field
        ld      a,E_TYPE
        jp      nc,error
        pop     de
        pop     af
        call    assign
        pop     hl
        call    skipsp
        cp      ','
        ret     nz
        call    nextc
        jr      _input_file_var
_input_file_line:
        push    hl
        call    file_read_line          ;INBUF = the line
        pop     hl
        jp      input_line_var

;;=file read line
;INBUF = the file's next line (up to CR; LF skipped). EOF met if the file has ended.
file_read_line:
        ld      hl,INBUF
        ld      b,0
_frl_loop:
        call    file_in_char            ;A, NC at the end of the file
        jr      nc,_frl_end
        cp      13
        jr      z,_frl_cr
        cp      10
        jr      z,_frl_loop
        ld      (hl),a
        inc     hl
        inc     b
        jr      nz,_frl_loop
        dec     hl
_frl_cr:
        call    skip_lf
_frl_end:
        ld      (hl),0
        ld      a,b
        or      a
        ret     nz
        call    file_at_end
        ret     nc
        ld      a,E_EOF
        jp      error

;;=file read field
;INBUF = the next field (up to ',' or CR, a quoted one up to its closing quote).
file_read_field:
        ld      hl,INBUF
        ld      b,0
        ld      c,0                     ;in quotes
_frf_skip:
        call    file_in_char
        jr      nc,_frf_eof
        cp      ' '
        jr      z,_frf_skip
        cp      13
        jr      z,_frf_skip
        cp      10
        jr      z,_frf_skip
        jr      _frf_have
_frf_loop:
        call    file_in_char
        jr      nc,_frf_end
_frf_have:
        cp      '"'
        jr      nz,_frf_not_quote
        ld      (hl),a
        inc     hl
        ld      a,c
        xor     1
        ld      c,a
        jr      _frf_loop
_frf_not_quote:
        bit     0,c
        jr      nz,_frf_put
        cp      ','
        jr      z,_frf_end
        cp      13
        jr      z,_frf_cr
_frf_put:
        cp      10
        jr      z,_frf_loop
        ld      (hl),a
        inc     hl
        inc     b
        jr      nz,_frf_loop
        dec     hl
_frf_cr:
        call    skip_lf
_frf_end:
        ld      (hl),0
        ret

;;=skip lf
;After a CR: an LF straight after it is read too (anything else is put back).
skip_lf:
        call    file_in_char
        ret     nc
        cp      10
        ret     z
        push    bc
        push    de
        push    hl
        call    CAS_RETURN
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        pop     hl
        pop     de
        pop     bc
        ret
_frf_eof:
        ld      a,E_EOF
        jp      error

;;=file in char
;A = the next character of the file being read; NC at its end.
file_in_char:
        push    bc
        push    de
        push    hl
        call    CAS_IN_CHAR
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        pop     hl
        pop     de
        pop     bc
        ret     c
        cp      $1a                     ;(the end of the file: not an error here)
        ret

;;=file at end
;C if the file being read has no more.
file_at_end:
        push    bc
        push    de
        push    hl
        call    CAS_TEST_EOF            ;NC: at the end
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        ccf
        pop     hl
        pop     de
        pop     bc
        ret

;; ---- from var.asm
;;=DIM
cmd_dim:
        cp      $02
        jp      c,syntax_error
        cp      $0e
        jp      nc,syntax_error
        call    var_type_of
        inc     hl
        inc     hl
        inc     hl
        call    skip_name
        call    skipsp
        cp      '('
        jr      z,_dim_go
        cp      '['
        jp      nz,syntax_error
_dim_go:
        call    get_subscripts
        push    hl
        call    find_array
        ld      a,E_DIMMED
        jp      z,error
        ld      a,(sub_count)           ;the counts: each subscript + 1
        ld      b,a
        ld      de,sub_buf
        ld      hl,sub_dims
_dim_counts:
        ld      a,(de)
        add     a,1
        ld      (hl),a
        inc     de
        inc     hl
        ld      a,(de)
        adc     a,0
        ld      (hl),a
        inc     de
        inc     hl
        djnz    _dim_counts
        call    make_array
        pop     hl
        call    skipsp
        cp      ','
        ret     nz
        call    nextc
        jr      cmd_dim

;;=ERASE
cmd_erase:
        cp      $02
        jp      c,syntax_error
        cp      $0e
        jp      nc,syntax_error
        call    var_type_of
        inc     hl
        inc     hl
        inc     hl
        call    skip_name
        push    hl
        call    find_array
        jp      nz,improper
        ld      de,free_start           ;the region's end pointer
        jr      nc,_erase_low
        ld      de,hi_arr_end
_erase_low:
        ld      (gc_limit),de
        ;HL = its type byte: find its start (back over the name) and its end
        push    hl
        call    name_length
        pop     hl
        ld      a,l
        sub     b
        ld      e,a
        ld      a,h
        sbc     a,0
        ld      d,a                     ;DE = its start
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      b,(hl)
        inc     hl
        add     hl,bc                   ;HL = its end
        push    hl
        ld      hl,(gc_limit)
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a                     ;the region's end
        pop     bc
        push    bc
        or      a
        sbc     hl,bc
        ld      b,h
        ld      c,l                     ;BC = the bytes after it
        pop     hl                      ;its end
        push    de
        ld      a,b
        or      c
        jr      z,_erase_none
        ldir
_erase_none:
        ld      hl,(gc_limit)
        ld      (hl),e
        inc     hl
        ld      (hl),d
        pop     de
        pop     hl
        call    skipsp
        cp      ','
        ret     nz
        call    nextc
        jr      cmd_erase

;;========================================================================== DEFINT etc
;;=DEFINT / DEFSTR / DEFREAL
cmd_defint:
        ld      c,T_INT
        jr      _deftype
cmd_defstr:
        ld      c,T_STR
        jr      _deftype
cmd_defreal:
        ld      c,T_REAL
_deftype:
        call    _deftype_letter         ;E = the first letter (0-25)
        ld      d,e
        call    skipsp
        cp      $f5                     ;- (a range)
        jr      nz,_deftype_set
        call    nextc
        push    de
        call    _deftype_letter
        ld      a,e
        pop     de
        ld      e,a
_deftype_set:                           ;D..E = C
        ld      a,e
        sub     d
        jp      c,syntax_error
        inc     a
        ld      b,a
        push    hl
        ld      hl,def_types
        ld      a,d
        add     a,l
        ld      l,a
        jr      nc,_deftype_fill
        inc     h
_deftype_fill:
        ld      (hl),c
        inc     hl
        djnz    _deftype_fill
        pop     hl
        call    skipsp
        cp      ','
        ret     nz
        call    nextc
        jr      _deftype
_deftype_letter:                        ;a letter: a variable token with a 1-letter name
        call    skipsp
        cp      $0b
        jp      c,syntax_error
        cp      $0e
        jp      nc,syntax_error
        inc     hl
        inc     hl
        inc     hl
        ld      a,(hl)
        bit     7,a
        jp      z,syntax_error
        and     $1f
        dec     a
        ld      e,a
        inc     hl
        ret

;; ---- from error.asm
;;=print error message
;A = error number: a new line if the cursor isn't at the start of one, the message, and
;" in n" for a program line. (A file error AMSDOS has reported already shows nothing more.)
print_error_message:
        call    gfx_stop                ;(GRAPHICS STOP: the error is seen)
        cp      E_FILE
        jr      nz,_pem_show
        ld      a,(DERR)
        bit     7,a
        ret     nz
        ld      a,E_FILE
_pem_show:
        push    af
        call    fresh_line
        pop     af
        call    error_text
        call    out_str
        ld      hl,(err_line_num)
        ld      a,h
        or      l
        call    nz,print_in_line
        jp      out_newline

print_in_line:
        push    hl
        ld      c,254                   ;(the BASIC5X.DATA ROM's word for it, in its language)
        call    _et_words
        jr      c,_pil_out
        ld      hl,msg_in
_pil_out:
        call    out_str
        pop     hl
        jp      out_uint

msg_in:         defb    " in ",0

;;=error text
;A = error number: HL = its message. The words are in the BASIC5X.DATA extension ROM (any
;language's: ROM D asks it, err_fill); with no such ROM, or no ROM D, the number alone:
;GURU MEDITATION ERROR #nnnn.
error_text:
        ld      hl,msg_break
        cp      E_BREAK
        ret     z
        ld      hl,ZMSG                 ;(KEY's and DATA's network words: the text they left)
        cp      E_KEY
        ret     z
        ld      c,a
        call    _et_words
        ret     c
        jr      _et_guru
_et_words:                              ;C = a number: C and HL = its words if the BASIC5X.DATA ROM gives
        call    romd_probe              ;them (ROM D asks it: err_fill). C kept.
        scf
        ccf
        ret     nz
        ld      a,c
        push    bc
        call    err_fill
        pop     bc
        ld      hl,ERRBUF
        ret
_et_guru:
        ld      hl,msg_guru
        ld      de,ERRBUF
        push    bc
        ld      bc,24
        ldir
        pop     bc
        ld      a,c                     ;its number, three digits after the 0
        ex      de,hl
        ld      b,'0'-1
_et_100:
        inc     b
        sub     100
        jr      nc,_et_100
        add     a,100
        ld      (hl),b
        inc     hl
        ld      b,'0'-1
_et_10:
        inc     b
        sub     10
        jr      nc,_et_10
        add     a,'0'+10
        ld      (hl),b
        inc     hl
        ld      (hl),a
        inc     hl
        ld      (hl),0
        ld      hl,ERRBUF
        ret

msg_break:      defb    "Break",0
msg_guru:       defb    "GURU MEDITATION ERROR #0"

;;=kw text
;A = a keyword's token, B = its set (0 the plain ones, 1 the functions after &FF, 2 the ones
;after &E9), DE = a buffer: the keyword's name there, in capitals, a 0 after it; C. NC if there
;is no such token. HL kept.
kw_text:
        ld      c,a
        push    hl
        push    de
        ld      hl,kw_by_token
_kt_find:
        ld      a,(hl)
        inc     hl
        ld      d,a
        ld      a,(hl)
        inc     hl
        cp      $ff
        jr      z,_kt_none
        cp      b
        jr      nz,_kt_skip
        ld      a,d
        cp      c
        jr      z,_kt_found
_kt_skip:
        bit     7,(hl)
        inc     hl
        jr      z,_kt_skip
        jr      _kt_find
_kt_found:
        pop     de
_kt_copy:
        ld      a,(hl)
        inc     hl
        ld      c,a
        and     $7f
        ld      (de),a
        inc     de
        bit     7,c
        jr      z,_kt_copy
        xor     a
        ld      (de),a
        pop     hl
        scf
        ret
_kt_none:
        pop     de
        pop     hl
        or      a
        ret

