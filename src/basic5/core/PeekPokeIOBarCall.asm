;; PeekPokeIOBarCall.asm - in ROM A (the core) only
;;<< PEEK, POKE, INP, OUT, WAIT, |BAR commands, CALL
;;========================================================
;; function PEEK

function_PEEK:  ; 1.1: &F208
        call    function_UNT
        rst     $20
        jp      store_A_in_accumulator_as_INT

;;========================================================================
;; command POKE

command_POKE:  ; 1.1: &F20F
        call    eval_expr_as_uint
        push    de
        call    eval_next_param_as_byte_or_error
        pop     de
        ld      (de),a
        ret

;;========================================================================
;; function INP
function_INP:  ; 1.1: &F219
        call    function_CINT
        ld      b,h
        ld      c,l
        in      a,(c)
        jp      store_A_in_accumulator_as_INT

;;========================================================================
;; command OUT

command_OUT:  ; 1.1: &F223
        call    eval_uint_and_byte_params_or_error
        out     (c),a
        ret

;;========================================================================
;; command WAIT
command_WAIT:  ; 1.1: &F229
        call    eval_uint_and_byte_params_or_error
        ld      d,a
        ld      a,$00
        call    nz,eval_next_param_as_byte_or_error
        ld      e,a
_command_wait_5:  ; 1.1: &F233
        in      a,(c)
        xor     e
        and     d
        jr      z,_command_wait_5 ;(-$06)
        ret

;;========================================================================
;;=eval uint and byte params or error
eval_uint_and_byte_params_or_error:  ; 1.1: &F23A
        call    eval_expr_as_uint
        ld      b,d
        ld      c,e
;;=eval next param as byte or error
eval_next_param_as_byte_or_error:  ; 1.1: &F23F
        call    next_token_if_comma;check for comma
        jp      eval_expr_as_byte_or_error;get number and check it's less than 255

;;=========================================================
;; BAR command

;; skip | symbol
BAR_command:  ; 1.1: &F245
        inc     hl
;; this is the name with last char with bit 7 set
        ld      a,(hl)
        or      a
        inc     hl
        push    hl
        call    z,KL_FIND_COMMAND ;firmware function: KL FIND COMMAND
        ex      de,hl
        pop     hl
        jr      nc,_bar_command_14;command not found...?
;; skip name
_bar_command_9:  ; 1.1: &F251
        ld      a,(hl)
        inc     hl
        rla
        jr      nc,_bar_command_9 ;(-$05)
        jr      _command_call_2   ;(+$09)

_bar_command_14:  ; 1.1: &F258
        call    byte_following_call_is_error_code
        defb $1c                  ;Inline error code: Unknown command

;;==================================================================
;; command CALL
command_CALL:  ; 1.1: &F25C
        call    eval_expr_as_uint ;get address
        ld      c,$ff
;; store address of function
_command_call_2:  ; 1.1: &F261
        ld      (address_of_last_used_ROM_or_RSX_JUMP_ins),de
;; store rom select
        ld      a,c
        ld      (ROM_select_number_if_address_above_is_in),a
        ld      (the_resetting_address_for_machine_Stack_),sp
        ld      b,$20             ;max 32 parameters
_command_call_7:  ; 1.1: &F26F
        call    next_token_if_prev_is_comma
        jr      nc,_command_call_14;(+$08)
        push    bc
        call    eval_expr_as_string
        pop     bc
        push    de                ;push parameter onto stack
        djnz    _command_call_7   ;(-$0d)
_command_call_14:  ; 1.1: &F27C
        call    syntax_error_if_not_02
        ld      (BASIC_Parser_position_moved_on_to__),hl
        ld      a,$20             ;max 32 parameters
;; B = $20-number of parameters specified
        sub     b
;; A = number of parameters
        ld      ix,$0000          ;##LIT##
        add     ix,sp             ;IX points to parameters on stack

;; IX = points to parameters
;; A = number of parameters
;; execute function
        rst     $18
        defw address_of_last_used_ROM_or_RSX_JUMP_ins
        ld      sp,(the_resetting_address_for_machine_Stack_)
        call    get_string_stack_first_free_ptr
        ld      hl,(BASIC_Parser_position_moved_on_to__)
        ret
