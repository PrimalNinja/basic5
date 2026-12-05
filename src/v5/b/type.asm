;; type.asm - TYPE "file"[, range][, #stream]: an ASCII file's text, straight from the file
;; (the program and variables in memory are left alone).
;;
;; The range is in the file's own line numbers, from 1: n, n-m, -m or n- (as LIST's). The
;; lines go to the stream (#0 if none), as LIST's do. A CR, an LF or a CR LF ends a line; a
;; &1A (or the file's end) ends the file. Control characters other than TAB (a space) aren't
;; sent. A file with a header that isn't ASCII (a tokenised program, a binary) is a File type
;; error. Escape pauses and a second Escape breaks, as in LIST.

ty_from         equ     SPILLBUF+60     ;the range
ty_to           equ     SPILLBUF+62
ty_line         equ     SPILLBUF+64     ;the line being read (from 1)
ty_stream       equ     SPILLBUF+66
ty_lf           equ     SPILLBUF+67     ;1: an LF now is the end of a CR LF
ty_col          equ     SPILLBUF+68     ;1: something of this line has been sent

;;=TYPE "file"[, range][, #stream]
cmd_type:
        call    file_name               ;B = the name's length (in FNAME_BUF)
        push    bc
        ld      de,1
        ld      (ty_from),de
        ld      de,$ffff
        ld      (ty_to),de
        xor     a
        ld      (ty_stream),a
        call    skipsp
        cp      ','
        jr      nz,_ty_end
        call    nextc
        cp      '#'
        jr      z,_ty_stream
        call    ty_range
        call    skipsp
        cp      ','
        jr      nz,_ty_end
        call    nextc
_ty_stream:
        call    eval_stream_needed
        ld      (ty_stream),a
_ty_end:
        call    end_or_error
        pop     bc
        push    hl
        ld      de,FNAME_BUF
        call    open_in
        ld      a,1
        ld      (loading),a             ;(an error from here abandons the file)
        ld      a,(in_type_f)
        and     $0e
        cp      $06                     ;ASCII
        ld      a,E_FILETYPE
        jp      nz,error
        ld      a,(ty_stream)
        call    set_out_stream
        ld      hl,1
        ld      (ty_line),hl
        xor     a
        ld      (ty_lf),a
        ld      (ty_col),a
        call    ty_in_range
        call    c,list_escape
_ty_char:
        call    CAS_IN_CHAR
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        jr      nc,_ty_nc
        cp      $1a
        jr      z,_ty_done
        cp      13
        jr      z,_ty_eol
        cp      10
        jr      nz,_ty_text
        ld      a,(ty_lf)               ;(an LF after a CR: nothing)
        or      a
        jr      nz,_ty_crlf
        ld      a,10
        jr      _ty_eol
_ty_crlf:
        xor     a
        ld      (ty_lf),a
        jr      _ty_char
_ty_text:
        ld      c,a
        xor     a
        ld      (ty_lf),a
        call    ty_in_range
        jr      nc,_ty_char
        ld      a,c
        cp      9
        jr      nz,_ty_notab
        ld      a,' '
_ty_notab:
        cp      ' '
        jr      c,_ty_char
        call    out_char
        ld      a,1
        ld      (ty_col),a
        jr      _ty_char
_ty_eol:                                ;a line's end: on to the next
        ld      (ty_lf),a               ;(13: an LF may follow; 0 after an LF)
        cp      10
        jr      nz,_ty_eol_cr
        xor     a
        ld      (ty_lf),a
_ty_eol_cr:
        call    ty_in_range
        call    c,out_newline
        xor     a
        ld      (ty_col),a
        ld      hl,(ty_line)
        inc     hl
        ld      (ty_line),hl
        ld      de,(ty_to)              ;past the range: the end
        ex      de,hl
        or      a
        sbc     hl,de
        jr      c,_ty_done
        call    ty_in_range
        call    c,list_escape
        jr      _ty_char
_ty_nc:
        cp      $1a                     ;the end ("soft" or not)
        jr      z,_ty_done
        cp      $0f
        jp      nz,file_error
_ty_done:
        ld      a,(ty_col)              ;(a last line with no end of its own)
        or      a
        call    nz,out_newline
        xor     a
        ld      (loading),a
        call    CAS_IN_CLOSE
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        call    select_stream_0
        pop     hl
        ret

;;=ty in range
;C if the line being read (ty_line) is in the range. A, DE changed.
ty_in_range:
        push    hl
        ld      hl,(ty_line)
        ld      de,(ty_from)
        or      a
        sbc     hl,de
        jr      c,_tir_no               ;before it
        ld      hl,(ty_to)
        ld      de,(ty_line)
        or      a
        sbc     hl,de
        ccf                             ;C: line <= to
        pop     hl
        ret
_tir_no:
        or      a
        pop     hl
        ret

;;=ty range
;HL at n, n-m, -m or n- (numbers as the tokeniser keeps them): ty_from, ty_to.
ty_range:
        cp      $f5                     ;-m
        jr      z,_tyr_to
        call    ty_num
        jp      nz,syntax_error
        ld      (ty_from),de
        ld      (ty_to),de
        call    skipsp
        cp      $f5
        ret     nz                      ;just n
        ld      de,$ffff                ;n- (unless an m follows)
        ld      (ty_to),de
_tyr_to:
        call    nextc
        call    ty_num
        ret     nz
        ld      (ty_to),de
        ret

;;=ty num
;HL at a number (a digit token, a byte, a word or a line number): Z, DE = it, HL after it.
;NZ if it isn't one.
ty_num:
        ld      a,(hl)
        cp      $0e
        jr      c,_tyn_no
        cp      $18
        jr      nc,_tyn_byte
        sub     $0e                     ;0-9
        ld      e,a
        ld      d,0
        inc     hl
        cp      a
        ret
_tyn_byte:
        cp      $19
        jr      nz,_tyn_word
        inc     hl
        ld      e,(hl)
        ld      d,0
        inc     hl
        cp      a
        ret
_tyn_word:
        cp      $1a
        jr      z,_tyn_w
        cp      $1e
        jr      nz,_tyn_no
_tyn_w:
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        cp      a
        ret
_tyn_no:
        or      1
        ret
