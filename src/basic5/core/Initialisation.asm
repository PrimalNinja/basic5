;; Initialisation.asm - in ROM A (the core) only
;;=======
;;BASIC 1.1

;ROM header
        defb $80                  ; foreground rom
        defb $01                  ;mark
        defb $02                  ;version
        defb $00                  ;modification

        defw rsx_name_table       ; name table

;On entry DE = first byte of available memory
;HL,BC = upper memory addreses??

        ld      sp,$c000          ;##LIT##
        call    KL_ROM_WALK       ;firmware function: kl rom walk

        call    initialise_memory_model
        jp      c,RESET_ENTRY     ;; reboot if not enough memory

        xor     a
        ld      (program_line_redundant_spaces_flag_),a

        ld      hl,version_string_message;startup message "BASIC 1.1"
        call    init_streams_and_display_ASCIIZ_string

        call    zero_current_line_address
        call    clear_errors_and_set_resume_addr_to_current
        call    REAL_init_random_number_generator;maths function - initialise random number generator?
        call    cancel_AUTO_mode
        call    reset_basic
        ld      de,$00f0          ;DE = 240
        call    SYMBOL_AFTER      ;symbol after 240
        jp      REPL_Read_Eval_Print_Loop

;;= version string message

version_string_message:  ; 1.1: &C033
        defb " BASIC 5.0",10,10,0

;;=rsx name table
rsx_name_table:  ; 1.1: &C040
        defb "BASIC","5"+$80     ; |BASIC5
        defb 0                    ;end of rsx name table
