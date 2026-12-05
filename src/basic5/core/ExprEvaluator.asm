;; ExprEvaluator.asm - in ROM A (the core) only
;;<< EXPRESSION EVALUATION
;;< Includes prefix operators and various lookup tables (operators, system vars etc.)
;;=====================================
;;EVAL EXPRESSIONS
;;====================================================
;;eval expr as byte or error
;; returns value in A
eval_expr_as_byte_or_error:  ; 1.1: &CEB8
        call    eval_expr_as_int  ;get number
        push    af

;;=error if D non zero
error_if_D_non_zero:  ; 1.1: &CEBC
        ld      a,d
        or      a
        jr      nz,raise_improper_argument_error_C;Error: Improper argument

;; it's lower than 256 return number
        pop     af
        ld      a,e
        ret

;;=============================================
;;eval expr as int less than 256
eval_expr_as_int_less_than_256:  ; 1.1: &CEC3
        call    eval_expr_as_int  ;get number
        push    af
        ld      a,d
        or      e
        jr      nz,error_if_D_non_zero;(-$0f)

;;+raise improper argument error
raise_improper_argument_error_C:  ; 1.1: &CECB
        jp      Error_Improper_Argument;Error: Improper Argument

;;=======================================
;;eval expr as positive int or error
;(0-32676)
eval_expr_as_positive_int_or_error:  ; 1.1: &CECE
        call    eval_expr_as_int  ;get number
        push    af
        ld      a,d
        rla
        jr      c,raise_improper_argument_error_C;(-$0b)
        pop     af
        ret

;;========================================
;;eval expr as int
eval_expr_as_int:  ; 1.1: &CED8
        call    eval_expression
        push    af
        ex      de,hl
        call    function_CINT
        ex      de,hl
        pop     af
        ret

;;========================================
;;eval expr as string
eval_expr_as_string:  ; 1.1: &CEE3
        call    eval_expression
        call    is_accumulator_a_string
        jr      nz,_eval_expr_as_uint_1;(+$0d)
        push    hl
        ld      hl,(accumulator)
        call    prob_copy_string_to_strings_area
        ex      de,hl
        pop     hl
        ret

;;========================================
;;eval expr as uint
eval_expr_as_uint:  ; 1.1: &CEF5
        call    eval_expression
_eval_expr_as_uint_1:  ; 1.1: &CEF8
        push    af
        push    bc
        push    hl
        call    function_UNT
        ex      de,hl
        pop     hl
        pop     bc
        pop     af
        ret

;;===========================================
;;eval expr as string and get length
eval_expr_as_string_and_get_length:  ; 1.1: &CF03
        call    eval_expression
        jp      get_accumulator_string_length

;;===========================================
;;eval expr and error if not string
eval_expr_and_error_if_not_string:  ; 1.1: &CF09
        call    eval_expression
        jp      error_if_accumulator_is_not_a_string

;;===========================================
;;eval line number range params
;Params for LIST and DELETE: [first][,|-][last]
eval_line_number_range_params:  ; 1.1: &CF0F
        ld      bc,$0001          ;Default values
        ld      de,$ffff          ;##LIT##;WARNING: Code area used as literal
        call    next_token_if_prev_is_comma
        call    nc,is_next_02
        ret     c

        cp      $23               ;"#"
        ret     z

        cp      $f5               ;"-"
        jr      z,get_range_end   ;(+$0a)

        call    eval_line_number_or_error
        ld      b,d
        ld      c,e
        ret     z

        call    next_token_if_prev_is_comma
        ret     c

;;=get range end
get_range_end:  ; 1.1: &CF2D
        call    next_token_if_equals_inline_data_byte
        defb $f5                  ;Inline token to test "-"
        ld      de,$ffff          ;##LIT##;WARNING: Code area used as literal
        ret     z

        call    next_token_if_prev_is_comma
        ret     c

        call    eval_line_number_or_error
        call    nz,next_token_if_prev_is_comma
        ex      de,hl
        call    compare_HL_BC     ;HL=BC?
        jp      c,Error_Improper_Argument;Error: Improper Argument
        ex      de,hl
        ret

;;===============================================
;;eval line number or error
;If data is a line pointer returns the line number of the line it points to.
eval_line_number_or_error:  ; 1.1: &CF48
        ld      a,(hl)
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        cp      $1e               ;16-bit line number
        jr      z,_eval_line_number_or_error_18;(+$0e)

        cp      $1d               ;16-bit line address pointer
        jp      nz,Error_Syntax_Error;Error: Syntax Error
        push    hl
        ex      de,hl             ;fetch line number from line address pointer
        inc     hl
        inc     hl
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        pop     hl

