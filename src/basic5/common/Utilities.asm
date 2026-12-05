;; Utilities.asm - in both ROMs (each has its own copy)
;;<< UTILITY ROUTINES
;;< Assorted memory copies, table lookups etc.
;;=========================================================
;; test if letter

test_if_letter:  ; 1.1: &FF92
        call    convert_character_to_upper_case;; convert character to upper case

        cp      $41               ;; 'A'
        ccf
        ret     nc
        cp      $5b               ;; 'Z'+1
        ret

;;=========================================
;; test if letter period or digit
test_if_letter_period_or_digit:  ; 1.1: &FF9C
        call    test_if_letter
        ret     c

;;+----------------------------------------
;; test if period or digit
test_if_period_or_digit:  ; 1.1: &FFA0
        cp      $2e               ;'.'
        scf
        ret     z

;;+----------------------------------------
;; test if digit
;
;; entry:
;; A = character
;; exit:
;; carry clear = not a digit
;; carry set = is a digit

test_if_digit:  ; 1.1: &FFA4
        cp      $30               ;'0'
        ccf
        ret     nc
        cp      $3a               ;'9'+1
        ret

;;========================================================
;; convert character to upper case

convert_character_to_upper_case:  ; 1.1: &FFAB
        cp      $61
        ret     c

        cp      $7b
        ret     nc

        sub     $20
        ret

;;=========================================================
;; get address from table
;; HL = address of table
;; A = code to find in table
;
;; table header:
;; 0: count
;; 1,2: address to return to if not found

;; each entry in table:
;; offset 0: code
;; offset 1,2: address

get_address_from_table:  ; 1.1: &FFB4
        push    af
        push    bc
        ld      b,(hl)            ;count in table
        inc     hl
        push    hl                ;save ptr to 'not found' routine

_get_address_from_table_5:  ; 1.1: &FFB9
        inc     hl
        inc     hl
        cp      (hl)              ;code = comparison
        inc     hl
        jr      z,_get_address_from_table_12;code found?
        djnz    _get_address_from_table_5

;;-----------------------------------------------
;; code not found
;
;; get address from start of table; putting address of end of table onto stack
        ex      (sp),hl           ;retrieve ptr to 'not found' routine
;;-----------------------------------------------
;; code found or not found

_get_address_from_table_12:  ; 1.1: &FFC2
        pop     af                ;remove unwanted from stack - either 'not found' routine or junk from prev. instr

;; get address from table
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
;;-----------------------------------------------
        pop     bc
        pop     af
        ret

;;=========================================================
;; check if byte exists in table
;
;; HL = base address of table (table terminated with 0)
;; A = value
;
;; carry set = byte exists in table
;; carry clear = byte doesn't exist
;; All other registers preserved

check_if_byte_exists_in_table:  ; 1.1: &FFCA
        push    bc
        ld      c,a               ;; C = byte to compare against

_check_if_byte_exists_in_table_2:  ; 1.1: &FFCC
        ld      a,(hl)            ;; get byte from table
;; table terminator?
        or      a
        jr      z,_check_if_byte_exists_in_table_9
        inc     hl
;; same as byte we want
        cp      c
        jr      nz,_check_if_byte_exists_in_table_2;(-$08)
;; byte found in table
        scf
;; byte found or not found
_check_if_byte_exists_in_table_9:  ; 1.1: &FFD5
        ld      a,c
        pop     bc
        ret

;;=========================================================
;; compare HL DE
compare_HL_DE:  ; 1.1: &FFD8
        ld      a,h
        sub     d
        ret     nz
        ld      a,l
        sub     e
        ret

;;=========================================================
;; compare HL BC
BC_equal_HL_minus_DE:  ; 1.1: &FFE4
        push    hl                ;; store HL
        or      a
        sbc     hl,de             ;; HL = HL - DE
        ld      b,h               ;; BC = HL - DE
        ld      c,l
        pop     hl                ;; restore HL
        ret

;;=========================================================
;; copy bytes LDIR  (A=count, HL=source, DE=dest)
;
;; HL = source
;; DE = destination
;; A = count

JP_BC:  ; 1.1: &FFFC
        push    bc
        ret

;;=========================================================
;; JP (DE)
