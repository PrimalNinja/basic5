;; V5Edit.asm - BASIC5 phase 2: changing the program in the second 64K. In ROM B.

;;=v5 make room
;Open BC bytes at program address HL (everything from HL to the end of the program moves up).
;HL, BC kept.
v5_make_room:
        push    hl
        push    bc
        ld      de,(address_after_end_of_program)
        ex      de,hl             ;HL = the end, DE = where
        add     hl,bc
        jr      c,_v5_make_room_full
        ld      (address_after_end_of_program),hl
        or      a
        sbc     hl,bc             ;HL = the old end
        or      a
        sbc     hl,de             ;HL = bytes to move
        push    hl
        ld      h,d
        ld      l,e               ;HL = from (where)
        ex      de,hl
        add     hl,bc
        ex      de,hl             ;DE = to (where + BC)
        pop     bc
        call    bank_move
        call    buffers_forget
        pop     bc
        pop     hl
        ret

_v5_make_room_full:
        ld      a,$07             ;Memory full
        jp      raise_error

;;=v5 delete bytes
;Close BC bytes at program address HL (everything after them moves down).
v5_delete_bytes:
        ld      a,b
        or      c
        ret     z
        push    hl
        push    bc
        ex      de,hl             ;DE = to (where)
        ld      h,d
        ld      l,e
        add     hl,bc             ;HL = from (where + BC)
        push    hl
        push    de
        ex      de,hl             ;DE = from
        ld      hl,(address_after_end_of_program)
        or      a
        sbc     hl,bc
        ld      (address_after_end_of_program),hl
        add     hl,bc             ;the old end
        or      a
        sbc     hl,de             ;bytes to move
        ld      b,h
        ld      c,l
        pop     de                ;to
        pop     hl                ;from
        call    bank_move
        call    buffers_forget
        pop     bc
        pop     hl
        ret

;;=v5 put line
;Put a tokenised line into the program, in line number order (replacing a line with the
;same number). HL = its tokens (in RAM), BC = how many, DE = its line number.
v5_put_line:
        push    hl                ;the tokens
        push    bc                ;their count
        push    de                ;the line number
        ld      hl,$0004
        add     hl,bc
        push    hl                ;the line's length
        call    find_address_of_line;HL = where it goes; C: a line with that number is there (BC long)
        call    c,v5_delete_bytes
        pop     bc
        call    v5_make_room
        ld      d,b
        ld      e,c
        call    bank_pokew        ;the length
        inc     hl
        inc     hl
        pop     de
        call    bank_pokew        ;the line number
        inc     hl
        inc     hl
        ex      de,hl
        pop     bc
        pop     hl
        jp      bank_put          ;the tokens

;;=v5 get bytes
;Copy BC bytes from program address HL to RAM DE (anywhere, through BOUNCE).
;Exit: HL, DE moved on.
v5_get_bytes:
        ld      a,b
        or      c
        ret     z
        push    bc
        ld      a,b
        or      a
        jr      nz,_v5_get_bytes_full
        ld      a,c
        cp      BOUNCE_LEN
        jr      c,_v5_get_bytes_n
_v5_get_bytes_full:
        ld      bc,BOUNCE_LEN
_v5_get_bytes_n:
        push    bc
        push    de
        ld      de,BOUNCE
        call    bank_get
        pop     de
        pop     bc
        push    hl
        push    bc
        ld      hl,BOUNCE
        ldir
        pop     bc
        pop     hl
        ex      (sp),hl
        or      a
        sbc     hl,bc
        ld      b,h
        ld      c,l
        pop     hl
        jr      v5_get_bytes

;;=v5 load stream
;Read BC bytes from the open input file into the program from program address DE.
;Exit: Z set if the file ended early (A = the disc error, as CAS IN CHAR gives).
v5_load_stream:
        ld      a,b
        or      c
        jr      z,_v5_load_stream_ok
        push    bc
        push    de
        ld      hl,BOUNCE
        ld      a,b
        or      a
        jr      nz,_v5_load_stream_full
        ld      a,c
        cp      BOUNCE_LEN
        jr      c,_v5_load_stream_n
_v5_load_stream_full:
        ld      bc,BOUNCE_LEN
_v5_load_stream_n:
        push    bc
_v5_load_stream_byte:
        push    bc
        push    hl
        call    CAS_IN_CHAR
        pop     hl
        pop     bc
        jr      nc,_v5_load_stream_eof
        ld      (hl),a
        inc     hl
        dec     bc
        ld      a,b
        or      c
        jr      nz,_v5_load_stream_byte
        pop     bc                ;this time
        pop     de
        ld      hl,BOUNCE
        push    bc
        call    bank_put          ;DE moved on
        pop     bc
        pop     hl                ;bytes left
        or      a
        sbc     hl,bc
        ld      b,h
        ld      c,l
        jr      v5_load_stream

_v5_load_stream_eof:
        pop     bc
        pop     de
        pop     bc
        cp      a                 ;Z
        ret

_v5_load_stream_ok:
        or      1                 ;NZ
        ret

;;=v5 stage program
;HL = program address, DE = length: a copy of those bytes in free RAM. HL = the copy.
v5_stage_program:
        push    hl
        push    de
        call    get_free_space_byte_count_in_HL_addr_in_DE;HL = free bytes, DE = where
        pop     bc
        or      a
        sbc     hl,bc
        jr      c,_v5_stage_program_full
        pop     hl
        push    de
        push    bc
        call    v5_get_bytes
        pop     de
        pop     hl
        ret

_v5_stage_program_full:
        ld      a,$07             ;Memory full
        jp      raise_error
