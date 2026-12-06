;; text.asm - reading the tokenised text. HL is the text pointer throughout BASIC5.

;;=skipsp
;A = the character at HL, after any spaces (HL moved past them).
skipsp:
        ld      a,(hl)
        cp      ' '
        ret     nz
        inc     hl
        jr      skipsp

;;=nextc
;Move past the character at HL, then skipsp.
nextc:
        inc     hl
        jr      skipsp

;;=at end
;skipsp; C if it's the end of the statement (0 = end of line, 1 = ':').
at_end:
        call    skipsp
        cp      $02
        ret

;;=end or error
;The statement must end here (Syntax error if not).
end_or_error:
        call    at_end
        ret     c
        jp      syntax_error

;;=expect
;The next character must be the byte after the CALL: step past it (Syntax error if not).
expect:
        call    skipsp
        ex      (sp),hl
        cp      (hl)
        inc     hl
        ex      (sp),hl
        jp      nz,syntax_error
        jp      nextc

;;=comma
;A comma must come next: step past it.
comma:
        call    skipsp
        cp      ','
        jp      nz,syntax_error
        jp      nextc

;;=opt comma
;If a comma is next, step past it and set C; else NC.
opt_comma:
        call    skipsp
        cp      ','
        scf
        ccf
        ret     nz
        call    nextc
        scf
        ret

;;=open bracket / close bracket
;(close_bracket keeps A: a value worked out just before it)
open_bracket:
        call    skipsp
        cp      '('
        jp      nz,syntax_error
        jp      nextc
close_bracket:
        push    af
        call    skipsp
        cp      ')'
        jp      nz,syntax_error
        call    nextc
        pop     af
        ret

;;=skip item
;Step HL over one item of tokenised text (a token with its data, a number, a variable, a
;quoted string, a REM's text...). Exit: A = the item's first byte, HL after it. At the end
;of a line (0) HL stays on it.
skip_item:
        ld      a,(hl)
        or      a
        ret     z
        cp      $02
        jr      c,_skip_item_1          ;&01 (':')
        cp      $0e
        jr      c,_skip_item_var        ;a variable: type, 2 bytes, name
        cp      $18
        jr      c,_skip_item_1          ;a digit 0-9
        cp      $19
        jr      z,_skip_item_2          ;a byte
        cp      $1f
        jr      c,_skip_item_3          ;a word (&1A-&1E)
        jr      z,_skip_item_6          ;a real
        cp      '"'
        jr      z,_skip_item_string
        cp      '|'
        jr      z,_skip_item_bar
        cp      $c0                     ;'
        jr      z,_skip_item_rem
        cp      $c5                     ;REM
        jr      z,_skip_item_rem
        cp      $ff
        jr      z,_skip_item_2          ;&FF and a function token
        cp      $e9
        jr      nz,_skip_item_1
        inc     hl                      ;&E9 and a second-set token (from &80: a bare &E9 is the old ANIMATE)
        bit     7,(hl)
        ret     z
_skip_item_1:
        inc     hl
        ret
_skip_item_2:
        inc     hl
        inc     hl
        ret
_skip_item_3:
        inc     hl
        inc     hl
        inc     hl
        ret
_skip_item_6:
        push    bc
        ld      bc,$0006
        add     hl,bc
        pop     bc
        ret
_skip_item_var:                         ;type, offset (2), name (last char with bit 7 set)
        inc     hl
        inc     hl
        jr      _skip_item_name
_skip_item_bar:                         ;'|', a 0, then a name with bit 7 on its last character
        inc     hl
_skip_item_name:
        inc     hl
        bit     7,(hl)
        jr      z,_skip_item_name
        inc     hl
        ret
_skip_item_string:
        inc     hl
        ld      a,(hl)
        or      a
        ret     z
        cp      '"'
        jr      nz,_skip_item_string
        inc     hl
        ld      a,'"'
        ret
_skip_item_rem:                         ;to the end of the line
        inc     hl
        ld      a,(hl)
        or      a
        jr      nz,_skip_item_rem
        ld      a,$c5
        ret

;;=skip statement
;Step HL to the end of the statement (the 0 or 1 that ends it). A = that byte.
skip_statement:
        ld      a,(hl)
        cp      $02
        ret     c
        call    skip_item
        jr      skip_statement

;;=skip line
;Step HL to the 0 that ends the line.
skip_line:
        ld      a,(hl)
        or      a
        ret     z
        call    skip_item
        jr      skip_line

;;=hex value
;A = a character: A = its value 0-15 and C, or NC if it isn't a hex digit.
hex_value:
        call    is_digit
        jr      nc,_hex_value_letter
        sub     '0'
        scf
        ret
_hex_value_letter:
        and     $df
        cp      'A'
        ccf
        ret     nc
        cp      'F'+1
        ret     nc
        sub     'A'-10
        scf
        ret

;;=is digit
;C if A is '0'-'9'. A kept.
is_digit:
        cp      '0'
        ccf
        ret     nc
        cp      '9'+1
        ret

;;=is letter
;C if A is a letter. A kept.
is_letter:
        push    af
        and     $df
        cp      'A'
        jr      c,_is_letter_no
        cp      'Z'+1
        jr      nc,_is_letter_no
        pop     af
        scf
        ret
_is_letter_no:
        pop     af
        or      a
        ret

;;=upper case
;A in upper case if it's a lower case letter.
upper_case:
        cp      'a'
        ret     c
        cp      'z'+1
        ret     nc
        sub     $20
        ret
