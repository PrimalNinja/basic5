;; Screen.asm - in ROM A (the core) only
;;<< SCREEN HANDLING FUNCTIONS
;;========================================================================
;; command PEN

command_PEN:  ; 1.1: &C224
        call    exec_TOS_on_evalled_stream_and_swap_back
        ld      bc,TXT_SET_PEN    ;firmware function: txt set pen
        call    nz,_command_paper_2
        call    next_token_if_prev_is_comma
        ret     nc
        call    check_number_is_less_than_2;check number is less than 2
        ld      bc,TXT_SET_BACK   ;firmware function: txt set back
        jr      _command_paper_3

;;========================================================================
;; command PAPER

command_PAPER:  ; 1.1: &C239
        call    exec_TOS_on_evalled_stream_and_swap_back
        ld      bc,TXT_SET_PAPER  ;firmware function: txt set paper
_command_paper_2:  ; 1.1: &C23F
        call    check_value_is_less_than_16;check parameter is less than 16

_command_paper_3:  ; 1.1: &C242
        push    hl
        call    JP_BC             ;JP (BC)
        pop     hl
        ret

;;=========================================================================
;; command BORDER

command_BORDER:  ; 1.1: &C248
        call    eval_one_or_two_numbers_less_than_32;one or two numbers each less than 32
;; B,C = numbers which are the inks
        push    hl
        call    SCR_SET_BORDER    ;firmware function: scr set border
        pop     hl
        ret

;;=========================================================================
;; command INK

command_INK:  ; 1.1: &C251
        call    check_value_is_less_than_16;check parameter is less than 16
        push    af
        call    next_token_if_comma;check for comma
        call    eval_one_or_two_numbers_less_than_32;one or two numbers each less than 32

;; B,C = numbers which are the inks
        pop     af
        push    hl
        call    SCR_SET_INK       ;firmware function: scr set ink
        pop     hl
        ret

;;=========================================================================
;; eval one or two numbers less than 32
;; used to get ink values
;
;; first number in B, second number in C

eval_one_or_two_numbers_less_than_32:  ; 1.1: &C262
        call    _eval_one_or_two_numbers_less_than_32_4
        ld      b,c
        call    next_token_if_prev_is_comma
        ret     nc

_eval_one_or_two_numbers_less_than_32_4:  ; 1.1: &C26A
        ld      a,$20
        call    check_byte_value_in_range;check value is in range
        ld      c,a
        ret

;;========================================================================
;; check value is less than 16
check_value_is_less_than_16:  ; 1.1: &C271
        ld      a,$10
        jp      check_byte_value_in_range;check value is in range

;;========================================================================
;; command MODE

command_MODE:  ; 1.1: &C275
        ld      a,$03
        call    check_byte_value_in_range;check value is in range
;; A = mode
        push    hl
        call    SCR_SET_MODE      ;firmware function: scr set mode
        pop     hl
        ret

;;=============================================================================
;; command CLS

command_CLS:  ; 1.1: &C280
        call    exec_TOS_on_evalled_stream_and_swap_back
        push    hl
        call    TXT_CLEAR_WINDOW  ;firmware function: txt clear window
        pop     hl
        ret

;;=eval stream param, and exec TOS, and swap back
eval_stream_param_and_exec_TOS_and_swap_back:  ; 1.1: &C289
        call    eval_and_validate_stream_number
        cp      $08
        jp      nc,raise_Improper_Argument_error;(-$73)
;;=exec TOS on stream and swap back
exec_tos_on_stream_and_swap_back_B:  ; 1.1: &C290
        push    af
        call    next_token_if_close_bracket;check for close bracket
        pop     af
        jp      exec_TOS_on_stream_and_swap_back

;;========================================================================
;; function COPYCHR$

function_COPYCHR:  ; 1.1: &C298
        call    eval_stream_param_and_exec_TOS_and_swap_back
        call    TXT_RD_CHAR       ;firmware function: txt rd char
        jp      _function_chr_2

;;========================================================================
;; function VPOS
function_VPOS:  ; 1.1: &C2A1
        call    eval_stream_param_and_exec_TOS_and_swap_back
        push    hl
        call    get_Y_cursor_position;get y cursor position
        jr      _function_pos_4   ;(+$0a)

;;========================================================================
;; function POS
function_POS:  ; 1.1: &C2AA
        call    eval_and_validate_stream_number
        call    exec_tos_on_stream_and_swap_back_B
        push    hl
        call    get_xpos_of_output_stream
_function_pos_4:  ; 1.1: &C2B4
        call    store_A_in_accumulator_as_INT
        pop     hl
        ret

;;========================================================================
;;=get xpos of output stream
;stream can be stream, file or printer
get_xpos_of_output_stream:  ; 1.1: &C2B9
        call    get_output_stream
        ld      a,(printer_stream_current_x_position_)
        ret     z

        ld      a,(file_output_stream_current_line_position)
        ret     nc

        jp      get_x_cursor_position

