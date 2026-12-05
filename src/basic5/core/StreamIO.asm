;; StreamIO.asm - in ROM A (the core) only
;;<< STREAM I/O
;;< Low level I/O via streams, WIDTH and EOF
;;=====================================================

;; init streams and display ASCIIZ string

init_streams_and_display_ASCIIZ_string:  ; 1.1: &C37D
        push    hl
        ld      hl,$8401
        ld      (printer_stream_current_x_position_),hl
        call    set_file_output_stream_line_pos_to_1
        call    select_txt_stream_zero
        pop     hl

;;+----------------------------------------------------
;;output ASCIIZ string
output_ASCIIZ_string:  ; 1.1: &C38B
        push    af
        push    hl
_output_asciiz_string_2:  ; 1.1: &C38D
        ld      a,(hl)            ;get character
        inc     hl
        or      a
        call    nz,output_char    ;; display text char
        jr      nz,_output_asciiz_string_2;(-$08)

        pop     hl
        pop     af
        ret

;;=======================================================
;; output new line
output_new_line:  ; 1.1: &C398
        push    af
        ld      a,$0a
        call    output_char       ;; display text char
        pop     af
        ret

;;=======================================================
;; output char
output_char:  ; 1.1: &C3A0
        push    af
        push    bc
        call    output_char_or_new_line
        pop     bc
        pop     af
        ret
;;-=======================================================
;;=output char or new line
output_char_or_new_line:  ; 1.1: &C3A8
        cp      $0a
        jp      nz,output_raw_char;(+$0c)

        call    get_output_stream
        jp      z,printer_new_line
        jp      nc,write_crlf_to_file;write cr, lf to file
        jp      display_cr_lf

;;-------------------------------------------------------------------
;;=output raw char
;A=char
output_raw_char_to_current_stream:  ; 1.1: &C3C1
        ld      a,(current_output_stream_)
        cp      $08
        jp      z,output_char_to_printer

        jp      nc,write_char_to_file;write char to file
        ld      a,c
        jp      do_txt_output

;;========================================================================
;;=turn display on
;and move cursor to new line if not at start of line
turn_display_on:  ; 1.1: &C3D0
        xor     a                 ;output letters using text functions
        call    TXT_SET_GRAPHIC   ;firmware function: txt set graphic
        xor     a                 ;opaque characters
        push    hl
        call    TXT_SET_BACK      ;firmware function: txt set back
        pop     hl
        call    TXT_VDU_ENABLE    ;firmware function: txt vdu enable

        call    get_x_cursor_position;get x cursor position
        dec     a
        ret     z

;;=display cr lf
display_cr_lf:  ; 1.1: &C3E2
        ld      a,$0d             ;print CR,LF
        call    do_txt_output
        ld      a,$0a
;;=do txt output
do_txt_output:  ; 1.1: &C3E9
        jp      TXT_OUTPUT        ;firmware function: txt output

;;========================================================================
;; get x cursor position
get_x_cursor_position:  ; 1.1: &C3EC
        push    bc
        push    hl
        call    get_Y_cursor_position
        ld      a,h
        pop     hl
        pop     bc
        ret
;;========================================================================
;;=printer new line
printer_new_line:  ; 1.1: &C3F5
        ld      c,$0d
        call    output_char_to_printer
        ld      c,$0a
;;=output char to printer
output_char_to_printer:  ; 1.1: &C3FC
        push    hl
        ld      hl,(printer_stream_current_x_position_)
        call    process_new_lines_for_file_or_printer
        ld      (printer_stream_current_x_position_),a
        pop     hl

;;=print char
print_char:  ; 1.1: &C407
        ld      a,c
        call    MC_PRINT_CHAR     ;firmware function: mc print char
        ret     c                 ;printed? (otherwise port busy)

        call    test_for_break_key;key - abort if break
        jr      print_char        ;repeat until printed?

;;=process new lines for file or printer
process_new_lines_for_file_or_printer:  ; 1.1: &C411
        ld      a,c
        xor     $0d
        jr      z,_process_new_lines_for_file_or_printer_13;(+$10)
        ld      a,c
        cp      $20               ;' '
        ld      a,l
        ret     c

        inc     h
        jr      z,_process_new_lines_for_file_or_printer_13;(+$08)
        cp      h
        jr      nz,_process_new_lines_for_file_or_printer_13;(+$05)
        call    output_new_line   ;; new text line
        ld      a,$01
_process_new_lines_for_file_or_printer_13:  ; 1.1: &C426
        inc     a
        ret     nz

        dec     a
        ret

;;========================================================================
;; command WIDTH
command_WIDTH:  ; 1.1: &C42A
        call    eval_expr_as_int_less_than_256
        ld      (WIDTH_),a
        ret

;;========================================================================
;; write cr,lf to file
write_crlf_to_file:  ; 1.1: &C431
        ld      c,$0d             ;; cr
        call    write_char_to_file;write char to file
        ld      c,$0a             ;; lf

;;=write char to file
write_char_to_file:  ; 1.1: &C438
        push    hl
        ld      hl,(file_output_stream_current_line_position)
        ld      h,$ff
        call    process_new_lines_for_file_or_printer
        ld      (file_output_stream_current_line_position),a
        pop     hl
        ld      a,c
        call    CAS_OUT_CHAR      ;firmware function: cas out char
        ret     c

        jr      nz,raise_file_not_open_error_B;(+$19)
;;=raise File not open error
raise_File_not_open_error:  ; 1.1: &C44C
        jp      raise_file_not_open_error_C

;;=================================================
;; variable EOF

variable_EOF:  ; 1.1: &C44F
        push    hl
        call    CAS_TEST_EOF      ;firmware function: cas test eof
        jr      z,raise_File_not_open_error;(-$09)
        ccf
        sbc     a,a
        call    store_sign_extended_byte_in_A_in_accumulator
        pop     hl
        ret

;;==================================================
;; read byte from cassette or disc
read_byte_from_cassette_or_disc:  ; 1.1: &C45C
        call    CAS_IN_CHAR       ;firmware function: cas in char
        ret     c

        jr      z,raise_File_not_open_error;(-$16)
        xor     $0e
        ret     nz

;;=raise File not open error
raise_file_not_open_error_B:  ; 1.1: &C465
        call    byte_following_call_is_error_code
        defb $1f                  ;Inline error code: File not open

;;=set file output stream line pos to 1
set_file_output_stream_line_pos_to_1:  ; 1.1: &C469
        ld      a,$01
        ld      (file_output_stream_current_line_position),a
        ret
