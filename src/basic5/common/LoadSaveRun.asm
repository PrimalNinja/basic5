;; LoadSaveRun.asm - in both ROMs (each has its own copy)
RUN_a_program_after_loading:  ; 1.1: &EAF1
        ld      hl,(address_to_load_cassette_file_to);load address
        call    CAS_IN_DIRECT     ;firmware function: cas in direct
        push    hl                ;execution address
        call    c,CAS_IN_CLOSE    ;firmware function: cas in close
        pop     hl                ;execution address passed into firmare function "mc boot program"
        ret

;;==========================================================================
;; command CHAIN
