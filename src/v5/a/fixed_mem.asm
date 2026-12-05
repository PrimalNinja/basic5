;; fixed_mem.asm - an entry at a fixed address, for disc ROMs written for BASIC 1.1.
;; UniDOS far-calls this in the BASIC ROM to borrow memory below HIMEM (|COPY, FORMAT), and
;; reads HIMEM itself at &AE5E (where BASIC5 keeps it too). Placed by v5.asm.

bas_setmemory:                          ;&F56E: DE = the new HIMEM (as MEMORY); Memory full if it can't
        push    de                      ;(UniDOS counts on DE still being the new HIMEM afterwards)
        ex      de,hl
        call    set_himem
        pop     de
        ld      h,d
        ld      l,e
        ret
