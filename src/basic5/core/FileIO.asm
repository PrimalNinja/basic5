;; FileIO.asm - in ROM A (the core) only
;;<< FILE I/O COMMANDS
;;< CAT, OPENIN, OPENOUT, CLOSEIN, CLOSEOUT
;;=============================================================================
;; command CAT
command_CAT:  ; 1.1: &D296
        ret     nz
        push    hl
        call    close_input_and_output_streams
        call    prob_alloc_2k_file_buffer_C;alloc 2k buffer??
        call    CAS_CATALOG       ;firmware function: cas catalog
        jp      z,raise_file_not_open_error_C
        pop     hl
        jp      prob_release_2k_file_buffer_C;release 2k buffer??

;;=============================================================================
;; command OPENOUT

command_OPENOUT:  ; 1.1: &D2A8
        call    read_filename
        call    prob_alloc_2k_file_buffer_B
        call    set_file_output_stream_line_pos_to_1
        jp      CAS_OUT_OPEN      ;firmware function: cas out open

;;=============================================================================
;; command OPENIN

command_OPENIN:  ; 1.1: &D2B4
        call    read_filename_and_open_in
        cp      $16
        ret     z

        call    byte_following_call_is_error_code
        defb $19                  ;Inline error code: File type error

;;=read filename and open in
read_filename_and_open_in:  ; 1.1: &D2BE
        call    read_filename
        call    prob_alloc_2k_file_buffer
        jp      CAS_IN_OPEN       ;firmware function: cas in open

;;=read filename
read_filename:  ; 1.1: &D2C7
        call    prob_alloc_2k_file_buffer_C
        call    eval_expr_as_string_and_get_length
        ex      (sp),hl
        ex      de,hl
        call    set_CAS_NOISY
        jp      z,raise_file_not_open_error_C
        pop     hl
        ret     c

        call    byte_following_call_is_error_code
        defb $1b                  ;Inline error code: File already open

;;=set CAS NOISY
set_CAS_NOISY:  ; 1.1: &D2DB
        push    de
        ld      a,b
        or      a
        jr      z,_set_cas_noisy_11;(+$0a)
        ld      a,(hl)
        cp      $21               ;"!" character?
        ld      a,$00
        jr      nz,_set_cas_noisy_11;(+$03)
        inc     hl
        dec     b
        cpl
_set_cas_noisy_11:  ; 1.1: &D2EA
        jp      CAS_NOISY         ;firmware function: cas set noisy

;;==========================================================================
;; command CLOSEIN

command_CLOSEIN:  ; 1.1: &D2ED
        push    hl
        call    CAS_IN_CLOSE      ;firmware function: cas in close
        pop     hl
        jp      prob_release_2k_file_buffer

;;==========================================================================
;; command CLOSEOUT

command_CLOSEOUT:  ; 1.1: &D2F5
        push    hl
        call    CAS_OUT_CLOSE     ;firmware function: cas out close
        jp      z,raise_file_not_open_error_C
        pop     hl
        jp      prob_release_2k_file_buffer_B

;;==========================================================================
;;close input and output streams
close_input_and_output_streams:  ; 1.1: &D300
        push    bc
        push    de
        push    hl
        call    CAS_IN_ABANDON    ;firmware function: cas in abandon
        call    prob_release_2k_file_buffer
        call    CAS_OUT_ABANDON   ;firmware function: cas out abandon
        call    prob_release_2k_file_buffer_B
        pop     hl
        pop     de
        pop     bc
        ret
