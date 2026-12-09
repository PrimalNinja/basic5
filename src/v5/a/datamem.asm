;; datamem.asm - DATA's own commands for the data memory (the store, see ramdisc.asm and
;; docs/STORE.md): its entries are named by a tag (a file name: up to 8 letters, a dot, up
;; to 3), and hold a file's bytes with its type, load and run addresses.
;;
;;   DATA                        list both drives, and the K free on each
;;   DATA CLEAR "R:" / "S:"      empty that drive
;;   DATA LOAD "R:tag", "file"   a file (from the disc or tape, as LOAD) into it, as "tag"
;;   DATA SAVE "R:tag", "file"   "tag" out to a file (as SAVE), with its type and addresses
;;   DATA DELETE "R:tag"         take "tag" out
;;   DATA COPY "R:from", "S:to"  a copy of "from", as "to" (either drive to either)
;;   DATA RENAME "R:old", "R:new"  "old" is called "new" (on the same drive)
;;
;; Every tag names its drive: R: the data drive, S: the compiled sprites' (GRAPHICS USING d,1:
;; page 3 of banks 1-7, port &7F only; block 7 on a 128K machine). An S: entry is in one piece, consecutive blocks in one
;; page (up to 16K), so it can be run where it is.
;;
;; The tokeniser keeps the words after DATA as text (DATA's items) unless the first is one
;; of CLEAR LOAD SAVE DELETE COPY RENAME: then the rest is tokenised as a statement. A DATA
;; statement that's one of these (or DATA on its own) runs; READ passes over these.
;;
;; While a command runs, its working bytes are in SPILLBUF (it's only used while lines are
;; put in the program) and a copy goes through MOVEBUF.

DS_TAG          equ     SPILLBUF        ;a tag (11: name and extension, padded with spaces)...
DS_DRV          equ     SPILLBUF+11     ;  ...and its drive: 1 R:, 2 S:
DS_TAG2         equ     SPILLBUF+12     ;the second tag
DS_DRV2         equ     SPILLBUF+23
ds_wblk         equ     SPILLBUF+24     ;writing: the block (0: none yet)
ds_wpage        equ     SPILLBUF+26     ;  its page
ds_wptr         equ     SPILLBUF+27     ;  the next byte's address
ds_wleft        equ     SPILLBUF+29     ;  bytes left in the block
ds_first        equ     SPILLBUF+31     ;  the entry's first block (0: none)
ds_len          equ     SPILLBUF+33     ;  its length so far (3)
ds_rnext        equ     SPILLBUF+36     ;reading: the next block
ds_rpage        equ     SPILLBUF+38     ;  the block's page
ds_rptr         equ     SPILLBUF+39     ;  the next byte's address
ds_rleft        equ     SPILLBUF+41     ;  bytes left in the block
ds_count        equ     SPILLBUF+43     ;  bytes left to read (3)
ds_next         equ     SPILLBUF+46     ;where a free block is looked for first
ds_type         equ     SPILLBUF+48     ;the entry's type, load and run addresses
ds_load         equ     SPILLBUF+49
ds_exec         equ     SPILLBUF+51
ds_cols         equ     SPILLBUF+53     ;the list: entries a row, and the count along it
ds_col          equ     SPILLBUF+54
ds_wdrv         equ     SPILLBUF+55     ;writing: 2 for S: (its blocks taken already, in a row)
ds_ldrv         equ     SPILLBUF+56     ;the list: the drive being listed

DE_TYPE         equ     12              ;a directory entry: +0 status, +1 the tag (11)
DE_LOAD         equ     13
DE_EXEC         equ     15
DE_LEN          equ     17
DE_FIRST        equ     20

;;=data command
;From DATA (HL after it, A = the next character): one of the commands above.
data_command:
        cp      $02
        jp      c,data_list
        cp      $86                     ;CLEAR
        jr      z,_dc_clear
        cp      $a8                     ;LOAD
        jp      z,data_load
        cp      $cb                     ;SAVE
        jp      z,data_save
        cp      $92                     ;DELETE
        jp      z,data_delete
        cp      $c3                     ;READ
        jr      z,_dc_net
        cp      $d9                     ;WRITE
        jr      z,_dc_net
        ld      de,ROMA.word_copy_a     ;(match_word is in ROM A: so are its words)
        call    match_word
        jp      z,data_copy
        ld      de,ROMA.word_rename_a
        call    match_word
        jp      z,data_rename
        call    gt_romd                 ;DATA FETCH / FIND / NEXT: the tables (ROM D)
        jp      data_more
_dc_net:                                ;DATA READ / DATA WRITE "address","file": a file over the M4 (ROM D)
        call    gt_romd
        jp      data_rw
_dc_clear:                              ;DATA CLEAR "R:" / "S:": every entry of that drive goes
        call    nextc
        ld      de,DS_TAG
        call    ds_drive_only
        call    end_or_error
        push    hl
        ld      a,(DS_DRV)
        call    ds_need
        ld      hl,(rd_dir)
        ld      a,(rd_dirn)
        ld      b,a
_dcl_entry:
        ld      a,(DS_DRV)
        cp      (hl)
        jr      nz,_dcl_next
        ld      (hl),0
        push    hl
        push    bc
        ld      de,DE_FIRST
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        call    ds_free_chain
        pop     bc
        pop     hl
_dcl_next:
        ld      de,32
        add     hl,de
        djnz    _dcl_entry
        call    sel_back
        pop     hl
        ret

;;=ds tag
;A string expression at HL: its tag into DE (11 bytes: the name and extension, in capitals,
;padded with spaces). Improper argument if it isn't one.
ds_tag:
        push    de
        call    eval_str
        pop     de
ds_tag_fac:                             ;(the string in fac already: ROM D's x_music)
        push    hl
        push    de
        ld      h,d
        ld      l,e
        ld      b,11
_dt_fill:
        ld      (hl),' '
        inc     hl
        djnz    _dt_fill
        ld      a,(fac)
        ld      c,a                     ;C = characters left
        ld      hl,(fac+1)
        call    ds_prefix               ;R: or S: (the drive at the tag's +11)
        ld      b,8                     ;the name: up to 8
        call    _dt_part
        jr      z,_dt_done
        inc     hl                      ;(the '.')
        dec     c
        pop     de
        push    de
        ld      a,e                     ;the extension: up to 3, at the tag's +8
        add     a,8
        ld      e,a
        jr      nc,_dt_ext
        inc     d
_dt_ext:
        ld      b,3
        call    _dt_part
        jp      nz,improper             ;(a second '.')
_dt_done:
        pop     de
        ld      a,(de)                  ;(there must be a name)
        cp      ' '
        jp      z,improper
        pop     hl
        ret
_dt_part:                               ;up to B characters into DE; Z at the end, NZ at a '.'
        ld      a,c
        or      a
        ret     z
        ld      a,(hl)
        cp      '.'
        jr      z,_dt_dot
        cp      '!'
        jp      c,improper
        cp      'a'
        jr      c,_dt_up
        cp      'z'+1
        jr      nc,_dt_up
        sub     $20
_dt_up:
        ld      (de),a
        inc     de
        inc     hl
        dec     c
        djnz    _dt_part
        ld      a,c                     ;the part is full: only the end or a '.' may follow
        or      a
        ret     z
        ld      a,(hl)
        cp      '.'
        jp      nz,improper
_dt_dot:
        or      a                       ;NZ
        ret

;;=ds prefix
;HL at a tag's text, C its length, DE = the tag (11 + its drive): "R:" or "S:" first (any
;case) - Improper argument if not. The drive goes at DE+11; HL, C after the prefix. DE kept.
ds_prefix:
        ld      a,c
        cp      2
        jp      c,improper
        inc     hl
        ld      a,(hl)
        dec     hl
        cp      ':'
        jp      nz,improper
        ld      a,(hl)
        and     $df
        ld      b,1
        cp      'R'
        jr      z,_dp_drv
        inc     b
        cp      'S'
        jp      nz,improper
_dp_drv:
        inc     hl
        inc     hl
        dec     c
        dec     c
        push    hl
        ld      hl,11
        add     hl,de
        ld      (hl),b
        pop     hl
        ret

;;=ds drive only
;A string expression at HL that's just "R:" or "S:": its drive at DE+11.
ds_drive_only:
        push    de
        call    eval_str
        pop     de
        push    hl
        ld      a,(fac)
        cp      2
        jp      nz,improper
        ld      hl,(fac+1)
        ld      a,(hl)
        and     $df
        ld      b,1
        cp      'R'
        jr      z,_ddo_c
        inc     b
        cp      'S'
        jp      nz,improper
_ddo_c:
        inc     hl
        ld      a,(hl)
        cp      ':'
        jp      nz,improper
        ld      hl,11
        add     hl,de
        ld      (hl),b
        pop     hl
        ret

;;=ds tags
;HL at "a", "b": the tags into DS_TAG and DS_TAG2. The statement must end there.
ds_tags:
        ld      de,DS_TAG
        call    ds_tag
        call    comma
        ld      de,DS_TAG2
        call    ds_tag
        jp      end_or_error

;;=ds need
;A = a drive (1 R:, 2 S:): there must be one (Data memory full if not). The system page goes
;into the window.
ds_need:
        ld      c,a
        ld      a,(rd_pages)
        or      a
        jr      z,_dn_none
        xor     a
        call    rd_sel
        ld      a,c
        cp      2
        ld      a,(rd_ron)              ;R: (it can be off: GRAPHICS USING d,s,0)
        jr      nz,_dn_on
        ld      a,(RD_SPR)
_dn_on:
        or      a
        ret     nz
        call    sel_back
_dn_none:
        ld      a,E_DATA_FULL
        jp      error

;;=ds find
;The system page in the window, DE = a tag: Z if it's there, HL = its entry. NZ if not.
ds_find:
        ld      hl,(rd_dir)
        ld      a,(rd_dirn)
        ld      b,a
_df_loop:
        push    hl                      ;(its drive: the tag's +11)
        ld      hl,11
        add     hl,de
        ld      a,(hl)
        pop     hl
        cp      (hl)
        jr      nz,_df_next
        push    hl
        push    de
        push    bc
        inc     hl
        ld      b,11
_df_cmp:
        ld      a,(de)
        cp      (hl)
        jr      nz,_df_diff
        inc     hl
        inc     de
        djnz    _df_cmp
_df_diff:
        pop     bc
        pop     de
        pop     hl
        ret     z
_df_next:
        push    de
        ld      de,32
        add     hl,de
        pop     de
        djnz    _df_loop
        or      1                       ;NZ
        ret

;;=ds find or fail
;As ds_find, but "Tag not found" if it isn't there.
ds_find_or_fail:
        call    ds_find
        ret     z
        call    sel_back
        ld      a,E_TAG_NOT_FOUND
        jp      error

;;=ds not there
;DE = a tag that mustn't be there yet ("Tag already exists" if it is): HL = a free entry
;("Data memory full" if there's none).
ds_not_there:
        call    ds_find
        ld      a,E_TAG_EXISTS
        jr      z,_dnt_fail
        ld      hl,(rd_dir)
        ld      de,32
        ld      a,(rd_dirn)
        ld      b,a
_dnt_loop:
        ld      a,(hl)
        or      a
        ret     z
        add     hl,de
        djnz    _dnt_loop
        ld      a,E_DATA_FULL
_dnt_fail:
        push    af
        call    sel_back
        pop     af
        jp      error

;;=ds fat
;HL = a block: HL = its FAT word's address (in the system page).
ds_fat:
        add     hl,hl
        push    de
        ld      de,RD_FAT
        add     hl,de
        pop     de
        ret

;;=ds blk addr
;DE = a block: A = its page, HL = its address in the window. DE kept.
ds_blk_addr:
        ld      a,e
        and     15
        add     a,a
        add     a,a
        add     a,$40
        ld      h,a
        ld      l,0
        push    de
        ld      a,e
        srl     d
        rra
        srl     d
        rra
        srl     d
        rra
        srl     d
        rra
        pop     de
        ret

;;=ds alloc
;The system page in the window: DE = a free block, now taken (the end of a chain). NC if
;there's none.
ds_alloc:
        ld      hl,(RD_FREE)
        ld      a,h
        or      l
        ret     z                       ;(NC)
        dec     hl
        ld      (RD_FREE),hl
        ld      a,(rd_pages)            ;BC = the blocks there are
        ld      l,a
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      b,h
        ld      c,l
        ld      de,(ds_next)
_da_from:
        ld      a,(rd_sys)              ;(the system page's blocks: below rd_sys)
        dec     a
        ld      l,a
        ld      h,0
        or      a
        sbc     hl,de
        jr      nc,_da_wrap
        ld      h,d
        ld      l,e
        or      a
        sbc     hl,bc
        jr      c,_da_look
_da_wrap:
        ld      a,(rd_sys)
        ld      e,a
        ld      d,0
_da_look:
        ld      h,d
        ld      l,e
        call    ds_fat
        ld      a,(hl)
        inc     hl
        or      (hl)
        jr      nz,_da_on
        push    hl                      ;(free: unless it's S:'s)
        call    ds_blk_addr
        call    rd_s_page
        pop     hl
        jr      nz,_da_got
_da_on:
        inc     de
        jr      _da_from
_da_got:
        ld      (hl),$ff                ;the end of a chain
        dec     hl
        ld      (hl),$ff
        inc     de
        ld      (ds_next),de
        dec     de
        scf
        ret

;;=ds alloc run
;The system page in the window, A = blocks (1-16): DE = the first of that many free blocks in
;a row in one of S:'s pages, now taken as a chain (and S:'s free less). NC if there's no room.
ds_alloc_run:
        ld      (ds_wleft),a            ;(the count, for now)
        ld      a,(rd_sp0)              ;C = the page (S:'s: 3, 7 ... 27; 0 on a 128K)
        ld      c,a
_dar_page:
        ld      a,c
        ld      hl,rd_pages
        cp      (hl)
        jr      nc,_dar_none            ;(past the store's pages)
        ld      hl,rd_slim
        cp      (hl)
        jr      nc,_dar_none
        ld      l,c                     ;HL = the page's first block = page x 16
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      b,0                     ;B = the place in the page (0-15)
_dar_try:
        ld      a,(ds_wleft)
        add     a,b
        cp      17
        jr      nc,_dar_next            ;(not enough of the page left)
        push    hl                      ;are the blocks from HL+B free?
        push    bc
        ld      e,b
        ld      d,0
        add     hl,de
        push    hl
        call    ds_fat
        ld      a,(ds_wleft)
        ld      b,a
_dar_check:
        ld      a,(hl)
        inc     hl
        or      (hl)
        inc     hl
        jr      nz,_dar_used
        djnz    _dar_check
        pop     de                      ;yes: DE = the first: a chain of them
        pop     bc
        pop     hl
        push    de
        ld      h,d
        ld      l,e
        call    ds_fat
        ld      a,(ds_wleft)
        ld      b,a
_dar_link:
        inc     de                      ;each to the next...
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        djnz    _dar_link
        dec     hl                      ;...the last: the end
        ld      (hl),$ff
        dec     hl
        ld      (hl),$ff
        ld      hl,(RD_SFREE)
        ld      a,(ds_wleft)
        ld      e,a
        ld      d,0
        or      a
        sbc     hl,de
        ld      (RD_SFREE),hl
        pop     de
        scf
        ret
_dar_used:
        pop     hl
        pop     bc
        pop     hl
        inc     b
        jr      _dar_try
_dar_next:
        ld      a,c
        add     a,4
        ld      c,a
        jr      _dar_page
_dar_none:
        or      a                       ;NC
        ret

;;=ds free chain
;The system page in the window, DE = a chain's first block (0: none): its blocks are free.
ds_free_chain:
        ld      a,d
        or      e
        ret     z
        ld      a,d
        and     e
        inc     a
        ret     z                       ;(&FFFF: the end)
        push    de                      ;(an S: block counts for S:)
        call    ds_blk_addr
        call    rd_s_page
        ld      bc,RD_FREE
        jr      nz,_dfc_r
        ld      bc,RD_SFREE
_dfc_r:
        pop     hl
        call    ds_fat
        ld      e,(hl)
        ld      (hl),0
        inc     hl
        ld      d,(hl)
        ld      (hl),0
        ld      a,(bc)
        ld      l,a
        inc     bc
        ld      a,(bc)
        ld      h,a
        inc     hl
        ld      a,h
        ld      (bc),a
        dec     bc
        ld      a,l
        ld      (bc),a
        jr      ds_free_chain

;;=ds write start / ds put
;A new chain being written: ds_put adds byte A to it (a block taken as needed: "Data memory
;full", with the chain given back, if there's none). The window: what's needed. BC DE HL kept.
ds_write_start:
        ld      hl,0
        ld      (ds_wblk),hl
        ld      (ds_wleft),hl
        ld      (ds_first),hl
        ld      (ds_len),hl
        xor     a
        ld      (ds_len+2),a
        inc     a
        ld      (ds_wdrv),a
        ret

;;=ds write start s
;As ds_write_start, for S:: C:HL... A:HL = the length to come (24 bits): its blocks are taken
;now, in a row in one page ("Data memory full" if it's over 16K or there's no room).
ds_write_start_s:
        push    af
        push    hl
        call    ds_write_start
        pop     hl
        pop     af
        or      a
        jr      nz,_dws_full            ;(16M... over 64K)
        ld      de,1023                 ;blocks = (length + 1023) / 1024
        add     hl,de
        jr      c,_dws_full
        ld      a,h
        srl     a
        srl     a                       ;(0 for an empty entry: no blocks)
        or      a
        ret     z
        cp      17
        jr      nc,_dws_full
        push    af
        xor     a
        call    rd_sel
        pop     af
        call    ds_alloc_run
        jr      nc,_dws_full
        ld      (ds_first),de
        ld      hl,0
        ld      (ds_wleft),hl
        ld      a,2
        ld      (ds_wdrv),a
        ret
_dws_full:
        call    sel_back
        ld      a,E_DATA_FULL
        jp      error
ds_put:
        push    hl
        push    de
        push    bc
        ld      c,a
        ld      hl,(ds_wleft)
        ld      a,h
        or      l
        push    bc
        call    z,_dp_block
        pop     bc
        ld      a,(ds_wpage)
        call    rd_sel
        ld      hl,(ds_wptr)
        ld      (hl),c
        inc     hl
        ld      (ds_wptr),hl
        ld      hl,(ds_wleft)
        dec     hl
        ld      (ds_wleft),hl
        ld      hl,ds_len
        inc     (hl)
        jr      nz,_dp_done
        inc     hl
        inc     (hl)
        jr      nz,_dp_done
        inc     hl
        inc     (hl)
_dp_done:
        pop     bc
        pop     de
        pop     hl
        ret
_dp_block:
        ld      a,(ds_wdrv)
        cp      2
        jr      nz,_dp_r
        ld      de,(ds_wblk)            ;S:: its blocks are in a row, taken already
        ld      a,d
        or      e
        inc     de
        jr      nz,_dp_set
        ld      de,(ds_first)
        jr      _dp_set
_dp_r:
        xor     a
        call    rd_sel
        call    ds_alloc
        jr      nc,ds_full
        ld      hl,(ds_wblk)
        ld      a,h
        or      l
        jr      nz,_dp_link
        ld      (ds_first),de
        jr      _dp_set
_dp_link:
        call    ds_fat                  ;the chain's last block goes on to this one
        ld      (hl),e
        inc     hl
        ld      (hl),d
_dp_set:
        ld      (ds_wblk),de
        call    ds_blk_addr
        ld      (ds_wpage),a
        ld      (ds_wptr),hl
        ld      hl,1024
        ld      (ds_wleft),hl
        ret

;;=ds full
;Out of blocks while writing: the chain so far is given back, and "Data memory full".
ds_full:
        xor     a
        call    rd_sel
        ld      de,(ds_first)
        call    ds_free_chain
        call    sel_back
        ld      a,E_DATA_FULL
        jp      error

;;=ds read start / ds get
;HL = an entry (the system page in the window): reading its bytes from the start; ds_get:
;A = the next (the window: what's needed). NC when there are no more. BC DE HL kept.
ds_read_start:
        push    hl
        ld      de,DE_LEN
        add     hl,de
        ld      de,ds_count
        ld      bc,3
        ldir
        ld      e,(hl)                  ;DE_FIRST
        inc     hl
        ld      d,(hl)
        ld      (ds_rnext),de
        ld      hl,0
        ld      (ds_rleft),hl
        pop     hl
        ret
ds_get:
        push    hl
        push    de
        push    bc
        ld      hl,ds_count             ;none left?
        ld      a,(hl)
        inc     hl
        or      (hl)
        inc     hl
        or      (hl)
        jr      z,_dg_none
        ld      hl,(ds_count)           ;one less
        ld      a,h
        or      l
        dec     hl
        ld      (ds_count),hl
        jr      nz,_dg_less
        ld      hl,ds_count+2
        dec     (hl)
_dg_less:
        ld      hl,(ds_rleft)
        ld      a,h
        or      l
        jr      nz,_dg_read
        xor     a                       ;on to the next block
        call    rd_sel
        ld      de,(ds_rnext)
        ld      h,d
        ld      l,e
        call    ds_fat
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ld      (ds_rnext),hl
        call    ds_blk_addr
        ld      (ds_rpage),a
        ld      (ds_rptr),hl
        ld      hl,1024
        ld      (ds_rleft),hl
_dg_read:
        dec     hl
        ld      (ds_rleft),hl
        ld      a,(ds_rpage)
        call    rd_sel
        ld      hl,(ds_rptr)
        ld      a,(hl)
        inc     hl
        ld      (ds_rptr),hl
        scf
_dg_none:
        pop     bc
        pop     de
        pop     hl
        ret

;;=ds new entry
;HL = a free entry, DE = its tag: it's filled in (ds_type, ds_load, ds_exec, ds_len, ds_first)
;and in use, and the system page is sealed. The window: the program's block again.
ds_new_entry:
        xor     a
        call    rd_sel
        push    hl
        ld      hl,11
        add     hl,de
        ld      a,(hl)                  ;(its drive)
        pop     hl
        ld      (hl),a
        inc     hl
        ex      de,hl
        ld      bc,11
        ldir
        ld      hl,ds_type              ;type, load, run (5), then the length (3)
        ld      bc,5
        ldir
        ld      hl,ds_len
        ld      bc,3
        ldir
        ld      hl,ds_first
        ld      bc,2
        ldir
        jp      sel_back

;;========================================================================== the commands
;;=DATA LOAD "tag", "file"
data_load:
        call    nextc
        ld      de,DS_TAG
        call    ds_tag
        call    comma
        call    file_name               ;B = the file name's length (it's in FNAME_BUF)
        push    bc
        call    end_or_error
        pop     bc
        push    hl                      ;the text
        push    bc
        ld      a,(DS_DRV)
        call    ds_need
        ld      de,DS_TAG               ;(one there already goes)
        call    ds_find
        jr      nz,_dl_new
        ld      (hl),0
        ld      de,DE_FIRST
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        call    ds_free_chain
_dl_new:
        ld      de,DS_TAG
        call    ds_not_there            ;HL = a free entry
        call    sel_back
        pop     bc
        push    hl                      ;the entry
        ld      de,FNAME_BUF
        call    open_in                 ;A = type, DE = load address, HL = header, BC = length
        ld      (ds_count),bc
        ld      (ds_type),a
        ld      (ds_load),de
        push    hl
        ld      de,26                   ;the run address
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      (ds_exec),de
        pop     hl
        ld      a,1
        ld      (loading),a             ;(an error abandons the file)
        ld      a,(DS_DRV)
        cp      2
        jr      z,_dl_s
        call    ds_write_start
        jr      _dl_byte
_dl_s:                                  ;S:: its length must be known (a file with a header)
        ld      a,(ds_type)
        cp      $16
        jp      z,improper
        ld      hl,(ds_count)
        xor     a
        call    ds_write_start_s
_dl_byte:
        call    CAS_IN_CHAR
        jr      nc,_dl_nc
        cp      $1a                     ;an ASCII file ends at a &1A
        jr      nz,_dl_put
        ld      a,(ds_type)
        cp      $16
        jr      z,_dl_ok
        ld      a,$1a
        jr      _dl_put
_dl_nc:
        cp      $1a                     ;a "soft" end: data, unless it's an ASCII file
        jr      nz,_dl_end
        ld      a,(ds_type)
        cp      $16
        jr      z,_dl_ok
        ld      a,$1a
_dl_put:
        call    ds_put
        jr      _dl_byte
_dl_end:
        cp      $0f                     ;the end of the file (else: an error)
        jr      z,_dl_ok
        cp      $1a
        jr      z,_dl_ok
        push    af                      ;(the bytes so far go back)
        xor     a
        call    rd_sel
        ld      de,(ds_first)
        call    ds_free_chain
        call    sel_back
        pop     af
        jp      file_error
_dl_ok:
        xor     a
        ld      (loading),a
        call    CAS_IN_CLOSE
        pop     hl                      ;the entry
        ld      de,DS_TAG
        call    ds_new_entry
        pop     hl
        ret

;;=DATA SAVE "tag", "file"
data_save:
        call    nextc
        ld      de,DS_TAG
        call    ds_tag
        call    comma
        call    file_name
        push    bc
        call    end_or_error
        pop     bc
        push    hl                      ;the text
        push    bc
        ld      a,(DS_DRV)
        call    ds_need
        ld      de,DS_TAG
        call    ds_find_or_fail
        call    ds_read_start
        ld      de,ds_type
        inc     hl
        ld      bc,11
        add     hl,bc
        ld      bc,5
        ldir                            ;ds_type, ds_load, ds_exec
        call    sel_back
        pop     bc
        ld      de,FNAME_BUF
        call    open_out                ;HL = the header
        ld      a,(ds_type)
        cp      $16                     ;an ASCII file: as it is
        jr      z,_ds_bytes
        ld      de,18                   ;(AMSDOS counts the length itself as the bytes go)
        add     hl,de
        ld      (hl),a                  ;18: type
        ld      de,21-18
        add     hl,de
        ld      bc,(ds_load)
        ld      (hl),c                  ;21: load address
        inc     hl
        ld      (hl),b
        ld      de,26-22
        add     hl,de
        ld      bc,(ds_exec)
        ld      (hl),c                  ;26: run address
        inc     hl
        ld      (hl),b
_ds_bytes:
        call    ds_get
        jr      nc,_ds_close
        call    file_out_byte
        jr      _ds_bytes
_ds_close:
        call    sel_back
        call    CAS_OUT_CLOSE
        jp      nc,file_error
        pop     hl
        ret

;;=DATA DELETE "tag"
data_delete:
        call    nextc
        ld      de,DS_TAG
        call    ds_tag
        call    end_or_error
        push    hl
        ld      a,(DS_DRV)
        call    ds_need
        ld      de,DS_TAG
        call    ds_find_or_fail
        ld      (hl),0
        ld      de,DE_FIRST
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        call    ds_free_chain
        call    sel_back
        pop     hl
        ret

;;=DATA RENAME "old", "new"
data_rename:
        call    ds_tags
        ld      a,(DS_DRV2)             ;(on the same drive)
        ld      c,a
        ld      a,(DS_DRV)
        cp      c
        jp      nz,improper
        push    hl
        call    ds_need
        ld      de,DS_TAG2
        call    ds_find
        ld      a,E_TAG_EXISTS
        jp      z,_dnt_fail
        ld      de,DS_TAG
        call    ds_find_or_fail
        inc     hl
        ex      de,hl
        ld      hl,DS_TAG2
        ld      bc,11
        ldir
        call    sel_back
        pop     hl
        ret

;;=DATA COPY "from", "to"
data_copy:
        call    ds_tags
        push    hl
        ld      a,(DS_DRV)
        call    ds_need
        ld      a,(DS_DRV2)
        call    ds_need
        ld      de,DS_TAG2
        call    ds_not_there            ;HL = a free entry
        push    hl
        ld      de,DS_TAG
        call    ds_find_or_fail
        call    ds_read_start
        ld      de,ds_type
        inc     hl
        ld      bc,11
        add     hl,bc
        ld      bc,5
        ldir
        ld      a,(DS_DRV2)
        cp      2
        jr      z,_dcp_s
        call    ds_write_start
        jr      _dcp_run
_dcp_s:                                 ;to S:: its blocks, in a row, first
        ld      hl,(ds_count)
        ld      a,(ds_count+2)
        call    ds_write_start_s
_dcp_run:
        call    ds_copy_run             ;(ROM D: the bytes, a buffer-full at a time)
_dcp_done:
        pop     hl
        ld      de,DS_TAG2
        call    ds_new_entry
        pop     hl
        ret

;;=DATA (on its own): the list
;Each drive in turn (R:, then S: if there's one): its entries as "NAME    .EXT  length", as
;many to a row as the window takes (20 columns each), then "nK free on R:".
data_list:
        push    hl
        call    TXT_GET_WINDOW          ;H, D = the left and right columns
        ld      a,d
        sub     h
        inc     a
        ld      b,0
_dli_cols:
        inc     b
        sub     20
        jr      nc,_dli_cols
        dec     b
        jr      nz,_dli_cols_ok
        inc     b
_dli_cols_ok:
        ld      a,b
        ld      (ds_cols),a
        ld      a,(rd_pages)            ;R: (unless it's off: GRAPHICS USING d,s,0)
        or      a
        jr      z,_dli_r
        ld      a,(rd_ron)
        or      a
        jr      z,_dli_nor
_dli_r:
        ld      a,1
        call    _dli_drive
_dli_nor:
        ld      a,(rd_pages)
        or      a
        jr      z,_dli_done
        xor     a
        call    rd_sel
        ld      a,(RD_SPR)
        call    sel_back
        or      a
        ld      a,2
        call    nz,_dli_drive
_dli_done:
        pop     hl
        ret
_dli_drive:                             ;A = the drive
        ld      (ds_ldrv),a
        xor     a
        ld      (ds_col),a
        ld      a,(rd_pages)
        or      a
        jr      z,_dli_free
        ld      hl,(rd_dir)
        ld      a,(rd_dirn)
        ld      b,a
_dli_entry:
        push    bc
        push    hl
        xor     a
        call    rd_sel
        ld      a,(ds_ldrv)
        cp      (hl)
        jr      nz,_dli_next
        ld      de,MOVEBUF              ;the entry, out of the window
        ld      bc,32
        ldir
        call    sel_back
        ld      hl,MOVEBUF+1
        ld      b,8
        call    _dli_chars
        ld      a,'.'
        call    out_char
        ld      b,3
        call    _dli_chars
        ld      a,' '
        call    out_char
        ld      hl,MOVEBUF+DE_LEN
        call    ds_out_len              ;(6 wide)
        ld      a,(ds_col)
        inc     a
        ld      hl,ds_cols
        cp      (hl)
        jr      c,_dli_same
        call    out_newline
        xor     a
_dli_same:
        ld      (ds_col),a
        jr      z,_dli_next
        ld      a,' '
        call    out_char
_dli_next:
        call    sel_back
        pop     hl
        ld      de,32
        add     hl,de
        pop     bc
        djnz    _dli_entry
_dli_free:
        ld      a,(ds_col)
        or      a
        call    nz,out_newline
        ld      a,(ds_ldrv)             ;the K free on it
        dec     a
        jr      nz,_dli_sfree
        call    rd_free_kb
        jr      _dli_kb
_dli_sfree:
        xor     a
        call    rd_sel
        ld      hl,(RD_SFREE)
        call    sel_back
_dli_kb:
        call    out_uint
        ld      hl,msg_dli_free
        call    out_str
        ld      a,(ds_ldrv)             ;(its name: 3 bytes each)
        ld      e,a
        add     a,a
        add     a,e
        ld      e,a
        ld      d,0
        ld      hl,msg_dli_drv-3
        add     hl,de
        call    out_str
        jp      out_newline
_dli_chars:
        ld      a,(hl)
        call    out_char
        inc     hl
        djnz    _dli_chars
        ret
msg_dli_free:
        defb    "K free on ",0
msg_dli_drv:
        defb    "R:",0,"S:",0

;;=ds out len
;HL at a 24-bit number: it's printed, right-justified in 6 (more if it needs more).
ds_out_len:
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      c,(hl)                  ;C:DE = the number
        ld      hl,num_buf+8
        ld      (hl),0
_dol_div:
        push    hl                      ;C:DE / 10: C:DE = the quotient, A = the remainder
        ld      hl,0
        ld      b,24
_dol_bit:
        sla     e
        rl      d
        rl      c
        adc     hl,hl
        ld      a,l
        sub     10
        jr      c,_dol_no
        ld      l,a
        inc     e
_dol_no:
        djnz    _dol_bit
        ld      a,l
        pop     hl
        add     a,'0'
        dec     hl
        ld      (hl),a
        ld      a,c
        or      d
        or      e
        jr      nz,_dol_div
_dol_pad:
        ld      a,l                     ;6 wide: from num_buf+2
        cp      (num_buf+2) & $ff
        jr      z,_dol_out
        jr      c,_dol_out
        dec     hl
        ld      (hl),' '
        jr      _dol_pad
_dol_out:
        jp      out_str
