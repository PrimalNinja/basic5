;; VariableArrayFN.asm - in ROM A (the core) only
;;<< VARIABLE ALLOCATION AND ASSIGNMENT
;;< DEFINT/REAL/STR, LET, DIM, ERASE
;;< (Lots more work to do here)
;;===================================

;;=delete program
delete_program:  ; 1.1: &D5EA
        call    prob_reset_variable_linked_list_pointers
        ld      hl,VARBASE        ;BASIC5: the variables start at VARBASE
        ld      (address_of_start_of_Variables_and_DEF_FN),hl
        ld      (address_of_start_of_Arrays_area_),hl
        ld      (address_of_start_of_free_space_),hl
        ret

;;=prob reset variable linked list pointers
;zero 36h bytes at adb7
prob_reset_variable_linked_list_pointers:  ; 1.1: &D5FA
        ld      hl,linked_list_headers_for_variables
        ld      a,$36
        call    zero_A_bytes_at_HL

;;=reset array linked list headers
;zero 6 bytes at aded
reset_array_linked_list_headers:  ; 1.1: &D602
        ld      hl,real_array_linked_list_head
        ld      a,$06

;;=zero A bytes at HL
zero_A_bytes_at_HL:  ; 1.1: &D607
        ld      (hl),$00
        inc     hl
        dec     a
        jr      nz,zero_A_bytes_at_HL;(-$06)
        ret

;;===================================
;;=clear DEFFN list and reset variable types and pointers
clear_DEFFN_list_and_reset_variable_types_and_pointers:  ; 1.1: &D60E
        ld      hl,$0000          ;##LIT##
        ld      (DEFFN_linked_list_head),hl
        jp      reset_variable_types_and_pointers

;;===================================
;;=get VarFN area and FN list head ptr
get_VarFN_area_and_FN_list_head_ptr:  ; 1.1: &D617
        ld      a,$5b             ;91 Returns with HL=&ade6

;;=get VarFN area and list head ptr
;Calculates an address for a linked list header relative to &ad35
;Entry: A=a value between &41 .. &5b, i.e. one of 'A'..'Z','[' (that final entry is for DEF FNs)
;Exit: BC=addr of variables/DEF FN area -1
;HL=address (based on A) in the BASIC data area of a pointer to a linked list
;HL=&ad35 + (A*2) = (&adb7 - ('A' * 2)) + (A * 2)
;where &adb7 is the block of data for the variable linked list headers
get_VarFN_area_and_list_head_ptr:  ; 1.1: &D619
        ld      bc,(address_of_start_of_Variables_and_DEF_FN)
        dec     bc                ;A=&41   |&5b
        add     a,a               ;A=&82   |&b6  A=A*2
        add a,linked_list_headers_for_variables - ('A' * 2) and $ff;formula version
;OLDd61f c635      add     a,$35            ;A=&b7   |&eb. A=A*2+53
        ld      l,a               ;L=&b7   |&eb
        adc a,linked_list_headers_for_variables >> 8;formula version
;OLDd622 cead      adc     a,$ad            ;A=&(1)64|$(1)98 (ie. carry)  173
        sub     l                 ;A=&ad   |$ad
        ld      h,a               ;HL=&adb7|&adeb
        ret

;;===================================
;;=get array area and array list head ptr for type
;Usually (always?) called with A=a variable data type
;Entry: A=variable data type (which equals a variable data size) = 2,3 or 5
;Exit: BC=addr of arrays area -1
;HL=address (based on A) in the BASIC data area (adef, adf1, or aded) of
;a pointer for a linked list of arrays of the given type
;Calculates: HL=&aded + (((A and 3) - 1) * 2)
get_array_area_and_array_list_head_ptr_for_type:  ; 1.1: &D627
        ld      bc,(address_of_start_of_Arrays_area_)
        dec     bc                ;A=   2  |  3  |  5    (int|string|real)
        and     $03               ;A=   2  |  3  |  1
        dec     a                 ;A=   1  |  2  |  0
        add     a,a               ;A=   2  |  4  |  0
        add     a,real_array_linked_list_head and 255;formula version
;OLDd630 c6ed      add     a,$ed            ;A= $ef  |$f1  |$ed  I.e add a,$aded and $ff
        ld      l,a               ;L= $ef  |$f1  |$ed
        adc     a,real_array_linked_list_head >> 8;formula version
;OLDd633 cead      adc     a,$ad            ;A= $19c |$19e |$19a (i.e. carry)  I.e. adc a,&aded shr 8
        sub     l                 ;A= $ad  |$ad  |$ad
        ld      h,a               ;HL=$adef|$adf1|$aded -> addresses in BASIC data area!
        ret

;;===================================
;;=defreal a to z
defreal_a_to_z:  ; 1.1: &D638
        ld      bc,$415a          ;'A''Z' - letter range
        ld      e,$05             ;REAL data type

;;=def letters BC to type E
;DEFs the type of a range of variables
;B=start of letter range ('A' to 'Z')
;C=end of letter range ('A' to 'Z')
;E=variable type (2,3,5)
def_letters_BC_to_type_E:  ; 1.1: &D63D
        ld      a,c
        sub     b                 ;calc number of items to set
        jr      c,raise_syntax_error_B;(+$3d)
        push    hl
        inc     a
        ld      hl,table_of_DEFINT_ - 'A';Relative to start of DEFxxxx table
        ld      b,$00
        add     hl,bc             ;HL=last item in range

