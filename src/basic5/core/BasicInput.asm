;; BasicInput.asm - in ROM A (the core) only
;;<< BASIC INPUT BUFFER
;;< As used by EDIT and INPUT etc.
;;===================================

;; prob read buffer and or break
prob_read_buffer_and_or_break:  ; 1.1: &CAEC
        call    input_text_to_BASIC_input_area;edit
        ret     c

        call    select_txt_stream_zero
        ld      sp,$c000          ;##LIT##
        jp      execute_tokenised_line

;;------------------------------------------------------------------------------------------
;;=input text to BASIC input area
input_text_to_BASIC_input_area:  ; 1.1: &CAF9
        ld      hl,BASIC_input_area_for_lines_
        ld      (hl),$00
        jp      TEXT_INPUT        ;TEXT INPUT

;;------------------------------------------------------------------------------------------
;;=edit text in BASIC input area and display new line
edit_text_in_BASIC_input_area_and_display_new_line:  ; 1.1: &CB01
        ld      hl,BASIC_input_area_for_lines_
        call    TEXT_INPUT        ;TEXT INPUT
        jp      output_new_line   ;; new text line

;;------------------------------------------------------------------------------------------
;;=read line from cassette or disc
;Reads into the BASIC input area
;Returns CF=1 if success
read_line_from_cassette_or_disc:  ; 1.1: &CB0A
        push    bc
        ld      hl,BASIC_input_area_for_lines_
        push    hl
        ld      b,$00             ;Buffer free bytes remaining

_read_line_from_cassette_or_disc_4:  ; 1.1: &CB11
        ld      c,$f5             ;C=previous byte

;;=read to buffer loop
read_to_buffer_loop:  ; 1.1: &CB13
        ld      (hl),$00          ;End of buffer marker
        call    read_byte_from_cassette_or_disc;read byte from cassette or disc
        jr      nc,_read_to_buffer_loop_19;(+$1a) end of file?
        cp      $0d               ;CR
        jr      z,_read_to_buffer_loop_15;(+$10) end of line = done
        ld      c,a
        inc     b
        djnz    _read_to_buffer_loop_10;(+$04) skip if not end of line
        cp      $0a               ;LF
        jr      z,_read_line_from_cassette_or_disc_4;(-$15) happy to skip LF at end of line
                                  ;(if may be followed by CR, which is true end of line

_read_to_buffer_loop_10:  ; 1.1: &CB26
        ld      (hl),a            ;Store byte
        inc     hl
        djnz    read_to_buffer_loop;(-$17) Loop for next byte

        call    byte_following_call_is_error_code;Buffer full
        defb $17                  ;Inline error code: Line too long

;CR read
_read_to_buffer_loop_15:  ; 1.1: &CB2E
        ld      a,c               ;get previous byte
        cp      $0a               ;LF
        jr      z,_read_line_from_cassette_or_disc_4;(-$22) End of line is LF followed by CR. If not keep reading
        scf                       ;Success

_read_to_buffer_loop_19:  ; 1.1: &CB34
        pop     hl
        pop     bc
        ret