_eval_line_number_or_error_18:  ; 1.1: &CF5F
        jp      get_next_token_skipping_space;get next token skipping space

;; EXPRESSION EVALUATOR
;;==================================
;; eval expression
;; This gets called to evaluate an expression after a statement or function
;; but will also be called recursively for sub-expressions,
;; eg. after an open bracket or by a function call within the expression
;; HL = ptr to first token

eval_expression:  ; 1.1: &CF62
        push    bc
        ld      b,$00             ;B=operator precedence
        call    do_eval_expression
        pop     bc
        dec     hl
        jp      get_next_token_skipping_space;return with the next token after the expression
                                  ; or sub expression

;;=do eval expression
do_eval_expression:  ; 1.1: &CF6D
        dec     hl
_do_eval_expression_1:  ; 1.1: &CF6E
        push    bc
        call    eval_sub_expression;process tokenised line
        push    hl

;;=infix operator or done
;If next token is an infix operator then expression continues,
;otherwise end of expression so return
infix_operator_or_done:  ; 1.1: &CF73
        pop     hl                ;look for possible infix operator
        pop     bc
        ld      a,(hl)
        cp      $ee
        ret     c

        cp      $fe
        ret     nc                ;continue if token >= $ee and < $fe (infix operators)

; infix operators

;comparison
; ee: >
; ef: =
; f0: >= =>
; f1: <
; f2: <>
; f3: <= =<

;maths and logic
; f4: +
; f5: -
; f6: *
; f7: /
; f8: ^
; f9: \ integer division
; fa: AND
; fb: MOD
; fc: OR
; fd: XOR

;;infix operators
        cp      $f4               ;"+" token
        jr      c,comparison_infix_operator;(+$45) tokens $ee to $f3
        call    z,is_accumulator_a_string;If "+" then is operand a string?
        jr      nz,maths_and_logic_infix_operators;(+$12)

;accumulator is a string and operator is addition.
        push    bc
        push    hl
        ld      hl,(accumulator)
        ex      (sp),hl
        call    eval_sub_expression;process tokenised line
        call    error_if_accumulator_is_not_a_string
        ex      (sp),hl
        call    concat_two_strings
        jr      infix_operator_or_done;(-$24)

;;=maths and logic infix operators
;; handle tokens f4 to fd
maths_and_logic_infix_operators:  ; 1.1: &CF97
        ld      a,(hl)
        sub     $f4               ;Table address = table start + ((token - $f4) * 3)
        ld      e,a               ;E = A * 3
        add     a,a
        add     a,e               ;use A as index into table at $cfed
        add     a,infix_maths_table and $ff;$ed
        ld      e,a
        adc     a,infix_maths_table >> 8;$cf
        sub     e
        ld      d,a
        ex      de,hl             ;HL=table item addr
        ld      a,b               ;Precedence of previous operator
        cp      (hl)              ;Compare with value in table
        ex      de,hl
        ret     nc                ;Return if new operator is lower precedence

        push    bc
;;=dispatch infix operator
;;DE = ptr to address of table entry
dispatch_infix_operator:  ; 1.1: &CFAA
        call    probably_push_accumulator_on_execution_stack
        push    de
        push    bc
        ld      a,(de)            ;Read or restore previous operator precedence value?
        ld      b,a
        call    _do_eval_expression_1;eval expression after operator
        pop     bc
        ex      (sp),hl
        inc     hl
        ld      a,(hl)            ;Read code address from table...
        inc     hl
        ld      h,(hl)
        ld      l,a
        ex      de,hl             ;...into DE
        ld      a,c
        call    probably_remove_A_bytes_off_execution_stack_and_get_address
        call    JP_DE             ;JP (DE) call infix eval routine
        jr      infix_operator_or_done;(-$52)

