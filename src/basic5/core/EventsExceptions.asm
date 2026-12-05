;; EventsExceptions.asm - in ROM A (the core) only
;;<< ERROR AND EVENT HANDLERS
;;< ON xx, DI, EI, AFTER, EVERY, REMAIN
;;========================================================================
;; command ON, ON ERROR GOTO
;(except ON ERROR GOTO 0!)

command_ON_ON_ERROR_GOTO:  ; 1.1: &C882
        cp      $9c               ;token for ERROR
        jp      z,ON_ERROR_GOTO

;ON [expr] GOTO/GOSUB [list of line numbers]
        call    eval_expr_as_byte_or_error;get number and check it's less than 255
        ld      c,a               ;C = index into list of item to goto/gosub
        ld      a,(hl)
        cp      $a0               ;GOTO token
        push    af
        jr      z,_command_on_on_error_goto_11;(+$05)

        call    next_token_if_equals_inline_data_byte
        defb $9f                  ;Inline token to test "GOSUB"
        dec     hl

;Loop reading line numbers and decrementing C until C gets to zero or we run out of items
_command_on_on_error_goto_11:  ; 1.1: &C896
        call    get_next_token_skipping_space;get next token skipping space
_command_on_on_error_goto_12:  ; 1.1: &C899
        dec     c
        jr      z,do_on_goto_gosub;(+$0a)
        call    eval_line_number_or_error
        call    next_token_if_prev_is_comma
        jr      c,_command_on_on_error_goto_12;(-$0b)
        pop     af
        ret

;;=do on goto gosub
do_on_goto_gosub:  ; 1.1: &C8A6
        call    eval_and_convert_line_number_to_line_address
        call    nz,skip_to_end_of_statement;NZ means item not found - call DATA to
                                  ;skip over list and contnue execution at the next line
        pop     af
        jp      nz,GOSUB_HL       ;Do a GOSUB
        ex      de,hl             ;else do a GOTO
        ret

;;=prob process pending events
prob_process_pending_events:  ; 1.1: &C8B2
        xor     a
        ld      (unknown_event_handler_data),a

_prob_process_pending_events_2:  ; 1.1: &C8B6
        call    KL_NEXT_SYNC      ;firmware function: kl next sync
        jr      nc,finished_processing_events;(+$1d)
        ld      b,a
        ld      a,(unknown_event_handler_data)
        and     $7f
        ld      (unknown_event_handler_data),a
        push    bc
        push    hl
        call    KL_DO_SYNC        ;firmware function: kl do sync
        pop     hl
        pop     bc
        ld      a,(unknown_event_handler_data)
        rla
        push    af
        ld      a,b
        call    nc,KL_DONE_SYNC   ;firmware function: kl done sync
        pop     af
        rla
        jr      nc,_prob_process_pending_events_2;(-$22) Loop for more

;;=finished processing events
finished_processing_events:  ; 1.1: &C8D8
        ld      a,(unknown_event_handler_data)
        and     $04
        call    nz,arm_break_handler
        ld      hl,(address_of_byte_before_current_statement)
        ld      a,(unknown_event_handler_data)
        and     $03
        ret     z

        rra
        jp      c,unknown_execution_error
        inc     hl
        pop     af
        jp      execute_end_of_line

;;=do ON BREAK
;(Called after the break pause and then unpause)
do_ON_BREAK:  ; 1.1: &C8F2
        ld      (address_of_location_holding_ROM_routine_),hl
        ld      a,$04
        jr      nc,poss_event_done;(+$52) ON BREAK STOP?

        ld      hl,(ON_BREAK_GOSUB_handler_line_address_)
        ld      a,h
        or      l
        call    nz,get_current_line_number
        ld      a,$41
        jr      nc,poss_event_done;(+$46) ON BREAK GOSUB

        push    bc                ;ON BREAK CONTinue?
        call    SOUND_CONTINUE    ;firmware function: sound continue
        pop     bc
        ld      de,RAM_ac17
        ld      c,$02
        jr      handle_event_etc_GOSUBs;(+$22)

;;=eval and setup event GOSUB handler
;Used by ON SQ, AFTER and EVERY
;evals the gosub and line number and stores in the relevant event data block
;DE=event data block address?
eval_and_setup_event_GOSUB_handler:  ; 1.1: &C911
        push    de
        call    next_token_if_equals_inline_data_byte
        defb $9f                  ;Inline token to test "GOSUB"
        call    eval_and_convert_line_number_to_line_address
        ld      b,d
        ld      c,e
        pop     de
        push    hl
        ld      hl,$000a
        add     hl,de
        ld      (hl),c
        inc     hl
        ld      (hl),b
        pop     hl
        ret

