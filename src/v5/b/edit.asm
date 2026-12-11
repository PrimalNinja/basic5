;; edit.asm - the program's lines: NEW, typing a line in, DELETE, RENUM, AUTO, EDIT, LIST.
;; Lines are kept in number order across the blocks; a line never crosses a block (see ram.asm).

;;=cmd new all
;No program, no variables.
cmd_new_all:
        call    prog_new
        jp      run_reset

;;=NEW
;(A direct command goes on after it: new:load"x" works.)
cmd_new:
        call    end_or_error
        push    hl
        call    cmd_new_all
        pop     hl
        ld      de,(cur_line)
        ld      a,d
        or      e
        ret     z
        jp      repl

;;=prog new
;An empty program.
prog_new:
        xor     a
        call    sel_blk
        call    win_lo
        ld      (hl),a
        inc     hl
        ld      (hl),a
        ld      (protected),a
        jp      prog_scan

;;=prog scan
;Walk the program: blk_end (each block's terminator, 0 if it isn't used), last_blk,
;last_num (the last line's number, 0 if none), code_used. The window's block is kept.
;(The line cache is cleared: the program has changed.)
prog_scan:
        call    line_cache_clear
        ld      a,(win_blk)
        push    af
        ld      hl,blk_end
        ld      b,BLOCKS*2
_ps_clear:
        ld      (hl),0
        inc     hl
        djnz    _ps_clear
        ld      hl,0
        ld      (last_num),hl
        ld      (code_used),hl
        ld      (code_used+2),hl
        xor     a
        ld      (last_blk),a
        call    sel_blk
        call    win_lo
_ps_line:
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        dec     hl
        ld      a,d
        or      e
        jr      z,_ps_term
        ld      a,d
        and     e
        inc     a
        jr      z,_ps_term
        push    hl                      ;a line: its number, its bytes
        inc     hl
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ld      (last_num),hl
        ld      hl,(code_used)
        add     hl,de
        ld      (code_used),hl
        jr      nc,_ps_used
        ld      hl,code_used+2
        inc     (hl)
_ps_used:
        pop     hl
        add     hl,de
        jr      _ps_line
_ps_term:                               ;HL = this block's terminator
        push    de
        ld      a,(win_blk)
        ld      (last_blk),a
        add     a,a
        ld      e,a
        ld      d,0
        push    hl
        ld      hl,blk_end
        add     hl,de
        pop     de
        ld      (hl),e
        inc     hl
        ld      (hl),d
        pop     de
        ld      a,d
        or      e
        jr      z,_ps_done              ;the end of the program
        ld      a,(win_blk)
        inc     a
        call    sel_blk
        call    win_lo
        jr      _ps_line
_ps_done:
        pop     af
        jp      sel_blk

;;=get blk end
;A = a block: HL = its terminator's address (0: not used). DE kept.
get_blk_end:
        push    de
        add     a,a
        ld      e,a
        ld      d,0
        ld      hl,blk_end
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ex      de,hl
        pop     de
        ret

;;=set blk end
;A = a block, HL = its terminator's address.
set_blk_end:
        push    de
        push    hl
        add     a,a
        ld      e,a
        ld      d,0
        ld      hl,blk_end
        add     hl,de
        pop     de
        ld      (hl),e
        inc     hl
        ld      (hl),d
        ex      de,hl
        pop     de
        ret

;;=blk room
;A = a block: HL = the bytes free in it (after its terminator). DE kept.
blk_room:
        push    de
        call    get_blk_end
        ex      de,hl
        ld      hl,WIN_HI-2
        or      a
        sbc     hl,de
        pop     de
        ret

;;========================================================================== typing a line
;;=program line
;DE = a line number, TOKBUF its tokens (BC long with their 0): the line goes into the program
;(or, with no tokens, the line goes). Variables are cleared, as BASIC 1.1 does.
program_line:
        push    de
        push    bc
        call    run_reset
        pop     bc
        pop     de
        push    de
        push    bc
        call    find_line               ;Z: it's there
        call    z,line_delete
        pop     bc
        pop     de
        dec     bc
        ld      a,b
        or      c
        jp      z,prog_scan             ;(no tokens: just deleted)
        inc     bc
        ld      hl,4                    ;the line's size
        add     hl,bc
        ld      (ins_len),hl
        ld      hl,MOVEBUF              ;the line, built in MOVEBUF
        ld      (hl),c                  ;(its length goes in last)
        inc     hl
        inc     hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ex      de,hl
        ld      hl,TOKBUF
        ldir
        ld      hl,(ins_len)
        ld      (MOVEBUF),hl
        ld      de,(MOVEBUF+2)
        call    find_line               ;HL = where it goes, its block selected
        call    line_insert
        jp      prog_scan

line_delete     equ     line_delete_real

;;=line insert
;HL = where a line goes (its block selected), MOVEBUF = the line (ins_len bytes).
line_insert:
        ld      (ins_pos),hl
        ld      a,(win_blk)
        ld      (ins_blk),a
_li_retry:
        ld      a,(ins_blk)
        call    blk_room
        ld      de,(ins_len)
        or      a
        sbc     hl,de
        jr      nc,_li_fits
        ld      a,(ins_blk)             ;at the block's end: it goes at the next one's start
        call    get_blk_end
        ld      de,(ins_pos)
        or      a
        sbc     hl,de
        jr      nz,_li_spill
        ld      a,(ins_blk)
        call    blk_next                ;the next block (made if new)
        ld      (ins_blk),a
        ld      hl,BLK_LO
        ld      (ins_pos),hl
        jr      _li_retry
_li_spill:                              ;room by moving this block's last line on
        ld      a,(ins_blk)
        call    blk_spill
        jr      _li_retry
_li_fits:
        ld      a,(ins_blk)
        ld      hl,(ins_pos)
        ld      de,MOVEBUF
        ld      bc,(ins_len)
        jp      raw_insert

;;=raw insert
;A = a block, HL = a place in it, DE = bytes in RAM, BC = how many: they go in there (the rest
;of the block moves up; there must be room). The block is left selected.
raw_insert:
        call    line_cache_clear
        ld      (ri_blk),a
        ld      (ri_pos),hl
        ld      (ri_src),de
        ld      (ri_len),bc
        call    sel_blk
        ld      a,(ri_blk)
        call    get_blk_end
        inc     hl
        inc     hl                      ;the end of what moves
        ld      de,(ri_pos)
        or      a
        sbc     hl,de
        ld      b,h
        ld      c,l                     ;its size
        ld      hl,(ri_pos)
        add     hl,bc
        dec     hl                      ;its last byte
        push    hl
        ld      de,(ri_len)
        add     hl,de
        ex      de,hl
        pop     hl
        lddr
        ld      a,(ri_blk)              ;the terminator moved on
        call    get_blk_end
        ld      de,(ri_len)
        add     hl,de
        ld      a,(ri_blk)
        call    set_blk_end
        ld      hl,(ri_src)
        ld      de,(ri_pos)
        ld      bc,(ri_len)
        ldir
        ret

;;=blk next
;A = a block: A = the next one, selected (started empty if it wasn't in use: this block's
;terminator becomes &FFFF). Memory full if there's no next block.
blk_next:
        inc     a
        push    bc
        ld      b,a
        ld      a,(prog_n)
        dec     a
        cp      b
        jp      c,mem_full
        ld      a,b
        pop     bc
        push    af
        call    get_blk_end
        ld      a,h
        or      l
        jr      nz,_bn_used
        pop     af
        push    af
        call    sel_blk                 ;a new block: just its terminator (0)
        ld      hl,BLK_LO
        ld      (hl),0
        inc     hl
        ld      (hl),0
        dec     hl
        pop     af
        push    af
        call    set_blk_end
        pop     af
        push    af
        dec     a                       ;the block before now goes on to it
        push    af
        call    sel_blk
        pop     af
        call    get_blk_end
        ld      (hl),$ff
        inc     hl
        ld      (hl),$ff
_bn_used:
        pop     af
        jp      sel_blk

;;=blk spill
;A = a block: its last line moves to the start of the next block (room is made there first,
;the same way).
blk_spill:
        push    af
        call    sel_blk
        call    win_lo               ;its last line
        ld      de,0
_bs_walk:
        ld      c,(hl)
        inc     hl
        ld      b,(hl)
        dec     hl
        ld      a,b
        or      c
        jr      z,_bs_last
        ld      a,b
        and     c
        inc     a
        jr      z,_bs_last
        ld      d,h
        ld      e,l
        add     hl,bc
        jr      _bs_walk
_bs_last:                               ;DE = the last line (0: none)
        ld      a,d
        or      e
        jp      z,mem_full
        ex      de,hl
        ld      c,(hl)
        inc     hl
        ld      b,(hl)
        dec     hl                      ;BC = its length
        pop     af
        push    hl                      ;stack: the line
        push    bc                      ;stack: length, line
        push    af                      ;stack: block, length, line
        call    blk_next                ;A = the next block (made if new)
_bs_room:
        push    af
        call    blk_room
        pop     af
        pop     de                      ;(D = our block)
        pop     bc
        push    bc
        push    de
        push    af
        or      a
        sbc     hl,bc
        jr      nc,_bs_has_room
        call    blk_spill               ;(the next block's last line on, in turn)
        pop     af
        jr      _bs_room
_bs_has_room:
        pop     af                      ;(the next block)
        pop     af                      ;our block
        pop     bc
        pop     hl
        push    af
        push    bc
        call    sel_blk
        ld      de,SPILLBUF             ;the line out
        push    hl
        ldir
        pop     de                      ;its place becomes our terminator (&FFFF)
        ld      a,$ff
        ld      (de),a
        inc     de
        ld      (de),a
        dec     de
        ex      de,hl
        pop     bc
        pop     af
        push    af
        push    bc
        call    set_blk_end
        pop     bc
        pop     af
        inc     a
        ld      hl,BLK_LO
        ld      de,SPILLBUF
        jp      raw_insert

;;========================================================================== DELETE etc
;;=line delete (the real one)
;HL = a line's start (its block selected): it goes; the block's terminator moves down.
line_delete_real:
        call    line_cache_clear
        ld      (ins_pos),hl
        ld      c,(hl)
        inc     hl
        ld      b,(hl)
        dec     hl
        ld      (ins_len),bc
        ld      a,(win_blk)
        call    get_blk_end
        inc     hl
        inc     hl
        ld      de,(ins_pos)
        or      a
        sbc     hl,de
        ld      bc,(ins_len)
        or      a
        sbc     hl,bc                   ;the bytes after the line (with the terminator)
        ld      b,h
        ld      c,l
        ld      hl,(ins_pos)
        ld      de,(ins_len)
        add     hl,de
        ld      de,(ins_pos)
        ldir
        ld      a,(win_blk)
        call    get_blk_end
        ld      de,(ins_len)
        or      a
        sbc     hl,de
        ld      a,(win_blk)
        jp      set_blk_end

;;=DELETE [a][-[b]]
cmd_delete:
        call    line_range              ;DE = from, BC = to
        push    hl
_delete_loop:
        push    bc
        push    de
        call    find_line               ;the first line from DE
        pop     de
        pop     bc
        jr      c,_delete_done
        push    de
        push    hl
        call    line_number_at
        ld      h,b
        ld      l,c
        or      a
        sbc     hl,de                   ;past the range?
        pop     hl
        pop     de
        jr      c,_delete_done
        push    bc
        push    de
        call    line_delete_real
        pop     de
        pop     bc
        jr      _delete_loop
_delete_done:
        call    prog_scan
        call    run_reset
        pop     hl
        jp      repl

;;=line range
;[a][-[b]] (line numbers): DE = from (0 if none), BC = to (65535 if none).
line_range:
        ld      de,0
        ld      bc,$ffff
        call    at_end
        ret     c
        cp      $1e
        jr      nz,_lr_dash
        push    bc
        call    line_ref_num            ;DE
        pop     bc
        call    skipsp
        cp      $f5                     ;-
        jr      z,_lr_to
        ld      b,d                     ;just one line
        ld      c,e
        ret
_lr_dash:
        cp      $f5
        ret     nz
_lr_to:
        call    nextc
        cp      $1e
        ret     nz
        push    de
        call    line_ref_num
        ld      b,d
        ld      c,e
        pop     de
        ret

;;=out char (ROM B's)
;As ROM A's (all registers kept), but while text is gathered in INBUF (out_inbuf: EDIT, and
;LIST in MODE 3) the character is put there from here: detok_line is in this ROM, and a trip
;to ROM A for each character costs more than the rest of the work.
out_char:
        push    af
        ld      a,(out_inbuf)
        or      a
        jr      nz,_oc_buf
_oc_a:
        pop     af
        jp      out_char_a
_oc_buf:
        push    hl
        push    de
        ld      hl,(inbuf_ptr)
        ld      de,INBUF+INBUF_LEN-1
        ld      a,l
        cp      e
        jr      nz,_oc_put
        ld      a,h
        cp      d
        jr      nz,_oc_put
        pop     de                      ;(full: ROM A's knows what to do)
        pop     hl
        jr      _oc_a
_oc_put:
        ex      de,hl
        ld      hl,5                    ;(the character: DE, HL, AF on the stack)
        add     hl,sp
        ld      a,(hl)
        ld      (de),a
        inc     de
        ld      (inbuf_ptr),de
        pop     de
        pop     hl
        pop     af
        ret

;;=list gather, list flush
;MODE 3's LIST: a line's text is gathered in INBUF (out_inbuf = 2) and written in one go,
;which is what MODE 3's writer is quick at. list_gather: from here on, if it's MODE 3 and a
;screen stream. list_flush: what's gathered is written (nothing, if nothing is). HL kept.
list_gather:
        ld      a,(gui_m)
        cp      3
        ret     nz
        ld      a,(out_stream)
        cp      8
        ret     nc
        push    hl
        ld      hl,INBUF
        ld      (inbuf_ptr),hl
        pop     hl
        ld      a,2
        ld      (out_inbuf),a
        ret
list_flush:
        ld      a,(out_inbuf)
        cp      2
        ret     nz
        push    hl
        push    de
        push    bc
        ld      hl,(inbuf_ptr)
        ld      de,INBUF
        or      a
        sbc     hl,de
        ld      b,l
        ex      de,hl
        ld      (inbuf_ptr),hl
        xor     a
        ld      (out_inbuf),a
        call    out_bytes
        ld      a,2
        ld      (out_inbuf),a
        pop     bc
        pop     de
        pop     hl
        ret

;;=LIST [range] [,#stream]
cmd_list:
        call    line_range
        push    de
        push    bc
        call    skipsp
        cp      ','
        ld      a,0
        jr      nz,_list_stream
        call    nextc
        call    eval_stream_needed
_list_stream:
        call    set_out_stream
        pop     bc
        pop     de
        push    hl
        ld      a,(win_blk)
        push    af
        push    bc
        call    find_line
        pop     bc
_list_loop:
        ld      a,(hl)
        inc     hl
        or      (hl)
        dec     hl
        jr      z,_list_end
        push    bc
        call    line_number_at
        pop     bc
        push    hl
        ld      h,b
        ld      l,c
        or      a
        sbc     hl,de
        pop     hl
        jr      c,_list_end             ;past the range
        push    bc
        call    list_escape             ;(Escape: a pause, or a Break)
        call    list_gather
        call    detok_line
        call    list_flush
        xor     a
        ld      (out_inbuf),a
        call    out_newline
        pop     bc
        push    bc
        call    line_next
        pop     bc
        jr      _list_loop
_list_end:
        pop     af
        call    sel_blk
        pop     hl
        jp      select_stream_0

;;=list escape
;Escape: a pause, and a second Escape is a Break (break_check doesn't come back). NC.
list_escape:
        call    break_check
        or      a
        ret

;;=RENUM [new][,[old][,step]]
cmd_renum:
        ld      de,10
        ld      (rn_new),de
        ld      de,0
        ld      (rn_old),de
        ld      de,10
        ld      (rn_step),de
        call    at_end
        jr      c,_renum_go
        cp      ','
        jr      z,_renum_old
        call    line_ref_num
        ld      (rn_new),de
        call    skipsp
        cp      ','
        jr      nz,_renum_go
_renum_old:
        call    nextc
        cp      ','
        jr      z,_renum_step
        call    line_ref_num
        ld      (rn_old),de
        call    skipsp
        cp      ','
        jr      nz,_renum_go
_renum_step:
        call    nextc
        call    line_ref_num
        ld      (rn_step),de
_renum_go:
        call    end_or_error
        ;pass 1: every line number in the text that names a line from rn_old on gets its new number
        call    prog_first
_rn_line:
        jr      z,_rn_pass2
        push    hl
        ld      de,4
        add     hl,de
_rn_item:
        ld      a,(hl)
        or      a
        jr      z,_rn_line_end
        cp      $1e
        jr      nz,_rn_skip
        push    hl
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)                  ;the number it names
        call    renum_new_number        ;C: DE = its new number
        pop     hl
        jr      nc,_rn_skip
        inc     hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        dec     hl
        dec     hl
_rn_skip:
        call    skip_item
        jr      _rn_item
_rn_line_end:
        pop     hl
        call    line_next
        jr      _rn_line
_rn_pass2:                              ;pass 2: the lines themselves
        ld      de,(rn_old)
        call    find_line
        ld      de,(rn_new)
_rn_set:
        ld      a,(hl)
        inc     hl
        or      (hl)
        dec     hl
        jr      z,_rn_done
        push    hl
        inc     hl
        inc     hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        ld      hl,(rn_step)
        add     hl,de
        ex      de,hl
        pop     hl
        push    de
        call    line_next
        pop     de
        jr      _rn_set
_rn_done:
        call    prog_scan
        call    run_reset
        jp      repl

;;=renum new number
;DE = a line number in the text: C and DE = its new number if it names a line from rn_old on.
;The window's block is kept.
renum_new_number:
        ld      hl,(rn_old)
        ex      de,hl
        push    hl
        or      a
        sbc     hl,de
        pop     hl
        ex      de,hl
        ccf
        ret     nc                      ;before rn_old: as it is
        ld      (rn_want),de
        ld      a,(win_blk)
        push    af
        ld      de,(rn_old)
        call    find_line               ;the first line renumbered
        ld      bc,(rn_new)
_rnn_loop:
        ld      a,(hl)
        inc     hl
        or      (hl)
        dec     hl
        jr      z,_rnn_none
        call    line_number_at          ;DE = this line's number
        push    hl
        ld      hl,(rn_want)
        or      a
        sbc     hl,de
        pop     hl
        jr      z,_rnn_found
        jr      c,_rnn_none             ;past it: it doesn't exist
        push    bc
        call    line_next
        pop     bc
        push    hl
        ld      hl,(rn_step)
        add     hl,bc
        ld      b,h
        ld      c,l
        pop     hl
        jr      _rnn_loop
_rnn_found:
        ld      d,b
        ld      e,c
        pop     af
        call    sel_blk
        scf
        ret
_rnn_none:
        pop     af
        call    sel_blk
        or      a
        ret

;;=AUTO [n][,step]
cmd_auto:
        ld      de,10
        ld      (auto_line),de
        ld      (auto_step),de
        call    at_end
        jr      c,_auto_go
        cp      ','
        jr      z,_auto_step
        call    line_ref_num
        ld      (auto_line),de
        call    skipsp
        cp      ','
        jr      nz,_auto_go
_auto_step:
        call    nextc
        call    line_ref_num
        ld      (auto_step),de
_auto_go:
        ld      a,1
        ld      (auto_on),a
        jp      repl_quiet

;;=EDIT n
cmd_edit:
        call    line_ref_num
        push    de
        call    find_line_or_error
        pop     hl
        jp      repl_edit_line

;;=detokenise line number
;DE = a line number: INBUF = "n " and the line's text if it exists (C), else just "n " (NC).
detokenise_line_number:
        ld      a,(win_blk)
        push    af
        ld      hl,INBUF
        ld      (inbuf_ptr),hl
        ld      a,1
        ld      (out_inbuf),a           ;out_char writes to INBUF meanwhile
        push    de
        call    find_line
        pop     de
        jr      nz,_dln_none
        call    detok_line
        scf
        jr      _dln_end
_dln_none:
        ex      de,hl
        call    out_uint
        call    out_space
        or      a
_dln_end:
        push    af
        xor     a
        ld      (out_inbuf),a
        ld      hl,(inbuf_ptr)
        ld      (hl),0
        pop     af
        pop     bc
        push    af
        ld      a,b
        call    sel_blk
        pop     af
        ret
