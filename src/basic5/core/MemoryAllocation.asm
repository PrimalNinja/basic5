;; MemoryAllocation.asm - in ROM A (the core) only
;;<< MEMORY ALLOCATION FUNCTIONS
;;< Includes MEMORY, SYMBOL (AFTER)
;;=======================================================

;;initialise memory model
;;sets addresses for where stuff is located in memory
;;HL=?? passed from MC_START_PROGRAM
;;DE=first byte of available memory passed from MC_START_PROGRAM
;;BC=?? passed from MC_START_PROGRAM
initialise_memory_model:  ; 1.1: &F53F
        ld      bc,program_line_redundant_spaces_flag_
        call    compare_HL_BC     ;HL=BC?
        ret     nc

        ld      (HIMEM_),hl       ;HIMEM
        ld      (address_of_end_of_Strings_area_),hl
        ld      (address_of_highest_byte_of_free_RAM_),hl
        ex      de,hl
        ld      (address_of_start_of_ROM_lower_reserved_a),hl;start of line entry buffer
        ld      hl,PBASE          ;BASIC5: the program is in the second 64K, from PBASE
        ld      (address_of_end_of_ROM_lower_reserved_are),hl
        call    v5_init_buffers
        ex      de,hl
        inc     hl
        sbc     hl,de
        ret     c

        ld      a,h
        cp      $04
        ret     c

        call    clear_RAMb075
        ld      (vars_and_data_at_end_of_memory_flag),a
        ret

;;========================================================================
;; command MEMORY

command_MEMORY:  ; 1.1: &F56B
        call    eval_expr_as_uint
        push    hl
        ld      hl,(address_of_highest_byte_of_free_RAM_)
        call    compare_HL_DE     ;HL=DE?
        jr      c,raise_memory_full_error;(+$31)
        inc     de
        call    compare_DE_to_HIMEM_plus_1;compare DE with HIMEM
        call    c,_command_memory_14
        ex      de,hl
        call    _symbol_after_18
        ld      hl,(RAM_b076)
        ld      (address_of_the_highest_byte_of_free_RAM_),hl
        pop     hl
        ret

_command_memory_14:  ; 1.1: &F58A
        call    TXT_GET_M_TABLE   ;firmware function: TXT GET M TABLE
        ld      bc,(HIMEM_)       ;HIMEM
        call    c,compare_HL_minus_BC_to_DE_minus_BC
        jr      c,raise_memory_full_error;(+$12)
        ld      hl,(RAM_b076)
        dec     hl
        call    compare_HL_minus_BC_to_DE_minus_BC
        ret     nc

        ld      a,(RAM_b075)
        or      a
        ret     z

        cp      $04
        jp      z,clear_RAMb075
;;=raise memory full error
raise_memory_full_error:  ; 1.1: &F5A8
        jp      raise_memory_full_error_C

_raise_memory_full_error_1:  ; 1.1: &F5AB
        push    de
        ex      de,hl
        add     hl,bc
        dec     hl
        ld      bc,(address_of_start_of_ROM_lower_reserved_a);input buffer address
        ex      (sp),hl
        ex      de,hl
        ld      hl,(HIMEM_)       ;HIMEM
        call    compare_HL_minus_BC_to_DE_minus_BC
        ex      de,hl
        ex      (sp),hl
        ex      de,hl
        call    c,compare_HL_minus_BC_to_DE_minus_BC
        jr      nc,raise_memory_full_error;(-$1b)
        ld      bc,(RAM_b076)
        ld      hl,$0fff
        add     hl,bc
        call    compare_HL_minus_BC_to_DE_minus_BC
        pop     de
        call    c,compare_HL_minus_BC_to_DE_minus_BC
        ret     c

        ex      de,hl
        ld      d,b
        ld      e,c
        call    compare_DE_to_HIMEM_plus_1;compare DE with HIMEM
        jp      nz,clear_RAMb075
        ld      (address_of_the_highest_byte_of_free_RAM_),hl
        ret

;;=========================
;;compare HL minus BC to DE minus BC
compare_HL_minus_BC_to_DE_minus_BC:  ; 1.1: &F5E0
        push    de
        push    hl
        or      a
        sbc     hl,bc
        ex      de,hl
        or      a
        sbc     hl,bc
        ex      de,hl
        jr      _compare_de_to_himem_plus_1_4;(+$06)

;;===========================
;;=compare DE to HIMEM plus 1
compare_DE_to_HIMEM_plus_1:  ; 1.1: &F5EC
        push    de
        push    hl
        ld      hl,(HIMEM_)       ;HIMEM
        inc     hl