;;==============================================
;;event handler routine
;Called by the firmware for events
event_handler_routine:  ; 1.1: &C926
        inc     hl
        inc     hl
        inc     hl
        ex      de,hl
        call    get_current_line_number
        ld      a,$40
        jr      nc,poss_event_done;(+$1a)
        ld      c,$01             ;GOSUB type

;;=handle event etc GOSUBs
;C specifies gosub type
;DE=address to store data for this event type
handle_event_etc_GOSUBs:  ; 1.1: &C933
        push    de
        call    special_GOSUB_HL
        ld      hl,(address_of_byte_before_current_statement)
        call    to_flat           ;BASIC5: as a program address
        ex      de,hl
        pop     hl
        ld      (hl),b
        inc     hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ex      de,hl
        ld      (address_of_byte_before_current_statement),hl
        ld      a,$c2

;;=poss event done?
poss_event_done:  ; 1.1: &C94B
        ld      hl,unknown_event_handler_data
        or      (hl)
        ld      (hl),a
        ret

;;=prob RETURN from event handler
;RETURN statement executed in an event handler
prob_RETURN_from_event_handler:  ; 1.1: &C951
        ld      a,(hl)
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        push    de
        ld      bc,$fff7          ;##LIT##;WARNING: Code area used as literal
        add     hl,bc
        call    KL_DONE_SYNC      ;firmware function: KL DONE SYNC
        pop     hl
        jr      _prob_return_from_break_handler_7;(+$11)

;;=prob RETURN from break handler
prob_RETURN_from_break_handler:  ; 1.1: &C961
        ld      a,(hl)
        ld      hl,(address_of_location_holding_ROM_routine_)
        ld      bc,$fffc          ;JP (BC) ##LIT##;WARNING: Code area used as literal
        add     hl,bc
        call    KL_DONE_SYNC      ;firmware function: KL DONE SYNC
        call    arm_break_handler
        ld      hl,(RAM_ac18)
_prob_return_from_break_handler_7:  ; 1.1: &C972
        pop     af
        jp      execute_line_atHL

;;========================================================================
;; command ON BREAK, ON BREAK CONT, ON BREAK STOP

command_ON_BREAK_ON_BREAK_CONT_ON_BREAK_STOP:  ; 1.1: &C976
        call    _command_on_break_on_break_cont_on_break_stop_2
        jp      get_next_token_skipping_space;get next token skipping space

_command_on_break_on_break_cont_on_break_stop_2:  ; 1.1: &C97C
        cp      $8b               ;token for "CONT"
        jp      z,ON_BREAK_CONT   ;ON BREAK CONT

        cp      $ce               ;token for "STOP"
        ld      de,$0000          ;##LIT##
        jr      z,set_ON_BREAK_handler_line_address;ON BREAK STOP

;
        call    next_token_if_equals_inline_data_byte
        defb $9f                  ; token for "GOSUB"
        call    eval_and_convert_line_number_to_line_address
        dec     hl

;;=set ON BREAK handler line address
set_ON_BREAK_handler_line_address:  ; 1.1: &C990
        ld      (ON_BREAK_GOSUB_handler_line_address_),de
        jp      ON_BREAK_STOP     ;ON BREAK STOP

;;EVENTS
;;========================================================================
;; command DI
command_DI:  ; 1.1: &C997
        push    hl
        call    KL_EVENT_DISABLE  ;firmware function: KL EVENT DISABLE
        pop     hl
        ret

;;========================================================================
;; command EI
command_EI:  ; 1.1: &C99D
        push    hl
        call    KL_EVENT_ENABLE   ;firmware function: KL EVENT ENABLE
        pop     hl
        ret

;;========================================================================
;;initialise event system
initialise_event_system:  ; 1.1: &C9A3
        call    SOUND_RESET       ;firmware function: SOUND RESET
        ld      hl,Ticker_and_Event_Block_for_AFTEREVERY_T
        ld      b,$04

;;delete sound events loop
_initialise_event_system_3:  ; 1.1: &C9AB
        push    hl
        call    KL_DEL_TICKER     ;firmware function: KL DEL TICKER
        pop     hl
        ld      de,$0012
        add     hl,de
        djnz    _initialise_event_system_3

        call    KM_DISARM_BREAK   ;firmware function: KL DISARM BREAK
        call    KL_SYNC_RESET     ;firmware function: KL SYNC RESET
        ld      hl,$0000          ;##LIT##
        ld      (ON_BREAK_GOSUB_handler_line_address_),hl
        call    arm_break_handler
        ld      hl,CEvent_Block_for_ON_SQ
        ld      de,$0305
        ld      bc,$0800
        call    Initialise_event_blocks
        ld      hl,chain_address_to_next_ticker_block;address of event block
        ld      de,$040b
        ld      bc,$0201          ;B = event class

