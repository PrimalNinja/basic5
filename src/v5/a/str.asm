;; str.asm - strings: the heap (from free_end up to HIMEM), the garbage collector, and joining
;; and comparing. A string's descriptor is its length and its address (3 bytes).
;; Every string in use has its descriptor in a variable, an array, the value stack, FAC or ARG,
;; so the garbage collector can find them all and move the strings to the top of the heap.

;;=str alloc
;C = a length: DE = room for that many bytes in the heap (String space full if there's none,
;even after a garbage collection). Any other string can move (look again at descriptors).
str_alloc:
        ld      b,0
        call    _str_alloc_try
        ret     nc
        push    bc
        call    garbage_collect
        pop     bc
        call    _str_alloc_try
        ret     nc
        ld      a,E_STRSPACE
        jp      error
_str_alloc_try:                         ;NC: DE = room
        ld      hl,(free_end)
        or      a
        sbc     hl,bc
        ret     c
        ex      de,hl
        ld      hl,(hi_arr_end)
        push    bc
        ld      bc,64                   ;(a little between the arrays and the strings)
        add     hl,bc
        pop     bc
        ex      de,hl
        push    hl
        or      a
        sbc     hl,de
        pop     de
        ret     c
        ld      (free_end),de
        ret

;;=str make new
;FAC (a string) is made a string of its own (copied if it's a variable's), so it can be kept.
str_make_new:
        ld      a,(str_new)
        or      a
        ret     nz
        ld      a,(fac)
        or      a
        ret     z                       ;"" needs no room
        ld      c,a
        call    str_alloc               ;DE = the room
        ld      a,(fac)
        ld      c,a
        ld      b,0
        ld      hl,(fac+1)
        ld      (fac+1),de
        ldir
        ld      a,1
        ld      (str_new),a
        ret

;;=fac set str
;FAC = the string of length C at DE, a new one.
fac_set_str:
        ld      a,c
        ld      (fac),a
        ld      (fac+1),de
        ld      a,T_STR
        ld      (fac_t),a
        ld      a,1
        ld      (str_new),a
        ret

;;=new str
;C = a length: a new string of that length in FAC (DE = its bytes, to fill in).
new_str:
        push    hl
        push    bc
        call    str_alloc
        pop     bc
        call    fac_set_str
        pop     hl
        ret

;;=string literal
;HL at '"': FAC = the string (copied to the heap), HL after the closing '"'.
string_literal:
        inc     hl
        push    hl
        ld      c,0
_string_literal_len:
        ld      a,(hl)
        or      a
        jr      z,_string_literal_end
        cp      '"'
        jr      z,_string_literal_end
        inc     hl
        inc     c
        jr      _string_literal_len
_string_literal_end:
        call    new_str                 ;DE = the room
        pop     hl
        ld      a,c
        or      a
        jr      z,_string_literal_copied
        ld      b,0
        ldir
_string_literal_copied:
        ld      a,(hl)
        or      a
        ret     z
        inc     hl                      ;past the closing '"'
        ret

;;=str concat
;ARG + FAC (strings). (The text pointer is on the stack, from binary_op.)
str_concat:
        ld      a,(arg)
        ld      hl,fac
        add     a,(hl)
        jr      c,_str_concat_long
        ld      c,a
        call    str_alloc               ;DE = the room (ARG and FAC may have moved)
        ld      hl,(arg+1)
        ld      a,(arg)
        or      a
        jr      z,_str_concat_right
        ld      c,a
        ld      b,0
        ldir
_str_concat_right:
        ld      hl,(fac+1)
        ld      a,(fac)
        ld      c,a
        or      a
        jr      z,_str_concat_done
        ld      b,0
        ldir
_str_concat_done:
        ld      a,(arg)
        ld      hl,fac
        add     a,(hl)
        ld      c,a
        ex      de,hl
        ld      b,0
        or      a
        sbc     hl,bc
        ex      de,hl                   ;DE = the start
        call    fac_set_str
        pop     hl
        ret
