;; Streams.asm - in ROM A (the core) only
;;<< (TEXT) STREAM MANAGEMENT
;;=========================================
;;select txt stream zero
select_txt_stream_zero:  ; 1.1: &C1A1
        xor     a
        call    swap_input_streams
        xor     a
;;=select txt stream
select_txt_stream:  ; 1.1: &C1A6
        push    hl
        push    af
        cp      $08
        call    c,TXT_STR_SELECT  ;firmware function: txt str select
        pop     af
        ld      hl,current_output_stream_
        jr      swap_stream_number_atHL;(+$04)

;;==========================================
;;swap input streams
swap_input_streams:  ; 1.1: &C1B3
        push    hl
        ld      hl,current_input_stream_

;;=swap stream number atHL
swap_stream_number_atHL:  ; 1.1: &C1B7
        push    de
        ld      e,a
        ld      a,(hl)
        ld      (hl),e
        pop     de
        pop     hl
        ret

;;-----------------------------------------------------------------
;;=get output stream
get_output_stream:  ; 1.1: &C1BE
        ld      a,(current_output_stream_)
        cp      $08
        ret

;;-----------------------------------------------------------------
;;=get input stream
;returns Carry clear if stream is on screen, Carry set if not on screen (i.e. a file)
get_input_stream:  ; 1.1: &C1C4
        ld      a,(current_input_stream_)
        cp      $09
        ret

;;-----------------------------------------------------------------
;;=eval and select txt stream
eval_and_select_txt_stream:  ; 1.1: &C1CA
        call    eval_and_validate_stream_number_if_present
        jr      select_txt_stream ;(-$29)

;;=exec BC on evalled stream and swap back
exec_BC_on_evalled_stream_and_swap_back:  ; 1.1: &C1CF
        call    eval_and_validate_stream_number_if_present
        jr      exec_TOS_on_stream_and_swap_back;(+$18)

;;=swap both streams, exec TOS and swap back
swap_both_streams_exec_TOS_and_swap_back:  ; 1.1: &C1D4
        call    eval_and_validate_stream_number_if_present
        call    swap_input_streams
        pop     bc
        push    af
        call    get_input_stream
        call    exec_BC_on_stream_and_swap_back
        pop     af
        jr      swap_input_streams;(-$32)

;;===============================================
;;=exec TOS on evalled stream and swap back
exec_TOS_on_evalled_stream_and_swap_back:  ; 1.1: &C1E5
        call    eval_and_validate_stream_number_if_present
        cp      $08
        jr      nc,raise_Improper_Argument_error;(+$31)
;;=exec TOS on stream and swap back
exec_TOS_on_stream_and_swap_back:  ; 1.1: &C1EC
        pop     bc
;;=exec BC on stream and swap back
exec_BC_on_stream_and_swap_back:  ; 1.1: &C1ED
        call    select_txt_stream
        push    af
        ld      a,(hl)
        cp      $2c               ;','
        call    JP_BC             ;JP (BC)
        pop     af
        jp      select_txt_stream

;;======================================
;;=eval and validate stream number if present
eval_and_validate_stream_number_if_present:  ; 1.1: &C1FB
        ld      a,(hl)
        cp      $23               ;#
        ld      a,$00
        ret     nz

        call    eval_and_validate_stream_number
        push    af
        call    next_token_if_prev_is_comma
        call    nc,syntax_error_if_not_02
        pop     af
        ret

;;====================================
;;=eval and validate stream number
eval_and_validate_stream_number:  ; 1.1: &C20D
        call    next_token_if_equals_inline_data_byte
        defb $23                  ;Inline token to test "#"

        ld      a,$0a
;;=check byte value in range.
;; if not give "Improper Argument" error message
;; In: A = max value
;; Out: A = value if in range
check_byte_value_in_range:  ; 1.1: &C213
        push    bc
        push    de
        ld      b,a
        call    eval_expr_as_byte_or_error;get number and check it's less than 255
        cp      b                 ;compare to value we want
        pop     de
        pop     bc
        ret     c                 ;; return if less than value

;; greater than value
;;=raise Improper Argument error
raise_Improper_Argument_error:  ; 1.1: &C21D
        jp      Error_Improper_Argument;Error: Improper Argument

;;========================================================================
;; check number is less than 2
check_number_is_less_than_2:  ; 1.1: &C220
        ld      a,$02
        jr      check_byte_value_in_range;check value is in range