;;=comparison infix operator
; tokens ee to f3
comparison_infix_operator:  ; 1.1: &CFC5
        ld      a,b               ;Precedence
        cp      $0a
        ret     nc                ;Return if previous operator is higher

        push    bc
        ld      a,(hl)            ;Operator
        sub     $ed               ;Calc precedence?
        ld      b,a               ;Predence
        call    is_accumulator_a_string;check operand type
        ld      de,infix_comparison_table
        jr      nz,dispatch_infix_operator;(-$2c) do comparison for non strings

        push    hl                ;otherwise it's a string comparison
        ld      hl,(accumulator)
        ex      (sp),hl
        push    bc
        ld      b,$0a             ;Precedence
        call    _do_eval_expression_1;eval expression after operator
        pop     bc
        ex      (sp),hl
        push    bc
        call    probably_string_comparison;string compare???
        pop     bc
        call    process_comparison_result
        jr      infix_operator_or_done;(-$7a)

;;=======================================
;Maths infix operator table format:
;byte=operator precedence? (higher values take higher priority)
;word=code address or evaluation routine

;;infix maths table
infix_maths_table:  ; 1.1: &CFED
        defb $0c
        defw infix_plus_          ; + ##LABEL##
        defb $0c
        defw infix_minus_         ; - ##LABEL##
        defb $12
        defw infix_multiply_      ; * ##LABEL##
        defb $12
        defw infix_divide_        ; / ##LABEL##
        defb $16
        defw infix_power_         ; ^ ##LABEL##
        defb $10
        defw infix_integer_division; \ integer division ##LABEL##
        defb $06
        defw infix_AND            ; AND ##LABEL##
        defb $0e
        defw infix_MOD            ; MOD ##LABEL##
        defb $04
        defw infix_OR             ;OR ##LABEL##
        defb $02
        defw infix_XOR            ;XOR ##LABEL##

;;=infix comparison table
infix_comparison_table:  ; 1.1: &D00B
        defb $0a
        defw eval_comparison_infix; ##LABEL##

;;=eval comparison infix
; ee: >
; ef: =
; f0: >= =>
; f1: <
; f2: <>
; f3: <= =<
eval_comparison_infix:  ; 1.1: &D00E
        push bc
        call infix_comparisons_plural
        pop bc

;;= process comparison result
;called after we've done a comparison operator. Presumably converts the result
;into a boolean value?
process_comparison_result:  ; 1.1: &D013
        add     a,$01
        adc     a,a
        and     b
        add     a,$ff
        sbc     a,a
        jp      store_sign_extended_byte_in_A_in_accumulator

;;=======================================
;; PREFIX OPERATORS
;;=======================================================================
;; prefix minus -
prefix_minus_:  ; 1.1: &D01D
        ld      b,$14             ;Operator precedence
        call    do_eval_expression
        push    hl
        call    negate_accumulator
        pop     hl
        ret

;;=======================================================================
;; prefix NOT

prefix_NOT:  ; 1.1: &D028
        ld      b,$08             ;Operator precedence
        call    do_eval_expression
        push    hl
        call    bitwise_complementinvert
        pop     hl
        ret

;;=========================================
;; EVAL A TOKENISED EXPRESSION
;;==========================================================================
;; eval sub expression
;; evaluate a sub-expression. Doesn't evaluate infix operators

eval_sub_expression:  ; 1.1: &D033
        call    get_next_token_skipping_space;get next token skipping space
;;+-----------
;;prefix plus
;if we have + as a prefix operator we don't need to do anything!

prefix_plus:  ; 1.1: &D036
        jr      z,raise_missing_operand;(+$1d)
        cp      $0e
        jr      c,eval_variable_references
        cp      $20               ;(space)
        jr      c,eval_constants
        cp      $22               ;(double quote)
        jp      z,get_quoted_string

        cp      $ff               ;keyword with $ff prefix?
        jp      z,eval_functions_with_ff_prefix

        push    hl
        ld      hl,prefix_token_table
        call    get_address_from_table
        ex      (sp),hl
        jp      get_next_token_skipping_space;get next token skipping space
                                  ; (Function will be returned to with a token in A)

;;+---------------------------------------------------------------------------
;;raise missing operand
raise_missing_operand:  ; 1.1: &D055
        call    byte_following_call_is_error_code
        defb $16                  ; Error: Operand Missing

;;===========================================================================
;; prefix token table
prefix_token_table:  ; 1.1: &D059

