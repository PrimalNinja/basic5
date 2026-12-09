;; eval.asm - expressions. The result is in FAC (fac_t, fac).
;; Precedence, lowest first: XOR, OR, AND, NOT, the comparisons, + -, MOD, \, * /, unary -, ^.

P_XOR   equ     1
P_OR    equ     2
P_AND   equ     3
P_NOT   equ     4
P_REL   equ     5
P_ADD   equ     6
P_MOD   equ     7
P_IDIV  equ     8
P_MUL   equ     9
P_NEG   equ     10
P_POW   equ     11

;;=eval
;An expression at HL: FAC = its value, HL after it.
eval:
        ld      b,0
;;=eval level
;An expression whose operators all bind at least as tightly as B.
eval_level:
        push    bc
        call    operand
_eval_loop:
        call    skipsp
        call    op_prec                 ;C = the operator's precedence (0: not an operator)
        pop     de                      ;D = the lowest precedence we may take
        push    de
        ld      a,c
        or      a
        jr      z,_eval_done
        cp      d
        jr      c,_eval_done
        ld      a,(hl)                  ;the operator
        inc     hl
        push    af
        push    bc
        call    push_fac
        pop     bc
        ld      b,c
        inc     b                       ;the right side binds tighter (left to right)
        call    eval_level
        pop     af
        call    binary_op
        jr      _eval_loop
_eval_done:
        pop     de
        ret

;;=op prec
;A = a character: C = its precedence as an operator, or 0. A kept.
op_prec:
        ld      c,0
        cp      $ee
        ret     c
        push    hl
        ld      hl,prec_table-$ee
        ld      c,a
        ld      b,0
        add     hl,bc
        ld      c,(hl)
        pop     hl
        ret
prec_table:                             ;&EE-&FE
        defb    P_REL,P_REL,P_REL,P_REL,P_REL,P_REL,P_ADD,P_ADD   ;> = >= < <> <= + -
        defb    P_MUL,P_MUL,P_POW,P_IDIV,P_AND,P_MOD,P_OR,P_XOR   ;* / ^ \ AND MOD OR XOR
        defb    0                                                 ;NOT (not a binary operator)

;;=operand
;An operand, with any unary -, + or NOT before it.
operand:
        call    skipsp
        cp      $f5                     ;-
        jr      z,_operand_neg
        cp      $f4                     ;+
        jr      z,_operand_plus
        cp      $fe                     ;NOT
        jr      z,_operand_not
        jp      primary
_operand_neg:
        inc     hl
        ld      b,P_NEG
        call    eval_level
        jp      fac_negate
_operand_plus:
        inc     hl
        ld      b,P_NEG
        call    eval_level
        jp      need_number
_operand_not:
        inc     hl
        ld      b,P_REL
        call    eval_level
        push    hl
        call    fac_to_int16
        ld      a,l
        cpl
        ld      l,a
        ld      a,h
        cpl
        ld      h,a
        call    fac_set_int
        pop     hl
        ret

;;=primary
primary:
        call    skipsp
        cp      $0e
        jr      c,_primary_low
        cp      $18
        jr      c,_primary_digit
        cp      $19
        jr      z,_primary_byte
        cp      $1d
        jr      c,_primary_word         ;&1A-&1C
        cp      $1f
        jr      z,_primary_real
        cp      '"'
        jp      z,string_literal
        cp      '('
        jr      z,_primary_bracket
        cp      $ff
        jp      z,function
        cp      $e9                     ;the second set (&E9 nn): &80 TIME$
        jr      z,_primary_ext
        cp      $e4                     ;FN
        jp      z,fn_call
        cp      $e3                     ;ERL
        jr      z,_primary_erl
        cp      '@'
        jp      z,var_address
        cp      '&'
        jr      z,_primary_amp          ;(not normally in tokenised text)
        cp      $ac                     ;MID$
        jp      z,fn_mid
        jp      operand_missing_or_syntax
