;; Sound.asm - in ROM A (the core) only
;;<< SOUND FUNCTIONS
;;========================================================================
;; command SOUND
command_SOUND:  ; 1.1: &D313
        call    eval_expr_as_byte_or_error;get number and check it's less than 255
        ld      (Current_SOUND_parameter_block_),a
        call    next_token_if_comma;check for comma
        call    eval_and_validate_tone_period
        ld      (tone_period),de
        call    next_token_if_prev_is_comma
        ld      de,$0014
        call    c,eval_expr_as_int;get number
        ld      (duration_or_envelope_repeat_count),de
        ld      bc,$100c
        call    eval_and_validate_sound_parameter
        ld      (initial_amplitude),a
        ld      c,$00
        call    eval_and_validate_sound_parameter
        ld      (amplitude_envelope_),a
        call    eval_and_validate_sound_parameter
        ld      (tone_envelope_),a
        ld      b,$20
        call    eval_and_validate_sound_parameter
        ld      (noise_period),a
        call    syntax_error_if_not_02
        push    hl
        ld      hl,Current_SOUND_parameter_block_
        call    SOUND_QUEUE       ;firmware function: sound queue
        pop     hl
        ret     c

        pop     af
        jp      execute_tokenised_line

;;=eval and validate sound parameter
eval_and_validate_sound_parameter:  ; 1.1: &D35F
        call    next_token_if_prev_is_comma
        ld      a,c
        ret     nc

        ld      a,(hl)
        cp      $2c
        ld      a,c
        ret     z

;;=eval expr and check less than B
eval_expr_and_check_less_than_B:  ; 1.1: &D369
        call    eval_expr_as_byte_or_error;get number and check it's less than 255
        cp      b
        ret     c

        jr      raise_improper_argument_error_D;(+$2b)

;;========================================================================
;; command RELEASE

command_RELEASE:  ; 1.1: &D370
        ld      b,$08
        call    eval_expr_and_check_less_than_B
        push    hl
        call    SOUND_RELEASE     ;firmware function: sound release
        pop     hl
        ret

;;========================================================
;; function SQ

function_SQ:  ; 1.1: &D37B
        call    function_CINT
        ld      a,l
        or      a
        rra
        jr      c,_function_sq_9  ;(+$06)
        rra
        jr      c,_function_sq_9  ;(+$03)
        rra
        jr      nc,raise_improper_argument_error_D;(+$12)
_function_sq_9:  ; 1.1: &D389
        or      h
        jr      nz,raise_improper_argument_error_D;(+$0f)
        ld      a,l
        call    SOUND_CHECK       ;firmware function: sound check
        jp      store_A_in_accumulator_as_INT

;;=eval expr and validate less than 128
eval_expr_and_validate_less_than_128:  ; 1.1: &D393
        call    eval_expr_as_int  ;get number
        ld      a,e
        add     a,a
        sbc     a,a
        cp      d
        ret     z

;;=raise improper argument error
raise_improper_argument_error_D:  ; 1.1: &D39B
        jp      Error_Improper_Argument;Error: Improper Argument

;;========================================================================
;; command ENV

;; get envelope number (must be between 0 and 15)
command_ENV:  ; 1.1: &D39E
        call    eval_expr_as_int_less_than_256
        cp      $10               ;16
        jr      nc,raise_improper_argument_error_D

        push    af
        ld      de,callback_for_ENV;read parameters    ##LABEL##
        call    read_parameters_for_ENV_and_ENT
        pop     af
        push    hl
        ld      hl,Current_Amplitude_or_Tone_Envelope_param
        ld      (hl),c            ;number of sections

        call    SOUND_AMPL_ENVELOPE;firmware function: sound ampl envelope
        pop     hl
        ret

;;----------------------------------
;;=callback for ENV
callback_for_ENV:  ; 1.1: &D3B7
        ld      a,(hl)
        cp      $ef               ;equals???
        jr      nz,_callback_for_env_10

        call    get_next_token_skipping_space;get next token skipping space
        ld      b,$10
        call    eval_expr_and_check_less_than_B;get number and check less than 255
        or      $80
        ld      c,a
        call    next_token_if_comma;check for comma
        jp      eval_expr_as_uint

;; ------------------------------?
_callback_for_env_10:  ; 1.1: &D3CD
        ld      b,$80
        call    eval_expr_and_check_less_than_B;get number and check less than 255
        jr      _callback_for_ent_12;(+$40)

;;========================================================================
;; command ENT

command_ENT:  ; 1.1: &D3D4
        call    eval_expr_and_validate_less_than_128;get number
        ld      a,d
        or      a
        ld      a,e
        jr      z,_command_ent_7  ;(+$02)

;; negate?
        cpl
        inc     a

_command_ent_7:  ; 1.1: &D3DE
        ld      e,a
        or      a
        jr      z,raise_improper_argument_error_D;(-$47)

        cp      $10               ;16
        jr      nc,raise_improper_argument_error_D

        push    de
        ld      de,callback_for_ENT;read parameters   ##LABEL##
        call    read_parameters_for_ENV_and_ENT
        pop     de
        push    hl
        ld      hl,Current_Amplitude_or_Tone_Envelope_param
        ld      a,d
        and     $80
        or      c
        ld      (hl),a
        ld      a,e
        call    SOUND_TONE_ENVELOPE;firmware function: sound tone envelope
        pop     hl
        ret

;;--------------------------------------
;;=callback for ENT
callback_for_ENT:  ; 1.1: &D3FD
        ld      a,(hl)
        cp      $ef
        jr      nz,_callback_for_ent_10;(+$0d)

        call    get_next_token_skipping_space;get next token skipping space
        call    eval_and_validate_tone_period
        ld      a,d
        add     a,$f0
        ld      c,a
        ld      b,e
        jr      _callback_for_ent_16;(+$0d)

_callback_for_ent_10:  ; 1.1: &D40F
        ld      b,$f0
        call    eval_expr_and_check_less_than_B
_callback_for_ent_12:  ; 1.1: &D414
        ld      c,a
        call    next_token_if_comma;check for comma
        call    eval_expr_and_validate_less_than_128
        ld      b,e
_callback_for_ent_16:  ; 1.1: &D41C
        call    next_token_if_comma;check for comma
        call    eval_expr_as_byte_or_error;get number and check it's less than 255
        ld      d,a
        ld      e,b
        ret

;;==================================
;;read parameters for ENV and ENT
; DE = address of subroutine to eval parameters for a single step
read_parameters_for_ENV_and_ENT:  ; 1.1: &D425
        ld      bc,$0500
_read_parameters_for_env_and_ent_1:  ; 1.1: &D428
        call    next_token_if_prev_is_comma
        jr      nc,_read_parameters_for_env_and_ent_25;(+$1c)
        push    de                ;push callback as return address
        push    bc
        call    JP_DE             ;JP (DE)
        ld      a,c
        pop     bc
        push    bc
        push    hl
        ld      hl,first_section_of_the_envelope
        ld      b,$00
        add     hl,bc
        add     hl,bc
        add     hl,bc
        ld      (hl),a
        inc     hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        pop     hl
        pop     bc
        inc     c
        pop     de
        djnz    _read_parameters_for_env_and_ent_1;(-$21)
_read_parameters_for_env_and_ent_25:  ; 1.1: &D449
        jp      syntax_error_if_not_02

;;=eval and validate tone period
eval_and_validate_tone_period:  ; 1.1: &D44C
        call    eval_expr_as_int  ;get number
        ld      a,d
        and     $f0
        jp      nz,raise_improper_argument_error_D
        ret