_def_letters_bc_to_type_e_8:  ; 1.1: &D649
        ld      (hl),e
        dec     hl
        dec     a
        jr      nz,_def_letters_bc_to_type_e_8;(-$05) Loop

        pop     hl
        ret

;;======================================================
;; command DEFSTR

command_DEFSTR:  ; 1.1: &D650
        ld      e,$03             ;String type
        jr      do_DEFtype        ;(+$06)

;;=============================================================================
;; command DEFINT

command_DEFINT:  ; 1.1: &D654
        ld      e,$02             ;Int type
        jr      do_DEFtype        ;(+$02)

;;=============================================================================
;; command DEFREAL
command_DEFREAL:  ; 1.1: &D658
        ld      e,$05             ;Real type

;;-----------------------------------------------------------------------------
;;=do DEFtype
do_DEFtype:  ; 1.1: &D65A
        ld      a,(hl)
        call    test_if_letter    ;is a alphabetical letter?
        jr      nc,raise_syntax_error_B;(+$1e)
        ld      c,a
        ld      b,a
        call    get_next_token_skipping_space;get next token skipping space
        cp      $2d               ;'-' - range of values
        jr      nz,_do_deftype_13 ;(+$0c)
        call    get_next_token_skipping_space;get next token skipping space
        call    test_if_letter    ;is a alphabetical letter?
        jr      nc,raise_syntax_error_B;(+$0d)
        ld      c,a
        call    get_next_token_skipping_space;get next token skipping space

_do_deftype_13:  ; 1.1: &D675
        call    def_letters_BC_to_type_E
        call    next_token_if_prev_is_comma
        jr      c,do_DEFtype      ;(-$23) comma = more items in list
        ret

;;=raise Syntax Error
raise_syntax_error_B:  ; 1.1: &D67E
        jp      Error_Syntax_Error;Error: Syntax Error

;;=raise Subscript out of range
raise_Subscript_out_of_range:  ; 1.1: &D681
        call    byte_following_call_is_error_code
        defb $09                  ;Inline error code: Subscript out of range

;;=raise Array already dimensioned
raise_Array_already_dimensioned:  ; 1.1: &D685
        call    byte_following_call_is_error_code
        defb $0a                  ;Inline error code: Array already dimensioned

;;========================================================================
;; BAR command or implicit LET
BAR_command_or_implicit_LET:  ; 1.1: &D689
        cp      $f8               ;'|'
        jp      z,BAR_command

;;========================================================================
;; command LET

command_LET:  ; 1.1: &D68E
        call    parse_and_find_or_create_a_var;Find (or alloc) the variables
        push    de                ;Preserve address(?)
        call    next_token_if_equals_sign;Test for '=' sign
        call    eval_expression   ;Evaluate the new value
        ld      a,b
        ex      (sp),hl           ;Retrieve the address
        call    copy_accumulator_to_atHL_as_type_B;Store the new value (also stores a string if appropriate)
        pop     hl                ;Retrieve code pointer
        ret

;;=copy accumulator to atHL as type B
copy_accumulator_to_atHL_as_type_B:  ; 1.1: &D69F
        ld      b,a
        call    get_accumulator_data_type
        cp      b
        ld      a,b
        call    nz,convert_accumulator_to_type_in_A
;;=copy accumulator to atHL
copy_accumulator_to_atHL:  ; 1.1: &D6A8
        call    is_accumulator_a_string
        jp      nz,copy_numeric_accumulator_to_atHL;It's a number
        push    hl                ;Otherwise it's a string
        call    _copy_accumulator_to_strings_area_4;Store string to strings area
        pop     de
        jp      copy_value_atHL_to_atDE_accumulator_type

;;========================================================================
;; command DIM

command_DIM:  ; 1.1: &D6B6
        call    do_DIM_item
        call    next_token_if_prev_is_comma
        jr      c,command_DIM     ;(-$08) Comma = more items in list
        ret

;;===================================================
;The variable/array/deffn token is followed by a pointer into the variables/arrays/deffn area.
;At reset this value is cleared to zero. Here we read the value. If it's set then add it to the base address,
;if not the search the relevant linked list to: find it; store the found value (and possibly clarify the variables type)
;(depeding on the routine) allocate space if the item isn't already created.

;;=parse and find or create a var
;Returns DE = address of variables value
parse_and_find_or_create_a_var:  ; 1.1: &D6BF
        call    parse_var_type_and_name
        call    convert_var_or_array_offset_into_address
        jr      c,get_accum_data_type_in_A_B_and_C;(+$42) variable offset set -> return
        jr      find_var_and_alloc_if_not_found;(+$28) variable offset not set -> find (and maybe alloc)

;;=parse and find var
parse_and_find_var:  ; 1.1: &D6C9
        call    parse_var_type_and_name
        call    convert_var_or_array_offset_into_address
        jr      c,get_accum_data_type_in_A_B_and_C;(+$38) variable offset set -> return
        push    hl
        ld      a,c
        call    get_VarFN_area_and_list_head_ptr;search list of vars (list depends on type)
        call    find_var_in_FN_or_var_linked_lists
        jr      pop_hl_and_get_accum_data_type_in_A_B_and_C_;(+$2d) return

