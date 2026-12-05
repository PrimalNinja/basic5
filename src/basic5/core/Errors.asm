;; Errors.asm - in ROM A (the core) only
;;<< EXCEPTION HANDLING
;;< Includes ERROR, STOP, END, ON ERROR GOTO 0 (not ON ERROR GOTO n!), RESUME and error messages
;;========================================================================
;; clear errors and set resume addr to current
clear_errors_and_set_resume_addr_to_current:  ; 1.1: &CB37
        xor     a
        ld      (DERR__Disc_Error_No),a
;;=clear error and set resume addr to current
clear_error_and_set_resume_addr_to_current:  ; 1.1: &CB3B
        ld      (ERR__Error_No),a
        call    get_current_line_address
        ld      (address_of_line_number_LB_in_line_contai),hl;resume address
        ret

;;========================================================================
;; - byte following call is error code
command_ERROR:  ; 1.1: &CB51
        call    eval_expr_as_int_less_than_256
        ret     nz

;;+raise error
; A = Error code
raise_error:  ; 1.1: &CB55
        call    clear_error_and_set_resume_addr_to_current
        ld      hl,(address_of_byte_before_current_statement)
        call    to_flat           ;BASIC5: as a program address
        ld      (address_of_byte_before_statement_contain),hl
        call    set_last_RUN_error_line_data;I presume we're testing for ON ERROR handlers
        call    prob_move_vars_and_arrays_back_from_end_of_memory
;;=raise error no tracking
raise_error_no_tracking:  ; 1.1: &CB64
        ld      sp,$c000          ;##LIT##
        ld      hl,(cache_of_execution_stack_next_free_ptr)
        call    set_execution_stack_next_free_ptr
        call    get_string_stack_first_free_ptr
        call    clear_FN_params_data
        call    get_resume_line_number;C set if we have resume address
        ld      hl,(address_line_specified_by_the_ON_ERROR_)
        ex      de,hl
        ld      hl,RESUME_flag_
        jr      nc,display_error_then_do_REPL;(+$0c) no resume address
        ld      a,d
        or      e
        jr      z,display_error_then_do_REPL;(+$08) resume address is zero
        and     (hl)              ;test if ON ERROR RESUME active ??
        jr      nz,display_error_then_do_REPL;(+$05)
        dec     (hl)
        ex      de,hl
        jp      execute_end_of_line;ON ERROR RESUME??

;;=display error then do REPL
display_error_then_do_REPL:  ; 1.1: &CB8B
        ld      (hl),$00
        ld      a,(ERR__Error_No)
        call    find_full_error_message
        ld      hl,(address_of_line_number_LB_in_line_contai);resume address
        call    set_current_line_address
        ld      a,(ERR__Error_No)
        xor     $20
        jr      nz,_display_error_then_do_repl_10;(+$04)
        ld      a,(DERR__Disc_Error_No)
        rla
_display_error_then_do_repl_10:  ; 1.1: &CBA4
        call    nc,display_error_in_current_line_number
        jp      REPL_Read_Eval_Print_Loop

;;=======================================================================
;;get resume line number
;C set if we have a resume line
get_resume_line_number:  ; 1.1: &CBAA
        ld      hl,(address_of_line_number_LB_in_line_contai);resume address
        call    get_line_number_atHL
        ret     c
        ld      hl,$0000          ;##LIT##
        ret

;;=======================================================================
;;division by zero error
division_by_zero_error:  ; 1.1: &CBB5
        push    de
        push    hl
        ld      hl,division_by_zero_message
        ld      e,$0b             ;Division by zero error
        jr      maths_error       ;(+$07)

;;=overflow error
overflow_error:  ; 1.1: &CBBE
        push    de
        push    hl
        ld      hl,overflow_message
        ld      e,$06             ;Overflow error

