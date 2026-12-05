;; var.asm - variables, arrays and DEF FN.
;; Main RAM from VARBASE to VAREND: the simple variables (they never move, so the text can cache
;; where each is), then the arrays (they move up when a variable is made). An array that doesn't
;; fit there goes above HIBASE, below the strings (which come down from HIMEM).
;;  a variable: next (2), name (upper case, bit 7 on its last character), type, value
;;  an array:   name, type, size (2: the bytes after it), dimensions (1), each dimension's
;;              count (2 each), the elements
;;  a DEF FN:   next (2), name, type, the definition's program address (2) and length (1)
;; In the text a variable is: its type token (&02 %, &03 $, &04 !, &0B-&0D none), 2 bytes of
;; cache (the variable's offset from VARBASE, plus 1), its name (bit 7 on the last character).

;;=clear vars
;No variables, arrays, DEF FNs or strings. All types real again. (Every variable's cache in
;the program goes too: a cache is trusted when its type matches, so none may be left over.)
clear_vars:
        call    clear_var_caches
        ld      hl,VARBASE
        ld      (var_start),hl
        ld      (arr_start),hl
        ld      (free_start),hl
        ld      hl,HIBASE
        ld      (hi_arr_end),hl
        ld      hl,(str_end)
        ld      (free_end),hl
        ld      hl,var_heads
        ld      b,26*2+2                ;the lists and fn_head
_clear_vars_heads:
        ld      (hl),0
        inc     hl
        djnz    _clear_vars_heads
        ld      hl,def_types
        ld      b,26
_clear_vars_types:
        ld      (hl),T_REAL
        inc     hl
        djnz    _clear_vars_types
        ret

;;=var type of
;HL at a variable's type token: C = its type (2, 3 or 5), var_letter = its first letter (0-25),
;var_name = the address of its name. HL kept.
var_type_of:
        push    hl
        ld      a,(hl)
        inc     hl
        inc     hl
        inc     hl
        ld      (var_name),hl
        ld      c,a
        ld      a,(hl)
        and     $1f
        dec     a                       ;A-Z / a-z: 0-25
        ld      (var_letter),a
        ld      a,c
        cp      $04
        jr      c,_var_type_set         ;2 or 3
        ld      c,T_REAL
        jr      z,_var_type_set
        push    de
        ld      a,(var_letter)          ;no suffix: DEFINT/DEFSTR/DEFREAL decide
        ld      e,a
        ld      d,0
        ld      hl,def_types
        add     hl,de
        ld      c,(hl)
        pop     de
_var_type_set:
        ld      a,c
        ld      (var_type),a
        pop     hl
        ret

;;=skip name
;HL at a name: HL after it (after the character with bit 7 set).
skip_name:
        bit     7,(hl)
        inc     hl
        jr      z,skip_name
        ret

;;=get var ref
;HL at a variable (its type token), with a subscript list if it's an array element:
;DE = the address of its value, A = its type (2, 3, 5), HL after it. Made if new.
;(var_name, var_type and var_letter are set as var_type_of sets them.)
get_var_ref:
        ld      a,(hl)                  ;its type token
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)                  ;DE = its cache
        inc     hl
        ld      (var_name),hl
        cp      $04
        jr      c,_gvr_type             ;2 (%) or 3 ($)
        ld      a,T_REAL
        jr      z,_gvr_type             ;(!)
        push    de                      ;no suffix: DEFINT/DEFSTR/DEFREAL decide
        ld      a,(hl)
        and     $1f
        dec     a
        ld      e,a
        ld      d,0
        push    hl
        ld      hl,def_types
        add     hl,de
        ld      a,(hl)
        pop     hl
        pop     de
_gvr_type:
        ld      (var_type),a
