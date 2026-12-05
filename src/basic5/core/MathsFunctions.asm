;; MathsFunctions.asm - in ROM A (the core) only
;;<< (REAL) MATHS FUNCTIONS
;;< Including ^ and random numbers
;;========================================================================
;; variable PI

variable_PI:  ; 1.1: &D51D
        push    hl
        call    set_accumulator_type_to_real
        call    get_accumulator_type_in_c_and_addr_in_HL
        call    REAL_PI
        pop     hl
        ret

;;========================================================================
;; command DEG
command_DEG:  ; 1.1: &D529
        ld      a,$ff
        jr      _command_rad_1    ;(+$01)

;;========================================================================
;; command RAD

command_RAD:  ; 1.1: &D52D
        xor     a
_command_rad_1:  ; 1.1: &D52E
        jp      SET_ANGLE_MODE    ;maths: set angle mode

;;========================================================
;; function SQR

function_SQR:  ; 1.1: &D531
        ld      bc,REAL_SQR
        jr      read_real_param_and_validate;(+$16)

;;========================================================
;; infix power ^
infix_power_:  ; 1.1: &D536
        push    hl
        push    bc
        call    function_CREAL
        ex      de,hl
        ld      hl,RAM_adb2
        call    REAL_copy_atDE_to_atHL
        pop     bc
        ex      (sp),hl
        ld      a,c
        call    copy_atHL_to_accumulator_type_A
        pop     de
        ld      bc,REAL_POWER

;;+-----------------
;; read real param and validate

read_real_param_and_validate:  ; 1.1: &D54C
        call    read_real_param
        ret     c

        jp      z,division_by_zero_error
        jp      m,overflow_error
        jp      Error_Improper_Argument;Error: Improper Argument

;;= read real param
read_real_param:  ; 1.1: &D559
        push    bc
        push    de
        call    function_CREAL
        pop     de
        ret

;;========================================================
;; function EXP
function_EXP:  ; 1.1: &D560
        ld      bc,REAL_EXP
        jr      read_real_param_and_validate;(-$19)

;;========================================================
;; function LOG10

function_LOG10:  ; 1.1: &D565
        ld      bc,REAL_LOG_10
        jr      read_real_param_and_validate;(-$1e)

;;========================================================
;; function LOG
function_LOG:  ; 1.1: &D56A
        ld      bc,REAL_LOG
        jr      read_real_param_and_validate;(-$23)

;;========================================================
;; function SIN

function_SIN:  ; 1.1: &D56F
        ld      bc,REAL_SINE
        jr      read_real_param_and_validate;(-$28)

;;========================================================
;; function COS
function_COS:  ; 1.1: &D574
        ld      bc,REAL_COSINE
        jr      read_real_param_and_validate;(-$2d)

;;========================================================
;; function TAN

function_TAN:  ; 1.1: &D579
        ld      bc,REAL_TANGENT
        jr      read_real_param_and_validate;(-$32)

;;========================================================
;; funciton ATN
funciton_ATN:  ; 1.1: &D57E
        ld      bc,REAL_ARCTANGENT
        jr      read_real_param_and_validate;(-$37)

;;========================================================================
;; random number seed message
random_number_seed_message:  ; 1.1: &D583
        defb "Random number seed ? ",0
;;========================================================================
;; command RANDOMIZE
command_RANDOMIZE:  ; 1.1: &D599
        jr      z,random_seed_prompt;(+$06) Do we have inline parameter, if not prompt for input
        call    eval_expression   ;if so read it
        push    hl                ;Save code ptr
        jr      dorandomize       ;(+$18)

;;=random seed prompt
random_seed_prompt:  ; 1.1: &D5A1
        push    hl                ;Save code ptr
;;=random seed loop
random_seed_loop:  ; 1.1: &D5A2
        ld      hl,random_number_seed_message;; "Random number seed?" message
        call    output_ASCIIZ_string;; display 0 terminated string
        call    prob_read_buffer_and_or_break;Key input text
        call    output_new_line   ;; new text line
        call    possibly_validate_input_buffer_is_a_number;Validate/convert to a number
        jr      nc,random_seed_loop;(-$11) Loop if invalid
        call    skip_space_tab_or_line_feed;skip space, lf or tab
        or      a
        jr      nz,random_seed_loop;(-$17) Loop if invalid

;;=do_randomize
dorandomize:  ; 1.1: &D5B9
        call    function_CREAL    ;Convert to a real
        call    REAL_RANDOMIZE_seed;Firmware: RANDOMIZE seed
        pop     hl                ;Retrieve code ptr
        ret

;;========================================================================
;; variable RND

variable_RND:  ; 1.1: &D5C1
        ld      a,(hl)            ;Do we have a parameter?
        cp      $28               ;'('
        jr      nz,rnd_generate   ;If not return simple value

        call    get_next_token_skipping_space;get next token skipping space
        call    eval_expression
        call    next_token_if_close_bracket;check for close bracket
        push    hl
        call    function_CREAL
        call    REAL_SIGNUMSGN    ;Is parameter +ve, zero or -ve?
        jr      nz,rnd_param_nonzero;(+$05) Non-zero
        call    REAL_rnd0         ;If zero, return copy of previous value
        pop     hl
        ret

;;=rnd param non-zero
rnd_param_nonzero:  ; 1.1: &D5DD
        call    m,REAL_RANDOMIZE_seed;If parameter is negative, new random seed
        pop     hl
;;=rnd generate
rnd_generate:  ; 1.1: &D5E1
        push    hl
        call    set_accumulator_type_to_real_and_HL_to_accumulator_addr
        call    REAL_RND
        pop     hl
        ret