;;=parse and find or create an FN
parse_and_find_or_create_an_FN:  ; 1.1: &D6DB
        call    parse_var_type_and_name
        jr      c,add_offset_to_addr_in_var_FN_area;(+$21) variable offset set -> add offset and return
        push    hl
        call    get_VarFN_area_and_FN_list_head_ptr;search list of DEF FNs
        call    _prob_find_item_in_linked_list_2
        call    nc,prob_alloc_space_for_a_DEF_FN;not found - alloc
        jr      pop_hl_and_get_accum_data_type_in_A_B_and_C_;(+$1c)

;;=parse and find or alloc FOR var
parse_and_find_or_alloc_FOR_var:  ; 1.1: &D6EC
        call    parse_var_type_and_name
        jr      c,add_offset_to_addr_in_var_FN_area;(+$10) variable offset set -> return

;;=find var and alloc if not found
find_var_and_alloc_if_not_found:  ; 1.1: &D6F1
        push    hl
        ld      a,c
        call    get_VarFN_area_and_list_head_ptr;search list of variables (list depends on type)
        call    find_var_in_FN_or_var_linked_lists
        ld      a,(accumulator_data_type)
        call    nc,prob_alloc_space_for_new_var;not found - alloc
        jr      pop_hl_and_get_accum_data_type_in_A_B_and_C_;(+$07)

;;=add offset to addr in var FN area
add_offset_to_addr_in_var_FN_area:  ; 1.1: &D701
        push    hl
        ld      hl,(address_of_start_of_Variables_and_DEF_FN)
        dec     hl
        add     hl,de
        ex      de,hl

;;=pop hl and get accum data type in A B and C
pop_hl_and_get_accum_data_type_in_A_B_and_C_:  ; 1.1: &D708
        pop     hl

;;=get accum data type in A B and C
get_accum_data_type_in_A_B_and_C:  ; 1.1: &D709
        ld      a,(accumulator_data_type)
        ld      b,a
        ld      c,a
        ret

;;============================
;;prob just skip over variable
prob_just_skip_over_variable:  ; 1.1: &D70F
        call    parse_var_type_and_name
        call    skip_over_batched_braces
        jr      get_accum_data_type_in_A_B_and_C;(-$0e)

;;==================================
;;=find var in FN or var linked lists
;Appears to check multiple lists? Maybe depends on variable type
find_var_in_FN_or_var_linked_lists:  ; 1.1: &D717
        push    de
        push    hl
        ld      hl,(FN_param_end) ;Are we in an FN?
        ld      a,h
        or      l
        jr      z,prob_find_item_in_linked_list;(+$10) Nope - just check regular variables
        inc     hl                ;otherwise check variable linked list for the FN...
        inc     hl
        push    bc
        ld      bc,$0000          ;which uses an absolute address (well, an offset from zero) ##LIT##
        call    find_named_item_in_linked_list
        pop     bc                ;and then check the regular variable linked list
        jr      nc,prob_find_item_in_linked_list;(+$04)
        pop     af
        pop     af
        scf
        ret

;;=prob find item in linked list
;finds an item within a single list
prob_find_item_in_linked_list:  ; 1.1: &D730
        pop     hl
        pop     de

_prob_find_item_in_linked_list_2:  ; 1.1: &D732
        push    de                ;this entry point searches DEF FNs list
        push    hl
        call    find_named_item_in_linked_list
        pop     hl
        jr      c,_prob_find_item_in_linked_list_9;(+$02)
        pop     de
        ret

_prob_find_item_in_linked_list_9:  ; 1.1: &D73C
        pop     hl
        jp      prob_store_offset_into_code

;;==================================
;;find named item in linked list
;BC=start of linked list
;HL=ptr to offset into list - item is at BC + (HL)
;($AE0E) addr of ASCIIZ name to compare to
;Type must match that of the accumulator
;EXIT: Carry set if item found
;(If found):
;HL = address of start of item
;DE = address of items data area (address after type specifier)

;Table format:
;Word: Offset (from BC) of next item in table (or zero if end of list)
;ASCIIZ string: item name
;Byte: Item type (2/3/5)
;Data area

find_named_item_in_linked_list:  ; 1.1: &D740
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        or      h
        ret     z                 ;Offset? is zero - end of list (or empty list)

        add     hl,bc             ;Add offset to start of table
        push    hl
        inc     hl                ;Step over (pointer) to string (var name)
        inc     hl                ;Ptr = offset of next item?
        ld      de,(poss_cached_addrvariable_name_address_o);Address of another string

_find_named_item_in_linked_list_11:  ; 1.1: &D74E
        ld      a,(de)            ;Compare ASCII7 string at HL to that at DE
        cp      (hl)
        jr      nz,_find_named_item_in_linked_list_23;(+$0d) Char doesn't match - fail
        inc     hl                ;Next char
        inc     de
        rla                       ;Is bit 7 set?
        jr      nc,_find_named_item_in_linked_list_11;(-$09) Loop for next char if not

        ld      a,(accumulator_data_type);Does the type also match?
        dec     a
        xor     (hl)
        and     $07
        ex      de,hl
_find_named_item_in_linked_list_23:  ; 1.1: &D75F
        pop     hl                ;Retrieve start address of item = ptr to next item
        jr      nz,find_named_item_in_linked_list;(-$22) Not a match, loop.
        inc     de                ;DE = ptr to the items data
        scf
        ret

