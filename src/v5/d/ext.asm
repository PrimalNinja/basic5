;; ext.asm - (ROM D) BASIC5X extension ROMs, and DATA's read-only tables.
;;
;; BASIC5X ROMs (docs/BASIC5X.md): any ROM, in any slot 1-251, whose name starts "BASIC5X." adds
;; commands to BASIC5. They are looked for once (ext_scan) and their numbers kept (ext_roms).
;; A statement that starts with a name which is no keyword and no RSX is looked for in their
;; command tables before it is a Syntax error (ext_cmd, from ROM B's implied_rsx), and is
;; then called as an RSX is: A = how many parameters, IX at the last.
;;
;;   &C000  2 (an extension ROM: the firmware leaves it alone), mark, version, modification
;;   &C004  the address of its name: "BASIC5X.name", the last letter with bit 7 set, then a 0
;;   &C006  jp (kept for later: not called)
;;   &C009  the address of its commands: for each, a length then that many bytes; a 0 ends them.
;;          A command is words with a space between: a word is capital letters and digits, or a
;;          BASIC keyword's token (&80 up). The longer of two that start alike goes first.
;;   &C00B  a jp for each command, in the table's order
;;
;; The tables: DATA FETCH "ROM:",n,number,name$,kind$,version$     (every ROM fitted)
;;             DATA FETCH "CAT:",n,name$,size                      (the disc's catalogue)
;;             DATA FIND "t:",0[,r]    the first record (r = its number, 0: there is none)
;;             DATA NEXT "t:",0[,r[,step]]   the next (or step away: -1 the one before)
;; FETCH's n is a record's number from 1, or 0 for the one FIND / NEXT is at.

X_STUB          equ     ZCODE           ;the reader (it runs with another ROM in)
X_HDR0          equ     ZBUF            ;ROM 0's first 16 bytes (an empty slot shows them again)
X_HDR           equ     ZBUF + 16       ;a ROM's first 16 bytes...
X_NAME          equ     ZBUF + 32       ;  ...and 32 from where its name is
X_OTH           equ     ZBUF + 64       ;another ROM's, to tell a slot that is one seen already (16)
X_TXT           equ     ZBUF + 80       ;the text after a command's name
X_TXT0          equ     ZBUF + 82       ;the text after the first word
X_ROM           equ     ZBUF + 84       ;the ROM being looked in
X_IDX           equ     ZBUF + 85       ;the command's place in its table
X_CMD           equ     ZBUF + 86       ;where in the table
X_OP            equ     ZBUF + 88       ;DATA's word: 0 FETCH, 1 FIND, 2 NEXT
X_TAB           equ     ZBUF + 89       ;the table: 1 ROM:, 2 CAT:, 3 MF2:
X_FIELD         equ     ZBUF + 90       ;the next field
X_ENT           equ     ZBUF + 91       ;CAT: the record's entry in FILE_IN_BUF
X_MSG           equ     ZBUF + 93       ;the disc ROM's "messages on / off" (a far address), and...
X_MSGO          equ     ZBUF + 96       ;  ...how they were
X_LEN           equ     ZBUF + 97       ;a field's string: its length, then it
X_STR           equ     ZBUF + 98
X_BUF           equ     ZBUF + 132      ;a command from a ROM's table (40)

;;=x init
;The reader into RAM, and ROM 0's header.
x_init:
        ld      hl,_x_stub
        ld      de,X_STUB
        ld      bc,_x_stub_end-_x_stub
        ldir
        call    KL_CURR_SELECTION
        ld      (X_STUB+_x_mine-_x_stub+1),a
        xor     a
        ld      hl,$c000
        ld      de,X_HDR0
        ld      bc,16
        jp      X_STUB
_x_stub:                                ;A = a ROM: BC bytes from HL in it to DE
        di
        push    bc
        ld      b,$df
        ld      c,a
        out     (c),c
        pop     bc
        ldir
_x_mine:
        ld      bc,$df00                ;(this ROM's number goes in the low byte)
        out     (c),c
        ei
        ret
_x_stub_end:

;;=x probe
;C = a ROM number: Z if a ROM is there (X_HDR its header, X_NAME its name), NZ if the slot is
;empty (it shows ROM 0 again), isn't a ROM, or is one of the ROMs below it again (a ROM board
;that only looks at the number's low bits). C kept.
x_probe:
        push    bc
        ld      a,c
        ld      hl,$c000
        ld      de,X_HDR
        ld      bc,16
        call    X_STUB
        pop     bc
        ld      a,c
        or      a
        jr      z,_xp_kind
        push    bc
        ld      hl,X_HDR
        ld      de,X_HDR0
        call    _xp_cmp16
        pop     bc
        jr      z,_xp_no
_xp_kind:
        ld      a,(X_HDR)
        and     $7f
        cp      3
        jr      nc,_xp_no
        push    bc
        ld      a,c
        ld      hl,(X_HDR+4)
        ld      de,X_NAME
        ld      bc,32
        call    X_STUB
        pop     bc
        ld      a,(X_HDR+5)             ;a ROM has a name: its table is in the ROM (&C000 up), and
        cp      $c0                     ;the name is 1 to 16 printable characters, the last with
        jr      c,_xp_no                ;bit 7 set. (An empty slot can read as anything: zeros, or
        ld      hl,X_NAME               ;whatever the board gives.)
        ld      b,16
_xp_nm:
        ld      a,(hl)
        and     $7f
        cp      $20
        jr      c,_xp_no
        cp      $7f
        jr      nc,_xp_no
        bit     7,(hl)
        jr      nz,_xp_nmok
        inc     hl
        djnz    _xp_nm
        jr      _xp_no
_xp_nmok:
        ld      a,c                     ;an empty slot shows the machine's own BASIC, which with
        or      a                       ;BASIC5 on a ROM board isn't ROM 0's: a foreground ROM named
        jr      z,_xp_real              ;BASIC anywhere but slot 0 is taken as nothing fitted
        ld      a,(X_HDR)
        and     $7f
        jr      nz,_xp_real
        push    bc
        ld      hl,X_NAME
        ld      de,_xp_basic
        ld      b,5
        call    _xp_c
        pop     bc
        jr      z,_xp_no
_xp_real:
        ld      b,15                    ;the same ROM at C AND 15, 31, 63 or 127?
_xp_alias:
        ld      a,c
        and     b
        cp      c
        jr      z,_xp_yes               ;(nothing lower under this mask, or a wider one)
        push    bc
        call    _xp_same
        pop     bc
        jr      z,_xp_no
        ld      a,b
        scf
        rla
        ld      b,a
        jr      _xp_alias
_xp_yes:
        xor     a
        ret
_xp_no:
        xor     a
        inc     a
        ret
_xp_same:                               ;A = a ROM: Z if its header and name are X_HDR's and X_NAME's
        push    af
        ld      hl,$c000
        ld      de,X_OTH
        ld      bc,16
        call    X_STUB
        ld      hl,X_OTH
        ld      de,X_HDR
        call    _xp_cmp16
        pop     bc                      ;(B = the ROM)
        ret     nz
        ld      a,b
        ld      hl,(X_HDR+4)
        ld      de,X_OTH
        ld      bc,16
        call    X_STUB
        ld      hl,X_OTH
        ld      de,X_NAME               ;(on into the compare)
_xp_cmp16:
        ld      b,16
_xp_c:
        ld      a,(de)
        cp      (hl)
        ret     nz
        inc     hl
        inc     de
        djnz    _xp_c
        ret
_xp_basic:
        defb    "BASI",'C'+$80

;;=ext scan
;Every ROM from 1 to 251: the ones named "BASIC5X.something" are noted (the first 8).
ext_scan:
        call    x_init
        ld      hl,0
        ld      (data_rom),hl           ;(no BASIC5X.DATA or BASIC5X.ZOSCII yet)
        ld      hl,ext_n                ;none yet, and their bytes 0
        ld      b,ext_ws+EXT_MAX-ext_n
_es_clear:
        ld      (hl),0
        inc     hl
        djnz    _es_clear
        ld      c,1
_es_rom:
        push    bc
        call    x_probe
        pop     bc
        jr      nz,_es_next
        ld      hl,X_NAME
        ld      de,_es_pre
        ld      b,8
_es_cmp:
        ld      a,(de)
        cp      (hl)
        jr      nz,_es_next
        inc     hl
        inc     de
        djnz    _es_cmp
        ld      a,(ext_n)
        cp      EXT_MAX
        jr      nc,_es_next
        ld      e,a
        ld      d,0
        ld      hl,ext_roms
        add     hl,de
        ld      (hl),c
        inc     a
        ld      (ext_n),a
        ld      de,_es_data             ;the two BASIC5 itself calls: the first of each
        ld      hl,data_rom
        call    _es_own
        ld      de,_es_zos
        ld      hl,zos_rom
        call    _es_own
_es_next:
        inc     c
        ld      a,c
        cp      252
        jr      c,_es_rom
        ld      a,EXT_MAGIC
        ld      (ext_magic),a
        ret
_es_pre:
        defb    "BASIC5X."
_es_data:
        defb    "DAT","A"+$80
_es_zos:
        defb    "ZOSCI","I"+$80
_es_own:                                ;DE = a name (its last letter with bit 7), HL = where its ROM's
        ld      a,(hl)                  ;number goes: the ROM C's, if that's its name after "BASIC5X."
        or      a                       ;and none has it yet. C kept.
        ret     nz
        push    hl
        ld      hl,X_NAME+8
_eso_cmp:
        ld      a,(de)
        cp      (hl)
        jr      nz,_eso_no
        inc     hl
        inc     de
        rla
        jr      nc,_eso_cmp
        pop     hl
        ld      (hl),c
        ret
_eso_no:
        pop     hl
        ret

;;=key cmd / data rw
;KEY's words and DATA READ / DATA WRITE (HL at the word, A = it) are in the BASIC5X.ZOSCII ROM
;(src/v5/z): it is called, at its &C006 or &C00B. Unknown command with no such ROM. The ROM
;calls BASIC5's routines by their addresses, so it must be this build's: its mark (the word at
;its &C00E) is ROMZ.ZSTAMP, or the error says so.
key_cmd:
        ld      de,$c006
        jr      _zc_go
data_rw:
        ld      de,$c00b
_zc_go:
        push    af
        push    hl
        push    de
        call    x_init
        ld      a,(ext_magic)
        cp      EXT_MAGIC
        call    nz,ext_scan
        ld      a,(zos_rom)
        or      a
        ld      a,E_UNKNOWN_CMD
        jp      z,error
        ld      a,(zos_rom)
        ld      hl,$c000
        ld      de,X_HDR
        ld      bc,16
        call    X_STUB
        ld      hl,(X_HDR+14)
        ld      de,ROMZ.ZSTAMP
        or      a
        sbc     hl,de
        jr      nz,_zc_old
        call    rom_A_number
        ld      (zrom_a),a
        ld      a,(zos_rom)
        ld      (ext_far+2),a
        pop     hl
        ld      (ext_far),hl
        pop     hl
        pop     af
        rst     $18
        defw    ext_far
        ret
_zc_old:
        ld      hl,_zc_msg
        ld      de,ZMSG
        ld      bc,_zc_msg_end-_zc_msg
        ldir
        ld      a,E_KEY
        jp      error
_zc_msg:
        defb    "The ZOSCII ROM is another BASIC5's",0
_zc_msg_end:

;;=data call
;The BASIC5X.DATA ROM's service (its &C006), if the ROM is fitted: A = what's wanted, BC DE HL
;its values; they come back as it left them, with C if it gave something. NC with no such ROM.
;  A = 0: E = an error's number, HL = a buffer: its words there (a 0 after them)
;  A = 1: BC = n (0 up), HL = a buffer: the help's nth word there; NC past the last
;  A = 2: DE = a word (capitals, a 0 after it), BC = n, HL = a buffer: that word's nth line of
;         help there; NC past its last line, or (n = 0) if the word isn't in the help
data_call:
        push    af
        push    bc
        push    de
        push    hl
        ld      a,(ext_magic)
        cp      EXT_MAGIC
        call    nz,ext_scan
        ld      a,(data_rom)
        or      a
        jr      z,_dc_none
        ld      (ext_far+2),a
        ld      hl,$c006
        ld      (ext_far),hl
        pop     hl
        pop     de
        pop     bc
        pop     af
        rst     $18
        defw    ext_far
        ret
_dc_none:
        pop     hl
        pop     de
        pop     bc
        pop     af
        or      a
        ret

;;=err fill
;A = an error's number: C if the BASIC5X.DATA ROM gave its words (in ERRBUF).
err_fill:
        ld      e,a
        xor     a
        ld      hl,ERRBUF
        jr      data_call

;;=CAT HELP [keyword] (HL after HELP, A = the next character)
;The online help, from the BASIC5X.DATA ROM. On its own: every word it has, one after another
;across the screen. With a word (a keyword, or a command's first word): the syntax of every
;form it has, a line each. It only lists: Escape pauses, a second Escape is a Break (as LIST).
;With no such ROM, or a word it hasn't: Improper argument.
cat_help:
        cp      2
        jr      nc,_ch_word
        push    hl
        call    fresh_line
        call    TXT_GET_WINDOW          ;H = its left column, D its right
        ld      a,d
        sub     h
        inc     a
        ld      (X_OP),a                ;the width
        xor     a
        ld      (X_FIELD),a             ;the column
        ld      bc,0
_ch_idx:
        push    bc
        ld      a,1
        ld      hl,ERRBUF
        call    data_call
        pop     bc
        jr      nc,_ch_idx_end
        push    bc
        ld      hl,ERRBUF               ;B = its length
        ld      b,0
_ch_len:
        ld      a,(hl)
        or      a
        jr      z,_ch_fit
        inc     hl
        inc     b
        jr      _ch_len
_ch_fit:
        ld      a,(X_FIELD)
        or      a
        jr      z,_ch_put               ;(a line's first)
        add     a,b                     ;the space and the word: within the width?
        ld      c,a
        ld      a,(X_OP)
        dec     a
        cp      c
        jr      nc,_ch_space
        push    bc
        call    out_newline
        call    break_check
        pop     bc
        xor     a
        ld      (X_FIELD),a
        jr      _ch_put
_ch_space:
        push    bc
        ld      a,' '
        call    out_char
        pop     bc
        ld      hl,X_FIELD
        inc     (hl)
_ch_put:
        ld      a,(X_FIELD)
        add     a,b
        ld      (X_FIELD),a
        ld      hl,ERRBUF
        call    out_str
        pop     bc
        inc     bc
        jr      _ch_idx
_ch_idx_end:
        ld      a,b
        or      c
        jp      z,_ch_none              ;(not one word: no ROM)
        call    out_newline
        pop     hl
        ret
_ch_none:
        pop     hl
        jp      improper
_ch_word:                               ;the word after HELP into X_STR, in capitals
        ld      de,X_STR
        cp      $0e
        jr      nc,_ch_token
        inc     hl                      ;a plain name (&02-&0D, two bytes, the name: its last
        inc     hl                      ;letter with bit 7)
        inc     hl
_ch_name:
        ld      a,(hl)
        inc     hl
        ld      c,a
        and     $7f
        cp      'a'
        jr      c,_ch_cap
        cp      'z'+1
        jr      nc,_ch_cap
        sub     $20
_ch_cap:
        ld      (de),a
        inc     de
        bit     7,c
        jr      z,_ch_name
        xor     a
        ld      (de),a
        jr      _ch_got
_ch_token:
        cp      $80
        jp      c,syntax_error
        ld      b,0
        inc     hl
        cp      $ff                     ;(a function: &FF, its number)
        jr      nz,_ch_e9
        ld      b,1
        jr      _ch_two
_ch_e9:
        cp      $e9                     ;(the second set: &E9, &80 up)
        jr      nz,_ch_kw
        ld      c,a
        ld      a,(hl)
        cp      $80
        ld      a,c
        jr      c,_ch_kw
        ld      b,2
_ch_two:
        ld      a,(hl)
        inc     hl
_ch_kw:
        call    kw_text
        jp      nc,syntax_error
_ch_got:
        call    skip_statement          ;(any words after it are passed over: CAT HELP SOUND USING)
        push    hl
        call    fresh_line
        ld      bc,0
_ch_line:
        push    bc
        ld      a,2
        ld      de,X_STR
        ld      hl,ERRBUF
        call    data_call
        pop     bc
        jr      nc,_ch_end
        push    bc
        ld      hl,ERRBUF
        call    out_str
        call    out_newline
        call    break_check
        pop     bc
        inc     bc
        jr      _ch_line
_ch_end:
        ld      a,b
        or      c
        jr      z,_ch_none              ;(no line at all: the word isn't there, or no ROM)
        pop     hl
        ret

;;=ext cmd
;From implied_rsx (ROM B): num_buf = a statement's first word (capitals, its last letter with
;bit 7), HL the text after it, and it is no RSX. If a BASIC5X ROM has a command that starts
;with it and the words after it match, it is called (as an RSX: ROM B's ir_params reads the
;parameters). Syntax error if none has.
ext_cmd:
        ld      (X_TXT0),hl
        call    x_init
        ld      a,(ext_magic)
        cp      EXT_MAGIC
        call    nz,ext_scan
        ld      a,(ext_n)
        or      a
        jp      z,syntax_error
        ld      b,a
        ld      hl,ext_roms
_ec_rom:
        push    bc
        push    hl
        ld      a,(hl)
        ld      (X_ROM),a
        call    _ec_search
        pop     hl
        pop     bc
        jr      c,_ec_found
        inc     hl
        djnz    _ec_rom
        jp      syntax_error
_ec_found:
        ld      hl,(X_TXT)
        jp      ir_params
_ec_search:                             ;the ROM X_ROM's table: C if it has the command (bar_addr, bar_rom, X_TXT)
        ld      a,(X_ROM)
        ld      hl,$c009
        ld      de,X_CMD
        ld      bc,2
        call    X_STUB
        xor     a
        ld      (X_IDX),a
_ecs_next:
        ld      a,(X_ROM)
        ld      hl,(X_CMD)
        ld      de,X_BUF
        ld      bc,40
        call    X_STUB
        ld      a,(X_BUF)
        or      a
        ret     z
        cp      40
        jr      c,_ecs_try
        or      a                       ;(not a table)
        ret
_ecs_try:
        call    _ec_match
        jr      c,_ecs_hit
        ld      a,(X_BUF)
        inc     a
        ld      hl,(X_CMD)
        add     a,l
        ld      l,a
        jr      nc,_ecs_same
        inc     h
_ecs_same:
        ld      (X_CMD),hl
        ld      hl,X_IDX
        inc     (hl)
        jr      _ecs_next
_ecs_hit:
        ld      (X_TXT),hl
        ld      a,(X_IDX)
        ld      l,a
        ld      h,0
        ld      e,l
        ld      d,h
        add     hl,hl
        add     hl,de
        ld      de,$c00b
        add     hl,de
        ld      (bar_addr),hl
        ld      a,(X_ROM)
        ld      (bar_rom),a
        call    rom_A_number            ;(for a ROM that calls back into BASIC5: ROM A's number)
        ld      (zrom_a),a
        scf
        ret
;X_BUF = a command (its length, its bytes): C if num_buf and the text at X_TXT0 are it, HL
;then the text after it.
_ec_match:
        ld      a,(X_BUF)
        ld      b,a                     ;B = bytes of the name left
        ld      de,X_BUF+1
        ld      hl,num_buf
_em_first:                              ;the first word: num_buf's
        ld      a,b
        or      a
        jr      z,_em_no
        ld      c,(hl)
        res     7,c
        ld      a,(de)
        cp      c
        jr      nz,_em_no
        inc     de
        dec     b
        bit     7,(hl)
        inc     hl
        jr      z,_em_first
        ld      hl,(X_TXT0)
        call    _em_wend                ;(the command's word must end here too)
        jr      nz,_em_no
_em_rest:                               ;the words after it: the text's
        ld      a,b
        or      a
        jr      z,_em_yes
        ld      a,(de)
        cp      ' '
        jr      nz,_em_item
        inc     de
        dec     b
        jr      _em_rest
_em_item:
        ld      a,(hl)                  ;(the text's spaces)
        cp      ' '
        jr      nz,_em_at
        inc     hl
        jr      _em_item
_em_at:
        ld      a,(de)
        cp      $80
        jr      c,_em_word
        cp      (hl)                    ;a keyword: the same token
        jr      nz,_em_no
        inc     hl
        inc     de
        dec     b
        jr      _em_rest
_em_word:                               ;a name in the text (its token, 2 bytes, its letters)
        ld      a,(hl)
        cp      $02
        jr      c,_em_no
        cp      $0e
        jr      nc,_em_no
        inc     hl
        inc     hl
        inc     hl
_em_wc:
        ld      a,b
        or      a
        jr      z,_em_no
        ld      a,(de)
        cp      ' '
        jr      z,_em_no
        cp      $80
        jr      nc,_em_no
        ld      c,a
        ld      a,(hl)
        and     $7f
        cp      'a'
        jr      c,_em_up
        cp      'z'+1
        jr      nc,_em_up
        sub     $20
_em_up:
        cp      c
        jr      nz,_em_no
        inc     de
        dec     b
        bit     7,(hl)
        inc     hl
        jr      z,_em_wc
        call    _em_wend
        jr      z,_em_rest
_em_no:
        or      a
        ret
_em_yes:
        scf
        ret
_em_wend:                               ;Z if the command's word ends at DE (B left): its end, a space or a token
        ld      a,b
        or      a
        ret     z
        ld      a,(de)
        cp      ' '
        ret     z
        cp      $80
        jr      nc,_em_wz
        or      a                       ;(NZ: a letter is never 0)
        ret
_em_wz:
        xor     a
        ret

;;=========================================================================== the tables
;;=data more
;From DATA (ROM A), HL at a word that is none of the store's: FETCH, FIND or NEXT.
data_more:
        ld      a,(hl)
        ld      b,2
        cp      $b0                     ;NEXT
        jr      nz,_dm_words
        call    nextc
        jr      _dm_have
_dm_words:
        ld      de,ROMA.word_fetch_a
        call    match_word
        ld      b,0
        jr      z,_dm_have
        ld      de,ROMA.word_find_a
        call    match_word
        ld      b,1
        jp      nz,syntax_error
_dm_have:
        ld      a,b
        ld      (X_OP),a
        call    eval_str                ;the table
        push    hl
        ld      a,(fac)
        cp      4
        jp      nz,improper
        ld      de,_dm_rom
        call    _dm_is
        ld      b,1
        jr      z,_dm_tab
        ld      de,_dm_cat
        call    _dm_is
        ld      b,2
        jr      z,_dm_tab
        ld      de,_dm_mf2
        call    _dm_is
        ld      b,3
        jp      nz,improper
_dm_tab:
        ld      a,b
        ld      (X_TAB),a
        pop     hl
        call    comma
        call    eval_int                ;FETCH: the record; FIND, NEXT: the order (0: as they come)
        ld      a,d
        or      a
        jp      nz,improper
        ld      a,(X_OP)
        or      a
        jr      z,_dm_fetch
        ld      a,e
        or      a
        jp      nz,improper
        ld      a,(X_OP)
        dec     a
        jr      nz,_dm_next
        ;FIND: the first record
        push    hl
        ld      a,(X_TAB)
        cp      2
        call    z,cat_read              ;(CAT: the disc is read again)
        call    t_none
        ld      a,1
        call    t_seek
        pop     hl
        jr      _dm_tell
_dm_next:                               ;NEXT "t:",0[,r[,step]]
        call    skipsp
        cp      ','
        ld      de,1
        jr      nz,_dmn_go
        push    hl                      ;(the comma: r is given the number from here, below)
        call    nextc
        call    get_var_ref
        call    skipsp
        cp      ','
        ld      de,1
        jr      nz,_dmn_step
        call    nextc
        call    eval_int
_dmn_step:
        call    end_or_error
        pop     hl
_dmn_go:
        push    hl
        call    t_cur                   ;A = where it is
        or      a
        jr      z,_dmn_none
        ld      l,a
        ld      h,0
        add     hl,de                   ;the record wanted: 1-255, or there is none
        ld      a,h
        or      a
        jr      nz,_dmn_none
        or      l
        jr      z,_dmn_none
        call    t_seek
        jr      c,_dmn_done
_dmn_none:
        call    t_none
_dmn_done:
        pop     hl
_dm_tell:                               ;",r": the record's number (0: none)
        call    skipsp
        cp      ','
        ret     nz
        call    nextc
        call    t_cur
        ld      e,a
        ld      d,0
        call    gw_let
        call    skipsp                  ;(NEXT's step has been read)
        cp      ','
        ret     nz
        jp      skip_statement
_dm_fetch:                              ;FETCH "t:",n[,variable...]
        push    hl
        ld      a,e
        or      a
        jr      nz,_dmf_seek
        call    t_cur
        or      a
        jr      z,_dmf_eof
_dmf_seek:
        call    t_seek
        jr      c,_dmf_have
_dmf_eof:
        ld      a,E_EOF
        jp      error
_dmf_have:
        pop     hl
        xor     a
        ld      (X_FIELD),a
_dmf_field:
        call    skipsp
        cp      ','
        ret     nz
        call    nextc
        push    hl
        ld      hl,X_FIELD
        inc     (hl)
        ld      a,(X_TAB)
        dec     a
        jr      nz,_dmf_cat
        call    rom_field
        jr      _dmf_put
_dmf_cat:
        dec     a
        jr      nz,_dmf_mf2
        call    cat_field
        jr      _dmf_put
_dmf_mf2:
        call    mf2_field
_dmf_put:                               ;C: a string (X_LEN, X_STR); NC: DE a number
        pop     hl
        jr      c,_dmf_str
        call    gw_let
        jr      _dmf_field
_dmf_str:
        call    get_var_ref
        push    hl
        push    af
        push    de
        ld      a,(X_LEN)
        ld      c,a
        call    str_alloc               ;DE = room for it
        ld      (fac+1),de
        ld      a,(X_LEN)
        ld      (fac),a
        or      a
        jr      z,_dmf_set
        ld      c,a
        ld      b,0
        ld      hl,X_STR
        ldir
_dmf_set:
        ld      a,T_STR
        ld      (fac_t),a
        ld      a,1
        ld      (str_new),a
        pop     de
        pop     af
        call    assign
        pop     hl
        jr      _dmf_field
_dm_rom:
        defb    "ROM:"
_dm_cat:
        defb    "CAT:"
_dm_mf2:
        defb    "MF2:"
_dm_is:                                 ;FAC's 4 characters are DE's (any case)? Z if so
        ld      hl,(fac+1)
        ld      b,4
_dmi_c:
        ld      a,(hl)
        cp      'a'
        jr      c,_dmi_up
        cp      'z'+1
        jr      nc,_dmi_up
        sub     $20
_dmi_up:
        ex      de,hl
        cp      (hl)
        ex      de,hl
        ret     nz
        inc     hl
        inc     de
        djnz    _dmi_c
        ret

;;=t cur / t none / t seek
;The table X_TAB. t_cur: A = the record it is at (0: none). t_none: it is at none.
;t_seek: A = a record's number (from 1): C if there is one (it is at it now, its fields ready).
t_cur:
        ld      a,(X_TAB)
        dec     a
        ld      a,(tab_rom)
        ret     z
        ld      a,(X_TAB)
        cp      3
        ld      a,(tab_cat)
        ret     nz
        ld      a,(tab_mf2)
        ret
t_none:
        ld      a,(X_TAB)
        dec     a
        jr      nz,_tn_cat
        ld      (tab_rom),a
        ret
_tn_cat:
        dec     a
        jr      nz,_tn_mf2
        ld      (tab_cat),a
        ret
_tn_mf2:
        xor     a
        ld      (tab_mf2),a
        ret
t_seek:
        ld      b,a
        ld      a,(X_TAB)
        dec     a
        jr      z,_ts_rom
        dec     a
        ld      a,b
        jp      z,cat_seek
        jp      mf2_seek
_ts_rom:
        ld      a,b
;ROM:'s: the A'th ROM that is there, counted from ROM 0 (from where it is, if that is before)
rom_seek:
        push    af
        call    x_init
        pop     af
        ld      b,a                     ;B = ROMs still to find
        ld      d,a                     ;D = the record
        ld      c,0
        ld      a,(tab_rom)
        or      a
        jr      z,_rs_rom
        ld      e,a
        ld      a,d
        sub     e
        jr      c,_rs_rom               ;(it is before where it is: from ROM 0)
        inc     a
        ld      b,a
        ld      a,(tab_romn)
        ld      c,a
_rs_rom:
        push    bc
        push    de
        call    x_probe
        pop     de
        pop     bc
        jr      nz,_rs_next
        dec     b
        jr      z,_rs_found
_rs_next:
        inc     c
        ld      a,c
        cp      252
        jr      c,_rs_rom
        or      a
        ret
_rs_found:
        ld      a,d
        ld      (tab_rom),a
        ld      a,c
        ld      (tab_romn),a
        scf
        ret

;;=rom field
;The ROM tab_romn (X_HDR, X_NAME): field X_FIELD. 1 its number, 2 its name, 3 its kind (F a
;foreground ROM, B a background ROM, X an extension), 4 its version ("1.2.0").
rom_field:
        ld      a,(X_FIELD)
        dec     a
        jr      nz,_rf_2
        ld      a,(tab_romn)
        ld      e,a
        ld      d,0
        or      a
        ret
_rf_2:
        dec     a
        jr      nz,_rf_3
        ld      hl,X_NAME
        ld      de,X_STR
        ld      b,0
_rf_name:
        ld      a,(hl)
        and     $7f
        ld      (de),a
        inc     de
        inc     b
        bit     7,(hl)
        inc     hl
        jr      nz,_rf_len
        ld      a,b
        cp      32
        jr      c,_rf_name
_rf_len:
        ld      a,b
        ld      (X_LEN),a
        scf
        ret
_rf_3:
        dec     a
        jr      nz,_rf_4
        ld      a,(X_HDR)
        and     $7f
        ld      e,a
        ld      d,0
        ld      hl,_rf_kinds
        add     hl,de
        ld      a,(hl)
        ld      (X_STR),a
        ld      a,1
        ld      (X_LEN),a
        scf
        ret
_rf_kinds:
        defb    "FBX"
_rf_4:
        dec     a
        jp      nz,improper
        ld      de,X_STR
        ld      a,(X_HDR+1)
        call    _rf_dec
        ld      a,'.'
        ld      (de),a
        inc     de
        ld      a,(X_HDR+2)
        call    _rf_dec
        ld      a,'.'
        ld      (de),a
        inc     de
        ld      a,(X_HDR+3)
        call    _rf_dec
        ld      a,e
        sub     X_STR & $ff
        ld      (X_LEN),a
        scf
        ret
_rf_dec:                                ;A as decimal digits at DE
        ld      c,0                     ;(a digit has been put)
        ld      b,100
        call    _rf_digit
        ld      b,10
        call    _rf_digit
        add     a,'0'
        ld      (de),a
        inc     de
        ret
_rf_digit:
        ld      l,'0'-1
_rf_sub:
        inc     l
        sub     b
        jr      nc,_rf_sub
        add     a,b
        ld      h,a
        ld      a,l
        cp      '0'
        jr      nz,_rf_show
        ld      a,c
        or      a
        jr      z,_rf_skip
_rf_show:
        ld      a,l
        ld      (de),a
        inc     de
        ld      c,1
_rf_skip:
        ld      a,h
        ret

;;=cat read
;The current drive's catalogue into FILE_IN_BUF, with nothing shown: an entry is 14 bytes (&FF,
;8 of name, 3 of type, the size in K), a 0 after the last.
cat_read:
        ld      a,(file_in_open)
        or      a
        ld      a,E_OPEN
        jp      nz,error
        ld      hl,0
        ld      (X_MSG),hl
        ld      a,$81                   ;the disc ROM's "messages off" (a missing disc is an error,
        ld      (num_buf),a             ;not a question nobody can see)
        ld      hl,num_buf
        call    KL_FIND_COMMAND
        jr      nc,_cr_cat
        ld      (X_MSG),hl
        ld      a,c
        ld      (X_MSG+2),a
        ld      a,$ff
        call    _cr_msg
        ld      (X_MSGO),a
_cr_cat:
        call    TXT_VDU_DISABLE
        ld      de,FILE_IN_BUF
        call    CAS_CATALOG
        push    af
        call    TXT_VDU_ENABLE
        ld      hl,(X_MSG)
        ld      a,h
        or      l
        ld      a,(X_MSGO)
        call    nz,_cr_msg
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        pop     af                      ;(a disc ROM's catalogue doesn't say if it failed: none are found)
        call    cat_count
        ld      (cat_n),a
        ld      (cat_sum),hl
        ret
_cr_msg:
        rst     $18
        defw    X_MSG
        ret
;A = the entries in FILE_IN_BUF, HL = their bytes' sum
cat_count:
        ld      hl,FILE_IN_BUF
        ld      de,0
        ld      c,0
_cc_entry:
        ld      a,(hl)
        or      a
        jr      z,_cc_done
        ld      b,14
_cc_byte:
        ld      a,(hl)
        add     a,e
        ld      e,a
        jr      nc,_cc_same
        inc     d
_cc_same:
        inc     hl
        djnz    _cc_byte
        inc     c
        ld      a,c
        cp      146
        jr      c,_cc_entry
_cc_done:
        ex      de,hl
        ld      a,c
        ret

;;=cat seek
;A = a record's number: C if the catalogue has it (X_ENT its entry). The catalogue is read
;first if it hasn't been, or FILE_IN_BUF has been used for something else since.
cat_seek:
        push    af
        ld      a,(cat_n)
        or      a
        jr      z,_cs_read
        call    cat_count
        ld      b,a
        ld      a,(cat_n)
        cp      b
        jr      nz,_cs_read
        ld      de,(cat_sum)
        or      a
        sbc     hl,de
        jr      z,_cs_ok
_cs_read:
        call    cat_read
_cs_ok:
        pop     af
        ld      b,a
        ld      a,(cat_n)
        cp      b
        ccf
        ret     nc                      ;(past the last)
        ld      a,b
        ld      (tab_cat),a
        ld      hl,FILE_IN_BUF-14
        ld      de,14
_cs_at:
        add     hl,de
        djnz    _cs_at
        ld      (X_ENT),hl
        scf
        ret

;;=cat field
;The entry X_ENT: field X_FIELD. 1 its name ("NAME.TYP"), 2 its size in K.
cat_field:
        ld      a,(X_FIELD)
        dec     a
        jr      nz,_cf_2
        ld      hl,(X_ENT)
        inc     hl
        ld      de,X_STR
        ld      b,8
        call    _cf_part
        ld      a,(hl)
        and     $7f
        cp      ' '
        jr      z,_cf_len
        ld      a,'.'
        ld      (de),a
        inc     de
        ld      b,3
        call    _cf_part
_cf_len:
        ld      a,e
        sub     X_STR & $ff
        ld      (X_LEN),a
        scf
        ret
_cf_part:                               ;B characters at HL to DE, up to a space; HL after all B
        ld      a,(hl)
        and     $7f
        inc     hl
        cp      ' '
        jr      z,_cf_skip
        ld      (de),a
        inc     de
_cf_skip:
        djnz    _cf_part
        ret
_cf_2:
        dec     a
        jp      nz,improper
        ld      hl,(X_ENT)
        ld      de,12
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        or      a
        ret

;;========================================================================== MF2:
;; A Multiface II keeps what was last written to the chips that can't be read back, in its own
;; RAM. "MF2:" gives them as records, each read from the Multiface when it is fetched:
;;   DATA FETCH "MF2:",n,name$,value
;;    1 MODE (0-3)        2 BORDER (hardware colour 0-31)   3-18 INK 0 to INK 15 (the same)
;;   19 PEN (the pen last chosen, 16: the border)           20 RAM (the configuration, 0-63)
;;   21 CRTC (the register last chosen)                     22-37 CRTC 0 to CRTC 15
;;   38 PPI (the 8255's control byte)                       39 GA (the Gate Array's mode byte now)
;;   40 GA SEEN (that byte as the Multiface has it: reading the Multiface writes it)
;;   41 BORDER 3FDF, 42 CRTC 1 1DB1 (the other addresses the notes give for those two)
;; With no Multiface (or one that is hiding) the table has no records.
MF2_RECS        equ     42

;;=mf2 seek
;A = a record: C if there is one (a Multiface answers), and it is at it.
mf2_seek:
        or      a
        ret     z
        cp      MF2_RECS + 1
        ret     nc
        ld      (tab_mf2),a
        ld      hl,$3fef
        call    mf2_peek
        ret     c
        xor     a
        ld      (tab_mf2),a
        ret

;;=mf2 peek
;HL = an address in the Multiface: A = the byte there, C. NC: no Multiface (the lower ROM's first
;bytes are the same with it switched in). D = the Gate Array's byte as the firmware has it (in
;C'). Interrupts are off while the Multiface is in: its ROM is where the firmware's interrupt
;entry is. Nothing in the low 16K of RAM is read here: the lower ROM is on over it.
mf2_peek:
        di
        exx
        ld      a,c
        exx
        push    af
        and     %11111011               ;the lower ROM on
        ld      bc,$7f00
        out     (c),a
        ld      de,($0000)
        ld      a,($0002)
        ld      bc,$fee8                ;the Multiface in
        out     (c),c
        push    hl
        ld      hl,($0000)
        or      a
        sbc     hl,de
        jr      nz,_mp_there
        ld      hl,$0002
        cp      (hl)
_mp_there:
        pop     hl
        ld      e,(hl)
        ld      bc,$feea                ;and out
        out     (c),c
        pop     bc                      ;the Gate Array as it was
        ld      d,b
        ld      a,b
        ld      bc,$7f00
        out     (c),a
        ei
        ld      a,e
        scf
        ret     nz
        or      a
        ret

;;=mf2 field
;Field X_FIELD of the record tab_mf2: 1 its name (C: X_LEN, X_STR), 2 its value (NC: DE).
mf2_field:
        ld      a,(tab_mf2)
        ld      c,a                     ;C = the record
        ld      hl,_mf_groups
_mf_group:
        ld      a,(hl)                  ;its first record...
        inc     hl
        ld      b,(hl)                  ;...and how many
        inc     hl
        add     a,b
        dec     a
        cp      c
        jr      nc,_mf_got
        ld      de,5
        add     hl,de
        jr      _mf_group
_mf_got:
        sub     c
        ld      e,a
        ld      a,b
        dec     a
        sub     e                       ;A = which of the group
        ld      e,a                     ;E = it
        ld      a,(X_FIELD)
        dec     a
        jr      z,_mf_name
        dec     a
        jp      nz,improper
        ld      a,(hl)                  ;the address, the mask
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      b,(hl)
        add     a,e
        ld      l,a
        ld      h,d
        ld      a,h
        or      a
        jr      nz,_mf_peek
        push    bc                      ;(address 0: the firmware's own copy)
        ld      hl,$3fef
        call    mf2_peek
        pop     bc
        ld      a,d
        jr      _mf_value
_mf_peek:
        push    bc
        call    mf2_peek
        pop     bc
_mf_value:
        and     b
        ld      e,a
        ld      d,0
        or      a
        ret
_mf_name:
        ld      a,e
        ld      (X_ENT),a               ;(which of the group)
        inc     hl
        inc     hl
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ld      de,X_STR
        ld      c,0
_mf_text:
        ld      a,(hl)
        or      a
        jr      z,_mf_num
        ld      (de),a
        inc     hl
        inc     de
        inc     c
        jr      _mf_text
_mf_num:
        ld      a,b                     ;(a group of one: its name has no number)
        dec     a
        jr      z,_mf_len
        ld      a,' '
        ld      (de),a
        inc     de
        inc     c
        ld      a,(X_ENT)
        cp      10
        jr      c,_mf_units
        sub     10
        ld      l,a
        ld      a,'1'
        ld      (de),a
        inc     de
        inc     c
        ld      a,l
_mf_units:
        add     a,'0'
        ld      (de),a
        inc     c
_mf_len:
        ld      a,c
        ld      (X_LEN),a
        scf
        ret
;the first record, how many, the address of the first, the mask, the name
_mf_groups:
        defb    1,1
        defw    $3fef
        defb    3
        defw    _mfn_mode
        defb    2,1
        defw    $3fd0
        defb    31
        defw    _mfn_border
        defb    3,16
        defw    $3f90
        defb    31
        defw    _mfn_ink
        defb    19,1
        defw    $3fcf
        defb    31
        defw    _mfn_pen
        defb    20,1
        defw    $3fff
        defb    63
        defw    _mfn_ram
        defb    21,1
        defw    $3cff
        defb    31
        defw    _mfn_crtc
        defb    22,16
        defw    $3db0
        defb    255
        defw    _mfn_crtc
        defb    38,1
        defw    $37ff
        defb    255
        defw    _mfn_ppi
        defb    39,1
        defw    0
        defb    255
        defw    _mfn_ga
        defb    40,1
        defw    $3fef
        defb    255
        defw    _mfn_seen
        defb    41,1
        defw    $3fdf
        defb    31
        defw    _mfn_b2
        defb    42,1
        defw    $1db1
        defb    255
        defw    _mfn_c2
_mfn_mode:      defb    "MODE",0
_mfn_border:    defb    "BORDER",0
_mfn_ink:       defb    "INK",0
_mfn_pen:       defb    "PEN",0
_mfn_ram:       defb    "RAM",0
_mfn_crtc:      defb    "CRTC",0
_mfn_ppi:       defb    "PPI",0
_mfn_ga:        defb    "GA",0
_mfn_seen:      defb    "GA SEEN",0
_mfn_b2:        defb    "BORDER 3FDF",0
_mfn_c2:        defb    "CRTC 1 1DB1",0

;;========================================================================== the M4's and the Pi's clocks
;;=m4 time
;The M4's time (its C_TIME): C, and ZBUF = "hh:mm:ss yyyy-mm-dd". NC: no M4.
m4_time:
        ld      hl,_m4f_code
        ld      de,ZBUF
        ld      bc,_m4f_end - _m4f_code
        ldir
        call    ZBUF
        ld      a,(z_rom)
        or      a
        ret     z
        ld      hl,_zrd_code
        ld      de,ZCODE
        ld      bc,_zrd_end - _zrd_code
        ldir
        ld      a,(z_rom)
        ld      (zrd_rom),a
        ld      hl,_pk_time
        call    m4_cmd
        ld      bc,3
        ld      de,ZBUF
        ld      a,19
        call    m4_resp
        scf
        ret
_pk_time:
        defb    2,$24,$43

;;=pi there
;C if cyborgpi.rom is fitted (its name, STREAMER, is found) and the link looks ready: its
;status port (&FD81) says room to write and nothing waiting (bits 1, 0 = 1, 0), which an
;idle link with a Pi on it reads and an empty port (&FF, or whatever the bus floats at)
;mostly doesn't. (The ROM alone isn't the Pi: with the ROM fitted and no Pi, TIME$ chose the
;Pi's clock and every TIME$ was "Pi not found".)
pi_there:
        ld      hl,_pi_name
        ld      de,ZBUF
        ld      bc,8
        ldir
        ld      hl,ZBUF
        call    KL_FIND_COMMAND
        ret     nc
        ld      bc,$fd81
        in      a,(c)
        and     3
        cp      2
        scf
        ret     z
        or      a
        ret
_pi_name:
        defb    "STREAME","R"+$80
;;=pi time
;The Pi's time (its clock service, through ZSC:'s channel): ZBUF = "hh:mm:ss yyyy-mm-dd".
;The errors are ZOSCII's own (Pi not found...).
pi_time:
        call    z_files_free
        ld      de,_pi_clock
        ld      b,7
        call    pi_send
        ld      hl,ZBUF
        ld      (hl),'N'
        inc     hl
        ld      (hl),'O'
        inc     hl
        ld      (hl),'W'
        ld      a,3
        ld      (z_n),a
        call    pi_ask
        call    pi_end
        ld      hl,ZBUF + 3
        ld      de,ZBUF
        ld      bc,19
        ldir
        ret
_pi_clock:
        defb    $80,5,"clock"
