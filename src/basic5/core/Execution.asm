;; Execution.asm - in ROM A (the core) only
next_token_if_open_bracket:  ; 1.1: &DE19
        ld      a,$28             ;'('
        jp      next_token_if_value_in_A

;;+----------------------------------------------------------
;; next token if close bracket
next_token_if_close_bracket:  ; 1.1: &DE1D
        ld      a,$29             ;')'
        jp      next_token_if_value_in_A

;;+----------------------------------------------------------
;; next token if equals sign
next_token_if_equals_sign:  ; 1.1: &DE21
        ld      a,$ef             ;token for '='
        jp      next_token_if_value_in_A

;;+----------------------------------------------------------
;; next token if equals inline data byte
is_next_02:  ; 1.1: &DE3D
        ld      a,(hl)
        cp      $02
        ret

;;=next token if prev is comma
execute_tokenised_line:  ; 1.1: &DE5D
        ld      hl,(address_of_byte_before_current_statement)

;;=execute line atHL
;HL points to first token, NOT line number
execute_line_atHL:  ; 1.1: &DE60
        ld      a,h               ;BASIC5: a program address goes into the line buffer
        cp      HIGH PBASE
        call    nc,prog_fix_flat
        ld      (address_of_byte_before_current_statement),hl;HL=current execution address
        call    KL_POLL_SYNCHRONOUS;handle pending events
        call    c,prob_process_pending_events
        call    get_next_token_skipping_space;get next token skipping space
        call    nz,execute_command_token;end of buffer?
        ld      a,h               ;BASIC5: (a command may have gone to a program address)
        cp      HIGH PBASE
        call    nc,prog_fix_flat
        ld      a,(hl)
        cp      $01               ;next statement on same line
        jr      z,execute_line_atHL;(-$14) Loop until end of line

        jr      nc,raise_syntax_error_E;(+$31)
        inc     hl

;;=execute end of line
execute_end_of_line:  ; 1.1: &DE77
        call    eol_next_line     ;BASIC5: HL = the next line, in the line buffer
        ld      a,(hl)            ;Next line number?
        inc     hl
        or      (hl)
        inc     hl
        jr      z,end_execution   ;(+$0f) line number zero = end of code marker
        call    eol_set_current_line;Start of current line
        inc     hl
        ld      a,(trace_flag)    ;trace on??
        or      a
        jr      z,execute_line_atHL;(-$27) if not loop - execute next line
        call    do_trace          ;trace
        jr      execute_line_atHL ;(-$2c) loop - execute next line

;;====================================
;;end execution
end_execution:  ; 1.1: &DE8C
        jp      prob_end_of_program

;;============================================
;;execute command token
;A=token
;Tokens >= &80 are tokenised words
;the only token < &80 we should have here are for bar commands or variable names (implicit LET)
execute_command_token:  ; 1.1: &DE8F
        add     a,a
        jp      nc,BAR_command_or_implicit_LET;token < &80: either a bar command or a variable (implicit LET)
        cp command_to_code_address_LUT_end - command_to_code_address_LUT - 1;version with formula;WARNING: Code area used as literal
;OLD de93 fec3      cp      $c3              ;the last valid token is &e1 which doubles to &c2, so >= &c3 is error
        jr      nc,raise_syntax_error_E;(+$10)
        ex      de,hl
        add     a,command_to_code_address_LUT and $ff;$e0 lookup token in table
        ld      l,a
        adc     a,command_to_code_address_LUT >> 8;$de
        sub     l
        ld      h,a
        ld      c,(hl)            ;code address into BC
        inc     hl
        ld      b,(hl)
        push    bc                ;push so we'll return to code with next token
        ex      de,hl
        jp      get_next_token_skipping_space;get next token skipping space

;;=raise syntax error
raise_syntax_error_E:  ; 1.1: &DEA7
        jp      Error_Syntax_Error;Error: Syntax Error

;;========================================================================
;; zero current line address
command_TRON:  ; 1.1: &DEC1
        ld      a,$ff
        jr      _command_troff_1  ;(+$01)

;;========================================================================
;; command TROFF
command_TROFF:  ; 1.1: &DEC5
        xor     a
_command_troff_1:  ; 1.1: &DEC6
        ld      (trace_flag),a
        ret

;;=============
;;do trace
do_trace:  ; 1.1: &DECA
        ld      a,$5b             ;'['
        call    output_char       ;; display text char
        push    hl
        ld      hl,(address_of_line_number_LB_of_line_of_cur);Current line address
        ld      a,(hl)            ;get line number
        inc     hl
        ld      h,(hl)
        ld      l,a
        call    display_decimal_number;Display current line number
        pop     hl
        ld      a,$5d             ;']'
        jp      output_char       ;; display text char

;;====================================================
;; command to code address LUT

