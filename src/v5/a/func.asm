;; func.asm - the functions (&FF and a function number; MID$ is &AC).

;;=function
;HL at &FF.
function:
        inc     hl
        ld      a,(hl)
        inc     hl
        cp      $12                     ;PEEK: its own brackets (an optional second argument)
        jp      z,fn_peek
        cp      $40
        jr      c,_function_1
        cp      $71
        jr      c,_function_0
        sub     $71                     ;&71-&7F: they read their own arguments
        cp      $0f
        jp      nc,syntax_error
        ld      de,func3_table
        jr      _function_jump
_function_0:                            ;&40-&4D: no argument
        sub     $40
        cp      $0e
        jp      nc,syntax_error
        ld      de,func0_table
_function_jump:
        add     a,a
        add     a,e
        ld      e,a
        jr      nc,_function_jump2
        inc     d
_function_jump2:
        ex      de,hl
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ex      de,hl
        push    de
        ret                             ;to it, HL = the text
_function_1:                            ;&00-&1D: (one argument)
        cp      $1e
        jp      z,fn_hit                ;(HIT(a, b): its own brackets)
        jp      nc,syntax_error
        push    af
        call    open_bracket
        call    eval
        call    close_bracket
        pop     af
        push    hl
        add     a,a
        ld      e,a
        ld      d,0
        ld      hl,func1_table
        add     hl,de
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        call    _function_call
        pop     hl
        ret
_function_call:
        jp      (hl)

func1_table:
        defw    fn_abs,fn_asc,fn_atn,fn_chr,fn_cint,fn_cos,fn_creal,fn_exp
        defw    fn_fix,fn_fre,fn_inkey,fn_inp,fn_int,fn_joy,fn_len,fn_log
        defw    fn_log10,fn_lower,0,fn_remain,fn_sgn,fn_sin,fn_space,fn_sq
        defw    fn_sqr,fn_str,fn_tan,fn_unt,fn_upper,fn_val
func0_table:
        defw    fn_eof,fn_err,fn_himem,fn_inkeys,fn_pi,fn_rnd,fn_time,fn_xpos
        defw    fn_ypos,fn_derr,fn_codemem,fn_storemem,fn_spritemem,fn_basic
func3_table:
        defw    fn_bin,fn_dec,fn_hex,fn_instr,fn_left,fn_max,fn_min,fn_pos
        defw    fn_right,fn_round,fn_string,fn_test,fn_testr,fn_copychr,fn_vpos

;;========================================================================== one argument
fn_abs:
        call    need_number
        ld      a,(fac_t)
        cp      T_INT
        jr      nz,_fn_abs_real
        ld      a,(fac+1)
        bit     7,a
        ret     z
        jp      fac_negate
_fn_abs_real:
        ld      hl,fac+3
        res     7,(hl)
        ret

fn_asc:
        call    need_string
        ld      a,(fac)
        or      a
        jp      z,improper
        ld      hl,(fac+1)
        ld      l,(hl)
        ld      h,0
        jp      fac_set_int

fn_chr:
        call    fac_byte                ;A
        ld      c,1
_fn_chr_a:
        push    af
        call    new_str
        pop     af
        ld      (de),a
        ret

fn_cint:
        jp      fac_to_int

fn_creal:
        jp      fac_to_real

;Real functions through the firmware: HL = the routine. NC from it: Improper argument.
fn_atn: ld      hl,REAL_ARCTANGENT
        jr      _fn_real_over
fn_cos: ld      hl,REAL_COSINE
        jr      _fn_real_imp
fn_sin: ld      hl,REAL_SINE
        jr      _fn_real_imp
fn_tan: ld      hl,REAL_TANGENT
        jr      _fn_real_over
fn_exp: ld      hl,REAL_EXP
        jr      _fn_real_over
fn_log: ld      hl,REAL_LOG
        jr      _fn_real_imp
fn_log10: ld    hl,REAL_LOG_10
        jr      _fn_real_imp
fn_sqr: ld      hl,REAL_SQR
_fn_real_imp:
        call    _fn_real
        ret     c
        jp      improper
_fn_real_over:
        call    _fn_real
        ret     c
        jp      overflow_warning
_fn_real:
        push    hl
        call    fac_to_real
        pop     de
        ld      hl,fac
        push    de
        ret