;;=poss step over string
poss_step_over_string:  ; 1.1: &D765
        ld      d,h
        ld      e,l
        inc     hl
        inc     hl
_poss_step_over_string_4:  ; 1.1: &D769
        bit     7,(hl)
        inc     hl
        jr      z,_poss_step_over_string_4;(-$05)
        ret

;;=prob alloc space for a DEF FN
prob_alloc_space_for_a_DEF_FN:  ; 1.1: &D76F
        ld      a,$02
        call    prob_alloc_space_for_new_var
        dec     de
        ld      a,(de)
        or      $40
        ld      (de),a
        inc     de
        ret

;;=prob alloc space for new var
prob_alloc_space_for_new_var:  ; 1.1: &D77B
        push    de
        push    hl
        push    bc
        push    af
        call    count_length_of_cached_string
        push    af
        ld      hl,(address_of_start_of_Arrays_area_)
        ex      de,hl
        call    unknown_alloc_and_move_memory_up
        call    prob_grow_variables_space_ptrs_by_BC
        pop     af
        call    copy_cached_string_and_store_data_type
        pop     bc

        xor     a                 ;Zero B bytes
_prob_alloc_space_for_new_var_14:  ; 1.1: &D793
        dec     hl
        ld      (hl),a
        djnz    _prob_alloc_space_for_new_var_14;(-$04)

        pop     bc
        ex      (sp),hl
        call    poss_update_list_headers
        pop     de
        pop     hl

;;=prob store offset into code
;stores the newly found/created variable/fn/array offset into the code where it is referenced
prob_store_offset_into_code:  ; 1.1: &D79E
        inc     hl
        ld      a,e
        sub     c
        ld      (hl),a
        call    prog_wt           ;BASIC5: and into the program
        inc     hl
        ld      a,d
        sbc     a,b
        ld      (hl),a
        call    prog_wt
        scf
        ret

;;=count length of cached string
count_length_of_cached_string:  ; 1.1: &D7A8
        add     a,$03
        ld      c,a
        ld      hl,(poss_cached_addrvariable_name_address_o);Address of cached string
        xor     a                 ;Count length of string
        ld      b,a
_count_length_of_cached_string_5:  ; 1.1: &D7B0
        inc     bc
        inc     a
        bit     7,(hl)
        inc     hl
        jr      z,_count_length_of_cached_string_5;(-$07)
        ret

;;=copy cached string and store data type
copy_cached_string_and_store_data_type:  ; 1.1: &D7B8
        ld      h,d
        ld      l,e
        add     hl,bc
        push    hl
        push    de
        inc     de
        inc     de
        ld      hl,(poss_cached_addrvariable_name_address_o)
        call    copy_bytes_LDIR__Acount_HLsource_DEdest;; copy bytes (A=count, HL=source, DE=dest)
        ld      a,(accumulator_data_type)
        dec     a
        ld      (de),a
        inc     de
        ld      b,d
        ld      c,e
        pop     de
        pop     hl
        ret

;;=poss update list headers
poss_update_list_headers:  ; 1.1: &D7D0
        ld      a,(hl)
        ld      (de),a
        ld      a,e
        sub     c
        ld      (hl),a
        inc     hl
        ld      a,(hl)
        push    af
        ld      a,d
        sbc     a,b
        ld      (hl),a
        pop     af
        inc     de
        ld      (de),a
        inc     de
        ret

;;==================================
;;do DIM item
do_DIM_item:  ; 1.1: &D7E0
        call    parse_var_type_and_name;skip over the array name...
        ld      a,(hl)            ;...and we should have an open brace (either type)
        cp      $28               ;'('
        jr      z,_do_dim_item_6  ;(+$05)
        xor     $5b               ;'['
        jp      nz,Error_Syntax_Error;Error: Syntax Error

_do_dim_item_6:  ; 1.1: &D7ED
        call    read_array_dimensions
        push    hl
        push    bc
        ld      a,(accumulator_data_type)
        call    get_array_area_and_array_list_head_ptr_for_type;Is the array already dimmed? Go look for it
        call    find_named_item_in_linked_list
        jp      c,raise_Array_already_dimensioned;if so, error

        pop     bc
        ld      a,$ff
        call    create_and_alloc_space_for_array;and create it
        pop     hl
        ret

;;=convert var or array offset into address
;allocates space for array if needed
;Entry: DE=offset into variables or arrays tables, unless:
;Carry set if the address has stored in the code, and DE = offset of element
;Exit: DE=absolute address of var/FN/array element data
convert_var_or_array_offset_into_address:  ; 1.1: &D806
        push    af
        ld      a,(hl)            ;token after variable name/type
        cp      $28               ;'('
        jr      z,get_array_element_address;(+$10)
        xor     $5b               ;'['
        jr      z,get_array_element_address;(+$0c)
        pop     af
        ret     nc

        push    hl                ;variable of FN
        ld      hl,(address_of_start_of_Variables_and_DEF_FN)
        dec     hl
        add     hl,de
        ex      de,hl
        pop     hl
        scf
        ret