_str_concat_long:
        ld      a,E_STRLONG
        jp      error

;;=str compare
;A = -1, 0 or 1 as ARG is before, the same as, or after FAC (strings, by character code).
str_compare:
        ld      hl,(arg+1)
        ld      de,(fac+1)
        ld      a,(arg)
        ld      b,a
        ld      a,(fac)
        ld      c,a
_str_compare_loop:
        ld      a,b
        or      a
        jr      z,_str_compare_arg_end
        ld      a,c
        or      a
        jr      z,_str_compare_after    ;FAC ended first
        ld      a,(de)
        cp      (hl)
        jr      c,_str_compare_after    ;ARG's character is bigger
        jr      nz,_str_compare_before
        inc     hl
        inc     de
        dec     b
        dec     c
        jr      _str_compare_loop
_str_compare_arg_end:
        ld      a,c
        or      a
        ret     z                       ;the same
_str_compare_before:
        ld      a,-1
        ret
_str_compare_after:
        ld      a,1
        ret

;;========================================================================== garbage collection
;;=garbage collect
;All the strings in use moved to the top of the heap, in order; free_end up to the lowest.
garbage_collect:
        push    hl
        push    de
        push    bc
        ld      hl,(str_end)
        ld      (gc_top),hl             ;where the next string goes (below this)
        ld      (gc_limit),hl           ;strings below this are still to move
_gc_round:
        ld      hl,0
        ld      (gc_best),hl
        ld      hl,_gc_find
        call    gc_roots
        ld      hl,(gc_best)
        ld      a,h
        or      l
        jr      z,_gc_done
        ld      (gc_old),hl
        ld      ix,(gc_bestd)
        ld      c,(ix+0)
        ld      b,0                     ;its length
        ld      hl,(gc_top)
        or      a
        sbc     hl,bc
        ld      (gc_new),hl
        ld      (gc_top),hl
        ex      de,hl                   ;DE = the new place
        ld      hl,(gc_old)
        ld      (gc_limit),hl
        or      a
        sbc     hl,de
        jr      z,_gc_fix               ;it's there already
        ld      hl,(gc_old)             ;move it up: from the top end down
        add     hl,bc
        dec     hl
        ex      de,hl
        add     hl,bc
        dec     hl
        ex      de,hl
        lddr
_gc_fix:
        ld      hl,_gc_relocate
        call    gc_roots
        jr      _gc_round
_gc_done:
        ld      hl,(gc_top)
        ld      (free_end),hl
        pop     bc
        pop     de
        pop     hl
        ret

_gc_find:                               ;DE = a descriptor: the best yet if its string is the
        ld      a,(de)                  ;highest below gc_limit (and in the heap)
        or      a
        ret     z
        ex      de,hl
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      b,(hl)                  ;BC = its address
        dec     hl
        dec     hl
        ex      de,hl
        ld      hl,(free_end)
        dec     hl
        or      a
        sbc     hl,bc
        ret     nc                      ;below the heap
        ld      hl,(gc_limit)
        dec     hl
        or      a
        sbc     hl,bc
        ret     c                       ;at or above the limit
        ld      hl,(gc_best)
        or      a
        sbc     hl,bc
        ret     nc                      ;not higher than the best
        ld      (gc_best),bc
        ld      (gc_bestd),de
        ret

_gc_relocate:                           ;DE = a descriptor: if its string was at gc_old, it's at gc_new now
        ld      a,(de)
        or      a
        ret     z
        ex      de,hl
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      b,(hl)
        push    hl
        ld      hl,(gc_old)
        or      a
        sbc     hl,bc
        pop     hl
        ret     nz
        ld      bc,(gc_new)
        ld      (hl),b
        dec     hl
        ld      (hl),c
        ret

;;=gc roots
;HL = a routine: it's called with DE = each string descriptor in use (it may change AF, BC,
;DE and HL).
gc_roots:
        ld      (gc_cb),hl
        ;the variables
        ld      b,26
        ld      hl,var_heads