;;=Initialise event blocks
;D=count of event blocks to initialise
Initialise_event_blocks:  ; 1.1: &C9DA
        push    bc
        push    de
        push    af
        call    rom_A_number      ; the events' routine is in ROM A, whichever ROM is selected
        ld      c,a
        pop     af             ;ROM select address
        ld      de,event_handler_routine;address of event routine ##LLABEL##;WARNING: Code area used as literal
        call    KL_INIT_EVENT     ;firmware function: KL INIT EVENT
        pop     de
        push    de
        ld      d,$00
        add     hl,de
        pop     de
        pop     bc
        ld      a,c
        or      a
        jr      z,_initialise_event_blocks_15;(+$02)
        rlc     b
_initialise_event_blocks_15:  ; 1.1: &C9F1
        dec     d
        jr      nz,Initialise_event_blocks;(-$1a) Loop for next block
        ret

;;========================================================================
;; command ON SQ
;ON SQ(channel) GOSUB [line]
;channel number = 1,2,4

command_ON_SQ:  ; 1.1: &C9F5
        call    next_token_if_open_bracket;check for open bracket
        call    eval_expr_as_byte_or_error;get number and check it's less than 255
        push    af
        call    get_event_block_for_channel
        or      a
        jr      nz,raise_improper_argument_error_B;(+$1d)
        call    next_token_if_close_bracket;check for close bracket
        call    eval_and_setup_event_GOSUB_handler;Read GOSUB and address and set up
        pop     af
        push    hl
        ex      de,hl
        call    SOUND_ARM_EVENT   ;firmware function: sound arm event
        pop     hl
        ret

;;=get event block for channel
get_event_block_for_channel:  ; 1.1: &CA10
        rra
        ld      de,CEvent_Block_for_ON_SQ
        ret     c

        rra
        ld      de,cevent_block_for_on_sq_B
        ret     c

        rra
        ld      de,cevent_block_for_on_sq_C
        ret     c

;;=raise Improper argument error
raise_improper_argument_error_B:  ; 1.1: &CA1F
        jp      Error_Improper_Argument;Error: Improper Argument

;;==================================================================
;; command AFTER
command_AFTER:  ; 1.1: &CA22
        call    eval_expr_as_positive_int_or_error;Get delay
        ld      bc,$0000          ;##LIT##
        jr      init_timer_event  ;(+$05)

;;==================================================================
;; command EVERY
command_EVERY:  ; 1.1: &CA2A
        call    eval_expr_as_positive_int_or_error;Get period
        ld      b,d
        ld      c,e

;;=init timer event
init_timer_event:  ; 1.1: &CA2F
        push    de
        push    bc
        call    next_token_if_prev_is_comma
        ld      de,$0000          ;##LIT##
        call    c,eval_expr_as_int;get timer number
        ex      de,hl
        call    calc_AFTEREVERY_ticker_block_address

        push    hl
        ld      bc,$0006
        add     hl,bc
        ex      de,hl
        call    eval_and_setup_event_GOSUB_handler
        pop     de
        pop     bc
        ex      (sp),hl
        ex      de,hl
        call    KL_ADD_TICKER     ;firmware function: kl add ticker
        pop     hl
        ret

;;========================================================
;; function REMAIN

function_REMAIN:  ; 1.1: &CA50
        call    function_CINT
        call    calc_AFTEREVERY_ticker_block_address
        call    KL_DEL_TICKER     ;firmware function: kl del ticker
        jr      c,_function_remain_5;(+$03)
        ld      de,$0000          ;##LIT##
_function_remain_5:  ; 1.1: &CA5E
        ex      de,hl
        jp      store_HL_in_accumulator_as_INT

;;=calc AFTER/EVERY ticker block address
;HL=ticker block number (0-3)
;out: HL=address
calc_AFTEREVERY_ticker_block_address:  ; 1.1: &CA62
        ld      a,h
        or      a
        jr      nz,raise_improper_argument_error_B;(-$47)
        ld      a,l
        cp      $04
        jr      nc,raise_improper_argument_error_B;(-$4c)
        add     a,a               ;Calc offset/address within ticker block
        add     a,a
        add     a,a
        add     a,l
        add     a,a
        ld      l,a
        ld      bc,Ticker_and_Event_Block_for_AFTEREVERY_T
        add     hl,bc
        ret