;;=maths error
;HL=error message address
;E=error code
maths_error:  ; 1.1: &CBC5
        push    af
        push    hl
        ld      hl,(address_line_specified_by_the_ON_ERROR_)
        ld      a,h
        or      l
        pop     hl
        ld      a,e               ;Error code
        jp      nz,raise_error    ;If we have ON ERROR handler raise by usual method

        xor     a                 ;Otherwise raise manually
        call    select_txt_stream
        push    af
        ex      de,hl
        call    display_error_message_atDE
        ex      de,hl
        call    output_new_line   ;; new text line
        pop     af
        call    select_txt_stream
        pop     af
        pop     hl
        pop     de
        ret

;;==================================================
;;undefined line n in n error
undefined_line_n_in_n_error:  ; 1.1: &CBE6
        call    turn_display_on
        ld      hl,undefined_line_message
        call    display_error_with_line_number
        jr      displey_error_in_current_line_number;(+$1c)

;;=undefined line message
undefined_line_message:  ; 1.1: &CBF1
        defb "Undefined line ",0

;;=========================================
;;break in n error
break_in_n_error:  ; 1.1: &CC01
        ld      de,Break_message  ;"Break"

;;=display error "in [current line number]"
display_error_in_current_line_number:  ; 1.1: &CC04
        call    select_txt_stream_zero
        call    turn_display_on
        call    display_error_message_atDE

;;=displey error "in [current line number]"
displey_error_in_current_line_number:  ; 1.1: &CC0D
        call    get_current_line_number
        ret     nc

        ex      de,hl
        ld      hl,in_message     ;; " in " message

;;=display error with line number
display_error_with_line_number:  ; 1.1: &CC15
        call    output_ASCIIZ_string;; display 0 terminated string
        ex      de,hl
        jp      display_decimal_number

;;=Break message
Break_message:  ; 1.1: &CC1C
        defb "Brea","k"+$80       ;($eb)

;;= in message
in_message:  ; 1.1: &CC21
        defb " in ",0

;;========================================================================
;; command STOP

command_STOP:  ; 1.1: &CC26
        ret     nz
        push    hl
        call    break_in_n_error
        pop     hl
        call    set_if_error_data_before_stopping
        jr      goto_REPL         ;(+$32)

;;========================================================================
;; command END
command_END:  ; 1.1: &CC31
        ret     nz
        call    set_if_error_data_before_stopping
        jr      close_files_and_do_REPL;(+$23)

;;=raise File not open error
raise_file_not_open_error_C:  ; 1.1: &CC37
        ld      (DERR__Disc_Error_No),a
        call    byte_following_call_is_error_code
        defb $20                  ;File not open error

;;=unknown execution error
unknown_execution_error:  ; 1.1: &CC3E
        call break_in_n_error
        ld hl,(address_of_byte_before_current_statement)
        call    set_last_RUN_error_line_data
        jr      goto_REPL         ;(+$1a)

;;=prob end of program
prob_end_of_program:  ; 1.1: &CC49
        call    get_current_line_number
        jr      nc,zero_current_line_and_do_REPL;(+$12)
        call    clear_last_RUN_error_line_address
        ld      a,(RESUME_flag_)
        or      a
        ld      a,$13             ;RESUME missing error
        jp      nz,raise_error

;;=close files and do REPL
close_files_and_do_REPL:  ; 1.1: &CC5A
        call    command_CLOSEIN   ;CLOSEIN
        call    command_CLOSEOUT  ;CLOSEOUT

;;=zero current line and do REPL
zero_current_line_and_do_REPL:  ; 1.1: &CC60
        call    zero_current_line_address

;;=goto REPL
goto_REPL:  ; 1.1: &CC63
        jp      REPL_Read_Eval_Print_Loop