fn_fix:
        ld      hl,REAL_FIX
        jr      _fn_fixint
fn_int:
        ld      hl,REAL_INT
_fn_fixint:
        call    need_number
        ld      a,(fac_t)
        cp      T_INT
        ret     z
        jp      fac_whole

fn_fre:
        ld      a,(fac_t)
        cp      T_STR
        call    z,garbage_collect
        call    fre_space
        jp      fac_set_uint

fn_inkey:
        call    fac_byte
        cp      80
        jp      nc,improper
        call    KM_TEST_KEY             ;NZ = pressed, C = shift and control
        ld      hl,-1
        jp      z,fac_set_int
        ld      a,c
        and     $a0
        ld      l,a
        ld      h,0
        jp      fac_set_int

fn_len:
        call    need_string
        ld      a,(fac)
        ld      l,a
        ld      h,0
        jp      fac_set_int

fn_lower:
        ld      c,0
        jr      _fn_case
fn_upper:
        ld      c,1
_fn_case:
        call    need_string
        push    bc
        xor     a
        ld      (str_new),a
        call    str_make_new            ;a copy of its own
        pop     bc
        ld      a,(fac)
        or      a
        ret     z
        ld      b,a
        ld      hl,(fac+1)
_fn_case_loop:
        ld      a,(hl)
        dec     c
        inc     c
        jr      z,_fn_case_lower
        cp      'a'
        jr      c,_fn_case_next
        cp      'z'+1
        jr      nc,_fn_case_next
        sub     $20
        jr      _fn_case_put
_fn_case_lower:
        cp      'A'
        jr      c,_fn_case_next
        cp      'Z'+1
        jr      nc,_fn_case_next
        add     a,$20
_fn_case_put:
        ld      (hl),a
_fn_case_next:
        inc     hl
        djnz    _fn_case_loop
        ret

fn_sgn:
        call    need_number
        ld      a,(fac_t)
        cp      T_INT
        jr      nz,_fn_sgn_real
        ld      hl,(fac)
        ld      a,h
        or      l
        ret     z
        ld      hl,1
        bit     7,a
        jp      z,fac_set_int
        ld      hl,-1
        jp      fac_set_int
_fn_sgn_real:
        ld      hl,fac
        call    REAL_SIGNUMSGN          ;A = -1, 0, 1
        ld      l,a
        ld      h,0
        or      a
        jp      p,fac_set_int
        dec     h
        jp      fac_set_int

fn_str:
        call    need_number
        call    fac_to_text             ;HL = num_buf, B = length
        ld      c,b
        push    bc
        call    new_str                 ;DE
        pop     bc
        ld      b,0
        ld      hl,num_buf
        ld      a,c
        or      a
        ret     z
        ldir
        ret

fn_unt:
        call    fac_to_int16
        jp      fac_set_int

fn_val:
        call    need_string
        ld      a,(fac)
        ld      c,a
        ld      b,0
        ld      hl,(fac+1)
        ld      de,MOVEBUF
        or      a
        jr      z,_fn_val_copied
        ldir
_fn_val_copied:
        xor     a
        ld      (de),a
        ld      hl,MOVEBUF
        call    skipsp
        ld      c,0                     ;the sign
        cp      '-'
        jr      nz,_fn_val_plus
        inc     c
        jr      _fn_val_sign
_fn_val_plus:
        cp      '+'
        jr      nz,_fn_val_number
_fn_val_sign:
        inc     hl
        call    skipsp
_fn_val_number:
        push    bc
        call    parse_number
        pop     bc
        dec     c
        ret     nz
        jp      fac_negate

;;=fn peek
;PEEK(address[,0|1]): 1 = the program's 64K.
fn_peek:
        call    open_bracket
        call    eval_int16              ;DE
        push    de
        call    skipsp
        ld      c,0
        cp      ','
        jr      nz,_fn_peek_where
        call    nextc
        call    eval_byte
        cp      2
        jp      nc,improper
        ld      c,a
_fn_peek_where:
        call    close_bracket
        ex      (sp),hl                 ;HL = the address
        call    peek_poke_where
        ld      a,(hl)
        call    sel_back
        ld      l,a
        ld      h,0
        call    fac_set_int
        pop     hl
        ret

