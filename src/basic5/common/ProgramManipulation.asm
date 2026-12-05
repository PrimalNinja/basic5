;; ProgramManipulation.asm - in both ROMs (each has its own copy)
convert_all_line_addresses_to_line_numbers:  ; 1.1: &E770
        ld      a,(line_address_vs_line_number_flag)
        or      a
        ret     z                 ;Abort if we already have line numbers

        push    bc
        push    de
        push    hl
        ld      bc,convert_line_addresses_to_line_numbers;convert line address to line number ##LABEL##
        call    iterator__call_BC_for_each_line;Iterator - calls code at BC for every line/statement
        pop     hl
        pop     de
        pop     bc
_convert_all_line_addresses_to_line_numbers_11:  ; 1.1: &E781
        xor     a
        ld      (line_address_vs_line_number_flag),a;Set flag
        ret

;;=================================================
;; convert line addresses to line numbers
;Converts line addresses (pointers) within a statement to line numbers
convert_line_addresses_to_line_numbers:  ; 1.1: &E786
        call    skip_next_tokenised_item
        cp      $02
        ret     c

        cp      $1d               ;16-bit line address pointer
        jr      nz,convert_line_addresses_to_line_numbers

        ld      d,(hl)            ;get address
        dec     hl
        ld      e,(hl)
        dec     hl
        push    hl
        ex      de,hl
        inc     hl
        inc     hl
        inc     hl
        call    prog_line_number  ;BASIC5: the target line's number, from the program
        ex      de,hl
        pop     hl
        ld      (hl),$1e          ;16-bit line number
        inc     hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        jr      convert_line_addresses_to_line_numbers

;;-----------------------------------------------------------------
iterator__call_BC_for_each_line:  ; 1.1: &E9B9
        call    get_current_line_address
        push    hl
        ld      hl,(address_of_end_of_ROM_lower_reserved_are)
        inc     hl                ;BASIC5: each line goes into SBUF, and back after
_iterator__call_bc_for_each_line_3:
        push    hl                ;the line's program address
        ld      de,$0000
        ld      (sb_line),de      ;(read it fresh)
        ex      de,hl
        call    sb_load
        pop     de
        jr      z,_iterator__call_bc_for_each_line_19
        push    de
        inc     de
        inc     de
        ex      de,hl
        call    set_current_line_address
        ex      de,hl
        inc     hl
        inc     hl
        inc     hl
_iterator__call_bc_for_each_line_11:  ; 1.1: &E9CB
        push    bc
        call    JP_BC             ;JP (BC)
        pop     bc
        dec     hl
        call    skip_until_ELSE_THEN_or_next_statement
        or      a
        jr      nz,_iterator__call_bc_for_each_line_11;(-$0c)
        push    bc                ;the line back into the program
        ld      hl,SBUF
        ld      de,(sb_line)
        ld      bc,(sb_len)
        call    bank_put
        pop     bc
        pop     hl
        ld      de,(sb_len)
        add     hl,de
        jr      _iterator__call_bc_for_each_line_3

_iterator__call_bc_for_each_line_19:  ; 1.1: &E9D9
        pop     hl
        jp      set_current_line_address

;;=skip until ELSE, THEN or next statement or error
;Raises an error if we hit the end of program before any of the above
;C=error code
skip_next_tokenised_item:  ; 1.1: &E9FD
        call    get_next_token_skipping_space;get next token skipping space
        ret     z

        cp      $0e
        jp      c,skip_until_bit7_set;(+$25)
        cp      $20               ;space
        jp      c,skip_over_numbers
        cp      $22               ;double quote
        jp      z,skip_over_string
        cp      $7c               ;'|'
        jp      z,skip_over_bar_command;(+$1b)
        cp      $c0               ;"'" comment
        jp      z,skip_over_comment;(+$30)
        cp      $c5               ;REM
        jp      z,skip_over_comment;(+$2c)
        cp      $ff
        ret     nz

        inc     hl
        ret

;;----------------------------------------------
;;=skip over string

callback_for_reset_variable_types_and_pointers:  ; 1.1: &EA5A
        push    hl
        call    skip_next_tokenised_item
        pop     de
        cp      $02               ;Tokens $02 ..$0d are for variables
        ret     c                 ;Exit at end of line or end (&00) of statement (&01)

        cp      $0e
        jr      nc,callback_for_reset_variable_types_and_pointers;(-$0c) Loop for values > &0e

        ex      de,hl             ;So, token is a variable
        call    get_next_token_skipping_space;get next token skipping space
        cp      $0d
        jr      c,_callback_for_reset_variable_types_and_pointers_12;(+$02) Skip changing token for $0d and higher
        ld      (hl),$0d          ;So we change tokens $02..$0c to $0d??
_callback_for_reset_variable_types_and_pointers_12:  ; 1.1: &EA70
        inc     hl
        xor     a                 ;Then zero the two bytes after
        ld      (hl),a
        inc     hl
        ld      (hl),a
        ex      de,hl
        jr      callback_for_reset_variable_types_and_pointers;(-$1e) loop for more
