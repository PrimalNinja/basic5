;; exec.asm - running statements, the statement table, events and Break.

;;=exec stmt
;HL at the start of a statement.
exec_stmt:
        ld      sp,$c000
        ld      (stmt_pos+1),hl         ;(the block is the window's: for RAM text it's not used)
        ld      a,(win_blk)
        ld      (stmt_pos),a
        call    KL_POLL_SYNCHRONOUS     ;C: an event (or Break) is waiting
        jr      c,_exec_events
_exec_events_done:
        ld      a,(event_pending)
        or      a
        jr      nz,_exec_pending
_exec_go:
        call    skipsp
        ld      de,exec_next
        push    de
        cp      $80
        jr      nc,_exec_keyword
        cp      $02
        jr      c,_exec_empty
        cp      $0e
        jp      c,cmd_let_var           ;a variable: LET
        cp      '|'
        jp      z,cmd_bar
        jp      syntax_error
_exec_empty:
        ret
_exec_sprite:
        inc     hl
        call    skipsp
        jp      cmd_sprite
_exec_ext:                              ;&E9 nn: the second set of statements (nn from &80)
        inc     hl
        ld      a,(hl)
        cp      $80
        jr      c,_exec_animate         ;(a bare &E9: the old ANIMATE token)
        jp      syntax_error            ;(the set has no statements yet; &80 is TIME$, a function: a/eval.asm)
_exec_animate:
        call    skipsp
        jp      cmd_animate