;;=fac byte
;FAC as an integer 0..255: A = it (Improper argument if not).
fac_byte:
        call    fac_to_int
        ld      a,h
        or      a
        jp      nz,improper
        ld      a,l
        ret

;;=need string
need_string:
        ld      a,(fac_t)
        cp      T_STR
        ret     z
        jp      type_mismatch

;;========================================================================== no argument
fn_err:
        ld      a,(ERR)
_fn_byte_a:
        push    hl
        ld      l,a
        ld      h,0
        call    fac_set_int
        pop     hl
        ret
fn_derr:
        ld      a,(DERR)
        jr      _fn_byte_a

fn_himem:
        push    hl
        ld      hl,(HIMEM)
        call    fac_set_uint
        pop     hl
        ret

fn_inkeys:
        push    hl
        call    KM_READ_CHAR            ;C: A = a character
        ld      c,0
        jr      nc,_fn_inkeys_none
        ld      c,1
_fn_inkeys_none:
        push    af
        call    new_str
        pop     af
        dec     c
        jr      nz,_fn_inkeys_done
        ld      (de),a
_fn_inkeys_done:
        pop     hl
        ret

fn_pi:
        push    hl
        ld      hl,fac
        call    REAL_PI
        ld      a,T_REAL
        ld      (fac_t),a
        pop     hl
        ret

;;=RND [(x)]: x < 0 restarts the sequence from x, 0 repeats the last, > 0 (or none) the next.
fn_rnd:
        call    skipsp
        cp      '('
        jr      nz,_fn_rnd_next
        call    nextc
        call    eval_real
        call    close_bracket
        push    hl
        ld      a,(fac+4)
        or      a
        jr      z,_fn_rnd_last
        ld      a,(fac+3)
        bit     7,a
        jr      z,_fn_rnd_next2
        ld      hl,fac
        call    REAL_RANDOMIZE_seed
        jr      _fn_rnd_next2
_fn_rnd_last:
        ld      hl,fac
        call    REAL_rnd0
        jr      _fn_rnd_done
_fn_rnd_next:
        push    hl
_fn_rnd_next2:
        ld      hl,fac
        call    REAL_RND
_fn_rnd_done:
        ld      a,T_REAL
        ld      (fac_t),a
        pop     hl
        ret

;;========================================================================== their own arguments
;;=INSTR([start,] a$, b$)
fn_instr:
        call    open_bracket
        call    eval
        ld      de,1                    ;the start
        ld      a,(fac_t)
        cp      T_STR
        jr      z,_fn_instr_have
        push    hl
        call    fac_to_int
        ex      de,hl
        pop     hl
        ld      a,d
        or      a
        jp      nz,improper
        ld      a,e
        or      a
        jp      z,improper
        push    de
        call    comma
        call    eval_str
        pop     de
_fn_instr_have:
        push    de
        call    push_fac
        call    comma
        call    eval_str
        call    close_bracket
        pop     de
        push    hl
        push    de
        call    pop_arg                 ;ARG = where to look, FAC = what to find
        pop     de
        ld      a,(arg)
        ld      c,a                     ;its length
        ld      a,(fac)
        ld      b,a                     ;what to find's length
        ld      a,e                     ;the start (1..)
        dec     a
        cp      c
        jr      nc,_fn_instr_beyond
        ld      hl,(arg+1)
        ld      d,0
        dec     e
        add     hl,de                   ;HL = where to start
        inc     e                       ;E = its position (1..)
        ld      a,b
        or      a
        jr      z,_fn_instr_found       ;"" is found at the start
_fn_instr_try:
        ld      a,c                     ;room left: C - (E-1) must be >= B
        sub     e
        inc     a
        cp      b
        jr      c,_fn_instr_none
        push    hl
        push    bc
        push    de
        ld      de,(fac+1)
_fn_instr_cmp:
        ld      a,(de)
        cp      (hl)
        jr      nz,_fn_instr_cmp_no
        inc     hl
        inc     de
        djnz    _fn_instr_cmp
        pop     de
        pop     bc
        pop     hl
        jr      _fn_instr_found
_fn_instr_cmp_no:
        pop     de
        pop     bc
        pop     hl
        inc     hl
        inc     e
        jr      _fn_instr_try