;;=set if error data before stopping
set_if_error_data_before_stopping:  ; 1.1: &CC66
        ex      de,hl
        call    get_current_line_number
        ex      de,hl
        ret     nc

        ld      a,(hl)
        cp      $01
        jr      z,_set_if_error_data_before_stopping_15;(+$0b)
        call    next_line         ;BASIC5: the next line into the buffer
        jr      nc,_set_if_error_data_ram
        jr      z,clear_last_RUN_error_line_address
        inc     de
        inc     de
        ex      de,hl
        call    set_current_line_address
        ex      de,hl
        inc     hl
        inc     hl
        inc     hl
        jr      _set_if_error_data_before_stopping_15
_set_if_error_data_ram:
        inc     hl
        ld      a,(hl)
        inc     hl
        or      (hl)
        jr      z,clear_last_RUN_error_line_address;(+$07)
        inc     hl
        call    set_current_line_address
        inc     hl
_set_if_error_data_before_stopping_15:  ; 1.1: &CC7C
        jr      set_last_RUN_error_line_data;(+$05)

;;= clear last RUN error line address
clear_last_RUN_error_line_address:  ; 1.1: &CC7E
        ld      hl,$0000          ;##LIT##
        jr      _set_last_run_error_line_data_6;(+$0c)

;;=set last RUN error line data
set_last_RUN_error_line_data:  ; 1.1: &CC83
        ex      de,hl
        call    get_current_line_number
        ret     nc

        call    get_current_line_address
        ld      (last_RUN_error_line_number),hl
        ex      de,hl
_set_last_run_error_line_data_6:  ; 1.1: &CC8F
        call    to_flat           ;BASIC5: as a program address
        ld      (last_RUN_error_address),hl
        ret

;;=============================================================================
;; command CONT
command_CONT:  ; 1.1: &CC93
        ret     nz
        ld      hl,(last_RUN_error_address)
        ld      a,h
        or      l
        ld      a,$11             ;Cannot CONTinue error
        jp      z,raise_error
        push    hl
        ld      hl,(last_RUN_error_line_number)
        call    set_current_line_address
        call    SOUND_CONTINUE    ;firmware function: sound continue
        pop     hl
        jp      execute_line_atHL

;;=clear error handlers
clear_error_handlers:  ; 1.1: &CCAC
        xor     a
        ld      (RESUME_flag_),a
;;=clear ON ERROR GOTO target
clear_ON_ERROR_GOTO_target:  ; 1.1: &CCB0
        ld      de,$0000          ;##LIT##
;;=set ON ERROR GOTO line address
set_ON_ERROR_GOTO_line_address:  ; 1.1: &CCB3
        ld      (address_line_specified_by_the_ON_ERROR_),de
        ret

;;=ON ERROR GOTO
ON_ERROR_GOTO:  ; 1.1: &CCB8
        call    get_next_token_skipping_space;get next token skipping space
        call    next_token_if_equals_inline_data_byte
        defb $a0                  ;Inline token to test "GOTO"
        call    eval_line_number_or_error
        push    hl
        call    find_address_of_line_or_error
        ex      de,hl
        pop     hl
        jr      set_ON_ERROR_GOTO_line_address;(-$17)

;;========================================================================
;; command ON ERROR GOTO 0
;(but not ON ERROR GOTO [n]!)
command_ON_ERROR_GOTO_0:  ; 1.1: &CCCA
        call    clear_ON_ERROR_GOTO_target
        ld      a,(RESUME_flag_)
        or      a
        ret     z

        jp      raise_error_no_tracking

;;========================================================================
;; command RESUME

command_RESUME:  ; 1.1: &CCD5
        jr      z,resume_and_execute;(+$11)
        cp      $b0
        jr      z,resume_skip_statement_and_execute;(+$14)
        call    eval_and_convert_line_number_to_line_address
        ret     nz

        call    restore_RESUME_data_or_error
        ex      de,hl
        inc     hl
        pop     af
        jp      execute_end_of_line

;;=resume and execute
resume_and_execute:  ; 1.1: &CCE8
        call    restore_RESUME_data_or_error
        pop     af
        jp      execute_line_atHL

