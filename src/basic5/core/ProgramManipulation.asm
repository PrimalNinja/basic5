;; ProgramManipulation.asm - in ROM A (the core) only
;;<< PROGRAM EDITING AND MANIPULATION
;;< DELETE, RENUM, DATA, REM, ', ELSE and
;;< a bunch of related utility stuff
;;=====================================================
;;poss clear program area
poss_clear_program_area:  ; 1.1: &E761
        ld      hl,(address_of_end_of_ROM_lower_reserved_are)
        ld      bc,$0003          ;BASIC5: the 0 before the first line and the end marker, in the second 64K
        call    bank_zero
        call    buffers_forget
        ld      (address_after_end_of_program),hl
        jp      _convert_all_line_addresses_to_line_numbers_11;(+$11)

;;=convert all line addresses to line numbers
;Scoots over every line to convert the line numbers to line addresses
eval_and_convert_line_number_to_line_address:  ; 1.1: &E827
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        cp      $1d               ;16-bit line address pointer
        jr      z,_eval_and_convert_line_number_to_line_address_31;(+$2a) already a pointer so skip to end
        cp      $1e               ;16-bit line number
        jp      nz,Error_Syntax_Error;Error: Syntax Error

        push    hl
        call    find_address_of_line_or_error;BASIC5: search from the first line
        dec     hl
        ex      de,hl
        pop     hl
        dec     hl
        dec     hl

                                  ;write line address and suitable token
        ld      a,$1d             ;16-bit line address pointer
        ld      (line_address_vs_line_number_flag),a
        ld      (hl),a
        call    prog_wt           ;BASIC5: and into the program
        inc     hl
        ld      (hl),e
        call    prog_wt
        inc     hl
        ld      (hl),d
        call    prog_wt

_eval_and_convert_line_number_to_line_address_31:  ; 1.1: &E859
        jp      get_next_token_skipping_space;get next token skipping space

;;==================================
;;find address of line or error
find_address_of_line_or_error:  ; 1.1: &E85C
        call    find_address_of_line
        ret     c

        call    byte_following_call_is_error_code
        defb $08                  ;Inline error code: "Line does not exist"

;;====================================
;;find address of line
;;BC=line number
find_address_of_line:  ; 1.1: &E864
        ld      hl,(address_of_end_of_ROM_lower_reserved_are)
        inc     hl
;;=find address of line from current
;Scan forward starting at current
find_address_of_line_from_current:  ; 1.1: &E868
        push    de                ;BASIC5: HL is a program address: read the line in the second 64K
        call    bank_peekw
        ld      b,d
        ld      c,e               ;BC = the line's length
        pop     de
        ld      a,b
        or      c
        ret     z

        push    hl
        inc     hl
        inc     hl
        push    de
        call    bank_peekw        ;DE = its line number
        pop     hl                ;HL = the line number wanted
        call    compare_HL_DE     ;HL=DE?
        ex      de,hl
        pop     hl
        ccf
        ret     nc

        ret     z

        add     hl,bc
        jr      find_address_of_line_from_current;(-$1a)

;;======================================
;;find first line at or after line number
;;BC=line number
skip_to_ELSE_statement:  ; 1.1: &E95B
        ld      b,$00
        dec     hl
_skip_to_else_statement_2:  ; 1.1: &E95E
        inc     b                 ;Inc nesting depth
_skip_to_else_statement_3:  ; 1.1: &E95F
        call    skip_next_tokenised_item
_skip_to_else_statement_4:  ; 1.1: &E962
        cp      $a1               ;IF token
        jr      z,_skip_to_else_statement_2;(-$08) - inc nesting depth
        cp      $02               ;end of statement
        jr      nc,_skip_to_else_statement_3;(-$0b)
        or      a
        ret     z                 ;end of line - done

        call    skip_next_tokenised_item
        cp      $97               ;ELSE token
        jr      nz,_skip_to_else_statement_4;(-$11)
        djnz    _skip_to_else_statement_3;(-$16) dec nesting depth and loop if non zero
        call    get_next_token_skipping_space;get next token skipping space
        inc     b
        ret

;;=skip over batched braces
skip_over_batched_braces:  ; 1.1: &E97A
        ld      a,(hl)
        cp      $5b               ;'['
        jr      z,_skip_over_batched_braces_5;(+$03)
        cp      $28               ;'('
        ret     nz

_skip_over_batched_braces_5:  ; 1.1: &E982
        ld      b,$00
_skip_over_batched_braces_6:  ; 1.1: &E984
        inc     b
_skip_over_batched_braces_7:  ; 1.1: &E985
        call    skip_next_tokenised_item
        cp      $5b               ;'['
        jr      z,_skip_over_batched_braces_6;(-$08)
        cp      $28               ;'('
        jr      z,_skip_over_batched_braces_6;(-$0c)
        cp      $5d               ;']'
        jr      z,_skip_over_batched_braces_19;(+$0b)
        cp      $29               ;')'
        jr      z,_skip_over_batched_braces_19;(+$07)
        cp      $02
        jr      nc,_skip_over_batched_braces_7;(-$17)
        jp      Error_Syntax_Error;Error: Syntax Error