_gvr_skip:                              ;past the name
        bit     7,(hl)
        inc     hl
        jr      z,_gvr_skip
        ld      a,(hl)
        cp      ' '
        call    z,skipsp
        cp      '('
        jr      z,_gvr_array
        cp      '['
        jr      z,_gvr_array
        ld      a,d                     ;the cache: VARBASE-1 + it is the variable
        or      e
        jr      z,_gvr_search
        push    hl
        ld      hl,VARBASE-1            ;(the cache holds the offset of the variable's type byte)
        add     hl,de
        ld      a,(var_type)
        cp      (hl)
        jr      nz,_gvr_stale           ;(DEFINT and the like change what a name means)
        inc     hl                      ;the value
        ex      de,hl
        pop     hl
        ret
_gvr_stale:
        pop     hl
_gvr_search:                            ;find it (or make it), and cache where it is
        push    hl
        ld      hl,(var_name)
        ld      a,(hl)
        and     $1f
        dec     a
        ld      (var_letter),a
        call    find_var                ;HL = the variable (its next link), Z if found
        call    nz,make_var
        inc     hl
        inc     hl
        call    skip_name               ;HL = its type byte
        push    hl
        ld      bc,-(VARBASE-1)
        add     hl,bc
        ex      de,hl                   ;DE = its offset + 1
        ld      hl,(var_name)
        dec     hl
        ld      (hl),d
        dec     hl
        ld      (hl),e
        pop     hl
        inc     hl                      ;(the type)
        ex      de,hl                   ;DE = the value
        pop     hl
        ld      a,(var_type)
        ret
_gvr_array:
        push    hl
        ld      hl,(var_name)
        ld      a,(hl)
        and     $1f
        dec     a
        ld      (var_letter),a
        pop     hl
        jp      array_element           ;HL at the bracket

;;=clear var caches
;Every variable's cache in the program back to 0 (none). The window's block is kept.
clear_var_caches:
        ld      a,(win_blk)
        push    af
        call    prog_first
_cvc_line:
        jr      z,_cvc_done
        push    hl
        ld      de,4
        add     hl,de
        call    zero_caches
        pop     hl
        call    line_next
        jr      _cvc_line
_cvc_done:
        pop     af
        jp      sel_blk

;;=zero caches
;HL at a line's tokens: each variable's cache in them = 0.
zero_caches:
        ld      a,(hl)
        or      a
        ret     z
        cp      $02
        jr      c,_zc_next
        cp      $0e
        jr      nc,_zc_next
        inc     hl
        ld      (hl),0
        inc     hl
        ld      (hl),0
        dec     hl
        dec     hl
_zc_next:
        call    skip_item
        jr      zero_caches

;;=skipsp keep
;A = the first character at HL that isn't a space; HL moves past the spaces.
skipsp_keep     equ     skipsp

;;=find var
;var_name/var_type/var_letter set: HL = the variable and Z, or NZ if there's none.
find_var:
        ld      a,(var_letter)
        add     a,a
        ld      e,a
        ld      d,0
        ld      hl,var_heads
        add     hl,de
_find_var_next:
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        or      h
        jr      z,_find_var_none
        push    hl
        inc     hl
        inc     hl
        call    match_name
        jr      nz,_find_var_no
        ld      a,(var_type)
        cp      (hl)
        jr      nz,_find_var_no
        pop     hl
        ret                             ;Z
_find_var_no:
        pop     hl
        jr      _find_var_next
_find_var_none:
        dec     a                       ;NZ
        ret

;;=match name
;HL at a stored name: Z if it's the same name as var_name's (letters in either case), HL
;after the stored name. NZ if not (HL on the first character that differs). BC, DE kept.
match_name:
        push    de
        ld      de,(var_name)
_match_name_loop:
        ld      a,(de)
        xor     (hl)
        jr      z,_match_name_same
        cp      $20                     ;(only bit 5 differs: the same letter in the other case?)
        jr      nz,_match_name_end
        ld      a,(hl)
        and     $5f
        cp      'A'
        jr      c,_match_name_no
        cp      'Z'+1
        jr      nc,_match_name_no
_match_name_same:
        ld      a,(hl)
        inc     de
        inc     hl
        bit     7,a
        jr      z,_match_name_loop
        xor     a                       ;Z
_match_name_end:
        pop     de
        ret
_match_name_no:
        or      1                       ;NZ
        pop     de
        ret

;;=upper name char
;A = a name character (bit 7 may be set): the same in upper case.
upper_name_char:
        push    bc
        ld      c,a
        and     $7f
        cp      'a'
        jr      c,_upper_name_same
        cp      'z'+1
        jr      nc,_upper_name_same
        ld      a,c
        sub     $20
        pop     bc
        ret
_upper_name_same:
        ld      a,c
        pop     bc
        ret

;;=name length
;B = the length of var_name's name. HL kept.
name_length:
        push    hl
        ld      hl,(var_name)
        ld      b,0
_name_length_loop:
        inc     b
        bit     7,(hl)
        inc     hl
        jr      z,_name_length_loop
        pop     hl
        ret

;;=make var
;A new variable (var_name, var_type, var_letter), at the end of the variables (the arrays
;move up). Exit: HL = it.
make_var:
        call    name_length
        ld      a,(var_type)
        add     a,b
        add     a,3                     ;next, name, type, value
        ld      c,a
        ld      b,0
        push    bc
        call    make_room_vars          ;HL = the room (BC bytes at arr_start's old place)
        pop     bc
        push    hl
        call    zero_bytes              ;(HL, BC bytes)
        pop     hl
        push    hl
        ld      a,(var_letter)          ;link it at the head of its list
        add     a,a
        ld      e,a
        ld      d,0
        ex      de,hl
        ld      bc,var_heads
        add     hl,bc                   ;HL -> the head
        ld      c,(hl)
        inc     hl
        ld      b,(hl)                  ;BC = the old head
        ld      (hl),d
        dec     hl
        ld      (hl),e
        ex      de,hl                   ;HL = the new variable
        ld      (hl),c
        inc     hl
        ld      (hl),b
        inc     hl
        call    copy_name               ;the name, upper case
        ld      a,(var_type)
        ld      (hl),a
        pop     hl
        ret

;;=copy name
;var_name's name to HL, upper case. HL after it.
copy_name:
        ld      de,(var_name)
_copy_name_loop:
        ld      a,(de)
        ld      (hl),a
        inc     hl
        inc     de
        bit     7,a
        jr      z,_copy_name_loop
        ret

;;=make room vars
;BC bytes more for the variables: the arrays move up. Exit: HL = the new room.
make_room_vars:
        push    bc
        call    need_room               ;Memory full unless BC more fit below the strings
        pop     bc
        ld      hl,(free_start)
        ld      de,(arr_start)
        or      a
        sbc     hl,de                   ;the arrays' size
        push    hl
        ld      hl,(free_start)
        dec     hl                      ;the arrays' last byte
        push    hl
        add     hl,bc
        ex      de,hl                   ;DE = its new place
        pop     hl
        ex      (sp),hl                 ;HL = size; stack: from
        push    bc
        ld      b,h
        ld      c,l
        pop     hl                      ;HL = the room's size
        ex      (sp),hl                 ;HL = from; stack: room
        ld      a,b
        or      c
        jr      z,_make_room_vars_none
        lddr
_make_room_vars_none:
        pop     bc                      ;the room
        ld      hl,(free_start)
        add     hl,bc
        ld      (free_start),hl
        ld      hl,(arr_start)
        push    hl
        add     hl,bc
        ld      (arr_start),hl
        pop     hl
        ret

;;=need room
;BC bytes more must fit below VAREND (Memory full if not).
need_room:
        call    low_room
        ret     nc
        jp      mem_full

;;=low room
;C if BC more bytes don't fit between free_start and VAREND. BC, DE kept.
low_room:
        ld      hl,(free_start)
        add     hl,bc
        ret     c
        push    de
        ex      de,hl
        ld      hl,VAREND
        or      a
        sbc     hl,de
        pop     de
        ret

;;=high room
;BC more bytes for an array above HIBASE: HL = their place (hi_arr_end moved on). They must
;fit below the strings (after a garbage collection if need be), else Memory full.
high_room:
        call    _high_room_test
        jr      nc,_high_room_take
        push    bc
        call    garbage_collect
        pop     bc
        call    _high_room_test
        jp      c,mem_full
_high_room_take:
        ld      hl,(hi_arr_end)
        push    hl
        add     hl,bc
        ld      (hi_arr_end),hl
        pop     hl
        ret
_high_room_test:                        ;C if hi_arr_end + BC + 64 > free_end
        ld      hl,(hi_arr_end)
        add     hl,bc
        ret     c
        ld      de,64
        add     hl,de
        ret     c
        ex      de,hl
        ld      hl,(free_end)
        or      a
        sbc     hl,de
        ret

;;=zero bytes
;BC bytes at HL = 0 (BC can be 0).
zero_bytes:
        ld      a,b
        or      c
        ret     z
        ld      (hl),0
        dec     bc
        ld      a,b
        or      c
        ret     z
        ld      d,h
        ld      e,l
        inc     de
        ldir
        ret

;;=get var value
;HL at a variable: FAC = its value, HL after it. A variable BASIC (no suffix: as BASIC 1.1
;tokenises the word, in a program it saved) is the BASIC function: 5, so one loader runs in both.
get_var_value:
        ld      a,(hl)
        cp      $0d
        jr      nz,_gvv_var
        push    bc
        push    de
        push    hl
        inc     hl                      ;(past the type and its cache: the name)
        inc     hl
        inc     hl
        ld      de,_gvv_basic
        ld      b,5
_gvv_cmp:
        ld      a,(hl)
        and     $df                     ;(any case)
        ex      de,hl
        cp      (hl)
        ex      de,hl
        jr      nz,_gvv_no
        inc     hl
        inc     de
        djnz    _gvv_cmp
        pop     de
        pop     de
        pop     bc
        jp      fn_basic
_gvv_no:
        pop     hl
        pop     de
        pop     bc
_gvv_var:
        call    get_var_ref
        ld      (fac_t),a
        push    hl
        ex      de,hl
        ld      de,fac
        ld      c,a
        ld      b,0
        ldir
        pop     hl
        xor     a
        ld      (str_new),a             ;(a variable's string is not a new one)
        ret

_gvv_basic:
        defb    "BASI","C"+$80

;;=var address
;@variable: FAC = the address of its value.
var_address:
        call    nextc
        cp      $02
        jp      c,syntax_error
        cp      $0e
        jp      nc,syntax_error
        call    get_var_ref
        push    hl
        ex      de,hl
        call    fac_set_uint
        pop     hl
        ret

;;=ref save
;DE = a value's address (from get_var_ref): kept as it can be found again after the arrays
;move (an array element's address is kept as its offset from arr_start). Exit: DE = the
;saved form, with bit 0 of A set for an array element... (A = the type, kept in the high bits)
;The saved form is two words: push them both (BC = the flag).
ref_save:
        push    hl
        ld      hl,(arr_start)
        ex      de,hl
        or      a
        sbc     hl,de                   ;HL = address - arr_start
        jr      c,_ref_save_var
        ex      de,hl
        ld      b,1
        pop     hl
        ret
_ref_save_var:
        add     hl,de
        ex      de,hl
        ld      b,0
        pop     hl
        ret

;;=ref restore
;DE, B from ref_save: DE = the address now.
ref_restore:
        dec     b
        ret     nz
        push    hl
        ld      hl,(arr_start)
        add     hl,de
        ex      de,hl
        pop     hl
        ret

;;=assign
;FAC into the value at DE of type A (converting a number, or Type mismatch).
assign:
        cp      T_STR
        jr      z,_assign_str
        push    af
        ld      a,(fac_t)
        cp      T_STR
        jp      z,type_mismatch
        pop     af
        cp      T_INT
        jr      z,_assign_int
        call    fac_to_real
        ld      hl,fac
        ld      bc,5
        ldir
        ret
_assign_int:
        push    de
        call    fac_to_int
        pop     de
        ex      de,hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        ret
_assign_str:
        ld      a,(fac_t)
        cp      T_STR
        jp      nz,type_mismatch
        push    de
        call    str_make_new            ;FAC's string, copied if it's a variable's
        pop     de
        ld      hl,fac
        ld      bc,3
        ldir
        xor     a
        ld      (str_new),a
        ret

;;========================================================================== arrays
;;=array element
;HL at the bracket after an array's name (var_name, var_type, var_letter set): DE = the
;element's address, A = its type, HL after the closing bracket. The array is made (with 10
;as each dimension's top subscript) if it doesn't exist yet.
array_element:
        call    get_subscripts          ;sub_count, sub_buf
        push    hl
        call    find_array              ;HL = the array's type byte, Z if found
        jr      z,_array_element_have
        ld      a,(sub_count)           ;new: each dimension 0..10
        ld      b,a
        ld      hl,sub_dims
_array_element_dims:
        ld      (hl),11
        inc     hl
        ld      (hl),0
        inc     hl
        djnz    _array_element_dims
        call    make_array
_array_element_have:
        call    element_address         ;DE = the element
        pop     hl
        ld      a,(var_type)
        ret

;;=get subscripts
;HL at '(' or '[': the subscripts (0..32767) into sub_buf, their count into sub_count, HL
;after the closing bracket. var_name, var_type and var_letter are kept (an expression in a
;subscript can look up other variables): they wait on the value stack meanwhile.
get_subscripts:
        push    hl
        ld      hl,var_name-1           ;(a type 0 entry: never a string)
        ld      a,(hl)
        push    af
        ld      (hl),0
        ex      de,hl
        call    push_raw                ;the 6 bytes at DE onto the value stack
        pop     af
        ld      (var_name-1),a
        pop     hl
        ld      b,0
_get_subs_loop:
        push    bc
        call    nextc                   ;past ( [ or ,
        call    eval_int                ;DE (and FAC an integer)
        bit     7,d
        jp      nz,subscript_error
        call    push_fac
        pop     bc
        inc     b
        ld      a,b
        cp      9
        jp      nc,subscript_error
        call    skipsp
        cp      ','
        jr      z,_get_subs_loop
        cp      ')'
        jr      z,_get_subs_end
        cp      ']'
        jp      nz,syntax_error
_get_subs_end:
        inc     hl
        push    hl
        ld      a,b
        ld      (sub_count),a
        add     a,a
        ld      e,a
        ld      d,0
        ld      hl,sub_buf-2
        add     hl,de                   ;the last subscript's place
_get_subs_store:
        push    hl
        call    pop_arg
        pop     hl
        ld      de,(arg)
        ld      (hl),e
        inc     hl
        ld      (hl),d
        dec     hl
        dec     hl
        dec     hl
        djnz    _get_subs_store
        call    pop_arg                 ;the variable's details back
        ld      hl,arg
        ld      de,var_name
        ld      bc,4
        ldir
        pop     hl
        ret

;;=push raw
;The 6 bytes at DE onto the value stack. HL kept.
push_raw:
        push    hl
        push    de
        ld      de,(vsp)
        ld      hl,VSTACK_END-6
        or      a
        sbc     hl,de
        jp      c,_push_fac_full
        pop     hl
        ld      bc,6
        ldir
        ld      (vsp),de
        pop     hl
        ret

;;=find array
;var_name, var_type set: HL = the array's type byte and Z (C if it's above HIBASE), or NZ.
find_array:
        ld      hl,(arr_start)
        ld      de,(free_start)
        call    _find_array_in
        ret     z
        ld      hl,HIBASE
        ld      de,(hi_arr_end)
        call    _find_array_in
        scf
        ret
_find_array_in:                         ;the arrays from HL to DE
        ld      (gc_limit),de
_find_array_loop:
        ex      de,hl
        ld      hl,(gc_limit)
        or      a
        sbc     hl,de
        ex      de,hl
        jr      z,_find_array_none
        call    match_name
        jr      z,_find_array_name
_find_array_skip:
        bit     7,(hl)
        inc     hl
        jr      z,_find_array_skip
        jr      _find_array_next_rec
_find_array_name:
        ld      a,(var_type)
        cp      (hl)
        ret     z
_find_array_next_rec:                   ;HL = the type byte
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        add     hl,de
        jr      _find_array_loop
_find_array_none:
        or      1                       ;NZ
        ret

;;=make array
;A new array (var_name, var_type) with sub_count dimensions whose counts are in sub_dims.
;Exit: HL = its type byte. Memory full if it doesn't fit.
make_array:
        ld      a,(sub_count)           ;the elements: the counts multiplied
        ld      b,a
        ld      hl,sub_dims
        ld      de,1
_make_array_mul:
        ld      c,(hl)
        inc     hl
        ld      a,(hl)
        inc     hl
        push    hl
        push    bc
        ld      h,a
        ld      l,c
        call    umul_check              ;HL = HL * DE, Memory full if it's too big
        ex      de,hl
        pop     bc
        pop     hl
        djnz    _make_array_mul
        ld      a,(var_type)            ;the elements' bytes
        ld      h,0
        ld      l,a
        call    umul_check
        ld      a,(sub_count)
        add     a,a
        inc     a                       ;+ dimensions byte and counts
        ld      c,a
        ld      b,0
        add     hl,bc
        jp      c,mem_full
        push    hl                      ;the size after the size word
        call    name_length
        ld      c,b
        ld      b,0
        add     hl,bc
        inc     hl                      ;+ type
        inc     hl
        inc     hl                      ;+ size word
        jp      c,mem_full
        ld      b,h
        ld      c,l
        call    low_room
        jr      c,_make_array_high
        ld      hl,(free_start)
        push    hl
        add     hl,bc
        ld      (free_start),hl
        pop     hl
        jr      _make_array_room
_make_array_high:
        push    bc
        call    high_room
        pop     bc
_make_array_room:
        push    hl
        call    zero_bytes
        pop     hl
        call    copy_name
        ld      a,(var_type)
        ld      (hl),a
        pop     de                      ;the size
        push    hl                      ;the type byte
        inc     hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ld      a,(sub_count)
        ld      (hl),a
        inc     hl
        ex      de,hl
        ld      hl,sub_dims
        add     a,a
        ld      c,a
        ld      b,0
        ldir
        pop     hl
        ret

;;=umul check
;HL = HL * DE (unsigned); Memory full if it's 65536 or more.
umul_check:
        ld      b,h                     ;(DE's bits from the bottom, done when none are left:
        ld      c,l                     ;an index of 0, or a size of 2 or 5, takes a step or
        ld      hl,0                    ;three, not 16)
_umul_loop:
        ld      a,d
        or      e
        ret     z
        srl     d
        rr      e
        jr      nc,_umul_next
        add     hl,bc
        jp      c,mem_full
_umul_next:
        ld      a,d
        or      e
        ret     z
        sla     c
        rl      b
        jp      c,mem_full
        jr      _umul_loop

;;=element address
;HL = an array's type byte, sub_count and sub_buf the subscripts: DE = the element's address.
;Subscript out of range if the count of subscripts or any subscript is wrong.
element_address:
        inc     hl
        inc     hl
        inc     hl                      ;the dimensions byte
        ld      a,(sub_count)
        cp      (hl)
        jp      nz,subscript_error
        ld      b,a
        inc     hl
        push    hl                      ;the counts
        ld      ix,sub_buf
        ld      de,0                    ;the index so far
_element_loop:
        ld      c,(hl)                  ;this dimension's count
        inc     hl
        ld      a,(hl)
        inc     hl
        push    hl
        push    bc
        ld      h,a
        ld      l,c                     ;HL = count
        ld      c,(ix+0)
        ld      b,(ix+1)                ;BC = the subscript
        push    hl
        or      a
        sbc     hl,bc
        pop     hl
        jp      z,subscript_error
        jp      c,subscript_error
        push    bc
        call    umul_check              ;index * count (HL = count, DE = index)
        pop     bc
        add     hl,bc
        ex      de,hl                   ;DE = index * count + subscript
        pop     bc
        pop     hl
        inc     ix
        inc     ix
        djnz    _element_loop
        ;HL = the first element; DE = the index
        pop     bc                      ;(the counts)
        push    hl
        ex      de,hl
        ld      a,(var_type)
        ld      e,a
        ld      d,0
        call    umul_check
        pop     de
        add     hl,de
        ex      de,hl
        ret

;;========================================================================== DEF FN
;;=DEF FN
;Its record keeps where its parameters (or its =) are in the program; FN runs it there.
cmd_def:
        cp      $e4                     ;FN
        jp      nz,syntax_error
        ld      de,(cur_line)
        ld      a,d
        or      e
        ld      a,E_DIRECT
        jp      z,error
        call    nextc
        cp      $02
        jp      c,syntax_error
        cp      $0e
        jp      nc,syntax_error
        call    var_type_of
        inc     hl
        inc     hl
        inc     hl
        call    skip_name               ;HL = the definition (parameters and =)
        push    hl
        call    find_fn
        jr      z,_def_have
        call    name_length
        ld      a,b
        add     a,6
        ld      c,a
        ld      b,0
        call    make_room_vars          ;HL = the room
        ld      de,(fn_head)
        ld      (fn_head),hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        call    copy_name
        ld      a,(var_type)
        ld      (hl),a
_def_have:                              ;HL = the type byte
        inc     hl
        ex      de,hl
        pop     hl
        call    pos_put                 ;its block and address
        jp      skip_statement

;;=find fn
;var_name, var_type set: HL = the DEF FN's type byte and Z, or NZ.
find_fn:
        ld      hl,fn_head
_find_fn_next:
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        or      h
        jr      z,_find_fn_none
        push    hl
        inc     hl
        inc     hl
        call    match_name
        jr      nz,_find_fn_no
        ld      a,(var_type)
        cp      (hl)
        jr      nz,_find_fn_no
        pop     de                      ;(Z kept)
        ret
_find_fn_no:
        pop     hl
        jr      _find_fn_next
_find_fn_none:
        dec     a
        ret

;;=fn call
;FNname[(arguments)]: the arguments are worked out (onto the value stack), then the
;parameters take them as their values while the definition's expression is worked out where
;it is in the program, and the parameters' own values come back after.
fn_call:
        call    nextc
        cp      $02
        jp      c,syntax_error
        cp      $0e
        jp      nc,syntax_error
        call    var_type_of
        inc     hl
        inc     hl
        inc     hl
        call    skip_name
        push    hl                      ;the caller's text
        call    find_fn
        ld      a,E_FN
        jp      nz,error
        inc     hl                      ;(the type byte is just before the position)
        ex      de,hl                   ;DE -> its position
        pop     hl
        push    de                      ;stack: position
        ld      b,0
        call    skipsp
        cp      '('
        jr      nz,_fn_args_done
_fn_arg:
        push    bc
        call    nextc
        call    eval
        ld      a,(fac_t)
        cp      T_STR
        push    hl
        call    z,str_make_new
        call    push_fac
        pop     hl
        pop     bc
        inc     b
        call    skipsp
        cp      ','
        jr      z,_fn_arg
        cp      ')'
        jp      nz,syntax_error
        inc     hl
_fn_args_done:                          ;B = the count; HL = the caller's text after them
        pop     de                      ;its position
        ld      a,(win_blk)
        push    hl                      ;stack: caller text
        push    af                      ;stack: caller block, caller text
        push    bc
        push    de
        call    pos_get                 ;HL = the definition, its block selected
        pop     de
        pop     bc
        push    de
        push    bc
        ld      c,1                     ;(convert the arguments)
        call    fn_swap                 ;HL after the parameters
        call    skipsp
        cp      $ef                     ;=
        jp      nz,syntax_error
        call    nextc
        call    eval
        pop     bc
        pop     de
        dec     de
        ld      a,(de)                  ;the FN's type
        inc     de
        push    bc
        push    de
        call    fac_convert
        pop     de
        call    pos_get                 ;the definition again
        pop     bc
        push    bc
        ld      c,0                     ;(the values back, as they are)
        call    fn_swap
        pop     bc
        ld      a,b
        or      a
        jr      z,_fn_no_drop
_fn_drop:
        call    drop_vtop
        djnz    _fn_drop
_fn_no_drop:
        pop     af
        cp      $ff
        call    nz,sel_blk
        pop     hl
        ret

;;=fn swap
;HL at an FN definition's parameters, B = how many arguments are on the value stack (the first
;deepest): each parameter's value and its argument swapped (C = 1: the argument converted to the
;parameter's type first). Syntax error if the counts differ. Exit: HL after the parameters.
fn_swap:
        call    skipsp
        ld      a,b
        or      a
        jr      nz,_fn_swap_some
        cp      '('                     ;(A is 0: never... check the text)
        ld      a,(hl)
        cp      '('
        jp      z,syntax_error
        ret
_fn_swap_some:
        cp      '('
        ld      a,(hl)
        cp      '('
        jp      nz,syntax_error
        push    hl
        ld      hl,(vsp)                ;the first argument's entry
        ld      de,-6
        ld      a,b
_fn_swap_back:
        add     hl,de
        djnz    _fn_swap_back
        ld      b,a
        ex      (sp),hl                 ;HL = text; stack: entry
_fn_swap_loop:
        push    bc
        call    nextc                   ;past ( or ,
        call    get_var_ref             ;DE = the value, A = type
        pop     bc
        ex      (sp),hl                 ;HL = entry; stack: text
        push    hl
        push    bc
        push    de
        dec     c
        jr      nz,_fn_swap_noconv
        push    af                      ;convert the argument to type A
        push    hl
        ld      de,fac_t
        ld      bc,6
        ldir
        ld      a,1
        ld      (str_new),a
        pop     hl
        pop     af
        push    hl
        push    af
        call    fac_convert
        pop     af
        pop     de
        push    de
        ld      hl,fac_t
        ld      bc,6
        ldir
        pop     hl
_fn_swap_noconv:
        pop     de
        inc     hl                      ;the entry's value
        ld      b,a
_fn_swap_bytes:
        ld      c,(hl)
        ld      a,(de)
        ld      (hl),a
        ld      a,c
        ld      (de),a
        inc     hl
        inc     de
        djnz    _fn_swap_bytes
        pop     bc
        pop     hl
        ld      de,6
        add     hl,de
        ex      (sp),hl                 ;HL = text; stack: next entry
        call    skipsp
        djnz    _fn_swap_loop
        cp      ')'
        jp      nz,syntax_error
        inc     hl
        pop     de
        ret

;;=fac convert
;FAC to type A (2, 3 or 5): a number converted, a string made new (a copy if it's a variable's).
fac_convert:
        cp      T_STR
        jr      z,_fac_convert_str
        push    af
        call    need_number
        pop     af
        cp      T_INT
        jp      nz,fac_to_real
        push    hl
        call    fac_to_int
        pop     hl
        ret
_fac_convert_str:
        ld      a,(fac_t)
        cp      T_STR
        jp      nz,type_mismatch
        push    hl
        call    str_make_new
        pop     hl
        ret