_fn_instr_found:
        ld      l,e
        ld      h,0
        jr      _fn_instr_set
_fn_instr_beyond:
        ld      a,b
        or      a
        jr      nz,_fn_instr_none
        ld      a,e                     ;"" past the end: found if the start is just past it
        dec     a
        cp      c
        jr      nz,_fn_instr_none
        jr      _fn_instr_found
_fn_instr_none:
        ld      hl,0
_fn_instr_set:
        call    fac_set_int
        pop     hl
        ret

;;=LEFT$(s, n) / RIGHT$(s, n)
fn_left:
        ld      b,0
        jr      _fn_leftright
fn_right:
        ld      b,1
_fn_leftright:
        push    bc
        call    open_bracket
        call    eval_str
        call    push_fac
        call    comma
        call    eval_byte               ;A
        call    close_bracket
        pop     bc
        push    hl
        push    af
        push    bc
        call    pop_arg
        call    arg_to_fac              ;FAC = the string again (a root while we work)
        pop     bc
        pop     af
        ld      c,a                     ;the length wanted
        ld      a,(fac)
        cp      c
        jr      nc,_fn_leftright_cut
        ld      c,a                     ;all of it
_fn_leftright_cut:
        ld      e,0                     ;the offset
        dec     b
        jr      nz,_fn_substr
        sub     c                       ;RIGHT$: from length - n
        ld      e,a
        jr      _fn_substr

;;=sub string
;FAC = a string: FAC = C bytes of it from offset E. (The text pointer is on the stack.)
_fn_substr:
        ld      d,0
        push    de
        push    bc
        ld      a,(fac)                 ;the descriptor waits in ARG (a root)
        ld      (arg),a
        ld      hl,(fac+1)
        ld      (arg+1),hl
        ld      a,T_STR
        ld      (arg_t),a
        call    new_str                 ;DE = the room (C bytes)
        pop     bc
        pop     hl                      ;the offset
        ld      a,c
        or      a
        jr      z,_fn_substr_done
        push    de
        ld      de,(arg+1)
        add     hl,de
        pop     de
        ld      b,0
        ldir
_fn_substr_done:
        xor     a
        ld      (arg_t),a
        pop     hl
        ret

;;=MID$(s, start[, n]) as a function
fn_mid:
        call    nextc
        call    open_bracket
        call    eval_str
        call    push_fac
        call    comma
        call    eval_byte
        or      a
        jp      z,improper
        push    af
        ld      a,255                   ;n: all the rest
        push    af
        call    skipsp
        cp      ','
        jr      nz,_fn_mid_close
        pop     af
        call    nextc
        call    eval_byte
        push    af
_fn_mid_close:
        call    close_bracket
        pop     bc                      ;B = n
        pop     af                      ;A = start
        push    hl
        push    bc
        push    af
        call    pop_arg
        call    arg_to_fac
        pop     af
        pop     bc
        dec     a
        ld      e,a                     ;the offset
        ld      a,(fac)
        sub     e                       ;the bytes from the offset
        jr      nc,_fn_mid_room
        xor     a
_fn_mid_room:
        cp      b
        jr      c,_fn_mid_n
        ld      a,b
_fn_mid_n:
        ld      c,a
        jr      _fn_substr

;;=MAX(...) / MIN(...)
fn_max:
        ld      b,1
        jr      _fn_maxmin
fn_min:
        ld      b,-1
_fn_maxmin:
        push    bc
        call    open_bracket
        call    eval_num
_fn_maxmin_loop:
        call    skipsp
        cp      ','
        jr      nz,_fn_maxmin_end
        call    push_fac
        call    nextc
        call    eval_num
        call    pop_arg
        push    hl
        call    num_compare             ;A = sign of ARG - FAC (converts both to real if mixed)
        pop     hl
        pop     bc
        push    bc
        cp      b
        call    z,arg_to_fac            ;ARG wins
        jr      _fn_maxmin_loop
_fn_maxmin_end:
        pop     bc
        jp      close_bracket

;;=eval stream needed
;"#n": A = n (0-9).
eval_stream_needed:
        call    skipsp
        cp      '#'
        jp      nz,syntax_error
        jp      eval_stream