;(call this entry if token not found)
        defb $08
        defw raise_syntax_error   ; Error: Syntax Error ##LABEL##

        defb $f5                  ; -
        defw prefix_minus_        ;##LABEL##
        defb $f4                  ; +
        defw prefix_plus          ;##LABEL##
        defb $28                  ; (
        defw prefix_open_bracket_ ;##LABEL##
        defb $fe                  ; NOT
        defw prefix_NOT           ;##LABEL##
        defb $e3                  ; ERL
        defw prefix_ERL           ;##LABEL##
        defb $e4                  ; FN
        defw prefix_FN            ;##LABEL##
        defb $ac                  ; MID$
        defw prefix_MID           ;##LABEL##
        defb $40                  ; @
        defw prefix_at_operator_  ;##LABEL##

;;===========================================================================
;; eval variable references
;eval tokens $00 to $0d
;These tokens are for variables. Tokens $00 (end of line) and $01 (end of statement)
;have already been preocessed.
;Tokens:
;&02: integer variable definition with % suffix
;&03: string variable definition with $ suffix
;&04: real variable definition with % suffix
;&05: ??
;&06: ??
;&07: ??
;&08: ??
;&09: ??
;&0a: ??
;&0b: integer variable definition (no suffix)
;&0c: string variable definition (no suffix)
;&0d: real variable definition (no suffix)
;Unknown stuff probably includes DEF FNs and DIMs

eval_variable_references:  ; 1.1: &D074
        call    parse_and_find_var
        jr      nc,undeclared_variable;(+$0b) Variable not declared/no value set yet
        cp      $03               ;String
        jr      z,eval_string_variable_reference;(+$0f)
        push    hl
        ex      de,hl
        call    copy_atHL_to_accumulator_type_A
        pop     hl
        ret

;;=undeclared variable
;undeclared/no value set so return zero or empty string
undeclared_variable:  ; 1.1: &D084
        cp      $03
        jp      nz,zero_accumulator
        ld      de,empty_string   ;Pointer to an empty string

;;=eval string variable reference
eval_string_variable_reference:  ; 1.1: &D08C
        ld      (accumulator),de
        ret

;;=empty string
empty_string:  ; 1.1: &D091
        defb $00

;;===========================================================================
;;eval constants
;; eval tokens $0e to $1f
;; Raw token|After sub $0e|Meaning
;; $0e..$17? $00-$0a       Constants 0-10
;; $18       $0b:          Byte constant following token
;; $19       $0c:          Word constant following token = decimal constant
;; $1a       $0d:          Word constant following token = binary constant (&X prefix)
;; $1b       $0e:          Word constant following token = hex constant (&H or & prefix)
;; $1c       $0f:          UINT at (token + 3)?? = BASIC program line pointer
;; $1d       $10:          UINT constant following token = BASIC line number
;; $1e       $11:          REAL cinstant following token

eval_constants:  ; 1.1: &D092
        sub     $0e
        ld      e,a
        ld      d,$00
        cp      $0a               ;Constant 0-10
        jr      c,eval_DE_as_number_constant

        inc     hl
        ld      e,(hl)
        cp      $0b               ;Token $18: Byte following token
        jr      z,eval_DE_as_number_constant

        inc     hl
        ld      d,(hl)
        cp      $0f               ;Tokens $19, $1a, $1b. Word following token. Values 0c, 0d, 0e
        jr      c,eval_DE_as_number_constant;(+$0f)
        cp      $11               ;Tokens $1c, $1d. Extended. Values 0f, 10h
        jr      c,eval_number_constant_extended;(+$12)
        jr      nz,raise_syntax_error;; Error: Syntax Error. Values <> 11h (shouldn't be here!)
        dec     hl                ;Token $1e, Value 11h
        ld      a,$05             ;REAL
        call    copy_atHL_to_accumulator_type_A
        dec     hl
        jr      eval_number_done  ;(+$18)

;;===========================================================================
;; eval DE as number constant
;; DE=value

eval_DE_as_number_constant:  ; 1.1: &D0B6
        ex      de,hl
        call    store_HL_in_accumulator_as_INT
        ex      de,hl
        jr      eval_number_done  ;(+$11)

;;+---------------------------------------------------------------------------
;;eval number constant extended
;DE=value stored after token
eval_number_constant_extended:  ; 1.1: &D0BD
        push    hl
        cp      $0f
        jr      nz,eval_DE_as_UINT;(+$07)

        inc     de                ;Token $1c value $0f
        ex      de,hl
        inc     hl
        inc     hl
        ld      e,(hl)            ;Read word at (token + 3)??
        inc     hl
        ld      d,(hl)

;;=eval DE as UINT
eval_DE_as_UINT:  ; 1.1: &D0C9
        ex      de,hl
        call    set_accumulator_as_REAL_from_unsigned_INT
        pop     hl

;;=eval number done
eval_number_done:  ; 1.1: &D0CE
        jp      get_next_token_skipping_space;get next token skipping space

;;=======================================================================
;; prefix open bracket (
prefix_open_bracket_:  ; 1.1: &D0D1
        call    eval_expression
        jp      next_token_if_close_bracket;check for close bracket

;;======================================================================
;; raise syntax error
raise_syntax_error:  ; 1.1: &D0D7
        jp      Error_Syntax_Error;Error: Syntax Error

;;======================================================================
;; eval functions with $ff prefix

eval_functions_with_ff_prefix:  ; 1.1: &D0DA
        inc     hl
        ld      c,(hl)            ;; get function token
        call    get_next_token_skipping_space;get next token skipping space

;; A = keyword id
        ld      a,c
        cp      $40
        jr      c,eval_function_which_arent_system_variables;(+$05)
        cp      $4a               ;****Change this value if extending the table.
        jp      c,eval_system_variables

;;-------------------------------------------------------------------------
;;=eval function which arent system variables
;; value < $40 or => $4a
eval_function_which_arent_system_variables:  ; 1.1: &D0E9
        call    next_token_if_open_bracket;function so we need opening bracket

;Convert token to index into table.
;Function tokens are $71 - $7f (complex parameter functions) and
;$00 - $1d (single simple parameter functions)
;This code converts them to a zero based index into the function look up table.
        ld      a,c
        add     a,a               ;Doubling A gives us values <initial> - $fe and $00 - <final>
        add     a,simple_function_table - function_table;<function_table>
;d0ee c61e      add     a,$1e    ;(Original) This value is twice the number of entries in the
                                  ;complex parameter function part of the table (tokens $71 - $7f)
                                  ;Adding it to A gives us our zero based index.
        ld      c,a

;; $00-$1d -> $1e->$58
;; $71-$7f -> $00->$1c
;; $40-$49 -> $9e->$b0

        cp    function_MIN - function_table - 1;;WARNING: Code area used as literal
;d0f1 fe59      cp      $59             ;(Original) Number of bytes in total function table plus 1
        jr      nc,raise_syntax_error;Error: Syntax Error
        cp      simple_function_table - function_table - 1
;d0f5 fe1d      cp      $1d              ;(Original) Number of bytes in complex parameter function table + 1
;For these functions we'll make them process their own parameters.
;Presumably for functions which don't take a single, simple, parameter.
;(Contrast with next code section). Tokens $71 - $7f
        jr      c,jp_to_routine_in_function_table;(+$09)

;; $ff prefix, then $00-$1d
;For these functions we'll eval the parameter beforehand and save it some work.
;These are, presumably, functions which take a single, simple, parameter.
;(Contrast with JR immediately above). Tokens $00 - $1d
        call    prefix_open_bracket_
        push    hl
        call    jp_to_routine_in_function_table
        pop     hl
        ret

;;==========================================================================
;;jp to routine in function table
;; $ff prefix, then $71 to $7f

jp_to_routine_in_function_table:  ; 1.1: &D102
        ld      de,function_table ;functions
;;= jp to routine in table
;; DE=table
;; C=offset
jp_to_routine_in_table:  ; 1.1: &D105
        push    hl
        ex      de,hl
        ld      b,$00
        add     hl,bc
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ex      (sp),hl           ;Routine address on stack
        ret

;;==========================================================================
;;eval system variables
;; keywords: $ff and $40 to $49
;
;; A = keyword index ($40-$49)

eval_system_variables:  ; 1.1: &D110
        add     a,a               ;; $40->$80, $41->$82...
        ld      c,a

;; A = keyword index
;; C = offset in table
        ld      de,system_variables_table - $80;d117-$80
        jr      jp_to_routine_in_table

;;+------------------------------------------------------------
;; system variables table
system_variables_table:  ; 1.1: &D117

        defw variable_EOF         ; EOF  ##LABEL##
        defw variable_ERR         ; ERR  ##LABEL##
        defw variable_HIMEM       ; HIMEM  ##LABEL##
        defw variable_INKEY       ; INKEY$  ##LABEL##
        defw variable_PI          ; PI  ##LABEL##
        defw variable_RND         ; RND  ##LABEL##
        defw variable_TIME        ; TIME  ##LABEL##
        defw variable_XPOS        ; XPOS  ##LABEL##
        defw variable_YPOS        ; YPOS  ##LABEL##
        defw variable_DERR        ; DERR  ##LABEL##
