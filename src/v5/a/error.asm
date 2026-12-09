;; error.asm - errors: the messages, ON ERROR GOTO, RESUME, STOP, END, CONT, ERROR.

syntax_error:   ld      a,E_SYNTAX
                jr      error
improper:       ld      a,E_IMPROPER
                jr      error
overflow:       ld      a,E_OVERFLOW
                jr      error
mem_full:       ld      a,E_MEMORY
                jr      error
type_mismatch:  ld      a,E_TYPE
                jr      error
subscript_error: ld     a,E_SUBSCRIPT
                jr      error
str_space_full: ld      a,E_STRSPACE
                jr      error
str_too_long:   ld      a,E_STRLONG
                jr      error
operand_missing: ld     a,E_OPERAND

;;=error
;A = the error number. With ON ERROR GOTO (in a program, not already handling an error) the
;handler line runs; otherwise the message, and back to Ready.
error:
        ld      sp,$c000
        push    af
        ld      a,(loading)             ;(an error while a program was loading: the file goes)
        or      a
        jr      z,_error_not_loading
        xor     a
        ld      (loading),a
        call    CAS_IN_ABANDON
_error_not_loading:
        call    trap_error              ;(reset_temps, unless a hidden load is going on: a/ramdisc.asm)
        pop     af
        ld      (ERR),a
        ld      hl,stmt_pos             ;where it happened (for RESUME and CONT)
        ld      de,err_pos
        ld      bc,3
        ldir
        ld      de,err_lpos
        call    cur_put
        ld      hl,(cur_line)           ;a direct command's error leaves CONT as it was (as BASIC 1.1)
        ld      a,h
        or      l
        jr      z,_error_nocont
        ld      hl,stmt_pos
        ld      de,cont_pos
        ld      bc,3
        ldir
        ld      a,1
        ld      (cont_from),a           ;CONT runs the statement again
        ld      de,cont_lpos
        call    cur_put
_error_nocont:
        call    get_line_number         ;HL = its number (0 in direct mode)
        ld      (err_line_num),hl
        ld      a,h
        or      l
        jr      z,_error_untrapped      ;direct mode
        ld      hl,(on_err_pos+1)
        ld      a,h
        or      l
        jr      z,_error_untrapped
        ld      a,(in_handler)
        or      a
        jr      nz,_error_untrapped
        inc     a
        ld      (in_handler),a
        ld      de,on_err_pos
        call    pos_get
        jp      exec_goto

_error_untrapped:
        xor     a
        ld      (in_handler),a
        call    select_stream_0
        ld      a,(ERR)
        call    print_error_message
        ld      a,(ERR)
        cp      E_SYNTAX
        jp      nz,repl
        ld      hl,(err_line_num)       ;Syntax error in a program line: edit that line
        ld      a,h
        or      l
        jp      z,repl
        jp      repl_edit_line

;;=math warning
;A = error (Overflow or Division by zero) in the maths: with ON ERROR GOTO it's an error;
;otherwise the message is shown and the program goes on (with the largest number).
math_warning:
        push    af
        ld      hl,(on_err_pos+1)
        ld      a,h
        or      l
        jr      z,_math_warning_show
        ld      hl,(cur_line)
        ld      a,h
        or      l
        jr      z,_math_warning_show
        pop     af
        jp      error
_math_warning_show:
        pop     af
        push    bc
        push    de
        push    hl
        call    out_error_text
        call    out_newline
        pop     hl
        pop     de
        pop     bc
        ret

;;=reset temps
;After an error, or at Ready: no temporary strings, no FN running.
reset_temps:
        ld      hl,VSTACK
        ld      (vsp),hl
        ret

;;========================================================================== commands
;;=ERROR n
cmd_error:
        call    eval_byte
        or      a
        jp      z,improper
        jp      error

;;=ON ERROR GOTO 0 (a token of its own)
cmd_on_error_goto_0:
        ld      de,$0000                ;(HL is the text: the statement goes on after it)
        ld      (on_err_pos+1),de
        ld      a,(in_handler)          ;in a handler: the error now stops the program, reported
        or      a                       ;where it happened (as BASIC 1.1)
        ret     z
        call    _resume_place
        ld      a,(ERR)
        jp      error

;;=RESUME [n|NEXT]
cmd_resume:
        ld      a,(in_handler)
        or      a
        ld      a,E_RESUME
        jp      z,error
        xor     a
        ld      (in_handler),a
        ld      (ERR),a
        call    at_end
        jr      c,_resume_same
        cp      $b0                     ;NEXT
        jr      z,_resume_next
        call    eval_line_ref           ;HL = the line's start, its block selected
        jp      exec_goto
_resume_same:                           ;the statement that had the error, again
        call    _resume_place
        jp      exec_from
_resume_next:                           ;the statement after it
        call    _resume_place
        call    skip_statement
        jp      exec_after
_resume_place:
        ld      de,err_lpos
        call    cur_get
        ld      de,err_pos
        jp      pos_get

;;=STOP
cmd_stop:
        call    end_or_error
        call    save_cont
        call    get_line_number
        ld      (err_line_num),hl
        call    select_stream_0
        ld      a,E_BREAK
        call    print_error_message
        jp      repl

;;=END
cmd_end:
        cp      $a1                     ;END IF (the end of a block IF): nothing to do
        jr      nz,_end_end
        call    nextc
        jp      end_or_error
_end_end:
        call    end_or_error
        call    save_cont
        call    close_files
        jp      repl

;;=save cont
;CONT goes on from after this statement (HL = its end).
save_cont:
        ld      de,(cur_line)           ;(a direct command's STOP or END leaves CONT as it was)
        ld      a,d
        or      e
        ret     z
        ld      de,cont_pos
        call    pos_put
        xor     a
        ld      (cont_from),a
        ld      de,cont_lpos
        jp      cur_put

;;=CONT
cmd_cont:
        call    end_or_error
        ld      hl,(cont_pos+1)
        ld      a,h
        or      l
        ld      a,E_CONT
        jp      z,error
        call    SOUND_CONTINUE
        ld      de,cont_lpos
        call    cur_get
        ld      de,cont_pos
        call    pos_get
        ld      a,(cont_from)
        or      a
        jp      nz,exec_from            ;from the statement (after an error or a Break)
        jp      exec_after              ;from after it (STOP, END)