;you can add extra items to the end of this list, HOWEVER, there is only one unused item before
;current last item in the table is &e1. You can add an item &e2. Items &e3 onwards are used for other keywords
command_to_code_address_LUT:  ; 1.1: &DEE0

        defw command_AFTER        ; AFTER  ##LABEL##
        defw command_AUTO         ; AUTO  ##LABEL##
        defw command_BORDER       ; BORDER  ##LABEL##
        defw command_CALL         ; CALL  ##LABEL##
        defw command_CAT          ; CAT  ##LABEL##
        defw command_CHAIN        ; CHAIN  ##LABEL##
        defw command_CLEAR_CLEAR_INPUT; CLEAR  ##LABEL##
        defw command_CLG          ; CLG  ##LABEL##
        defw command_CLOSEIN      ; CLOSEIN  ##LABEL##
        defw command_CLOSEOUT     ; CLOSEOUT  ##LABEL##
        defw command_CLS          ; CLS   ##LABEL##
        defw command_CONT         ; CONT  ##LABEL##
        defw skip_to_end_of_statement; DATA  ##LABEL##
        defw command_DEF          ; DEF   ##LABEL##
        defw command_DEFINT       ; DEFINT  ##LABEL##
        defw command_DEFREAL      ; DEFREAL  ##LABEL##
        defw command_DEFSTR       ; DEFSTR  ##LABEL##
        defw command_DEG          ; DEG  ##LABEL##
        defw command_DELETE       ; DELETE  ##LABEL##
        defw command_DIM          ; DIM  ##LABEL##
        defw command_DRAW         ; DRAW  ##LABEL##
        defw command_DRAWR        ; DRAWR  ##LABEL##
        defw command_EDIT         ; EDIT  ##LABEL##
        defw skip_to_end_of_line  ; ELSE  ##LABEL##
        defw command_END          ; END  ##LABEL##
        defw command_ENT          ; ENT  ##LABEL##
        defw command_ENV          ; ENV  ##LABEL##
        defw command_ERASE        ; ERASE  ##LABEL##
        defw command_ERROR        ; ERROR  ##LABEL##
        defw command_EVERY        ; EVERY  ##LABEL##
        defw command_FOR          ; FOR  ##LABEL##
        defw command_GOSUB        ; GOSUB  ##LABEL##
        defw command_GOTO         ; GOTO  ##LABEL##
        defw command_IF           ; IF  ##LABEL##
        defw command_INK          ; INK  ##LABEL##
        defw command_INPUT        ; INPUT  ##LABEL##
        defw command_KEY          ; KEY  ##LABEL##
        defw command_LET          ; LET   ##LABEL##
        defw command_LINE_INPUT   ; LINE  ##LABEL##
        defw command_LIST         ; LIST  ##LABEL##
        defw command_LOAD         ; LOAD  ##LABEL##
        defw command_LOCATE       ; LOCATE  ##LABEL##
        defw command_MEMORY       ; MEMORY  ##LABEL##
        defw command_MERGE        ; MERGE  ##LABEL##
        defw command_MID          ; MID$  ##LABEL##
        defw command_MODE         ; MODE  ##LABEL##
        defw command_MOVE         ; MOVE  ##LABEL##
        defw command_MOVER        ; MOVER  ##LABEL##
        defw command_NEXT         ; NEXT  ##LABEL##
        defw command_NEW          ; NEW  ##LABEL##
        defw command_ON_ON_ERROR_GOTO; ON   ##LABEL## (and ON ERROR GOTO [line])
        defw command_ON_BREAK_ON_BREAK_CONT_ON_BREAK_STOP; ON BREAK  ##LABEL##
        defw command_ON_ERROR_GOTO_0; ON ERROR GOTO 0 ##LABEL##
        defw command_ON_SQ        ; ON SQ  ##LABEL##
        defw command_OPENIN       ; OPENIN  ##LABEL##
        defw command_OPENOUT      ; OPENOUT  ##LABEL##
        defw command_ORIGIN       ; ORIGIN  ##LABEL##
        defw command_OUT          ; OUT  ##LABEL##
        defw command_PAPER        ; PAPER  ##LABEL##
        defw command_PEN          ; PEN  ##LABEL##
        defw command_PLOT         ; PLOT  ##LABEL##
        defw command_PLOTR        ; PLOTR  ##LABEL##
        defw command_POKE         ; POKE  ##LABEL##
        defw command_PRINT        ; PRINT  ##LABEL##
        defw command__or_REM      ; '  ##LABEL##
        defw command_RAD          ; RAD  ##LABEL##
        defw command_RANDOMIZE    ; RANDOMIZE  ##LABEL##
        defw command_READ         ; READ  ##LABEL##
        defw command_RELEASE      ; RELEASE  ##LABEL##
        defw command__or_REM      ; REM  ##LABEL##
        defw command_RENUM        ; RENUM  ##LABEL##
        defw command_RESTORE      ; RESTORE  ##LABEL##
        defw command_RESUME       ; RESUME  ##LABEL##
        defw command_RETURN       ; RETURN  ##LABEL##
        defw command_RUN          ; RUN  ##LABEL##
        defw command_SAVE         ; SAVE  ##LABEL##
        defw command_SOUND        ; SOUND  ##LABEL##
        defw command_SPEED_WRITE_SPEED_KEY_SPEED_INK; SPEED  ##LABEL##
        defw command_STOP         ; STOP  ##LABEL##
        defw command_SYMBOL       ; SYMBOL  ##LABEL##
        defw command_TAG          ; TAG  ##LABEL##
        defw command_TAGOFF       ; TAGOFF  ##LABEL##
        defw command_TROFF        ; TROFF  ##LABEL##
        defw command_TRON         ; TRON  ##LABEL##
        defw command_WAIT         ; WAIT  ##LABEL##
        defw command_WEND         ; WEND  ##LABEL##
        defw command_WHILE        ; WHILE  ##LABEL##
        defw command_WIDTH        ; WIDTH   ##LABEL##
        defw command_WINDOW_WINDOW_SWAP; WINDOW  ##LABEL##
        defw command_WRITE        ; WRITE  ##LABEL##
        defw command_ZONE         ; ZONE  ##LABEL##
        defw command_DI           ; DI  ##LABEL##
        defw command_EI           ; EI  ##LABEL##
        defw command_FILL         ; FILL  ##LABEL##
        defw command_GRAPHICS_PAPER__GRAPHICS_PEN_and_set_graphics_draw_mode; GRAPHICS  ##LABEL##
        defw command_MASK         ; MASK  ##LABEL##
        defw MC_WAIT_FLYBACK      ; FRAME  ##LABEL##
        defw command_CURSOR       ; CURSOR  ##LABEL##

command_to_code_address_LUT_end:
