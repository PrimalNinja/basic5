;; Execution.asm - in both ROMs (each has its own copy)
;;<< PROGRAM EXECUTION
;;< Execute tokenised code (except expressions)
;;< Includes token handling utilities, TRON, TROFF,
;;< and the command/statement look up table.
;;============================================
;; next token if comma
next_token_if_comma:  ; 1.1: &DE15
        ld      a,$2c             ;','
        jr      next_token_if_value_in_A

;;+----------------------------------------------------------
;; next token if open bracket
next_token_if_equals_inline_data_byte:  ; 1.1: &DE25
        ex      (sp),hl           ;get return address from top of stack/save HL
        ld      a,(hl)            ;get byte
        inc     hl                ;increment pointer
        ex      (sp),hl           ;put return address back to stack/restore HL

;;+----------------------------------------------------------
;; next token if value in A
;; A = char to check against
next_token_if_value_in_A:  ; 1.1: &DE29
        cp      (hl)
        jr      nz,raise_syntax_error_D;(+$0f)

;;=get next token skipping space
;; skip spaces
get_next_token_skipping_space:  ; 1.1: &DE2C
        inc     hl
        ld      a,(hl)
        cp      $20               ;' '
        jr      z,get_next_token_skipping_space

        cp      $01
        ret     nc
        or      a
        ret

;;+----------------------------------------------------------
;;syntax error if not $02
syntax_error_if_not_02:  ; 1.1: &DE37
        ld      a,(hl)
        cp      $02
        ret     c

;;=raise syntax error
raise_syntax_error_D:  ; 1.1: &DE3B
        jp      raise_syntax_error_E;(+$6a)

;;=is next $02
;Carry set if EOLN or end of statement
next_token_if_prev_is_comma:  ; 1.1: &DE41
        dec     hl
        call    get_next_token_skipping_space;get next token skipping space
        xor     $2c               ;','
        ret     nz

        call    get_next_token_skipping_space;get next token skipping space
        scf
        ret

;;=======================================================================
;; skip space, tab or line feed
skip_space_tab_or_line_feed:  ; 1.1: &DE4D
        ld      a,(hl)
        inc     hl
        cp      $20               ;' '
        jr      z,skip_space_tab_or_line_feed;skip space, lf or tab
        cp      $09               ;TAB
        jr      z,skip_space_tab_or_line_feed;skip space, lf or tab
        cp      $0a               ;LF
        jr      z,skip_space_tab_or_line_feed;skip space, lf or tab
        dec     hl
        ret

;**tk
;;=======================================================================
;; execute tokenised line
zero_current_line_address:  ; 1.1: &DEAA
        ld      hl,$0000          ;##LIT##

;;=set current line address
set_current_line_address:  ; 1.1: &DEAD
        ld      (address_of_line_number_LB_of_line_of_cur),hl
        ret

;;========================================================================
;;get current line address
get_current_line_address:  ; 1.1: &DEB1
        ld      hl,(address_of_line_number_LB_of_line_of_cur)
        ret

;;========================================================================
;; get current line number
;; returns Z if current line number address is zero
;; returns C if we HL returns a current line number
get_current_line_number:  ; 1.1: &DEB5
        ld      hl,(address_of_line_number_LB_of_line_of_cur);address of current line

;;+get line number atHL
get_line_number_atHL:  ; 1.1: &DEB8
        ld      a,h
        or      l
        ret     z                 ;; no current line

        call    prog_line_number  ;BASIC5: get line number (from the program or RAM)
        scf
        ret

;;========================================================================
;; command TRON