_exec_keyword:
        cp      $e8                     ;SPRITE (BASIC5's: past the table)
        jr      z,_exec_sprite
        cp      $e9                     ;the second set's prefix
        jr      z,_exec_ext
        cp      $e3
        jp      nc,syntax_error
        sub     $80
        add     a,a
        ld      e,a
        ld      d,0
        ex      de,hl
        ld      bc,stmt_table
        add     hl,bc
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ex      de,hl                   ;DE = the routine
        inc     hl
        call    skipsp
        push    de
        ret

_exec_events:
        push    hl
        call    do_events
        pop     hl
        jr      _exec_events_done
_exec_pending:
        push    hl
        call    event_gosub             ;(it doesn't come back if it GOSUBs)
        pop     hl
        jr      _exec_go

;;=exec next
;HL at the end of a statement (0 or ':').
exec_next:
        ld      a,(hl)
        dec     a
        jr      nz,_exec_next_not_colon
        inc     hl
        jp      exec_stmt
_exec_next_not_colon:
        inc     a
        jp      nz,syntax_error         ;the statement didn't end where it should
        ld      de,(cur_line)
        ld      a,d
        or      e
        jp      z,repl                  ;the end of a direct command
        inc     hl                      ;the next line
        call    line_norm               ;Z: the end of the program
        jr      z,end_of_program
_exec_line:                             ;HL = a line's start, its block selected
        inc     hl
        inc     hl
        ld      (cur_line),hl
        ld      a,(win_blk)
        ld      (cur_blk),a
        inc     hl
        inc     hl
        ld      a,(trace)
        or      a
        call    nz,trace_line
        jp      exec_stmt

;;=end of program
end_of_program:
        ld      hl,$0000
        ld      (cont_pos+1),hl
        call    close_files
        jp      repl

;;=exec goto
;HL = a line's start (its block selected): run from there.
exec_goto:
        call    line_norm
        jr      z,end_of_program
        jr      _exec_line

;;=exec from
;HL = the start of a statement (its block selected, cur_line set).
exec_from       equ     exec_stmt

;;=exec after
;HL = the end of a statement (its block selected, cur_line set).
exec_after      equ     exec_next

;;=cur put
;The line running (cur_blk, cur_line) into the 3 bytes at DE. HL kept.
cur_put:
        ld      a,(cur_blk)
        ld      (de),a
        inc     de
        ld      a,(cur_line)
        ld      (de),a
        inc     de
        ld      a,(cur_line+1)
        ld      (de),a
        inc     de
        ret

;;=cur get
;The line running from the 3 bytes at DE. HL kept.
cur_get:
        ld      a,(de)
        ld      (cur_blk),a
        inc     de
        ld      a,(de)
        ld      (cur_line),a
        inc     de
        ld      a,(de)
        ld      (cur_line+1),a
        inc     de
        ret

;;=trace line
;TRON: "[n]".
trace_line:
        push    hl
        ld      a,'['
        call    out_char
        ld      hl,(cur_line)
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        call    out_uint
        ld      a,']'
        call    out_char
        pop     hl
        ret

;;=get line number
;HL = the line number of cur_line (0 in direct mode). BC kept.
get_line_number:
        ld      hl,(cur_line)
        ld      a,h
        or      l
        ret     z
        push    de
        ld      a,(cur_blk)
        call    blk_peekw
        ex      de,hl
        pop     de
        ret

stmt_table:
        defw    cmd_after,cmd_auto,cmd_border,cmd_call,cmd_cat,cmd_chain,cmd_clear,cmd_clg      ;80
        defw    cmd_closein,cmd_closeout,cmd_cls,cmd_cont,cmd_data,cmd_def,cmd_defint,cmd_defreal ;88
        defw    cmd_defstr,cmd_deg,cmd_delete,cmd_dim,cmd_draw,cmd_drawr,cmd_edit,cmd_else      ;90
        defw    cmd_end,cmd_ent,cmd_env,cmd_erase,cmd_error,cmd_every,cmd_for,cmd_gosub         ;98
        defw    cmd_goto,cmd_if,cmd_ink,cmd_input,cmd_key,cmd_let,cmd_line,cmd_list            ;A0
        defw    cmd_load,cmd_locate,cmd_memory,cmd_merge,cmd_mid,cmd_mode,cmd_move,cmd_mover    ;A8
        defw    cmd_next,cmd_new,cmd_on,cmd_on_break,cmd_on_error_goto_0,cmd_on_sq,cmd_openin,cmd_openout ;B0
        defw    cmd_origin,cmd_out,cmd_paper,cmd_pen,cmd_plot,cmd_plotr,cmd_poke,cmd_print      ;B8
        defw    cmd_rem,cmd_rad,cmd_randomize,cmd_read,cmd_release,cmd_rem,cmd_renum,cmd_restore ;C0
        defw    cmd_resume,cmd_return,cmd_run,cmd_save,cmd_sound,cmd_speed,cmd_stop,cmd_symbol  ;C8
        defw    cmd_tag,cmd_tagoff,cmd_troff,cmd_tron,cmd_wait,cmd_wend,cmd_while,cmd_width     ;D0
        defw    cmd_window,cmd_write,cmd_zone,cmd_di,cmd_ei,cmd_fill,cmd_graphics,cmd_mask      ;D8
        defw    cmd_frame,cmd_cursor,cmd_type                                                   ;E0

;;=REM / ' / DATA / ELSE (as a statement: the rest of the line is skipped)
cmd_else:
        call    block_else              ;(a block's ELSE: doesn't come back)
        jp      skip_line
cmd_rem:                                ;(REM's and ''s text is as it was typed, not tokens: a '|'
        ld      a,(hl)                  ;in it isn't an RSX)
        or      a
        ret     z
        inc     hl
        jr      cmd_rem
cmd_data:                               ;DATA's items are passed over; its own commands run
        cp      $02
        jp      c,data_command          ;(DATA on its own: the list)
        call    data_is_cmd
        jp      z,data_command
        jp      skip_statement

;;========================================================================== events
;;=do events
;Run the firmware's waiting synchronous events (their routines just note them).
do_events:
        call    KL_NEXT_SYNC            ;HL = an event, A = the old priority; NC: none
        jr      c,_de_one
        ld      a,(slot_k)              ;then, with memory slots, a hot key (ROM C)
        dec     a
        ret     z
        jp      slot_poll
_de_one:
        push    af
        push    hl
        call    KL_DO_SYNC
        pop     hl
        pop     af
        call    KL_DONE_SYNC
        jr      do_events

;;=timer event
;The firmware runs this for an AFTER/EVERY (HL in its block): note it.
timer_event:
        ld      de,evt_blocks
        or      a
        sbc     hl,de
        ld      a,l                     ;/16: the timer
        rrca
        rrca
        rrca
        rrca
        and     3
        ld      b,a
        inc     b
        ld      a,%10000000
_timer_event_bit:
        rlca
        djnz    _timer_event_bit        ;bit n
        ld      hl,event_pending
        or      (hl)
        ld      (hl),a
        ret

;;=sq event
;ON SQ: HL in its block (sq_blocks, 7 bytes each).
sq_event:
        ld      de,sq_blocks
        or      a
        sbc     hl,de
        ld      a,l
        ld      b,4                     ;bit 4 + channel (0-2)
_sq_event_div:
        sub     7
        jr      c,_sq_event_bit
        inc     b
        jr      _sq_event_div
_sq_event_bit:
        ld      a,1
_sq_event_shift:
        rlca
        djnz    _sq_event_shift
        rrca                            ;(1 shifted 4+n times, less the first: bit 4+n... see below)
        rlca
        ld      hl,event_pending
        or      (hl)
        ld      (hl),a
        ret

;;=break event
;Escape was pressed.
break_event:
        ld      a,(event_pending)
        or      $80
        ld      (event_pending),a
        ret

;;=event gosub
;An event is waiting (event_pending): Break, or a GOSUB to its line (unless DI or one is
;being handled already).
event_gosub:
        bit     7,a
        jr      nz,do_break
        ld      a,(events_off)
        or      a
        ret     nz
        ld      a,(cur_line+1)          ;(not in direct mode)
        ld      hl,cur_line
        or      (hl)
        ret     z
        ld      a,(in_event)
        or      a
        ret     nz
_event_find:                            ;the lowest bit waiting: timers 0-3 (bit 3 = timer 3 first)
        ld      c,%00001000             ;timer 3 has the highest priority
        ld      hl,evt_pos+9
        ld      b,4
_event_timer:
        ld      a,(event_pending)
        and     c
        jr      nz,_event_take
        srl     c
        dec     hl
        dec     hl
        dec     hl
        djnz    _event_timer
        ld      c,%00010000             ;then sound channels
        ld      hl,sq_pos
        ld      b,3
_event_sq:
        ld      a,(event_pending)
        and     c
        jr      nz,_event_take
        sla     c
        inc     hl
        inc     hl
        inc     hl
        djnz    _event_sq
        ret
_event_take:
        ld      a,c
        cpl
        ld      de,event_pending
        ex      de,hl
        and     (hl)
        ld      (hl),a
        ex      de,hl                   ;HL -> the line's position
        inc     hl
        ld      a,(hl)
        inc     hl
        or      (hl)
        dec     hl
        dec     hl
        ex      de,hl
        ret     z
        ld      a,1
        ld      (in_event),a
        push    de
        ld      de,stmt_pos             ;come back to this statement
        ld      b,3                     ;a GOSUB frame: an event's, back to the statement's start
        call    push_gosub
        pop     de
        jp      goto_pos

;;=do break
do_break:
        ld      a,(event_pending)
        and     $7f
        ld      (event_pending),a
        call    arm_break
        ld      a,(break_on)
        dec     a
        ret     z                       ;ON BREAK CONT
        dec     a
        jr      z,_do_break_gosub
        call    flush_escape            ;(the Escape that made the event)
        call    KM_WAIT_CHAR            ;a pause: Escape again is a Break, any other key goes on
        call    is_escape
        ret     nz
        call    flush_escape
break_now:
        ld      hl,(cur_line)           ;a direct command's Break leaves CONT as it was (as BASIC 1.1)
        ld      a,h
        or      l
        jr      z,_break_now_msg
        ld      hl,stmt_pos
        ld      de,cont_pos
        ld      bc,3
        ldir
        ld      a,1
        ld      (cont_from),a
        ld      de,cont_lpos
        call    cur_put
_break_now_msg:
        call    get_line_number
        ld      (err_line_num),hl
        call    select_stream_0
        ld      a,E_BREAK
        call    print_error_message
        jp      repl
_do_break_gosub:
        ld      hl,(cur_line)
        ld      a,h
        or      l
        ret     z
        ld      de,stmt_pos
        ld      b,1                     ;back to the statement's start
        call    push_gosub
        ld      de,break_pos
        jp      goto_pos

;;=is escape
;Z if A is Escape (&FC) or the break token (&EF).
is_escape:
        cp      $fc
        ret     z
        cp      $ef
        ret

;;=flush escape
;Escapes waiting in the keyboard buffer go (another key stays).
flush_escape:
        call    KM_READ_CHAR
        ret     nc
        call    is_escape
        jr      z,flush_escape
        jp      KM_CHAR_RETURN

;;=break check
;For long jobs outside the statement loop (LIST...): Escape pauses, and a second Escape is a Break.
break_check:
        push    bc
        push    de
        push    hl
        call    KL_POLL_SYNCHRONOUS
        call    c,do_events
        ld      a,$42                   ;(Escape held down now counts too)
        call    KM_TEST_KEY
        ld      a,(event_pending)
        jr      z,_break_check_key
        or      $80
_break_check_key:
        bit     7,a
        call    nz,do_break
        pop     hl
        pop     de
        pop     bc
        ret

;;=arm break
;Escape makes a Break event.
arm_break:
        call    rom_A_number
        ld      c,a
        ld      de,break_event
        jp      KM_ARM_BREAK
