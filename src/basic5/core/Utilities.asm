;; Utilities.asm - in ROM A (the core) only
compare_HL_BC:  ; 1.1: &FFDE
        ld      a,h
        sub     b
        ret     nz
        ld      a,l
        sub     c
        ret

;;=========================================================
;; BC equal HL minus DE
;
;; HL,DE preserved
;; flags corrupt

copy_bytes_LDIR__Acount_HLsource_DEdest:  ; 1.1: &FFEC
        ld      c,a
        ld      b,$00
;; BC = count

;;+--------------------------------------------------------------
;; copy bytes LDIR (BC=count, HL=source, DE=dest)
;; BC=0?
copy_bytes_LDIR_BCcount_HLsource_DEdest:  ; 1.1: &FFEF
        ld      a,b
        or      c
        ret     z

;; copy if BC<>0
        ldir
        ret

;;=========================================================
;; copy bytes LDDR (BC=count, HL=source, DE=dest)
;; BC=0?
copy_bytes_LDDR_BCcount_HLsource_DEdest:  ; 1.1: &FFF5
        ld      a,b
        or      c
        ret     z
;; copy if BC<>0
        lddr
        ret

;;=========================================================
;; JP (HL)
JP_HL:  ; 1.1: &FFFB
        jp      (hl)

;;=========================================================
;; JP (BC)
JP_DE:  ; 1.1: &FFFE
        push    de
        ret
;;--------------------------------------------------------------