_skip_over_batched_braces_19:  ; 1.1: &E99F
        djnz    _skip_over_batched_braces_7;(-$1c)
        inc     hl
        ret

;;=============================================================================
;;skip to end of statement
;; command DATA
skip_to_end_of_statement:  ; 1.1: &E9A3
        ld      b,$01
        jr      skip_to_EOLN_or_token_B;(+$08)

;;========================================================================
;; command ' or REM
command__or_REM:  ; 1.1: &E9A7
        ld      a,(hl)
        or      a
        ret     z
        inc     hl
        jr      command__or_REM   ;(-$06)

;;========================================================================
;; skip to end of line
;;command ELSE
;We arrive at an ELSE because we've just executed the preceding THEN code.

skip_to_end_of_line:  ; 1.1: &E9AD
        ld      b,$00
;;=skip to EOLN or token B
skip_to_EOLN_or_token_B:  ; 1.1: &E9AF
        dec     hl
_skip_to_eoln_or_token_b_1:  ; 1.1: &E9B0
        call    skip_next_tokenised_item
        or      a
        ret     z                 ;return at end of line

        cp      b                 ;check for koen
        jr      nz,_skip_to_eoln_or_token_b_1;(-$08) keep going if no match
        ret

;;=iterator - call BC for each line
;Iterates over every line/statement (not totally sure)
;and calls the code in BC for each.
;;Takes a code address to call in BC
skip_until_ELSE_THEN_or_next_statement_or_error:  ; 1.1: &E9DD
        call    skip_until_ELSE_THEN_or_next_statement
        or      a
        ret     nz                ;Non-zero = not end of statement

        call    next_line         ;BASIC5: in a buffer, the next line goes into it
        jr      nc,_skip_until_or_error_ram
        ld      a,c               ;Error code
        jp      z,raise_error     ;end of the program
        inc     hl
        inc     hl                ;HL -> its line number
        inc     de
        inc     de                ;DE = the line number's program address
        inc     hl
        ret

_skip_until_or_error_ram:         ;the direct-mode line
        inc     hl
        ld      a,(hl)
        inc     hl
        or      (hl)              ;Test for end of program marker (line number zero)
        ld      a,c               ;Error code
        jp      z,raise_error
        inc     hl
        ld      d,h
        ld      e,l
        inc     hl
        ret

;;=skip until ELSE, THEN or next statement
skip_until_ELSE_THEN_or_next_statement:  ; 1.1: &E9EF
        call    skip_next_tokenised_item
        cp      $02
        ret     c

        cp      $97               ;ELSE
        ret     z

        cp      $eb               ;THEN
        jr      nz,skip_until_ELSE_THEN_or_next_statement;(-$0d)
        ret

;;=skip next tokenised item
;Advances over the next tokenised item,
;including stepping over strings, comments, bar commands etc.
skip_over_string:  ; 1.1: &EA1E
        inc     hl
        ld      a,(hl)
        cp      $22               ;'"'
        ret     z
        or      a
        jr      nz,skip_over_string;(-$08)

        dec     hl
        ld      a,$22             ;'"'
        ret

;;----------------------------------------------
;;=skip until bit7 set
skip_until_bit7_set:  ; 1.1: &EA2A
        inc     hl
        inc     hl
;;=skip over bar command
skip_over_bar_command:  ; 1.1: &EA2C
        push    af
_skip_over_bar_command_1:  ; 1.1: &EA2D
        inc     hl
        ld      a,(hl)
        rla
        jr      nc,_skip_over_bar_command_1;(-$05)
        pop     af
        ret

;;--------------------------------------------------
;;=skip over numbers
skip_over_numbers:  ; 1.1: &EA34
        cp      $18
        ret     c

        cp      $19               ;8-bit integer decimal value
        jr      z,skip_1_byte_
        cp      $1f               ;floating point value
        jr      c,skip_2_bytes_

;; skip 5 bytes
; (length of floating point value representation)
        inc     hl
        inc     hl
        inc     hl

;;--------------------------------
;;=skip 2 bytes
;(length of 16-bit values)
;; - 16 bit integer decimal value
;; - 16 bit integer binary value
;; - 16 bit integer hexidecimal value
skip_2_bytes_:  ; 1.1: &EA42
        inc     hl
;;--------------------------------
;;=skip 1 byte
;(length of 8-bit values)
skip_1_byte_:  ; 1.1: &EA43
        inc     hl
        ret

;;--------------------------------
;;=skip over comment
skip_over_comment:  ; 1.1: &EA45
        push    af
        inc     hl
        call    command__or_REM   ;' or REM
        pop     af
        dec     hl
        ret

;;=reset variable types and pointers
;Could also be removing links to allocated strings, arrays etc.
;Iterates over program and resets all variable type tokens to &0d (real)
;and two bytes after word pointer after to &0000 (ptr to variable data)
reset_variable_types_and_pointers:  ; 1.1: &EA4D
        push    bc
        push    de
        push    hl
        ld      bc,callback_for_reset_variable_types_and_pointers;##LABEL##
        call    iterator__call_BC_for_each_line
        pop     hl
        pop     de
        pop     bc
        ret

;;=callback for reset variable types and pointers