_primary_ext:
        inc     hl
        ld      a,(hl)
        inc     hl
        sub     $80                     ;&80 TIME$, &81 DATE$
        cp      2
        jp      nc,syntax_error
        push    af
        call    romc_need               ;(ROM C's)
        pop     af
        jp      fn_times
_primary_low:
        cp      $02
        jp      c,operand_missing
        jp      get_var_value           ;a variable (&02-&0D)
_primary_digit:
        sub     $0e
        ld      (fac),a
        xor     a
        ld      (fac+1),a
        jr      _primary_int1
_primary_byte:
        inc     hl
        ld      a,(hl)
        ld      (fac),a
        xor     a
        ld      (fac+1),a
        jr      _primary_int1
_primary_word:
        inc     hl
        ld      a,(hl)
        ld      (fac),a
        inc     hl
        ld      a,(hl)
        ld      (fac+1),a
_primary_int1:
        inc     hl
        ld      a,T_INT
        ld      (fac_t),a
        ret
_primary_real:
        inc     hl
        ld      de,fac
        ld      bc,5
        ldir
        ld      a,T_REAL
        ld      (fac_t),a
        ret
_primary_bracket:
        inc     hl
        call    eval
        jp      close_bracket
_primary_erl:
        inc     hl
        push    hl
        ld      hl,(err_line_num)
        call    fac_set_uint
        pop     hl
        ret
_primary_amp:
        jp      parse_amp

;;=operand missing or syntax
;A keyword or other character where an operand should be.
operand_missing_or_syntax:
        cp      $80
        jp      nc,operand_missing
        jp      syntax_error

;;========================================================================== the value stack
;;=push fac
;FAC onto the value stack (strings there are seen by the garbage collector). HL kept.
push_fac:
        push    hl
        ld      de,(vsp)
        ld      hl,VSTACK_END-6
        or      a
        sbc     hl,de
        jr      c,_push_fac_full
        ld      hl,fac_t
        ld      bc,6
        ldir
        ld      (vsp),de
        pop     hl
        ret
_push_fac_full:
        ld      a,E_COMPLEX
        jp      error

;;=pop arg
;The top of the value stack into ARG (arg_t, arg). HL and BC kept.
pop_arg:
        push    hl
        push    bc
        ld      hl,(vsp)
        ld      de,-6
        add     hl,de
        ld      (vsp),hl
        ld      de,arg_t
        ld      bc,6
        ldir
        pop     bc
        pop     hl
        ret

;;=drop vtop
;Drop the top of the value stack. HL kept.
drop_vtop:
        push    hl
        ld      hl,(vsp)
        ld      de,-6
        add     hl,de
        ld      (vsp),hl
        pop     hl
        ret

;;=vtop
;DE = the top entry of the value stack (its type byte).
vtop:
        push    hl
        ld      hl,(vsp)
        ld      de,-6
        add     hl,de
        ex      de,hl
        pop     hl
        ret

;;========================================================================== binary operators
;;=binary op
;A = the operator; the left value is on the value stack, the right in FAC.
binary_op:
        push    hl
        push    af
        call    pop_arg
        pop     af
        ld      c,a
        ld      a,(arg_t)
        cp      T_STR
        jr      z,_binop_str
        ld      a,(fac_t)
        cp      T_STR
        jp      z,type_mismatch
        ld      a,c
        sub     $ee
        add     a,a
        ld      e,a
        ld      d,0
        ld      hl,binop_table
        add     hl,de
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        jp      (hl)                    ;to the routine, with the text pointer on the stack
_binop_str:
        ld      a,(fac_t)
        cp      T_STR
        jp      nz,type_mismatch
        ld      a,c
        cp      $f4
        jp      z,str_concat            ;(pops HL itself)
        cp      $f4
        jp      nc,type_mismatch
        push    bc
        call    str_compare             ;A = -1, 0 or 1 (ARG against FAC)
        pop     bc
        jp      _binop_rel_result

binop_table:
        defw    op_gt,op_eq,op_ge,op_lt,op_ne,op_le,op_add,op_sub
        defw    op_mul,op_div,op_pow,op_idiv,op_and,op_mod,op_or,op_xor

;;=op add / op sub / op mul
op_add:
        call    both_int
        jr      nz,_op_add_real
        ld      hl,(arg)
        ld      de,(fac)
        or      a
        adc     hl,de
        jp      po,_op_int_ok
_op_add_real:
        call    both_real
        ld      hl,fac
        ld      de,arg
        call    REAL_ADDITION
        jr      _op_real_done
op_sub:
        call    both_int
        jr      nz,_op_sub_real
        ld      hl,(arg)
        ld      de,(fac)
        or      a
        sbc     hl,de
        jp      po,_op_int_ok
_op_sub_real:
        call    both_real
        ld      hl,fac
        ld      de,arg
        call    REAL_REVERSE_SUBTRACTION ;FAC = ARG - FAC
        jr      _op_real_done
op_mul:
        call    both_int
        jr      nz,_op_mul_real
        ld      hl,(arg)
        ld      de,(fac)
        call    int_mul                 ;C if it doesn't fit
        jr      nc,_op_int_ok
_op_mul_real:
        call    both_real
        ld      hl,fac
        ld      de,arg
        call    REAL_MULTIPLICATION
        jr      _op_real_done
_op_int_ok:
        ld      (fac),hl
        ld      a,T_INT
        ld      (fac_t),a
        pop     hl
        ret
_op_real_done:                          ;C = it fitted
        call    nc,overflow_warning
        pop     hl
        ret

;;=op div
op_div:
        call    both_real
        call    fac_is_zero
        jr      z,_op_div_zero
        ld      hl,arg
        ld      de,fac
        call    REAL_DIVISION
        call    arg_to_fac
        jr      _op_real_done
_op_div_zero:
        call    arg_to_fac
        ld      a,E_DIV0
        call    math_warning
        call    fac_max
        pop     hl
        ret

;;=op pow
op_pow:
        call    both_real
        ld      hl,arg
        ld      de,fac
        call    REAL_POWER
        push    af
        call    arg_to_fac
        pop     af
        jr      _op_real_done

;;=op idiv / op mod
op_idiv:
        call    both_to_int
        call    int_divmod              ;HL = ARG \ FAC, DE = ARG MOD FAC
        jr      _op_int_ok
op_mod:
        call    both_to_int
        call    int_divmod
        ex      de,hl
        jr      _op_int_ok

;;=op and / op or / op xor
op_and:
        call    both_to_int16
        ld      a,h
        and     d
        ld      h,a
        ld      a,l
        and     e
        ld      l,a
        jr      _op_int_ok
op_or:
        call    both_to_int16
        ld      a,h
        or      d
        ld      h,a
        ld      a,l
        or      e
        ld      l,a
        jr      _op_int_ok
op_xor:
        call    both_to_int16
        ld      a,h
        xor     d
        ld      h,a
        ld      a,l
        xor     e
        ld      l,a
        jr      _op_int_ok

;;=the comparisons
op_gt:  ld      c,%001                  ;true when the sign of ARG-FAC is: bit 0 +, bit 1 0, bit 2 -
        jr      _op_rel
op_eq:  ld      c,%010
        jr      _op_rel
op_ge:  ld      c,%011
        jr      _op_rel
op_lt:  ld      c,%100
        jr      _op_rel
op_ne:  ld      c,%101
        jr      _op_rel
op_le:  ld      c,%110
_op_rel:
        push    bc
        call    num_compare             ;A = -1, 0, 1
        pop     bc
        jr      _op_rel_test
_binop_rel_result:                      ;(strings) A = the comparison, the operator still in C
        push    af
        ld      a,c
        sub     $ee
        ld      e,a
        ld      d,0
        ld      hl,rel_bits
        add     hl,de
        ld      c,(hl)
        pop     af
_op_rel_test:                           ;A = -1/0/1, C = the bits for true
        ld      b,%010
        or      a
        jr      z,_op_rel_bit
        ld      b,%001
        jp      p,_op_rel_bit
        ld      b,%100
_op_rel_bit:
        ld      a,b
        and     c
        ld      hl,0
        jp      z,_op_int_ok
        dec     hl                      ;true is -1
        jp      _op_int_ok
rel_bits:
        defb    %001,%010,%011,%100,%101,%110

;;=num compare
;A = the sign of ARG - FAC (numbers).
num_compare:
        call    both_int
        jr      nz,_num_compare_real
        ld      hl,(arg)
        ld      de,(fac)
        ld      a,h
        xor     d
        jp      p,_num_compare_same
        ld      a,h                     ;different signs: ARG's sign decides
        or      a
        ld      a,1
        ret     p
        neg
        ret
_num_compare_same:
        or      a
        sbc     hl,de
        ld      a,0
        ret     z
        ld      a,1
        ret     nc
        neg
        ret
_num_compare_real:
        call    both_real
        ld      hl,arg
        ld      de,fac
        jp      REAL_COMPARISON

;;========================================================================== conversions
;;=both int
;Z if ARG and FAC are both integers.
both_int:
        ld      a,(arg_t)
        ld      hl,fac_t
        and     (hl)
        cp      T_INT
        ret

;;=both real
;ARG and FAC both as reals.
both_real:
        call    fac_to_real
;;=arg to real
arg_to_real:
        ld      a,(arg_t)
        cp      T_REAL
        ret     z
        ld      a,T_REAL
        ld      (arg_t),a
        ld      hl,(arg)
        ld      de,arg
        jp      int_to_real

;;=fac to real
;FAC as a real (a number). All registers but AF kept.
fac_to_real:
        ld      a,(fac_t)
        cp      T_REAL
        ret     z
        cp      T_INT
        jp      nz,type_mismatch
        push    bc
        push    de
        push    hl
        ld      a,T_REAL
        ld      (fac_t),a
        ld      hl,(fac)
        ld      de,fac
        call    int_to_real
        pop     hl
        pop     de
        pop     bc
        ret

;;=int to real
;HL = a signed integer: the real at DE.
int_to_real:
        ld      a,h
        bit     7,a
        jr      z,_int_to_real_pos
        xor     a
        sub     l
        ld      l,a
        sbc     a,a
        sub     h
        ld      h,a
        ld      a,$80
        jp      INTEGER_TO_REAL
_int_to_real_pos:
        xor     a
        jp      INTEGER_TO_REAL

;;=fac to int
;FAC as an integer (-32768..32767, rounded; Overflow if not). Exit: HL = it. DE, BC kept.
fac_to_int:
        ld      a,(fac_t)
        cp      T_INT
        jr      z,_fac_to_int_have
        cp      T_REAL
        jp      nz,type_mismatch
        push    bc
        push    de
        ld      hl,fac
        call    REAL_TO_INTEGER         ;HL = size, A bit 7 = sign, C = fitted 16 bits
        jp      nc,overflow
        bit     7,a
        jr      z,_fac_to_int_pos
        ld      a,h                     ;up to 32768
        cp      $80
        jr      c,_fac_to_int_neg
        jp      nz,overflow
        ld      a,l
        or      a
        jp      nz,overflow
_fac_to_int_neg:
        xor     a
        sub     l
        ld      l,a
        sbc     a,a
        sub     h
        ld      h,a
        jr      _fac_to_int_set
_fac_to_int_pos:
        bit     7,h
        jp      nz,overflow
_fac_to_int_set:
        pop     de
        pop     bc
fac_set_int:
        ld      (fac),hl
        ld      a,T_INT
        ld      (fac_t),a
        ret
_fac_to_int_have:
        ld      hl,(fac)
        ret

;;=fac to int16
;FAC as 16 bits (-32768..65535 allowed, as AND/OR/POKE take). HL = it.
fac_to_int16:
        ld      a,(fac_t)
        cp      T_INT
        jr      z,_fac_to_int_have
        cp      T_REAL
        jp      nz,type_mismatch
        push    bc
        push    de
        ld      hl,fac
        call    REAL_TO_INTEGER
        jp      nc,overflow
        bit     7,a
        jr      z,_fac_to_int_set       ;0..65535 as it is
        jr      _fac_to_int_neg

;;=fac set uint
;FAC = HL (0..65535): an integer if it fits, else a real.
fac_set_uint:
        bit     7,h
        jr      z,fac_set_int
        ld      a,T_REAL
        ld      (fac_t),a
        xor     a
        ld      de,fac
        jp      INTEGER_TO_REAL

;;=both to int
;ARG and FAC as integers: HL = ARG, DE = FAC.
both_to_int:
        call    fac_to_int
        push    hl
        call    arg_to_fac
        call    fac_to_int
        pop     de
        ret
;;=both to int16
both_to_int16:
        call    fac_to_int16
        push    hl
        call    arg_to_fac
        call    fac_to_int16
        pop     de
        ret

;;=arg to fac
arg_to_fac:
        push    bc
        push    de
        push    hl
        ld      hl,arg_t
        ld      de,fac_t
        ld      bc,6
        ldir
        pop     hl
        pop     de
        pop     bc
        ret

;;=fac is zero
;Z if FAC (a number) is 0.
fac_is_zero:
        ld      a,(fac_t)
        cp      T_INT
        jr      nz,_fac_is_zero_real
        ld      a,(fac)
        push    hl
        ld      hl,fac+1
        or      (hl)
        pop     hl
        ret
_fac_is_zero_real:
        ld      a,(fac+4)
        or      a
        ret

;;=fac negate
;FAC = -FAC (a number). -32768 becomes the real 32768.
fac_negate:
        ld      a,(fac_t)
        cp      T_INT
        jr      nz,_fac_negate_real
        push    hl
        ld      hl,(fac)
        ld      a,h
        cp      $80
        jr      nz,_fac_negate_int
        ld      a,l
        or      a
        jr      nz,_fac_negate_int
        call    fac_to_real
        pop     hl
        jr      _fac_negate_real
_fac_negate_int:
        xor     a
        sub     l
        ld      l,a
        sbc     a,a
        sub     h
        ld      h,a
        ld      (fac),hl
        pop     hl
        ret
_fac_negate_real:
        cp      T_REAL
        jp      nz,type_mismatch
        ld      a,(fac+4)
        or      a
        ret     z                       ;(-0 is 0)
        ld      a,(fac+3)
        xor     $80
        ld      (fac+3),a
        ret

;;=need number
;Type mismatch unless FAC is a number.
need_number:
        ld      a,(fac_t)
        cp      T_STR
        ret     nz
        jp      type_mismatch

;;=overflow warning
overflow_warning:
        ld      a,E_OVERFLOW
        call    math_warning
        jp      fac_max

;;========================================================================== integer arithmetic
;;=int mul
;HL = HL * DE (signed). C if the result doesn't fit in 16 bits.
int_mul:
        ld      a,h
        xor     d
        push    af                      ;the result's sign
        bit     7,h
        call    nz,neg_hl
        ex      de,hl
        bit     7,h
        call    nz,neg_hl
        ld      b,h                     ;BC = one, DE = the other (both 0..32768)
        ld      c,l
        ld      hl,0
        ld      a,16
_int_mul_loop:
        add     hl,hl
        jr      c,_int_mul_over
        ex      de,hl
        add     hl,hl
        ex      de,hl
        jr      nc,_int_mul_next
        add     hl,bc
        jr      c,_int_mul_over
_int_mul_next:
        dec     a
        jr      nz,_int_mul_loop
        pop     af
        jp      m,_int_mul_neg
        bit     7,h
        scf
        ret     nz
        or      a
        ret
_int_mul_neg:
        ld      a,h                     ;up to 32768
        cp      $80
        jr      c,_int_mul_negate
        scf
        ret     nz
        ld      a,l
        or      a
        scf
        ret     nz
_int_mul_negate:
        call    neg_hl
        or      a
        ret
_int_mul_over:
        pop     af
        scf
        ret

;;=neg hl
neg_hl:
        xor     a
        sub     l
        ld      l,a
        sbc     a,a
        sub     h
        ld      h,a
        ret

;;=int divmod
;HL = HL \ DE, DE = HL MOD DE (signed; the remainder has the dividend's sign).
;Division by zero is an error.
int_divmod:
        ld      a,d
        or      e
        jr      nz,_int_divmod_ok
        ld      a,E_DIV0
        jp      error
_int_divmod_ok:
        ld      a,h
        push    af                      ;the dividend's sign (for the remainder)
        xor     d
        push    af                      ;the quotient's sign
        bit     7,h
        call    nz,neg_hl
        ex      de,hl
        bit     7,h
        call    nz,neg_hl
        ex      de,hl
        call    udivmod                 ;HL = HL / DE, DE = remainder
        pop     af
        or      a
        call    m,neg_hl
        pop     af
        or      a
        ret     p
        ex      de,hl
        call    neg_hl
        ex      de,hl
        bit     7,h                     ;-32768 \ -1 doesn't fit
        ret     z
        ld      a,h
        and     l
        inc     a
        ret     nz
        ret

;;=udivmod
;HL = HL / DE, DE = HL MOD DE (unsigned, DE not 0).
udivmod:
        ld      b,h
        ld      c,l                     ;BC = dividend
        ld      hl,0                    ;HL = remainder
        ld      a,16
_udiv_loop:
        sla     c
        rl      b
        adc     hl,hl
        or      a
        sbc     hl,de
        jr      nc,_udiv_fits
        add     hl,de
        jr      _udiv_next
_udiv_fits:
        inc     c
_udiv_next:
        dec     a
        jr      nz,_udiv_loop
        ex      de,hl
        ld      h,b
        ld      l,c
        ret

;;========================================================================== typed evaluation
;;=eval num
;A number: FAC.
eval_num:
        call    eval
        jp      need_number

;;=eval real
eval_real:
        call    eval
        jp      fac_to_real

;;=eval int
;HL = an integer (-32768..32767); the text pointer is kept in DE... no: on exit DE = the
;integer and HL the text pointer.
eval_int:
        call    eval
        push    hl
        call    fac_to_int
        ex      de,hl
        pop     hl
        ret

;;=eval int16
;DE = a 16-bit value (-32768..65535), HL the text pointer.
eval_int16:
        call    eval
        push    hl
        call    fac_to_int16
        ex      de,hl
        pop     hl
        ret

;;=eval byte
;A = an integer 0..255 (Improper argument if not). DE = it too.
eval_byte:
        call    eval_int
        ld      a,d
        or      a
        jp      nz,improper
        ld      a,e
        ret

;;=eval str
;A string: FAC.
eval_str:
        call    eval
        ld      a,(fac_t)
        cp      T_STR
        ret     z
        jp      type_mismatch

;;=opt stream
;An optional "#n" and the comma after it: A = n (0 if there's none).
opt_stream:
        call    skipsp
        cp      '#'
        ld      a,0
        ret     nz
        call    eval_stream
        push    af
        call    skipsp
        cp      ','
        call    z,nextc
        pop     af
        ret

;;=eval stream
;An optional "#n" at HL: A = the stream (0 if none). Improper unless 0-9.
eval_stream:
        call    skipsp
        cp      '#'
        ld      a,0
        ret     nz
        call    nextc
        call    eval_byte
        cp      10
        jp      nc,improper
        ret
