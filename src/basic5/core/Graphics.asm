;; Graphics.asm - in ROM A (the core) only
;;<< GRAPHICS FUNCTIONS
;;========================================================================
;; command ORIGIN

command_ORIGIN:  ; 1.1: &C4DE
        call    eval_two_int_params;params x,y
        push    bc
        push    de
        call    next_token_if_prev_is_comma
        jr      nc,_command_origin_18;(+$17) only two params
        call    eval_two_int_params;params left, right
        push    bc
        push    de
        call    next_token_if_comma;check for comma
        call    eval_two_int_params;params top,bottom
        push    bc
        ex      (sp),hl
        call    GRA_WIN_HEIGHT    ;firmware function: gra win height
        pop     hl
        pop     de
        ex      (sp),hl
        call    GRA_WIN_WIDTH     ;firmware function: gra win width
        pop     hl
_command_origin_18:  ; 1.1: &C4FF
        pop     de
        ex      (sp),hl
        call    GRA_SET_ORIGIN    ;firmware function: gra set origin
        pop     hl
        ret

;;=============================================================================
;; command CLG

command_CLG:  ; 1.1: &C506
        call    is_next_02
        call    nc,validate_and_set_graphics_paper
        push    hl
        call    GRA_CLEAR_WINDOW  ;firmware function: GRA CLEAR WINDOW
        pop     hl
        ret

;;========================================================================
;; command FILL
command_FILL:  ; 1.1: &C512
        call    check_value_is_less_than_16;check parameter is less than 16
        push    hl
        push    af
        call    _function_fre_6   ;(free up?) and calc free memory?
        call    get_free_space_byte_count_in_HL_addr_in_DE
        ld      bc,$001d
        call    compare_HL_BC     ;HL=BC?
        ld      a,$07             ;Memory full error
        jp      c,raise_error
        ex      de,hl
        pop     af
        call    GRA_FILL          ;firmware function: GRA FILL
        pop     hl
        ret

;;========================================================================
;; command MOVE
command_MOVE:  ; 1.1: &C52F
        ld      bc,GRA_MOVE_ABSOLUTE;firmware function: gra move absolute
        jr      plotdraw_general_function

;;========================================================================
;; command MOVER
command_MOVER:  ; 1.1: &C534
        ld      bc,GRA_MOVE_RELATIVE;firmware function: gra move relative
        jr      plotdraw_general_function

;;========================================================================
;; command DRAW
command_DRAW:  ; 1.1: &C539
        ld      bc,GRA_LlNE_ABSOLUTE;firmware function: gra line absolute
        jr      plotdraw_general_function

;;========================================================================
;; command DRAWR
command_DRAWR:  ; 1.1: &C53E
        ld      bc,GRA_LINE_RELATIVE;firmware function: gra line relative
        jr      plotdraw_general_function

;;========================================================================
;; command PLOT
command_PLOT:  ; 1.1: &C543
        ld      bc,GRA_PLOT_ABSOLUTE;firmware function: gra plot absolute
        jr      plotdraw_general_function

;;========================================================================
;; command PLOTR
command_PLOTR:  ; 1.1: &C548
        ld      bc,GRA_PLOT_RELATIVE;firmware function: gra plot relative

;;+------------------------------------------------------------------------
;; plot/draw general function
;;reads parameters and calls the address in BC to do the actual function
plotdraw_general_function:  ; 1.1: &C54B
        push    bc
        call    eval_two_int_params
        call    next_token_if_prev_is_comma
        jr      nc,_plotdraw_general_function_6;(+$05)
        cp      $2c               ;','
        call    nz,validate_and_set_graphics_pen

_plotdraw_general_function_6:  ; 1.1: &C559
        call    next_token_if_prev_is_comma
        jr      nc,_plotdraw_general_function_13;(+$0a)
        ld      a,$04
        call    check_byte_value_in_range;check value is in range
        push    hl
        call    SCR_ACCESS        ;firmware function: scr access
        pop     hl

_plotdraw_general_function_13:  ; 1.1: &C568
        ex      (sp),hl
        push    bc
        ex      (sp),hl
        pop     bc
        call    JP_BC             ;JP (BC)
        pop     hl
        ret

;;========================================================================
;; function TEST
function_TEST:  ; 1.1: &C571
        ld      bc,GRA_TEST_ABSOLUTE;firmware function: GRA TEST ABSOLUTE
        jr      _function_testr_1

;;========================================================================
;; function TESTR
function_TESTR:  ; 1.1: &C576
        ld      bc,GRA_TEST_RELATIVE;firmware function: GRA TEST RELATIVE
;;------------------------------------------------------------------------
_function_testr_1:  ; 1.1: &C579
        push    bc
        call    eval_two_int_params
        call    next_token_if_close_bracket;check for close bracket
        ex      (sp),hl
        push    bc
        ex      (sp),hl
        pop     bc
        call    JP_BC             ;JP (BC)
        call    store_A_in_accumulator_as_INT
        pop     hl
        ret
;;------------------------------------------------------------------------
;;=eval two int params
eval_two_int_params:  ; 1.1: &C58C
        call    eval_expr_as_int  ;get number
        push    de
        call    next_token_if_comma;check for comma
        call    eval_expr_as_int  ;get number
        ld      b,d
        ld      c,e
        pop     de
        ret

;;========================================================================
;; command GRAPHICS PAPER / GRAPHICS PEN and set graphics draw mode
command_GRAPHICS_PAPER__GRAPHICS_PEN_and_set_graphics_draw_mode:  ; 1.1: &C59A
        cp      $ba               ;token for "PAPER"
        jr      z,eval_and_set_graphics_paper;set graphics paper

        call    next_token_if_equals_inline_data_byte
        defb $bb                  ; token for "PEN"
        cp      $2c               ;','
        call    nz,validate_and_set_graphics_pen;set graphics pen

        call    next_token_if_prev_is_comma
        ret     nc

;;=validate and set graphics background mode
        call    check_number_is_less_than_2;check number is less than 2
        jp      GRA_SET_BACK      ;firmware function: GRA SET BACK

;;=eval and set graphics paper
eval_and_set_graphics_paper:  ; 1.1: &C5B1
        call    get_next_token_skipping_space;get next token skipping space
;;=validate and set graphics paper
validate_and_set_graphics_paper:  ; 1.1: &C5B4
        call    check_value_is_less_than_16;check parameter is less than 16
        jp      GRA_SET_PAPER     ;firmware function: GRA SET PAPER

;;=validate and set graphics pen
validate_and_set_graphics_pen:  ; 1.1: &C5BA
        call    check_value_is_less_than_16;check parameter is less than 16
        jp      GRA_SET_PEN       ;firmware function: GRA SET PEN

;;========================================================================
;; command MASK

command_MASK:  ; 1.1: &C5C0
        cp      $2c               ;','
        jr      z,_command_mask_4

        call    eval_expr_as_byte_or_error;get number and check it's less than 255
        call    GRA_SET_LINE_MASK ;firmware function: GRA SET LINE MASK

_command_mask_4:  ; 1.1: &C5CA
        call    next_token_if_prev_is_comma
        ret     nc

        call    check_number_is_less_than_2;check number is less than 2
        jp      GRA_SET_FIRST     ;firmware function: GRA SET FIRST