;;=resume, skip statement and execute
resume_skip_statement_and_execute:  ; 1.1: &CCEF
        call    get_next_token_skipping_space;get next token skipping space
        ret     nz

        call    restore_RESUME_data_or_error
        inc     hl
        jp      skip_to_end_of_statement;; DATA

;;=restore RESUME data or error
restore_RESUME_data_or_error:  ; 1.1: &CCFA
        ld      a,(RESUME_flag_)
        or      a
        ld      a,$14             ;Unexpected RESUME error
        jp      z,raise_error
        xor     a
        ld      (ERR__Error_No),a
        ld      (RESUME_flag_),a
        ld      hl,(address_of_line_number_LB_in_line_contai);resume address
        call    set_current_line_address
        ld      hl,(address_of_byte_before_statement_contain)
        jp      prog_fix          ;BASIC5: into the line buffer

;;ERROR MESSAGES
;;===================================
;;+-----------------------------
;;error message partials list

;Compressed table of error message.
;Each message or sub-message ends with bit 7 set.
;Constants within messages are indexes of other sub-messages to include.
error_message_partials_list:  ; 1.1: &CD14
        defb "p","e"+$80          ;$00 "pe"
        defb "i","n"+$80          ;$01 "in"
        defb "e","r"+$80          ;$02 "er"
        defb "e","x"+$80          ;$03 "ex"
        defb "io","n"+$80         ;$04 "ion"
        defb " f","u"+$80         ;$05 " fu"
        defb "co","m"+$80         ;$06 "com"
        defb "ra","n"+$80         ;$07 "ran"
        defb "t ","o"+$80         ;$08 "t o"
        defb "me","n"+$80         ;$09 "men"
        defb "te","d"+$80         ;$0a "ted"
        defb "WEN","D"+$80        ;$0b "WEND"
        defb "o",$00,"n"+$80      ;$0c "open"
        defb "File"," "+$80       ;$0d "File "
        defb "not"," "+$80        ;$0e "not "
        defb "too"," "+$80        ;$0f "too "
        defb " mi","s"+$80        ;$10 " mis"
        defb "L",$01,"e"," "+$80  ;$11 "Line "
        defb "NEX","T"+$80        ;$12 "NEXT"
        defb "s",$04," "+$80      ;$13 "sion "
        defb $05,"l","l"+$80      ;$14 " full"
        defb " ",$02,"ro","r"+$80 ;$15 " error"
        defb "RESUM","E"+$80      ;$16 "RESUME"
        defb "Str",$01,"g"," "+$80;$17 "String "
        defb " ",$06,"man","d"+$80;$18 " command"
        defb $10,"s",$01,"g"+$80  ;$19 " missing"
        defb "Unknow","n"+$80     ;$1a "Unknown"
        defb $0f,"lon","g"+$80    ;$1b "too long"
        defb "already"," "+$80    ;$1c "already "
        defb "Un",$03,"pec",$0a," "+$80;$1d "Unexpected "
        defb "irect",$18+$80      ;$1e "irect command"

;;=error message full list
;;Value equals error message number
error_message_full_list:  ; 1.1: &CD94
        defb $1a,$15+$80          ;$00 "Unknown error"
        defb $1d,$12+$80          ;$01 "Unexpected NEXT"
        defb "Syntax",$15+$80     ;$02 "Syntax error"
        defb $1d,"RETUR","N"+$80  ;$03 "Unexpected RETURN"
        defb "DATA ",$03,"haus",$0a+$80;$04 "DATA exhausted"
        defb "Impro",$00,"r argu",$09,"t"+$80;$05 "Improper argument"
;;=overflow message
overflow_message:  ; 1.1: &CDBF
        defb "Ov",$02,"flo","w"+$80;$06 "Overflow"
        defb "Memory",$14+$80     ;$07 "Memory full"
        defb $11,"does ",$0e,$03,"is","t"+$80;$08 "Line does not exist"
        defb "Subscrip",$08,"u",$08,"f ",$07,"g","e"+$80;$09 "Subscript out of range"
        defb "Array ",$1c,"di",$09,"s",$04,"e","d"+$80;$0a "Array already dimensioned"
