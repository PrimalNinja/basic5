;; StreamIO.asm - in both ROMs (each has its own copy)
output_raw_char:  ; 1.1: &C3B8
        push    af
        push    bc
        ld      c,a
        call    output_raw_char_to_current_stream
        pop     bc
        pop     af
        ret
;;-------------------------------------------------------------------
;;=output raw char to current stream
;C=char
;stream could be printer, file or display
