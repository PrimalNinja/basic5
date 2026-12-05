;; ControlFlowUtils.asm - in ROM A (the core) only
;;<< FIND ENDS OF CONTROL LOOPS
;;< Don't have a good phrase for this :(
;;============================

;;=find matching NEXT
;Scan forward from a FOR statement to find the matching NEXT,
;ie. the NEXT with the same loop counter variable, considering that a NEXT
;can list multiple variables, (or with an implicit control variable)
;Records the 'depth' for FOR..NEXT nesting in the B register - this
;must be zero when we find the matching NEXT.

find_matching_NEXT:  ; 1.1: &CA76
        call    scan_to_sb        ;BASIC5: scan in SBUF
        ex      de,hl
        call    get_current_line_address
        ex      de,hl
        dec     hl
        ld      b,$01             ;Nesting depth counter
_find_matching_next_5:  ; 1.1: &CA7E
        ld      c,$1a             ;NEXT missing error
        call    skip_until_ELSE_THEN_or_next_statement_or_error;Skip guff
        push    hl
        call    get_next_token_skipping_space
        cp      $b0               ;NEXT token
        jr      z,match_within_NEXT;(+$08)
        pop     hl

        cp      $9e               ;FOR token
        jr      nz,_find_matching_next_5;(-$12) Not a FOR - loop
        inc     b                 ;Found a nested FOR - increase depth and loop
        jr      _find_matching_next_5;(-$15)

;;==============================================
;;=match within NEXT
match_within_NEXT:  ; 1.1: &CA93
        pop     af
        ex      de,hl
        push    hl
        call    get_current_line_address
        ex      (sp),hl
        call    set_current_line_address
        ex      de,hl
        dec     b                 ;Dec depth
        jr      z,match_within_NEXT_done;(+$24) Done if zero
        call    get_next_token_skipping_space;get next token skipping space
        jr      z,_match_within_next_19;(+$0e) No variables specified

_match_within_next_11:  ; 1.1: &CAA6
        push    bc                ;NEXT has one or more variable names listed - check them
        push    de
        call    parse_and_find_or_create_a_var
        pop     de
        pop     bc
        call    next_token_if_prev_is_comma
        jr      nc,_match_within_next_19;(+$02) End of list - done
        djnz    _match_within_next_11;(-$0e) Loop until nestin depth=0

_match_within_next_19:  ; 1.1: &CAB4
        dec     hl
        ld      a,b
        or      a
        jr      z,match_within_NEXT_done;(+$0c) Nesting level zero - done

        ex      de,hl
        call    get_current_line_address
        ex      (sp),hl
        call    set_current_line_address
        pop     hl
        ex      de,hl
        jr      _find_matching_next_5;(-$47) Continue looking for NEXTs

;;=match within NEXT done
match_within_NEXT_done:  ; 1.1: &CAC5
        pop     de
        jp      get_next_token_skipping_space;get next token skipping space

;;==============================================
;;=find matching WEND
;Scan forward to find the next WEND, ignoring any intermedtiate WHILE/WEND loops
;It does this with a depth counter in the B register
find_matching_WEND:  ; 1.1: &CAC9
        call    scan_to_sb        ;BASIC5: scan in SBUF
        dec     hl
        ex      de,hl
        call    get_current_line_address
        ex      de,hl
        ld      b,$00             ;Init depth counter

_find_matching_wend_5:  ; 1.1: &CAD1
        inc     b                 ;Inc depth counter

_find_matching_wend_6:  ; 1.1: &CAD2
        ld      c,$1d             ;WEND missing error
        call    skip_until_ELSE_THEN_or_next_statement_or_error;Find next statement
        push    hl
        call    get_next_token_skipping_space;get next token skipping space
        pop     hl
        cp      $d6               ;WHILE token
        jr      z,_find_matching_wend_5;(-$0f) Inc depth counter

        cp      $d5               ;WEND token
        jr      nz,_find_matching_wend_6;(-$12)
        djnz    _find_matching_wend_6;(-$14) Dec depth counter and loop if non zero

        call    get_next_token_skipping_space;get next token skipping space
        jp      get_next_token_skipping_space;get next token skipping space