;;=division by zero message
division_by_zero_message:  ; 1.1: &CDF6
        defb "Divi",$13,"by z",$02,"o"+$80;$0b "Division by zero"
        defb "Invalid d",$1e+$80  ;$0c "Invalid direct command"
        defb "Ty",$00,$10,"matc","h"+$80;$0d "Type mismatch"
        defb $17,"space",$14+$80  ;$0e "String space full"
        defb $17,$1b+$80          ;$0f "String too long"
        defb $17,$03,"pres",$13,$0f,$06,"pl",$03+$80;$10 "String expression too complex"
        defb "Can",$0e,"CONT",$01,"u","e"+$80;$11 "Cannot CONTinue"
        defb $1a," us",$02,$05,"nct",$04+$80;$12 "Unknown user function"
        defb $16,$19+$80          ;$13 "RESUME missing"
        defb $1d,$16+$80          ;$14 "Unexpected RESUME"
        defb "D",$1e," foun","d"+$80;$15 "Direct command found"
        defb "O",$00,$07,"d",$19+$80;$16 "Operand missing"
        defb $11,$1b+$80          ;$17 "Line too long"
        defb "EOF me","t"+$80     ;$18 "EOF met"
        defb $0d,"ty",$00,$15+$80 ;$19 "File type error"
        defb $12,$19+$80          ;$1a "NEXT missing"
        defb $0d,$1c,$0c+$80      ;$1b "File already open"
        defb $1a,$18+$80          ;$1c "Unknown command"
        defb $0b,$19+$80          ;$1d "WEND missing"
        defb $1d,$0b+$80          ;$1e "Unexpected WEND"
        defb $0d,$0e,$0c+$80      ;(WAS WRONG!!)$1f "File not open"
        defb "Broken ",$01+$80    ;(WAS WRONG!!)$20 "Broken in" (user terminated a cassette/disc operation?)

;;+------------------------------------------------------
;;display error message inc partials
display_error_message_inc_partials:  ; 1.1: &CE73
        ld      de,error_message_partials_list
        call    find_error_message_in_table

;;+display error message atDE
display_error_message_atDE:  ; 1.1: &CE79
        push    de
        ld      a,(de)            ;get code
        and     $7f
        cp      $20

;; if $20<code<$7f -> code is a ASCII character. Display character.
;; if $00<code<$1f -> code is a message number. Display this message.
        call    nc,output_char    ;; display text char
        call    c,display_error_message_inc_partials;; display message partial
        pop     de
;; get char
        ld      a,(de)
        inc     de
;; end of string marker
        rla
        jr      nc,display_error_message_atDE;(-$12)

        ret

;;+------------------------------------------------------
;;find full error message
;; A=error number

find_full_error_message:  ; 1.1: &CE8C
        ld      de,error_message_full_list
        cp      $21
        ret     nc

;;+find error message in table
;; DE=table ptr
;; A=error index
find_error_message_in_table:  ; 1.1: &CE92
        or      a
        ret     z

        push    bc
        ld      b,a
_find_error_message_in_table_4:  ; 1.1: &CE96
        ld      a,(de)
        inc     de
        rla
        jr      nc,_find_error_message_in_table_4;(-$05)
        djnz    _find_error_message_in_table_4;(-$07)
        pop     bc
        ret

;;+---------------------------
;;unknown data block after error messages??
        out     ($c7),a
        rst     $00
        rst     $00
        rst     $00
        rst     $00
        rst     $00
        rst     $00
        rst     $00
        rst     $00
        rst     $00
        rst     $00
        rst     $00
        rst     $00
        rst     $00
        rst     $00
        rst     $00
        rst     $00
        rst     $00
        rst     $00
        rst     $00
        rst     $00
        rst     $00
        rst     $00
        rst     $00
