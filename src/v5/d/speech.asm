;; speech.asm - a new entry written into the data memory (R:) by an extension ROM, a piece at a
;; time: for BASIC5X.SPEECH (speech/src/speech3x.asm), whose SPEECH PREPARE makes a voice's
;; samples and has nowhere of its own to keep them. It far-calls x_speech at &C022.
;; © 2026 Cyborg Unicorn Pty Ltd
;;
;;   A = 0  HL = a string's descriptor ("R:name"): a new entry of that name is begun (one of
;;          that name already there goes). HL back = the entry, for A = 2.
;;          File already open if a file is being read or written (the caller works in the two
;;          file buffers); Improper argument for S:.
;;   A = 1  DE = bytes, BC = how many: added to it (Data memory full, with what was written
;;          given back, if there's no room)
;;   A = 2  HL = the entry: made, as a binary file with no load or run address
;;   A = 3  given up: what was written is given back
;;
;; Between A = 0 and A = 2 (or 3) nothing else may use the data memory: the tag and the
;; chain being written are in SPILLBUF, as DATA LOAD's are.

;;=x speech
x_speech:
        or      a
        jr      z,_xs_begin
        dec     a
        jr      z,_xs_put
        dec     a
        jr      z,_xs_end
        xor     a                       ;given up
        call    rd_sel
        ld      de,(ROMA.ds_first)
        call    ds_free_chain
        jp      sel_back
_xs_put:                                ;(DATA COPY's writer: a block's first byte by ds_put, the rest of it one LDIR)
        ld      a,b
        or      c
        ret     z
        xor     a                       ;(nothing being read: it stops when these are written)
        ld      hl,ROMA.ds_count
        ld      (hl),a
        inc     hl
        ld      (hl),a
        inc     hl
        ld      (hl),a
        ex      de,hl
        call    _dcp_out
        jp      sel_back
_xs_end:
        push    hl
        ld      a,2
        ld      (ROMA.ds_type),a
        ld      hl,0
        ld      (ROMA.ds_load),hl
        ld      (ROMA.ds_exec),hl
        pop     hl
        ld      de,ROMA.DS_TAG
        jp      ds_new_entry
_xs_begin:
        ld      de,(file_in_open)       ;(file_out_open is the byte after)
        ld      a,d
        or      e
        ld      a,E_OPEN
        jp      nz,error
        ld      a,(hl)
        ld      (fac),a
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      (fac+1),de
        ld      de,ROMA.DS_TAG
        call    ds_tag_fac
        ld      a,(ROMA.DS_DRV)
        dec     a
        jp      nz,improper
        ld      a,1
        call    ds_need
        ld      de,ROMA.DS_TAG          ;(one there already goes)
        call    ds_find
        jr      nz,_xs_new
        ld      (hl),0
        ld      de,ROMA.DE_FIRST
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        call    ds_free_chain
_xs_new:
        ld      de,ROMA.DS_TAG
        call    ds_not_there            ;HL = a free entry
        call    sel_back
        push    hl
        call    ds_write_start
        pop     hl
        ret