_compare_de_to_himem_plus_1_4:  ; 1.1: &F5F2
        call    compare_HL_DE     ;HL=DE?
        pop     hl
        pop     de
        ret

;;==========================
;;=get size of strings area in BC
get_size_of_strings_area_in_BC:  ; 1.1: &F5F8
        push    de
        push    hl
        ld      hl,(address_of_end_of_free_space_)
        ex      de,hl
        ld      hl,(address_of_end_of_Strings_area_)
        call    BC_equal_HL_minus_DE;BC = HL-DE
        pop     hl
        pop     de
        ret

;;=prob grow all program space pointers by BC
prob_grow_all_program_space_pointers_by_BC:  ; 1.1: &F607
        ld      hl,(address_after_end_of_program)
        add     hl,bc
        ld      (address_after_end_of_program),hl
        ret                       ;BASIC5: the variables are in main RAM, not after the program

;;=prob grow program space ptrs by BC
;;(but DOESN'T do any memory moving)
prob_grow_program_space_ptrs_by_BC:  ; 1.1: &F613
        ld      hl,(address_of_start_of_Variables_and_DEF_FN)
        add     hl,bc
        ld      (address_of_start_of_Variables_and_DEF_FN),hl
;;=prob grow variables space ptrs by BC
prob_grow_variables_space_ptrs_by_BC:  ; 1.1: &F61A
        ld      hl,(address_of_start_of_Arrays_area_)
        add     hl,bc
        ld      (address_of_start_of_Arrays_area_),hl
;;=prob grow array space ptrs by BC
prob_grow_array_space_ptrs_by_BC:  ; 1.1: &F621
        ld      hl,(address_of_start_of_free_space_)
        add     hl,bc
        ld      (address_of_start_of_free_space_),hl
        ret

;;==============================
;;prob move vars and arrays to end of memory
prob_move_vars_and_arrays_to_end_of_memory:  ; 1.1: &F629
        ret                       ;BASIC5: the program doesn't share memory with the variables
        call    get_free_space_byte_count_in_HL_addr_in_DE
        ld      b,h
        ld      c,l
        ld      hl,(address_after_end_of_program)
        ex      de,hl
        call    unknown_alloc_and_move_memory_up
        ld      a,$ff
        ld      (vars_and_data_at_end_of_memory_flag),a
        jr      prob_grow_program_space_ptrs_by_BC;(-$29)

;;=============================
;;prob move vars and arrays back from end of memory
prob_move_vars_and_arrays_back_from_end_of_memory:  ; 1.1: &F63C
        ret                       ;BASIC5: (as above)
        xor     a
        ld      (vars_and_data_at_end_of_memory_flag),a
        ld      hl,(address_after_end_of_program)
        ex      de,hl
        ld      hl,(address_of_start_of_Variables_and_DEF_FN)
        call    BC_equal_HL_minus_DE;BC = HL-DE
        call    move_lower_memory_down
        jr      prob_grow_program_space_ptrs_by_BC;(-$3c)

;;==============================
;;prob clear execution stack
prob_clear_execution_stack:  ; 1.1: &F64F
        ld      hl,$ae6f
        ld      (execution_stack_next_free_ptr),hl
        ld      a,$01
        call    possibly_alloc_A_bytes_on_execution_stack
        ld      (hl),$00
        inc     hl

;;=set execution stack next free ptr and its cache
set_execution_stack_next_free_ptr_and_its_cache:  ; 1.1: &F65D
        ld      (cache_of_execution_stack_next_free_ptr),hl
        jr      set_execution_stack_next_free_ptr;(+$0c)

;;======================================
;;probably remove A bytes off execution stack and get address
probably_remove_A_bytes_off_execution_stack_and_get_address:  ; 1.1: &F662
        ld      hl,(execution_stack_next_free_ptr)
        cpl
        inc     a
        ret     z

        add     a,l
        ld      l,a
        ld      a,$ff
        adc     a,h
        ld      h,a

;;=set execution stack next free ptr
set_execution_stack_next_free_ptr:  ; 1.1: &F66E
        ld      (execution_stack_next_free_ptr),hl
        ret

;;===================================
;;possibly alloc A bytes on execution stack
possibly_alloc_A_bytes_on_execution_stack:  ; 1.1: &F672
        ld      hl,(execution_stack_next_free_ptr)
        push    hl
        add     a,l               ;HL = HL + A?
        ld      l,a
        adc     a,h
        sub     l
        ld      h,a
        ld      (execution_stack_next_free_ptr),hl
        ld      a,$94             ;check for stack overflow???
        add     a,l
        ld      a,$4f
        adc     a,h
        pop     hl
        ret     nc

        call    prob_clear_execution_stack
        jp      raise_memory_full_error_C

;;==================================
;;empty strings area
empty_strings_area:  ; 1.1: &F68C
        ld      hl,(address_of_end_of_Strings_area_)
        ld      (address_of_end_of_free_space_),hl
        ret

;;==============================
;;alloc C bytes in string space
alloc_C_bytes_in_string_space:  ; 1.1: &F693
        ld      b,$00
;;=alloc BC bytes in string space
alloc_BC_bytes_in_string_space:  ; 1.1: &F695
        ld      hl,(address_of_start_of_free_space_)
        ex      de,hl
        ld      hl,(address_of_end_of_free_space_)
        or      a
        sbc     hl,bc
        dec     hl
        dec     hl
        call    compare_HL_DE     ;HL=DE?
        jr      nc,poss_alloc_and_write_string_pointer;(+$09)
        call    _function_fre_6
        jr      c,alloc_BC_bytes_in_string_space;(-$16)
        call    byte_following_call_is_error_code
        defb $0e                  ;Inline error code: String Space Full error

;;===============================
;;poss alloc and write string pointer
poss_alloc_and_write_string_pointer:  ; 1.1: &F6AF
        ld (address_of_end_of_free_space_),hl
        inc     hl
        ld      (hl),c
        inc     hl
        ld      (hl),b
        inc     hl
        ret

;;================================
;;unknown alloc and move memory up
;I think this moves memory between DE and HL up by BC bytes
unknown_alloc_and_move_memory_up:  ; 1.1: &F6B8
        call    get_start_of_free_space
_unknown_alloc_and_move_memory_up_1:  ; 1.1: &F6BB
        push    bc
        push    de
        push    de
        push    hl
        add     hl,bc
        jr      c,raise_memory_full_error_B;(+$0e)
        ex      de,hl
_unknown_alloc_and_move_memory_up_8:  ; 1.1: &F6C3
        call    get_end_of_free_space_or_start_of_variables
        call    compare_HL_DE     ;HL=DE?
        jr      nc,move_lower_memory_up;(+$08)
        call    _function_fre_6
        jr      c,_unknown_alloc_and_move_memory_up_8;(-$0d)
;;=raise Memory Full error
raise_memory_full_error_B:  ; 1.1: &F6D0
        jp      raise_memory_full_error_C

;;=================================
;;move lower memory up
move_lower_memory_up:  ; 1.1: &F6D3
        pop     hl
        pop     bc
        push    de
        ld      a,l               ;BC=HL-BC
        sub     c
        ld      c,a
        ld      a,h
        sbc     a,b
        ld      b,a
        dec     hl
        dec     de
        call    copy_bytes_LDDR_BCcount_HLsource_DEdest;copy bytes LDDR (BC = count)
        pop     hl
        pop     de
        pop     bc
        ret

;;===================================
;;move lower memory down
move_lower_memory_down:  ; 1.1: &F6E5
        push    bc
        push    de
        ex      de,hl             ;DE=DE+BC
        add     hl,bc
        ex      de,hl
        call    get_start_of_free_space
        call    BC_equal_HL_minus_DE;BC = HL-DE
        ex      de,hl
        pop     de
        call    copy_bytes_LDIR_BCcount_HLsource_DEdest;copy bytes LDIR (BC = count)
        pop     de
        ld      hl,RESET_ENTRY
        jp      BC_equal_HL_minus_DE;BC = HL-DE

;;============================
;;get free space byte count in HL addr in DE
get_free_space_byte_count_in_HL_addr_in_DE:  ; 1.1: &F6FC
        ld      hl,(address_of_start_of_free_space_)
        ex      de,hl
        ld      hl,(address_of_end_of_free_space_)
        or      a
        sbc     hl,de
        ret

;;==============================
;;get end of free space or start of variables
get_end_of_free_space_or_start_of_variables:  ; 1.1: &F707
        ld      a,(vars_and_data_at_end_of_memory_flag)
        or      a
        ld      hl,(address_of_end_of_free_space_)
        ret     z

        ld      hl,(address_of_start_of_Variables_and_DEF_FN)
        dec     hl
        ret

;;==================================
;;get start of free space
get_start_of_free_space:  ; 1.1: &F714
        ld      a,(vars_and_data_at_end_of_memory_flag)
        or      a
        ld      hl,(address_of_start_of_free_space_)
        ret     z

        ld      hl,(address_after_end_of_program)
        ret

;;=prob alloc 2k file buffer
prob_alloc_2k_file_buffer:  ; 1.1: &F720
        ld      de,$0001
        jr      _prob_alloc_2k_file_buffer_c_1;(+$08)

;;=prob alloc 2k file buffer
prob_alloc_2k_file_buffer_B:  ; 1.1: &F725
        ld      de,$0802
        jr      _prob_alloc_2k_file_buffer_c_1;(+$03)

;;=prob alloc 2k file buffer
;returns address in DE
prob_alloc_2k_file_buffer_C:  ; 1.1: &F72A
        ld      de,$0800
_prob_alloc_2k_file_buffer_c_1:  ; 1.1: &F72D
        push    bc
        push    hl
        ld      a,(RAM_b075)
        or      a
        jr      nz,_prob_alloc_2k_file_buffer_c_17;(+$18)
        push    de
        ld      hl,(HIMEM_)       ;HIMEM
        inc     hl
        ld      (address_of_the_highest_byte_of_free_RAM_),hl
        ld      de,$f000          ;##LIT##;WARNING: Code area used as literal
        add     hl,de
        jp      nc,raise_memory_full_error_C
        call    _symbol_after_18
        ld      (RAM_b076),hl
        pop     de
        ld      a,$04
_prob_alloc_2k_file_buffer_c_17:  ; 1.1: &F74D
        or      e
        ld      hl,(RAM_b076)
        ld      e,$00
        add     hl,de
        ex      de,hl
        pop     hl
        pop     bc
        jr      set_RAMb075       ;(+$27)

;;=prob release 2k file buffer
prob_release_2k_file_buffer:  ; 1.1: &F759
        ld      a,$fe
        jr      _prob_release_2k_file_buffer_c_1;(+$06)

;;=prob release 2k file buffer
prob_release_2k_file_buffer_B:  ; 1.1: &F75D
        ld      a,$fd
        jr      _prob_release_2k_file_buffer_c_1;(+$02)

;;=prob release 2k file buffer
;DE=address
prob_release_2k_file_buffer_C:  ; 1.1: &F761
        ld      a,$ff
_prob_release_2k_file_buffer_c_1:  ; 1.1: &F763
        push    hl
        ld      hl,RAM_b075
        and     (hl)
        ld      (hl),a
        cp      $04
        jr      nz,_prob_release_2k_file_buffer_c_11;(+$09)
        ld      hl,(RAM_b076)
        ex      de,hl
        call    compare_DE_to_HIMEM_plus_1;compare DE with HIMEM
        jr      z,_prob_release_2k_file_buffer_c_13;(+$02)
_prob_release_2k_file_buffer_c_11:  ; 1.1: &F776
        pop     hl
        ret

_prob_release_2k_file_buffer_c_13:  ; 1.1: &F778
        ld      hl,(address_of_the_highest_byte_of_free_RAM_)
        call    _symbol_after_18
        pop     hl

;;=clear RAM_b075
clear_RAMb075:  ; 1.1: &F77F
        xor     a
;;=set RAM_b075
set_RAMb075:  ; 1.1: &F780
        ld      (RAM_b075),a
        ret

;;========================================================================
;; command SYMBOL
command_SYMBOL:  ; 1.1: &F784
        cp      $80               ;AFTER
        jr      z,_command_symbol_26;(+$29)
        call    eval_expr_as_byte_or_error;get number and check it's less than 255
        ld      c,a
        call    next_token_if_comma;check for comma
        ld      b,$08
        scf
_command_symbol_7:  ; 1.1: &F792
        call    nc,next_token_if_prev_is_comma
        sbc     a,a
        call    c,eval_expr_as_byte_or_error;get number and check it's less than 255
        push    af
        or      a
        djnz    _command_symbol_7 ;(-$0b)
        ex      de,hl
        ld      a,c
        call    TXT_GET_MATRIX    ;firmware function: TXT GET MATRIX
        jp      nc,Error_Improper_Argument;Error: Improper Argument
        ld      bc,LOW_JUMP
        add     hl,bc
_command_symbol_19:  ; 1.1: &F7A9
        pop     af
        dec     hl
        ld      (hl),a
        dec     c
        jr      nz,_command_symbol_19;(-$06)
        ex      de,hl
        ret

_command_symbol_26:  ; 1.1: &F7B1
        call    get_next_token_skipping_space;get next token skipping space
        call    eval_expr_as_int  ;get number
        push    hl
        ld      hl,$0100
        call    compare_HL_DE     ;HL=DE?
        jp      c,Error_Improper_Argument;Error: Improper Argument
        push    de
        call    TXT_GET_M_TABLE   ;firmware function: TXT GET M TABLE
        ex      de,hl
        jr      nc,_command_symbol_50;(+$1b)
;; A = first character
;; HL = address of table
        cpl
        ld      l,a
        ld      h,$00
        inc     hl
        add     hl,hl             ;x2
        add     hl,hl             ;x4
        add     hl,hl             ;x8
        call    compare_DE_to_HIMEM_plus_1;compare DE with HIMEM
        jp      nz,Error_Improper_Argument;Error: Improper Argument
        add     hl,de
        call    _symbol_after_18
        call    prob_release_2k_file_buffer_C
                                  ; HL = Address of table
        ld      de,$0100          ;first character in table
        call    TXT_SET_M_TABLE   ;firmware function: TXT SET M TABLE
_command_symbol_50:  ; 1.1: &F7E3
        pop     de
        call    SYMBOL_AFTER      ;no defined table
        pop     hl
        ret

;;+-------------
;; SYMBOL AFTER
;; A = number
SYMBOL_AFTER:  ; 1.1: &F7E9
        ld      hl,$0100
        or      a
        sbc     hl,de
        ret     z

        push    de
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ex      de,hl
        ld      hl,(HIMEM_)       ;HIMEM
        sbc     hl,de
        ld      a,h
        cp      $40
        jp      c,raise_memory_full_error_C
        inc     hl
        call    _symbol_after_18
        pop     de
        jp      TXT_SET_M_TABLE   ;firmware function: TXT SET M TABLE

_symbol_after_18:  ; 1.1: &F808
        push    hl
        call    _function_fre_6
        ex      de,hl
        call    get_size_of_strings_area_in_BC
        ld      hl,(address_of_start_of_free_space_)
        add     hl,bc
        ccf
        call    c,compare_HL_DE   ;HL=DE?
        jr      nc,raise_memory_full_error_C;(+$5b)
        ld      hl,(HIMEM_)       ;HIMEM
        ex      de,hl
        scf
        sbc     hl,de
        ld      (RAM_b07a),hl
        push    hl
        ld      de,_symbol_after_72;##LABEL##
        call    iterate_all_string_variables
        pop     bc
        ld      a,b
        rlca
        jr      c,_symbol_after_51;(+$14)
        or      c
        jr      z,_symbol_after_67;(+$2b)
        ld      hl,(address_of_end_of_Strings_area_)
        ld      d,h
        ld      e,l
        add     hl,bc
        push    hl
        call    get_size_of_strings_area_in_BC
        ex      de,hl
        call    copy_bytes_LDDR_BCcount_HLsource_DEdest;copy bytes LDDR (BC = count)
        pop     hl
        jr      _symbol_after_64  ;(+$13)

_symbol_after_51:  ; 1.1: &F844
        ld      hl,(address_of_end_of_free_space_)
        ld      d,h
        ld      e,l
        add     hl,bc
        push    hl
        call    get_size_of_strings_area_in_BC
        ex      de,hl
        inc     hl
        inc     de
        call    copy_bytes_LDIR_BCcount_HLsource_DEdest;copy bytes LDIR (BC = count)
        ex      de,hl
        dec     hl
        pop     de
_symbol_after_64:  ; 1.1: &F857
        ld      (address_of_end_of_Strings_area_),hl
        ex      de,hl
        ld      (address_of_end_of_free_space_),hl
_symbol_after_67:  ; 1.1: &F85E
        pop     hl
        dec     hl
        ld      (HIMEM_),hl       ;HIMEM
        inc     hl
        ret

_symbol_after_72:  ; 1.1: &F865
        ld      hl,VARBASE        ;BASIC5: every string is in RAM
        call    compare_HL_BC     ;HL=BC?
        ret     nc

        ld      hl,(RAM_b07a)
        add     hl,bc
        ex      de,hl
        ld      (hl),d
        dec     hl
        ld      (hl),e
        ret

;;=raise Memory Full error
raise_memory_full_error_C:  ; 1.1: &F875
        call    byte_following_call_is_error_code
        defb $07                  ;Inline error code: Memory full