;;========================================================================
;; get Y cursor position
get_Y_cursor_position:  ; 1.1: &C2C7
        call    TXT_GET_CURSOR    ;firmware function: txt get cursor
        call    TXT_VALIDATE      ;firmware function: txt validate
        ld      a,l
        ret

;;========================================================================
;;=pos is xpos in D in range
pos_is_xpos_in_D_in_range:  ; 1.1: &C2CF
        call    get_output_stream
        jr      z,poss_get_screen_width;(+$0d)
        ret     nc

        push    de
        push    hl
        call    TXT_GET_WINDOW    ;firmware function: txt get window
        ld      a,d
        sub     h
        inc     a
        pop     hl
        pop     de
        scf
        ret

;;=poss get screen width
poss_get_screen_width:  ; 1.1: &C2E1
        ld      a,(WIDTH_)
        cp      $ff
        ret

;;=poss validate xpos in D
poss_validate_xpos_in_D:  ; 1.1: &C2E7
        push    hl
        ld      h,a
        call    pos_is_xpos_in_D_in_range
        ccf
        jr      c,_poss_validate_xpos_in_d_15;(+$0e)
        ld      l,a
        call    get_xpos_of_output_stream
        dec     a
        scf
        jr      z,_poss_validate_xpos_in_d_15;(+$06)
        add     a,h
        ccf
        jr      nc,_poss_validate_xpos_in_d_15;(+$02)
        dec     a
        cp      l
_poss_validate_xpos_in_d_15:  ; 1.1: &C2FD
        pop     hl
        ret

;;========================================================================
;; command LOCATE

command_LOCATE:  ; 1.1: &C2FF
        call    exec_TOS_on_evalled_stream_and_swap_back
        call    eval_two_params_minus_1_to_D_E
        push    hl
        ex      de,hl
        inc     h
        inc     l
        call    TXT_SET_CURSOR    ;firmware function: txt set cursor
        pop     hl
        ret

;;========================================================================
;; command WINDOW, WINDOW SWAP
command_WINDOW_WINDOW_SWAP:  ; 1.1: &C30E
        cp      $e7
        jr      z,window_swap     ;(+$16)
        call    exec_TOS_on_evalled_stream_and_swap_back
        call    eval_two_params_minus_1_to_D_E
        push    de
        call    next_token_if_comma;check for comma
        call    eval_two_params_minus_1_to_D_E
        ex      (sp),hl
        ld      a,d
        ld      d,l
        ld      l,a
        call    TXT_WIN_ENABLE    ;firmware function: txt win enable
        pop     hl
        ret

;;========================================================================
;;=window swap
window_swap:  ; 1.1: &C328
        call    get_next_token_skipping_space;get next token skipping space
        call    eval_number_less_than_8;get number less than 8
        ld      c,a
        call    next_token_if_prev_is_comma
        ld      a,$00
        call    c,eval_number_less_than_8;get number less than 8
        ld      b,a
        push    hl
        call    TXT_SWAP_STREAMS  ;firmware function: txt swap streams
        pop     hl
        ret

;;=eval number less than 8
eval_number_less_than_8:  ; 1.1: &C33E
        ld      a,$08
        jp      check_byte_value_in_range;check value is in range

;;========================================================================
;; command TAG
command_TAG:  ; 1.1: &C343
        call    exec_TOS_on_evalled_stream_and_swap_back
        ld      a,$ff
        jr      _command_tagoff_2 ;(+$04)

;;========================================================================
;; command TAGOFF
command_TAGOFF:  ; 1.1: &C34A
        call    exec_TOS_on_evalled_stream_and_swap_back
        xor     a
_command_tagoff_2:  ; 1.1: &C34E
        jp      TXT_SET_GRAPHIC   ;firmware function: txt set graphic

;;-------------------------------------------------------------------------
;;=eval two params minus 1 to D E
eval_two_params_minus_1_to_D_E:  ; 1.1: &C351
        call    eval_param_minus_1_to_E
        ld      d,e
        call    next_token_if_comma;check for comma

;;--------------------------------------------------------------------------
;;=eval param minus 1 to E
eval_param_minus_1_to_E:  ; 1.1: &C358
        push    de
        call    eval_expr_as_int_less_than_256
        pop     de
        ld      e,a
        dec     e
        ret

;;========================================================================
;; command CURSOR

command_CURSOR:  ; 1.1: &C360
        call    exec_TOS_on_evalled_stream_and_swap_back
        jr      z,_command_cursor_6;(+$0a)
        call    check_number_is_less_than_2;check number is less than 2
        or      a
        call    z,TXT_CUR_OFF     ;firmware function: txt cur off
        call    nz,TXT_CUR_ON     ;firmware function: txt cur on
_command_cursor_6:  ; 1.1: &C36F
        call    next_token_if_prev_is_comma
        ret     nc

        call    check_number_is_less_than_2;check number is less than 2
        or      a
        jp      z,TXT_CUR_DISABLE ;firmware function: txt cur disable
        jp      TXT_CUR_ENABLE    ;firmware function: txt cur enable
