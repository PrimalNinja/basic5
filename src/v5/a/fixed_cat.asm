;; fixed_cat.asm - an entry at a fixed address, for disc ROMs written for BASIC 1.1.
;; UniDOS far-calls &D297 in the BASIC ROM for its |CAT. Placed by v5.asm (ds up to &D297).

bas_cat:                                ;&D297: CAT the current drive (as the CAT statement)
        jp      cmd_cat