;;=get array element address
;allocates space for array if needed
get_array_element_address:  ; 1.1: &D81C
        call    read_array_dimensions;push array dimensions onto execution stack;count in B
        pop     af
        push    hl
        jr      nc,_get_array_element_address_8;(+$07)
        ld      hl,(address_of_start_of_Arrays_area_);address stored in code (which means it's a constant value??)
        dec     hl
        add     hl,de             ;get absolute address
        jr      _get_array_element_address_20;(+$15)

_get_array_element_address_8:  ; 1.1: &D82A
        push    bc
        push    de
        ld      a,(accumulator_data_type)
        call    get_array_area_and_array_list_head_ptr_for_type;try and find the array
        call    find_named_item_in_linked_list
        jr      nc,_get_array_element_address_24;(+$0f) not found - create it
        inc     de
        inc     de
        pop     hl
        call    prob_store_offset_into_code
        pop     bc
        ex      de,hl
_get_array_element_address_20:  ; 1.1: &D83F
        ld      a,b               ;number of dimensions
        sub     (hl)              ;compare with stored value
        jp      nz,raise_Subscript_out_of_range
        jr      _get_array_element_address_30;(+$0a)

_get_array_element_address_24:  ; 1.1: &D846
        pop     hl                ;create array
        pop     bc
        xor     a
        call    create_and_alloc_space_for_array
        call    prob_store_offset_into_code
        ex      de,hl

_get_array_element_address_30:  ; 1.1: &D850
        ld      de,$0000          ;we now have the address of the array ##LIT##
        ld      b,(hl)            ;get number of dimensions

        inc     hl                ;point to size of first dimension
_get_array_element_address_33:  ; 1.1: &D855
        push    hl                ;read size of dimension
        push    de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        call    pop_word_off_execution_stack;pop index into dimension
        call    compare_HL_DE     ;HL=DE? validate
        jp      nc,raise_Subscript_out_of_range;index * size of dimension?
        ex      (sp),hl
        call    do_16x16_multiply_with_overflow
        pop     de
        add     hl,de             ;add to offset -> new offset
        ex      de,hl
        pop     hl
        inc     hl
        inc     hl
        djnz    _get_array_element_address_33;(-$1a) loop for more dimensions

        ex      de,hl
        ld      b,h               ;Multiply index by element size
        ld      c,l
        ld      a,(accumulator_data_type)
        sub     $03
        jr      c,_get_array_element_address_59;(+$04)
        add     hl,hl
        jr      z,_get_array_element_address_59;(+$01)
        add     hl,hl
_get_array_element_address_59:  ; 1.1: &D87D
        add     hl,bc
        add     hl,de
        ex      de,hl
        pop     hl
        scf
        ret

;;=read array dimensions
;reads array dimensions and pushes them onto the execution stack
;B returns the number of dimensions
read_array_dimensions:  ; 1.1: &D883
        push    de
        call    get_next_token_skipping_space;get next token skipping space
        ld      a,(accumulator_data_type)

        push    af
        ld      b,$00             ;B=number of dimensions
_read_array_dimensions_5:  ; 1.1: &D88D
        call    eval_expr_as_positive_int_or_error;Read value
        push    hl
        ld      a,$02             ;push value onto the execution stack
        call    possibly_alloc_A_bytes_on_execution_stack
        ld      (hl),e
        inc     hl
        ld      (hl),d
        pop     hl

        inc     b                 ;inc dimension counter
        call    next_token_if_prev_is_comma;any more?
        jr      c,_read_array_dimensions_5;(-$13) if so, loop
        ld      a,(hl)            ;finish list with brackets of either type
        cp      $29               ;')'
        jr      z,_read_array_dimensions_21;(+$05)
        cp      $5d               ;']'
        jp      nz,Error_Syntax_Error;otherwise, Error: Syntax Error

_read_array_dimensions_21:  ; 1.1: &D8AA
        call    get_next_token_skipping_space;get next token skipping space
        pop     af
        ld      (accumulator_data_type),a
        pop     de
        ret

;;=create and alloc space for array
;B=number of dimensions
;Sizes of each dimension are pushed on the execution stack
create_and_alloc_space_for_array:  ; 1.1: &D8B3
        push    hl
        ld      (RAM_ae0d),a
        push    bc
        ld      a,b
        add     a,a
        add     a,$03
        call    count_length_of_cached_string
        push    af
        ld      hl,(address_of_start_of_free_space_)
        ex      de,hl
        call    unknown_alloc_and_move_memory_up;Move data up out of the way
        pop     af
        call    copy_cached_string_and_store_data_type;Copy/store array name and type
        ld      h,b
        ld      l,c
        pop     bc
        push    de
        inc     hl
        inc     hl
        ld      a,(accumulator_data_type)
        ld      e,a
        ld      d,$00

        ld      (hl),b            ;number of dimensions (and loop counter)
        push    hl
        inc     hl

_create_and_alloc_space_for_array_25:  ; 1.1: &D8DA
        push    de                ;Loop for each dimension
        ld      a,(RAM_ae0d)
        or      a
        ld      de,$000a
        ex      de,hl
        call    nz,pop_word_off_execution_stack;pop size of this dimension
        ex      de,hl
        inc     de
        ld      (hl),e            ;store dimension size
        inc     hl
        ld      (hl),d
        inc     hl
        ex      (sp),hl
        call    do_16x16_multiply_with_overflow;size of this dimension?
        jp      c,raise_Subscript_out_of_range

        ex      de,hl
        pop     hl
        djnz    _create_and_alloc_space_for_array_25;(-$1d) loop for more dimensions

        ld      b,d               ;Restore the following memory
        ld      c,e
        ld      d,h
        ld      e,l
        call    _unknown_alloc_and_move_memory_up_1
        ld      (address_of_start_of_free_space_),hl

        push    bc                ;Clear BC bytes of memory - cleanup? zero allocated space?
_create_and_alloc_space_for_array_50:  ; 1.1: &D902
        dec     hl
        ld      (hl),$00
        dec     bc
        ld      a,b
        or      c
        jr      nz,_create_and_alloc_space_for_array_50;(-$08)

        pop     bc
        pop     hl
        ld      e,(hl)
        ld      d,a
        ex      de,hl
        add     hl,hl
        inc     hl
        add     hl,bc
        ex      de,hl
        dec     hl
        dec     hl
        ld      (hl),e            ;store pointer to next item in list?
        inc     hl
        ld      (hl),d
        inc     hl
        ex      (sp),hl
        ex      de,hl

        ld      a,(accumulator_data_type)
        call    get_array_area_and_array_list_head_ptr_for_type
        call    poss_update_list_headers;and update list header?
        pop     de
        pop     hl
        ret

;;=pop word off execution stack
pop_word_off_execution_stack:  ; 1.1: &D927
        ld      a,$02
        call    probably_remove_A_bytes_off_execution_stack_and_get_address
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ret

;;=================================
;;parse var type and name
;if the offset is set within the variables token data, returns it in DE and skips over the name,
;otherwise copies the variables name onto the execution stack and sets (&ae0e) to point to the first char,
;and returns the first letter in uppercase in C
;Carry set if we're returning the offset.
;Entry: HL=pointer to variable definition, token data
;Exit:DE=value (offset)
;C=first letter of name converted to upper case
;Carry set if offset found
parse_var_type_and_name:  ; 1.1: &D931
        call    set_accum_type_from_variable_type_atHL;Set accumulator to match variable token type
        inc     hl
        ld      e,(hl)            ;read var offset into DE
        inc     hl
        ld      d,(hl)
        ld      a,d
        or      e
        jr      z,copy_var_name_onto_exec_stack;(+$0a) if offset is zero we need to find offset

_parse_var_type_and_name_8:  ; 1.1: &D93C
        inc     hl                ;skip over var name (ends with bit 7 set)
        ld      a,(hl)
        rla
        jr      nc,_parse_var_type_and_name_8;(-$05)

        call    get_next_token_skipping_space;get next token skipping space
        scf
        ret

;;=copy var name onto exec stack
;;Parse variable name onto execution stack, set (AE0E) as a poiner to it
;Exit: C=first letter of name converted to uppercase
copy_var_name_onto_exec_stack:  ; 1.1: &D946
        dec     hl
        dec     hl                ;HL now ponts to variable type token
        ex      de,hl
        pop     bc
        ld      hl,(poss_cached_addrvariable_name_address_o);Old top of execution stack?
        push    hl
        ld      hl,_copy_var_name_onto_exec_stack_15;##LABEL##
        push    hl                ;!!!Push code address onto stack - not sure where this comes out!!!
        push    bc
        ex      de,hl
        push    hl
        call    copy_var_name_onto_execution_stack
        ld      (poss_cached_addrvariable_name_address_o),de
        pop     de
        ret

_copy_var_name_onto_exec_stack_15:  ; 1.1: &D95E
        push    hl
        ld      hl,(poss_cached_addrvariable_name_address_o)
        call    set_execution_stack_next_free_ptr
        pop     hl
        ex      (sp),hl
        ld      (poss_cached_addrvariable_name_address_o),hl
        pop     hl
        ret

;;=======================================
;;=copy var name onto execution stack
;Entry: DE=address of a variable type token
;Exit: C=first letter of name converted to uppercase
copy_var_name_onto_execution_stack:  ; 1.1: &D96C
        push    hl
        ld      a,(hl)            ;Get var type
        inc     hl
        inc     hl
        inc     hl                ;HL=pointer to var name
        ld      c,(hl)            ;First char of name
        res     5,c               ;To upper case
        ex      (sp),hl
        cp      $0b
        jr      c,do_the_name_copying;(+$17) variable type is known

;establish the variables type ... and poke that into the variables token data
        ld      a,c               ;Get index into DEFtype table...
        and     $1f
        add     a,$f2             ;...which starts at ADF3
        ld      e,a
        adc     a,$ad
        sub     e
        ld      d,a
        ld      a,(de)            ;Type from DEFtype table
        ld      (accumulator_data_type),a
        ld      (hl),$0d          ;Set the vars type as real/unspecified
        call    prog_wt           ;BASIC5: and into the program
        cp      $05               ;Real?
        jr      z,do_the_name_copying;(+$03)

        add     a,$09             ;Set the variables type (as no suffix defined)
        ld      (hl),a
        call    prog_wt

;;=do the name copying
do_the_name_copying:  ; 1.1: &D990
        pop     de
        ld      a,$28             ;Max name length??
        call    possibly_alloc_A_bytes_on_execution_stack
        push    hl
        ld      b,$29

_do_the_name_copying_5:  ; 1.1: &D999
        dec     b
        jp      z,Error_Syntax_Error;Error: Syntax Error (name too long)

        ld      a,(de)            ;Copy char
        inc     de
        and     $df               ;Convert to upper case
        ld      (hl),a
        inc     hl
        rla                       ;Bit 7 set? (Last char)
        jr      nc,_do_the_name_copying_5;(-$0d) Loop for next char

        call    set_execution_stack_next_free_ptr;Push onto execution stack
        ex      de,hl
        dec     hl
        pop     de
        jp      get_next_token_skipping_space;get next token skipping space

;;==============================================
;;=set accum type from variable type atHL
;variable data type tokens = 2/3/4 if have suffix, $b/$c/$d if no suffix
set_accum_type_from_variable_type_atHL:  ; 1.1: &D9AF
        ld      a,(hl)
        cp      $0b               ;No suffix
        jr      c,_set_accum_type_from_variable_type_athl_4;(+$02)
        add     a,$f7             ;Subtract 9
_set_accum_type_from_variable_type_athl_4:  ; 1.1: &D9B6
        cp      $04               ;REAL type token
        jr      z,set_accum_type_as_REAL;(+$09)
        jr      nc,raise_syntax_error_C;(+$04)
        cp      $02               ;INT type token
        jr      nc,set_accumulator_type;(+$05)

;;=raise Syntax Error
raise_syntax_error_C:  ; 1.1: &D9C0
        jp      Error_Syntax_Error;Error: Syntax Error

;;=set accum type as REAL
set_accum_type_as_REAL:  ; 1.1: &D9C3
        ld      a,$05
;;=set accumulator type
set_accumulator_type:  ; 1.1: &D9C5
        ld      (accumulator_data_type),a
        ret

;;=========================================
;;=update array list heads
;iterate over all arrays and update the list heads (there's one for each data type 2,3,5)
;works by:
;reset heads to nil
;works from start to arrays area
;for each array, update list head for that type
;until end of arrays area
;so, each list head will now point to the last array for it's type
update_array_list_heads:  ; 1.1: &D9C9
        call    reset_array_linked_list_headers
        ld      hl,(address_of_start_of_free_space_);get bounds of arrays area
        ex      de,hl
        ld      hl,(address_of_start_of_Arrays_area_)
_update_array_list_heads_4:  ; 1.1: &D9D3
        call    compare_HL_DE     ;HL=DE?
        ret     z                 ;end once we go beyond end of arrays area

        push    de                ;DE = start of arrays area
        call    poss_step_over_string;skip over array name...
        ld      a,(hl)            ;...to get to type
        inc     hl
        and     $07
        inc     a
        push    hl                ;HL=start of current item
        call    get_array_area_and_array_list_head_ptr_for_type;get list head ptr for item type
        call    poss_update_list_headers;update head ptr to current item
        pop     hl                ;back to start of item
        ld      e,(hl)            ;read offset ptr to next item
        inc     hl
        ld      d,(hl)
        inc     hl
        add     hl,de             ;add offset to start of arrays area
        pop     de                ;retrieve start of arrays area
        jr      _update_array_list_heads_4;(-$1d) next

;;========================================================================
;; command ERASE

command_ERASE:  ; 1.1: &D9F0
        call    reset_variable_types_and_pointers
_command_erase_1:  ; 1.1: &D9F3
        call    do_ERASE_parameter
        call    next_token_if_prev_is_comma
        jr      c,_command_erase_1;(-$08) loop if more parameters
        ret

;;=do ERASE parameter
do_ERASE_parameter:  ; 1.1: &D9FC
        call    parse_var_type_and_name;find the array
        push    hl
        ld      a,(accumulator_data_type)
        call    get_array_area_and_array_list_head_ptr_for_type
        call    find_named_item_in_linked_list
        jp      nc,Error_Improper_Argument;Error: Improper Argument (array not dimmed)

        ex      de,hl
        ld      c,(hl)            ;offset to next item
        inc     hl
        ld      b,(hl)
        inc     hl
        add     hl,bc             ;calc size of item
        call    BC_equal_HL_minus_DE;BC = HL-DE
        call    move_lower_memory_down;move other items to fill gap
        call    prob_grow_array_space_ptrs_by_BC
        call    update_array_list_heads;rebuild list pointers??
        pop     hl
        ret

;;============================
;;=clear FN params data
clear_FN_params_data:  ; 1.1: &DA20
        ld      hl,$0000          ;##LIT##
        ld      (FN_param_end),hl
        ld      (FN_param_start),hl
        ret

;;=push FN header on execution stack
;DE=address of the DEF FN for this FN
push_FN_header_on_execution_stack:  ; 1.1: &DA2A
        push    hl
        ld      hl,(FN_param_start)
        ex      de,hl
        ld      a,$06
        call    possibly_alloc_A_bytes_on_execution_stack
        ld      (FN_param_start),hl
        ld      (hl),e            ;store address of DEF FN
        inc     hl
        ld      (hl),d
        inc     hl
        xor     a
        ld      (hl),a            ;store zero
        inc     hl
        ld      (hl),a            ;store zero
        inc     hl
        ld      de,(FN_param_end)
        ld      (hl),e            ;store end of FN params
        inc     hl
        ld      (hl),d
        pop     hl
        ret

;;=copy FN param start to FN param end
copy_FN_param_start_to_FN_param_end:  ; 1.1: &DA49
        push    hl                ;Called after pushing all params on exec stack
        ld      hl,(FN_param_start)
        ld      (FN_param_end),hl
        pop     hl
        ret

;;=remove FN data from stack
remove_FN_data_from_stack:  ; 1.1: &DA52
        ld      hl,(FN_param_start);free our data off the exec stack
        call    set_execution_stack_next_free_ptr
        ld      e,(hl)            ;read and restore previous param_start
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      (FN_param_start),de
        inc     hl                ;step over list header
        inc     hl
        ld      e,(hl)            ;read and restore prev param_end
        inc     hl
        ld      d,(hl)
        ex      de,hl
        ld      (FN_param_end),hl
        ret

;;=push FN parameter on execution stack
;An FN parameter uses the same data structures a regular variable. I.e a linked list
;this allocates space, copies the name and type, and updates the relevant list pointers
push_FN_parameter_on_execution_stack:  ; 1.1: &DA6A
        push    hl
        ld      a,$02             ;alloc space for link to next item
        call    possibly_alloc_A_bytes_on_execution_stack
        ex      (sp),hl
        call    set_accum_type_from_variable_type_atHL
        call    copy_var_name_onto_execution_stack
        ex      (sp),hl
        ex      de,hl
        ld      hl,(FN_param_start)
        inc     hl
        inc     hl
        ld      bc,$0000          ;##LIT##
        call    poss_update_list_headers
        ld      a,(accumulator_data_type);variable type (and byte-size)
        ld      b,a
        inc     a                 ;add a byte for data type descriptor
        call    possibly_alloc_A_bytes_on_execution_stack;alloc space for variable type and data
        ld      a,b
        dec     a
        ld      (hl),a            ;store the data type
        inc     hl
        ex      de,hl
        pop     hl
        ret

;;=iterate all string variables
;iterates through all string variables and calls the code in DE for each one.
iterate_all_string_variables:  ; 1.1: &DA93
        ld      hl,(FN_param_start);start with any FNs, if present

;;=FN stack loop
FN_stack_loop:  ; 1.1: &DA96
        ld      a,h
        or      l
        jr      z,iterate_all_main_variables;(+$0e) no/end of/ FNs, do main variables
        ld      c,(hl)            ;pointer to next FN data block on stack
        inc     hl
        ld      b,(hl)
        inc     hl
        push    bc
        ld      bc,$0000          ;FN pointers are relative to start of memory ##LIT##
        call    iterate_all_strings_in_a_linked_list
        pop     hl
        jr      FN_stack_loop     ;(-$12)

;;=iterate all main variables
iterate_all_main_variables:  ; 1.1: &DAA8
        ld      bc,$1a41          ;B=number of linked lists. C=index of first one ('A')
;;=var linked list headers loop
var_linked_list_headers_loop:  ; 1.1: &DAAB
        push    bc
        ld      a,c               ;list index
        call    get_VarFN_area_and_list_head_ptr;get list header (and base for offsets)
        call    iterate_all_strings_in_a_linked_list
        pop     bc
        inc     c                 ;next index
        djnz    var_linked_list_headers_loop;(-$0c) loop

                                  ;now do array linked lists
        ld      a,$03             ;string type
        call    get_array_area_and_array_list_head_ptr_for_type;get list header for string arrays (and base for offsets)
        push    hl

;;=array linked list loop
array_linked_list_loop:  ; 1.1: &DABD
        pop     hl                ;walk each item in the linked list
        ld      c,(hl)            ;get offset for first/next item
        inc     hl
        ld      b,(hl)
        ld      a,b
        or      c
        ret     z                 ;end of list

        ld      hl,(address_of_start_of_Arrays_area_)
        dec     hl
        add     hl,bc             ;absolute address of item
        push    hl
        push    de
        call    poss_step_over_string;step over array name and type
        pop     de
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      b,(hl)            ;BC=size of array data?
        inc     hl
        push    hl                ;current
        add     hl,bc             ;array end
        ex      (sp),hl           ;stack=array end/HL=current
        ld      c,(hl)            ;C=number of dimensions
        inc     hl
        ld      b,$00             ;BC=number of dimensions
        add     hl,bc             ;step over dimensions data
        add     hl,bc             ;HL=first element of array
        pop     bc                ;BC=end of elements data

;;=array elements loop
array_elements_loop:  ; 1.1: &DADE
        call    compare_HL_BC     ;HL=BC?
        jr      z,array_linked_list_loop;(-$26) next item in list
        call    read_string_data_and_call_callback
        inc     hl
        jr      array_elements_loop;(-$0b)

;;=iterate all strings in a linked list
iterate_all_strings_in_a_linked_list:  ; 1.1: &DAE9
        ld      a,(hl)            ;offset of next item
        inc     hl
        ld      h,(hl)
        ld      l,a
        or      h
        ret     z                 ;end of list

        add     hl,bc             ;add base to offset
        push    hl
        push    de
        call    poss_step_over_string;step over variable name
        pop     de
        ld      a,(hl)            ;type??
        inc     hl
        and     $07
        cp      $02               ;type must be 2??? that's int, not strings!!
        call    z,read_string_data_and_call_callback;do callback
        pop     hl
        jr      iterate_all_strings_in_a_linked_list;(-$19) loop

;;=read string data and call callback
read_string_data_and_call_callback:  ; 1.1: &DB02
        push    bc
        push    de
        ld      a,(hl)            ;length
        inc     hl
        ld      c,(hl)            ;address
        inc     hl
        ld      b,(hl)
        push    hl
        ex      de,hl
        or      a
        call    nz,JP_HL          ;JP (HL) - dispatch callback
        pop     hl
        pop     de
        pop     bc
        ret