_gc_roots_lists:
        push    bc
        push    hl
_gc_roots_var:
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        or      h
        jr      z,_gc_roots_list_end
        push    hl
        inc     hl
        inc     hl
        call    skip_name
        ld      a,(hl)
        inc     hl
        cp      T_STR
        ex      de,hl
        call    z,gc_call
        pop     hl
        jr      _gc_roots_var
_gc_roots_list_end:
        pop     hl
        inc     hl
        inc     hl
        pop     bc
        djnz    _gc_roots_lists
        ;the arrays: below VAREND, then above HIBASE
        ld      hl,(free_start)
        ld      (arr_walk_end),hl
        ld      hl,(arr_start)
        call    _gc_roots_arrays
        ld      hl,(hi_arr_end)
        ld      (arr_walk_end),hl
        ld      hl,HIBASE
        call    _gc_roots_arrays
        jr      _gc_roots_arrays_done
_gc_roots_arrays:
_gc_roots_array:
        ex      de,hl
        ld      hl,(arr_walk_end)
        or      a
        sbc     hl,de
        ex      de,hl
        ret     z
        call    skip_name
        ld      a,(hl)                  ;its type
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      b,(hl)
        inc     hl                      ;HL = the dimensions byte, BC = the size from here
        push    hl
        add     hl,bc
        ex      (sp),hl                 ;stack: the next array
        cp      T_STR
        jr      nz,_gc_roots_array_next
        ld      a,(hl)                  ;skip the dimensions
        add     a,a
        inc     a
        ld      e,a
        ld      d,0
        add     hl,de
        ex      de,hl                   ;DE = the first element
_gc_roots_element:
        pop     hl
        push    hl
        or      a
        sbc     hl,de
        jr      z,_gc_roots_array_next
        push    de
        call    gc_call
        pop     de
        inc     de
        inc     de
        inc     de
        jr      _gc_roots_element
_gc_roots_array_next:
        pop     hl
        jr      _gc_roots_array
_gc_roots_arrays_done:
        ;the value stack
        ld      hl,VSTACK
_gc_roots_vstack:
        ex      de,hl
        ld      hl,(vsp)
        or      a
        sbc     hl,de
        ex      de,hl
        jr      z,_gc_roots_vstack_done
        ld      a,(hl)
        inc     hl
        cp      T_STR
        push    hl
        ex      de,hl
        call    z,gc_call
        pop     hl
        ld      de,5
        add     hl,de
        jr      _gc_roots_vstack
_gc_roots_vstack_done:
        ld      a,(fac_t)
        cp      T_STR
        ld      de,fac
        call    z,gc_call
        ld      a,(arg_t)
        cp      T_STR
        ld      de,arg
        ret     nz
gc_call:
        push    bc
        push    hl
        ld      hl,(gc_cb)
        call    _gc_call_hl
        pop     hl
        pop     bc
        ret
_gc_call_hl:
        jp      (hl)

;;========================================================================== FRE
;;=fre space
;HL = the free bytes: below VAREND, and between the high arrays and the strings.
fre_space:
        ld      hl,(free_end)
        ld      de,(hi_arr_end)
        or      a
        sbc     hl,de
        ex      de,hl
        ld      hl,VAREND
        ld      bc,(free_start)
        or      a
        sbc     hl,bc
        add     hl,de
        ret

;;=set himem fix
;A gc_roots callback for set_himem (ROM B): it has to be in ROM A, where gc_roots calls it.
set_himem_fix:                          ;for MEMORY (set_himem in ROM B): DE = a descriptor: its address moves too
        ld      a,(de)
        or      a
        ret     z
        ex      de,hl
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ex      de,hl
        push    de
        ld      de,(gc_new)
        add     hl,de
        ex      de,hl
        pop     hl
        ld      (hl),d
        dec     hl
        ld      (hl),e
        ret
