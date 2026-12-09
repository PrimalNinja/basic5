;; misc.asm - the other ROM A statements: text windows, memory, CALL, events, SYMBOL, MID$...

;;========================================================================== text streams
;;=txt stream
;An optional "#n," (0-7): that stream selected until txt_end. A = the character after.
txt_stream:
        call    opt_stream              ;A = n
        cp      8
        jp      nc,improper
        push    hl
        push    bc
        push    de
        call    TXT_STR_SELECT
        ld      (old_stream),a
        pop     de
        pop     bc
        pop     hl
        jp      skipsp

;;=txt end
;The stream from before txt_stream back. HL kept.
txt_end:
        push    hl
        ld      a,(old_stream)
        call    TXT_STR_SELECT
        pop     hl
        ret

;;=CLS [#n]
cmd_cls:
        call    txt_stream
        push    hl
        call    sel_main                ;(main RAM at &4000: it may be the screen cleared)
        call    TXT_CLEAR_WINDOW
        call    sel_back
        pop     hl
        jr      txt_end

;;=LOCATE [#n,] x, y
cmd_locate:
        call    txt_stream
        call    eval_byte
        push    af
        call    comma
        call    eval_byte
        pop     de
        push    hl
        ld      h,d
        ld      l,a
        call    TXT_SET_CURSOR
        pop     hl
        jr      txt_end

;;========================================================================== memory
;;=POKE address, value[, 0|1]
cmd_poke:
        call    eval_int16
        push    de
        call    comma
        call    eval_byte
        push    af
        call    skipsp
        ld      c,0
        cp      ','
        jr      nz,_poke_go
        call    nextc
        call    eval_byte
        cp      2
        jp      nc,improper
        ld      c,a
_poke_go:
        pop     af
        pop     de
        push    hl
        ex      de,hl
        ld      b,a
        call    peek_poke_where         ;HL = where, the right RAM selected
        ld      (hl),b
        call    sel_back
        pop     hl
        ret

;;=peek poke where
;HL = an address, C = 0 (main RAM) or 1 (the second 64K): HL = where to read or write it, with
;the right RAM in the window (sel_back after). BC kept... B kept.
peek_poke_where:
        ld      a,c
        or      a
        jr      nz,_ppw_prog
        call    sel_main
        ret
_ppw_prog:
        ld      a,h                     ;the second 64K: blocks 0-3 by the top 2 bits
        rlca
        rlca
        and     3
        push    bc
        push    hl
        ld      c,a
        ld      a,(win_blk)
        push    af
        ld      a,c
        call    sel_blk
        pop     af
        ld      (win_blk),a             ;(sel_back puts the old block back)
        pop     hl
        pop     bc
        ld      a,h
        and     $3f
        or      $40
        ld      h,a
        ret

;;========================================================================== events
;;========================================================================== SYMBOL
;;========================================================================== MID$ =
;;=MID$(var$, start[, n]) = string
cmd_mid:
        call    open_bracket
        cp      $02
        jp      c,syntax_error
        cp      $0e
        jp      nc,syntax_error
        call    get_var_ref
        cp      T_STR
        jp      nz,type_mismatch
        call    ref_save
        push    de
        push    bc
        call    comma
        call    eval_byte
        or      a
        jp      z,improper
        push    af
        ld      a,255
        push    af
        call    skipsp
        cp      ','
        jr      nz,_mid_close
        pop     af
        call    nextc
        call    eval_byte
        push    af
_mid_close:
        call    close_bracket
        call    skipsp
        cp      $ef
        jp      nz,syntax_error
        call    nextc
        call    eval_str
        pop     af
        ld      (us_intd),a             ;n (borrowed bytes)
        pop     af
        ld      (us_count),a            ;start
        pop     bc
        pop     de
        call    ref_restore             ;DE = the variable's descriptor
        push    hl
        ex      de,hl
        ld      a,(us_count)
        dec     a
        ld      c,a                     ;the offset
        ld      a,(hl)                  ;its length
        cp      c
        jp      c,improper
        jp      z,improper              ;(the start must be inside it... BASIC 1.1: Improper)
        sub     c
        ld      b,a                     ;room from the offset
        ld      a,(us_intd)
        cp      b
        jr      nc,_mid_room
        ld      b,a
_mid_room:
        ld      a,(fac)
        cp      b
        jr      nc,_mid_count
        ld      b,a
_mid_count:                             ;B = the characters to replace
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ex      de,hl
        ld      e,c
        ld      d,0
        add     hl,de
        ex      de,hl                   ;DE = where
        ld      hl,(fac+1)
        ld      a,b
        or      a
        jr      z,_mid_done
        ld      c,b
        ld      b,0
        ldir
_mid_done:
        pop     hl
        ret

;;========================================================================== |commands
