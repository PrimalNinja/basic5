;; flow.asm - LET, GOTO, GOSUB, RETURN, FOR, NEXT, WHILE, WEND, IF, ON, RUN and the
;; execution stack (XSTACK: FOR, GOSUB and WHILE frames; each frame ends with its type and size).

F_FOR   equ     'F'
F_GOSUB equ     'G'
F_WHILE equ     'W'
FOR_SIZE equ    21                      ;var (2), type, limit (5), step (5), pos (3), line (3), type, size
GOSUB_SIZE equ  9                       ;pos (3), line (3), flag, type, size
WHILE_SIZE equ  8                       ;pos (3), line (3), type, size

;;========================================================================== LET
;;=LET
cmd_let:
        cp      $02
        jp      c,syntax_error
        cp      $0e
        jp      nc,syntax_error
        jr      _let_go                 ;(LET: no implied RSX)
;;=let var
;HL at a variable: var = expression.
cmd_let_var:
        cp      $0d                     ;a plain name (no % $ !) with no = or ( after it: an
        jr      nz,_let_go              ;implied RSX (FRED "x",1 is |FRED,"x",1) if there's one
        push    hl
        inc     hl
        inc     hl
        inc     hl
        call    skip_name
        call    skipsp
        pop     hl
        cp      $ef                     ;=
        jr      z,_let_go
        cp      '('
        jp      nz,implied_rsx
_let_go:
        ld      a,(hl)
        call    get_var_ref             ;DE = its value, A = its type
        push    af
        call    ref_save                ;(an array element's place survives new variables)
        push    de
        push    bc
        call    skipsp
        cp      $ef                     ;=
        jp      nz,syntax_error
        call    nextc
        call    eval
        pop     bc
        pop     de
        call    ref_restore
        pop     af
        push    hl
        call    assign
        pop     hl
        ret

;;========================================================================== line references
;;=line ref num
;HL at a line number (&1E and 2 bytes): DE = it, HL after it.
line_ref_num:
        call    skipsp
        cp      $1e
        jp      nz,syntax_error
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ret

;;=find line or error
;DE = a line number: HL = its start, its block selected (Line does not exist if there's none).
find_line_or_error:
        call    find_line
        ret     z
        ld      a,E_LINE
        jp      error

;;=eval line ref
;A line number at HL: HL = that line's start, its block selected.
eval_line_ref:
        call    line_ref_num
        jr      find_line_or_error

;;=line ref to pos
;A line number at HL: its line's position into the 3 bytes at DE (the window's block is kept).
;HL after the number.
line_ref_to_pos:
        push    de
        call    line_ref_num
        ex      (sp),hl                 ;HL = where to; stack: text
        push    hl
        ld      a,(win_blk)
        push    af
        call    find_line_or_error
        pop     af
        pop     de
        push    af
        call    pos_put
        pop     af
        call    sel_blk
        pop     hl
        ret

;;=goto pos
;DE -> a line's position: run from it.
goto_pos:
        call    pos_get
        jp      exec_goto

;;========================================================================== GOTO GOSUB RETURN
;;=GOTO
cmd_goto:
        call    eval_line_ref
        jp      exec_goto

;;=GOSUB
cmd_gosub:
        call    line_ref_num            ;DE
        push    de
        call    end_or_error            ;(HL at the statement's end: where RETURN comes back to)
        ld      de,tmp_pos
        call    pos_put
        ld      de,tmp_pos
        ld      b,0
        call    push_gosub
        pop     de
        call    find_line_or_error
        jp      exec_goto

;;=push gosub
;A GOSUB frame: DE -> the position to come back to (3 bytes), B = its flags (bit 0: back to
;the start of that statement, not after it; bit 1: an event's). DE kept.
push_gosub:
        push    de
        push    bc
        ld      c,GOSUB_SIZE
        call    xpush                   ;HL = the frame
        pop     bc
        pop     de
        push    de
        push    bc
        ex      de,hl
        ld      bc,3
        ldir
        call    cur_put
        pop     bc
        ld      a,b
        ld      (de),a
        inc     de
        ld      a,F_GOSUB
        ld      (de),a
        pop     de
        ret

;;=xpush
;C = a frame's size: room for it on the execution stack (Memory full if none), its type
;byte and size filled in later by the caller... HL = the frame's start.
xpush:
        ld      hl,(xstack_ptr)
        push    hl
        ld      b,0
        add     hl,bc
        ex      de,hl
        ld      hl,XSTACK_END
        or      a
        sbc     hl,de
        jp      c,mem_full
        ld      (xstack_ptr),de
        ex      de,hl
        dec     hl
        ld      (hl),c                  ;its size
        pop     hl
        ret

;;=x top
;HL = the top frame's start, A = its type (0 if there are no frames). DE corrupt.
x_top:
        ld      hl,(xstack_ptr)
        ld      de,XSTACK
        or      a
        sbc     hl,de
        ld      a,0
        ret     z
        add     hl,de
        dec     hl
        ld      e,(hl)                  ;its size
        dec     hl
        ld      a,(hl)                  ;its type
        inc     hl
        inc     hl
        push    af
        ld      d,0
        or      a
        sbc     hl,de
        pop     af
        ret

;;=x drop
;Drop the top frame. HL = where it started.
x_drop:
        call    x_top
        ld      (xstack_ptr),hl
        ret

;;=RETURN
cmd_return:
        call    end_or_error
_return_find:
        call    x_top
        or      a
        jr      nz,_return_frame
        ld      a,E_RETURN
        jp      error
_return_frame:
        cp      F_GOSUB
        jr      z,_return_have
        call    x_drop                  ;(FORs and WHILEs inside the subroutine go)
        jr      _return_find
_return_have:
        ld      (xstack_ptr),hl         ;(the frame is dropped; its bytes are still there)
        push    hl
        ld      de,3
        add     hl,de
        ex      de,hl
        call    cur_get
        ld      a,(de)                  ;the flags
        pop     de
        push    af
        call    pos_get
        pop     af
        bit     1,a
        jr      z,_return_not_event
        push    af
        xor     a
        ld      (in_event),a
        pop     af
_return_not_event:
        bit     0,a
        jp      nz,exec_from
        jp      exec_after

;;========================================================================== FOR NEXT
;;=FOR var = a TO b [STEP c]
cmd_for:
        cp      $02
        jp      c,syntax_error
        cp      $0e
        jp      nc,syntax_error
        call    get_var_ref             ;DE = its value, A = its type
        cp      T_STR
        jp      z,type_mismatch
        push    de
        push    af
        call    skipsp
        cp      $ef                     ;=
        jp      nz,syntax_error
        call    nextc
        call    eval
        pop     af
        pop     de
        push    de
        push    af
        push    hl
        call    assign
        pop     hl
        pop     af
        pop     de
        push    de
        push    af
        call    for_forget              ;any open FOR of this variable goes (and those above it)
        call    skipsp
        cp      $ec                     ;TO
        jp      nz,syntax_error
        call    nextc
        call    eval
        pop     af
        push    af
        call    fac_convert             ;the limit, as the variable's type
        call    push_fac
        call    skipsp
        cp      $e6                     ;STEP
        jr      nz,_for_step1
        call    nextc
        call    eval
        jr      _for_step_have
_for_step1:
        push    hl
        ld      hl,1
        call    fac_set_int
        pop     hl
_for_step_have:
        pop     af
        push    af
        call    fac_convert
        call    end_or_error            ;HL = the statement's end: where NEXT comes back to
        push    hl
        ld      c,FOR_SIZE
        call    xpush                   ;HL = the frame
        pop     de                      ;the text
        pop     af                      ;the type
        pop     bc                      ;the variable
        push    de
        push    hl                      ;the frame
        ld      (hl),c
        inc     hl
        ld      (hl),b
        inc     hl
        ld      (hl),a
        inc     hl
        push    hl
        call    pop_arg                 ;the limit
        pop     de
        ld      hl,arg
        ld      bc,5
        ldir
        ld      hl,fac                  ;the step
        ld      bc,5
        ldir
        pop     hl
        ex      (sp),hl                 ;HL = text; stack: frame
        push    hl
        call    pos_put
        call    cur_put
        ld      a,F_FOR
        ld      (de),a
        pop     hl
        pop     de                      ;the frame
        push    hl
        call    for_ended               ;C: the loop is over before it starts
        pop     hl
        ret     nc
        push    hl                      ;(x_drop changes HL)
        call    x_drop
        pop     hl
        jp      for_skip                ;on after the matching NEXT

;;=for forget
;DE = a variable's value: an open FOR of it (and every frame above it, down to a GOSUB) goes.
for_forget:
        push    hl
        ld      hl,(xstack_ptr)
_for_forget_loop:
        push    de
        ld      de,XSTACK
        or      a
        sbc     hl,de
        add     hl,de
        pop     de
        jr      z,_for_forget_done
        dec     hl
        ld      c,(hl)                  ;size
        dec     hl
        ld      a,(hl)                  ;type
        inc     hl
        inc     hl
        ld      b,0
        or      a
        sbc     hl,bc                   ;its start
        cp      F_GOSUB
        jr      z,_for_forget_done
        cp      F_FOR
        jr      nz,_for_forget_loop
        ld      a,(hl)
        cp      e
        jr      nz,_for_forget_loop
        inc     hl
        ld      a,(hl)
        dec     hl
        cp      d
        jr      nz,_for_forget_loop
        ld      (xstack_ptr),hl         ;it and all above go
_for_forget_done:
        pop     hl
        ret

;;=for ended
;DE = a FOR frame: C if its variable is past the limit (in the step's direction).
for_ended:
        ex      de,hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)                  ;DE = the variable
        inc     hl
        ld      a,(hl)                  ;its type
        inc     hl                      ;HL = the limit
        cp      T_INT
        jr      nz,_for_ended_real
        push    hl
        ld      bc,6
        add     hl,bc
        ld      a,(hl)                  ;the step's high byte
        pop     hl
        ld      c,(hl)
        inc     hl
        ld      b,(hl)                  ;BC = the limit
        ex      de,hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)                  ;DE = the value
        ld      h,b
        ld      l,c                     ;HL = the limit
        bit     7,a
        jr      z,_for_ended_cmp        ;up: over if limit < value
        ex      de,hl                   ;down: over if value < limit
_for_ended_cmp:                         ;C if HL < DE (signed)
        ld      a,h
        xor     d
        jp      m,_for_ended_signs
        or      a
        sbc     hl,de
        ret
_for_ended_signs:
        bit     7,h
        scf
        ret     nz
        or      a
        ret
_for_ended_real:
        push    hl
        ld      bc,8
        add     hl,bc
        ld      c,(hl)                  ;the step's sign byte
        pop     hl
        push    bc
        push    de                      ;(the firmware's maths can change its operands: copies)
        ld      de,ftmp2
        ld      bc,5
        ldir
        pop     hl
        ld      de,ftmp1
        ld      bc,5
        ldir
        ld      hl,ftmp1
        ld      de,ftmp2
        call    REAL_COMPARISON         ;A = sign of variable - limit
        pop     bc
        bit     7,c
        jr      nz,_for_ended_real_down
        cp      1
        scf
        ret     z
        or      a
        ret
_for_ended_real_down:
        cp      $ff
        scf
        ret     z
        or      a
        ret

;;=NEXT [var [, var...]]
cmd_next:
        call    at_end
        jr      nc,_next_var
        ld      (next_text),hl
        call    x_top                   ;no variable: the top frame
        cp      F_FOR
        ld      a,E_NEXT
        jp      nz,error
        jr      _next_frame
_next_var:
        cp      $02
        jp      c,syntax_error
        cp      $0e
        jp      nc,syntax_error
        call    get_var_ref             ;DE = the variable
        ld      (next_text),hl
_next_find:
        push    de
        call    x_top
        pop     de
        cp      F_FOR
        ld      a,E_NEXT
        jp      nz,error
        ld      a,(hl)
        cp      e
        jr      nz,_next_not
        inc     hl
        ld      a,(hl)
        dec     hl
        cp      d
        jr      z,_next_frame
_next_not:
        call    x_drop                  ;an inner loop left open: it goes
        jr      _next_find
_next_frame:                            ;HL = the FOR frame
        push    hl                      ;stack: frame; the text is in... save it
        call    for_step                ;the variable += the step
        pop     de
        push    de
        call    for_ended
        pop     de
        jr      c,_next_done
        ex      de,hl                   ;on round: back to the end of its FOR
        ld      de,13
        add     hl,de
        ex      de,hl                   ;DE -> its position
        push    de
        inc     de
        inc     de
        inc     de
        call    cur_get
        pop     de
        call    pos_get
        jp      exec_after
_next_done:
        ex      de,hl
        ld      (xstack_ptr),hl         ;the frame goes
        ld      hl,(next_text)
        call    skipsp
        cp      ','
        ret     nz
        call    nextc
        jr      _next_var

;;=for step
;HL = a FOR frame: its variable += its step. (The text pointer is saved in next_text by the
;caller... see cmd_next.)
for_step:
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      a,(hl)
        inc     hl
        inc     hl
        inc     hl
        inc     hl
        inc     hl
        inc     hl                      ;HL = the step
        cp      T_INT
        jr      nz,_for_step_real
        ld      c,(hl)
        inc     hl
        ld      b,(hl)
        ex      de,hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ex      de,hl
        or      a
        adc     hl,bc
        jp      pe,_for_step_over
        ex      de,hl
        ld      (hl),d
        dec     hl
        ld      (hl),e
        ret
_for_step_over:                         ;the integer overflowed: the loop is over
        jp      overflow
_for_step_real:                         ;(the firmware's maths reads its operands with the lower ROM
        push    de                      ;in: they must be above &3FFF, so it works on copies)
        ld      de,ftmp2
        ld      bc,5
        ldir
        pop     hl                      ;HL = the variable
        push    hl
        ld      de,ftmp1
        ld      bc,5
        ldir
        ld      hl,ftmp1
        ld      de,ftmp2
        call    REAL_ADDITION
        pop     de
        jp      nc,overflow
        ld      hl,ftmp1
        ld      bc,5
        ldir
        ret

;;=for skip
;The loop doesn't run: on after the NEXT that matches it (nested FORs counted). HL = the end
;of the FOR statement.
for_skip:
        ld      a,E_NEXT_MISS
        ld      (scan_err),a
        ld      b,1                     ;the depth
_for_skip_loop:
        call    scan_item               ;A = the item (crossing lines); error if the program ends
        cp      $9e                     ;FOR
        jr      nz,_for_skip_not_for
        inc     b
        jr      _for_skip_loop
_for_skip_not_for:
        cp      $b0                     ;NEXT
        jr      nz,_for_skip_loop
        call    skipsp
        call    at_end
        jr      c,_for_skip_one
_for_skip_vars:
        call    skip_item               ;a variable
        djnz    _for_skip_more
        jr      _for_skip_found
_for_skip_more:
        call    skipsp
        cp      ','
        jr      nz,_for_skip_loop
        inc     hl
        call    skipsp
        jr      _for_skip_vars
_for_skip_one:
        djnz    _for_skip_loop
        ret                             ;(at the NEXT's end)
_for_skip_found:                        ;more variables after: NEXT goes on with them
        call    skipsp
        cp      ','
        ret     nz
        call    nextc
        jp      _next_var

;;=scan item
;Step over one item of the program's text, crossing into the next line (and block) at a line's
;end (cur_line follows). A = the item's first byte. NEXT missing / WEND missing... the caller
;gives the error in C? (The end of the program is an error: E_NEXT_MISS, or scan_err.)
scan_item:
        ld      a,(hl)
        or      a
        jp      nz,skip_item
        ld      de,(cur_line)
        ld      a,d
        or      e
        jr      z,_scan_item_end
        inc     hl
        push    bc
        call    line_norm
        pop     bc
        jr      z,_scan_item_end
        inc     hl
        inc     hl
        ld      (cur_line),hl
        ld      a,(win_blk)
        ld      (cur_blk),a
        inc     hl
        inc     hl
        ld      a,1                     ;(a statement starts here)
        ret
_scan_item_end:
        ld      a,(scan_err)
        jp      error

;;========================================================================== WHILE WEND
;;=WHILE cond
cmd_while:
        call    eval_num
        call    end_or_error
        push    hl
        call    x_top
        cp      F_WHILE
        jr      nz,_while_new
        push    hl                      ;is it this WHILE's?
        ld      de,stmt_pos
        ld      b,3
_while_same:
        ld      a,(de)
        cp      (hl)
        jr      nz,_while_other
        inc     hl
        inc     de
        djnz    _while_same
        pop     hl
        jr      _while_have
_while_other:
        pop     hl
_while_new:
        call    fac_is_zero
        jr      z,_while_skip
        ld      c,WHILE_SIZE
        call    xpush
        ex      de,hl
        ld      hl,stmt_pos
        ld      bc,3
        ldir
        call    cur_put
        ld      a,F_WHILE
        ld      (de),a
        pop     hl
        ret
_while_have:                            ;HL = its frame
        call    fac_is_zero
        jr      z,_while_end
        pop     hl
        ret
_while_end:
        ld      (xstack_ptr),hl
_while_skip:                            ;on after the matching WEND
        pop     hl
        ld      a,E_WEND_MISS
        ld      (scan_err),a
        ld      b,1
_while_skip_loop:
        call    scan_item
        cp      $d6                     ;WHILE
        jr      nz,_while_skip_not
        inc     b
        jr      _while_skip_loop
_while_skip_not:
        cp      $d5                     ;WEND
        jr      nz,_while_skip_loop
        djnz    _while_skip_loop
        ret

;;=WEND
cmd_wend:
        call    end_or_error
        call    x_top
        cp      F_WHILE
        ld      a,E_WEND
        jp      nz,error
        ex      de,hl
        push    de
        inc     de
        inc     de
        inc     de
        call    cur_get
        pop     de
        call    pos_get
        jp      exec_from               ;the WHILE again

;;========================================================================== IF ON
;;=IF cond THEN|GOTO ... [ELSE ...]
cmd_if:
        call    eval_num
        call    skipsp
        cp      $eb                     ;THEN
        jr      z,_if_then
        cp      $a0                     ;GOTO
        jp      nz,syntax_error
        call    fac_is_zero
        jp      nz,exec_stmt            ;(runs the GOTO)
        jr      _if_false
_if_then:
        call    nextc
        or      a
        jr      z,_if_block             ;THEN at the line's end: a block IF
        call    fac_is_zero
        jr      z,_if_false
        ld      a,(hl)
_if_go:                                 ;a line number, or statements
        cp      $1e
        jp      nz,exec_stmt
        call    eval_line_ref
        jp      exec_goto
_if_false:                              ;find this IF's ELSE on the line
        ld      b,0
_if_scan:
        call    skip_item
        or      a
        ret     z                       ;no ELSE: the line's end
        cp      $a1                     ;IF
        jr      nz,_if_scan_not_if
        inc     b
        jr      _if_scan
_if_scan_not_if:
        cp      $97                     ;ELSE
        jr      nz,_if_scan
        dec     b
        jp      p,_if_scan
        call    skipsp
        jr      _if_go

;;========================================================================== block IF
;;IF cond THEN (nothing after THEN on the line) starts a block, ended by END IF on a line of its
;;own; ELSE IF cond THEN and ELSE, each on a line of its own, may come between (any number of
;;ELSE IFs, one ELSE). Blocks nest. Nothing is kept on a stack:
;; - a false condition skips forward (counting nested blocks) to its block's next ELSE IF
;;   (whose condition is then tried), ELSE (the lines after it run) or END IF;
;; - running into the block's own ELSE IF or ELSE (a branch has been taken) skips to END IF;
;; - END IF does nothing.
;;So a GOTO out of a block, or an error in one, leaves nothing behind. A line "opens" a block
;;when its last item is THEN; an ELSE (IF) or END IF is one when it's the line's first.
_if_block:
        call    fac_is_zero
        ret     nz                      ;true: on into the block
        ld      a,(cur_line+1)          ;(a direct command: no lines to skip over)
        or      a
        ret     z
        ld      a,1                     ;false: to the next ELSE IF, ELSE or END IF
        jr      block_skip

;;=block else
;ELSE as a line's first statement (ELSE or ELSE IF ... THEN): a branch of the block has been
;taken, so on to its END IF. NZ if this ELSE isn't the line's first (a one-line IF's ELSE).
block_else:
        push    hl
        ld      hl,(cur_line)
        ld      a,h
        or      l
        jr      z,_be_no                ;(a direct command)
        inc     hl
        inc     hl
        ld      de,(stmt_pos+1)
        or      a
        sbc     hl,de
        jr      nz,_be_no
        pop     hl
        xor     a                       ;to END IF only
        jr      block_skip
_be_no:
        pop     hl
        or      1
        ret

;;=block skip
;A = 1: to the running block's next ELSE IF (if its condition is true), ELSE or END IF; 0: to
;its END IF. The line after the one found runs next. "END IF missing" if there's none.
block_skip:
        ld      (bi_mode),a
        xor     a
        ld      (bi_depth),a
        ld      hl,(cur_line)           ;from the line running
        dec     hl
        dec     hl
        ld      a,(cur_blk)
        call    sel_blk
_bs_line:
        call    line_next               ;Z: the program's end
        ld      a,E_ENDIF_MISSING
        jp      z,error
        push    hl
        ld      de,4
        add     hl,de
        call    skipsp
        cp      $98                     ;END IF?
        jr      nz,_bs_else
        call    nextc
        cp      $a1
        jr      nz,_bs_other_hl
        ld      a,(bi_depth)
        or      a
        jr      z,_bs_found
        dec     a
        ld      (bi_depth),a
        jr      _bs_next
_bs_else:
        cp      $97                     ;ELSE or ELSE IF?
        jr      nz,_bs_other
        ld      a,(bi_depth)            ;(only its own block's count)
        ld      b,a
        ld      a,(bi_mode)
        dec     a
        or      b
        jr      nz,_bs_next
        call    nextc
        or      a
        jr      z,_bs_found             ;ELSE: the lines after it
        cp      $a1
        jr      nz,_bs_next
        pop     de                      ;ELSE IF: its condition (the line is the one running)
        push    de
        inc     de
        inc     de
        ld      (cur_line),de
        ld      a,(win_blk)
        ld      (cur_blk),a
        call    nextc
        call    eval_num
        call    skipsp
        cp      $eb                     ;THEN
        jp      nz,syntax_error
        call    fac_is_zero
        jr      nz,_bs_found
        jr      _bs_next
_bs_other_hl:
_bs_other:                              ;does the line open a block (its last item is THEN)?
        pop     hl
        push    hl
        ld      de,4
        add     hl,de
        ld      c,0                     ;C = the last item (spaces aside)
_bs_items:
        ld      a,(hl)
        or      a
        jr      z,_bs_items_end
        cp      ' '
        jr      z,_bs_space
        push    bc
        call    skip_item
        pop     bc
        ld      c,a
        jr      _bs_items
_bs_space:
        inc     hl
        jr      _bs_items
_bs_items_end:
        ld      a,c
        cp      $eb                     ;THEN
        jr      nz,_bs_next
        ld      hl,bi_depth
        inc     (hl)
_bs_next:
        pop     hl
        jp      _bs_line
_bs_found:                              ;the line after this one runs next
        pop     hl
        call    line_next
        jp      z,end_of_program
        jp      exec_goto

;;=ON n GOTO|GOSUB list / ON ERROR GOTO n
cmd_on:
        cp      $9c                     ;ERROR
        jr      z,_on_error
        call    eval_byte               ;A = n
        push    af
        call    skipsp
        ld      c,a                     ;GOTO or GOSUB
        cp      $a0
        jr      z,_on_go
        cp      $9f
        jp      nz,syntax_error
_on_go:
        pop     af
        ld      b,a
        call    nextc
        ld      a,b
        or      a
        jp      z,skip_statement        ;0: on to the next statement
_on_pick:
        dec     b
        jr      z,_on_this
        call    line_ref_num
        call    skipsp
        cp      ','
        jp      nz,skip_statement       ;(n is past the list's end)
        call    nextc
        jr      _on_pick
_on_this:
        call    line_ref_num            ;DE = the line
        ld      a,c
        cp      $9f
        jr      z,_on_gosub
        call    find_line_or_error
        jp      exec_goto
_on_gosub:
        push    de
        call    skip_statement
        ld      de,tmp_pos
        call    pos_put
        ld      de,tmp_pos
        ld      b,0
        call    push_gosub
        pop     de
        call    find_line_or_error
        jp      exec_goto

_on_error:                              ;ON ERROR GOTO n (n = 0: off)
        call    nextc
        cp      $a0
        jp      nz,syntax_error
        call    nextc
        push    hl
        call    line_ref_num
        ld      a,d
        or      e
        pop     hl
        jp      z,_on_error_off
        ld      de,on_err_pos
        jp      line_ref_to_pos
_on_error_off:
        call    line_ref_num
        jp      cmd_on_error_goto_0

;;========================================================================== RUN
;;=RUN [line | "file"]
cmd_run:
        cp      '"'
        jp      z,run_file              ;(ROM B: LOAD and run)
        call    at_end
        jr      c,_run_start
        call    line_ref_num
        push    de
        call    run_reset
        pop     de
        call    find_line_or_error
        jp      exec_goto
_run_start:
        call    run_reset
        call    prog_first
        jp      exec_goto

;;=run reset
;Before a program runs: no variables, no frames, DATA from the start, no ON ERROR, no events,
;and BASIC5's own VDP closed (its flyback event off: RUN, NEW, LOAD and MERGE start without it).
run_reset:
        call    vdp_close_if
        call    clear_vars
;;=reset stacks
reset_stacks:
        ld      hl,XSTACK
        ld      (xstack_ptr),hl
        call    reset_temps
        ld      hl,0
        ld      (data_pos+1),hl
        ld      (on_err_pos+1),hl
        ld      (cont_pos+1),hl
        xor     a
        ld      (in_handler),a
        ld      (in_event),a
        ld      (event_pending),a
        ld      (events_off),a
        ld      (break_on),a
        jp      stop_timers
