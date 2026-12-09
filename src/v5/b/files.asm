;; files.asm - LOAD, SAVE, MERGE, CHAIN, RUN "file", OPENIN/OPENOUT, CLOSEIN/CLOSEOUT, CAT, EOF.
;; BASIC programs are kept in BASIC 1.1's file format (a tokenised program, or an ASCII listing);
;; a binary file loads into, and saves from, main RAM.

;;=file name
;A string expression at HL: B = its length, DE = its address (kept on the value stack while the
;file is open... it's copied to TOKBUF's end, safe from garbage collection).
file_name:
        call    eval_str
        push    hl
        ld      a,(fac)
        ld      c,a
        ld      b,0
        ld      hl,(fac+1)
        ld      de,FNAME_BUF
        or      a
        jr      z,_fn_empty
        cp      20
        jr      c,_fn_copy
        ld      c,20
_fn_copy:
        ldir
_fn_empty:
        ld      a,(fac)
        cp      20
        jr      c,_fn_len
        ld      a,20
_fn_len:
        ld      b,a
        ld      de,FNAME_BUF
        pop     hl
        ret

;;=file error
;A = the firmware's (AMSDOS's) error code: DERR = it, and the error "Broken in" (32)... or, for
;Escape, a Break.
file_error:
        ld      (DERR),a
        ld      a,E_FILE
        jp      error

;;=open in
;B, DE = a file's name: it's opened for reading (into FILE_IN_BUF). A = its type, DE = its
;address, BC = its length (from its header).
open_in:
        ld      a,(file_in_open)
        or      a
        ld      a,E_OPEN
        jp      nz,error
        ex      de,hl
        ld      de,FILE_IN_BUF
        call    CAS_IN_OPEN
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        jr      nc,_open_fail
        ld      (in_type_f),a
        ret
_open_fail:
        jp      z,file_error            ;(Z: AMSDOS has said what went wrong)
        jp      break_now               ;Escape

;;=open out
;B, DE = a name: it's opened for writing. HL = its header.
open_out:
        ld      a,(file_out_open)
        or      a
        ld      a,E_OPEN
        jp      nz,error
        ex      de,hl
        ld      de,FILE_OUT_BUF
        call    CAS_OUT_OPEN
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        jr      nc,_open_fail
        ret

;;========================================================================== LOAD MERGE CHAIN RUN
;;=LOAD "name"[, address]
cmd_load:
        call    file_name
        push    bc
        push    de
        call    skipsp
        ld      de,0                    ;(no address given)
        ld      c,0
        cp      ','
        jr      nz,_load_open
        call    nextc
        call    eval_int16
        ld      c,1
_load_open:
        ld      a,c
        ld      (load_addr_given),a
        ld      (load_addr),de
        pop     de
        pop     bc
        push    hl
        call    open_in                 ;A = type, DE = its address, HL = its header
        call    ld_len_set
        and     $0e
        cp      2
        jr      z,_load_binary
        call    prog_new
        call    load_program_whole      ;(BASIC, protected or ASCII)
        call    CAS_IN_CLOSE
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        call    cmd_new_vars
        pop     hl
        jp      repl
_load_binary:
        ld      a,(load_addr_given)
        or      a
        jr      z,_load_bin_own
        ld      de,(load_addr)
_load_bin_own:
        ex      de,hl
        call    sel_main
        call    CAS_IN_DIRECT
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        push    af
        call    CAS_IN_CLOSE
        call    sel_back                ;(after the close: UniDOS leaves main RAM in the window)
        pop     af
        pop     hl
        ret     c
        jp      file_error

;;=load program whole
;As load_program, for LOAD and RUN "file" (the variables go anyway): a tokenised program that
;fits the variables' space (&1760-&3FFF) is read in one go (CAS IN DIRECT) and its lines taken
;from there - much faster than a byte at a time.
load_program_whole:
        ld      a,1
        ld      (ld_ok),a
;;=load program
;The open file's program (tokenised, or an ASCII listing) into the program (merged: a line of
;the same number replaces the one there). (An error meanwhile abandons the file: loading.)
load_program:
        ld      a,1
        ld      (loading),a
        call    _load_program
        xor     a
        ld      (loading),a
        ld      (ld_ok),a
        ld      (ld_mem),a
        ret
_load_program:
        ld      a,(in_type_f)
        and     $0e
        cp      $06                     ;ASCII (no header)
        jr      z,_lp_ascii
        and     $02
        ld      a,(in_type_f)
        and     1
        ld      (protected),a
        call    ld_whole
        ld      a,(ld_ok)
        cp      2
        ret     z                       ;(read straight into the block: done)
_lp_line:                               ;tokenised: length, number, tokens, 0
        call    file_byte
        ld      l,a
        call    file_byte
        ld      h,a
        ld      a,h
        or      l
        ret     z                       ;the end
        ld      (ins_len),hl
        ld      de,MOVEBUF_LEN+1
        or      a
        sbc     hl,de
        ld      a,E_LINE_LONG
        jp      nc,error
        ld      hl,(ins_len)
        ld      (MOVEBUF),hl
        dec     hl
        dec     hl
        ld      b,h
        ld      c,l
        ld      hl,MOVEBUF+2
_lp_bytes:
        call    file_byte
        ld      (hl),a
        inc     hl
        dec     bc
        ld      a,b
        or      c
        jr      nz,_lp_bytes
        ld      hl,MOVEBUF+4            ;(its variables' caches came from somewhere else)
        call    zero_caches
        ld      de,(MOVEBUF+2)
        call    place_line
        jr      _lp_line
_lp_ascii:                              ;lines of text, each tokenised
        call    file_text_line          ;INBUF; NC: the file's end
        ret     nc
        ld      hl,INBUF
        call    skipsp
        or      a
        jr      z,_lp_ascii
        cp      ' '                     ;(not text: what's left in the file's last record after
        ret     c                       ;the listing, from a file with no &1A at its end)
        cp      $7f
        ret     nc
        call    tokenise_line           ;C: DE = its number, BC = the tokens' length
        ld      a,E_DIRECT_FOUND
        jp      nc,error
        push    de
        ld      hl,4
        add     hl,bc
        ld      (ins_len),hl
        ld      (MOVEBUF),hl
        ld      (MOVEBUF+2),de
        ld      hl,TOKBUF
        ld      de,MOVEBUF+4
        ldir
        pop     de
        call    place_line
        jr      _lp_ascii

;;=place line
;DE = its number, MOVEBUF = a line (ins_len bytes): into the program, quickly when it comes
;after the last line (as a file's lines do).
place_line:
        ld      hl,(last_num)
        or      a
        sbc     hl,de
        jr      nc,_pl_find
        call    line_cache_clear
        ld      a,(last_blk)
        call    sel_blk
        call    get_blk_end
        push    de
        call    line_insert
        pop     de
        ld      (last_num),de
        ld      a,(ins_blk)
        ld      (last_blk),a
        ret
_pl_find:
        push    de
        call    find_line
        call    z,line_delete
        pop     de
        push    de
        call    find_line
        call    line_insert
        pop     de
        jp      prog_scan

;;=ld len set
;HL = an open file's header: ld_len = its length (+64, 3 bytes: what's on the disc; AMSDOS
;doesn't keep +24 for a file written a byte at a time). All registers kept.
ld_len_set:
        push    hl
        push    de
        push    bc
        ld      de,64
        add     hl,de
        ld      de,ld_len
        ld      bc,3
        ldir
        pop     bc
        pop     de
        pop     hl
        ret

;;=ld whole
;A tokenised program's file open, nothing read yet: if it may (ld_ok), it's read whole into
;the variables' space (CAS IN DIRECT) and ld_mem set: file_byte then takes it from memory. Up
;to &3FFF it's main RAM alone. Bigger, with 3 or more program blocks, it runs on through the
;window (the program's last block there: no line gets to that block until well after the
;file's bytes there are read) and from &8000 up to HIMEM.
ld_whole:
        xor     a
        ld      (ld_mem),a
        ld      (ld_cfg),a
        ld      a,(ld_ok)
        or      a
        ret     z
        ld      a,(ld_len+2)
        or      a
        ret     nz                      ;(64K or more)
        ld      hl,(ld_len)
        ld      a,h
        or      l
        ret     z
        ld      de,WIN_HI-BLK0_LO-1
        or      a
        sbc     hl,de
        jr      c,ld_direct             ;(it fits the first block: straight there)
        ld      hl,(ld_len)
        ld      de,VAREND-VARBASE+1
        or      a
        sbc     hl,de
        jr      c,_lw_go                ;(it fits below &4000)
        ld      a,(prog_n)
        cp      3
        ret     c
        ld      hl,(HIMEM)              ;room: VARBASE to HIMEM
        ld      de,VARBASE-1
        or      a
        sbc     hl,de
        ld      de,(ld_len)
        or      a
        sbc     hl,de
        ret     c                       ;(too big: a byte at a time)
        ld      a,(prog_n)              ;the last block's config
        dec     a
        ld      e,a
        ld      d,0
        ld      hl,prog_tab
        add     hl,de
        ld      a,(hl)
        ld      (ld_cfg),a
_lw_go:
        call    run_reset               ;(no variables: their space is about to be used)
        call    ld_window
        ld      hl,VARBASE
        call    CAS_IN_DIRECT
        push    af
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        pop     af
        jp      nc,file_error
        ld      hl,VARBASE
        ld      (ld_ptr),hl
        ld      hl,(ld_len)
        ld      (ld_left),hl
        ld      a,1
        ld      (ld_mem),a
        ret

;;=ld direct
;As BASIC 1.1 does: the file read straight into the program's first block (CAS IN DIRECT),
;then each line's variable caches cleared (they were the other BASIC's) - ld_mem stays 0 and
;ld_mem's caller is told it's done (ld_ok 2).
ld_direct:
        xor     a
        call    sel_blk
        ld      hl,BLK0_LO
        call    CAS_IN_DIRECT
        push    af
        call    sel_back
        pop     af
        jp      nc,file_error
        xor     a
        call    sel_blk
        ld      hl,BLK0_LO               ;each line: its caches cleared; it must end in the block
_ldd_line:
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        dec     hl
        ld      a,d
        or      e
        jr      z,_ldd_end
        push    hl
        add     hl,de
        jr      c,_ldd_bad
        ld      a,h
        cp      WIN_HI>>8
        jr      nc,_ldd_bad
        ex      (sp),hl
        ld      de,4
        add     hl,de
        call    zero_caches
        pop     hl
        jr      _ldd_line
_ldd_bad:
        pop     hl
        call    prog_new
        ld      a,E_EOF
        jp      error
_ldd_end:
        call    sel_back
        ld      a,2
        ld      (ld_ok),a
        ret

;;=ld window
;The block under the file's &4000-&7FFF (ld_cfg) into the window, if there is one. AF changed.
ld_window:
        ld      a,(ld_cfg)
        or      a
        ret     z
        push    bc
        ld      c,a
        ld      a,(slot_b)
        ld      b,a
        ld      a,c
        ld      c,BANK_LO
        out     (c),a
        pop     bc
        ret

;;=file byte
;A = the open file's next byte (EOF met at its end). A &1A byte is data here: AMSDOS reports it
;as a "soft" end of file (&1A), which a tokenised program can hold.
file_byte:
        ld      a,(ld_mem)
        or      a
        jr      z,_fb_file
        push    hl
        ld      hl,(ld_left)
        ld      a,h
        or      l
        jr      z,_fb_end
        dec     hl
        ld      (ld_left),hl
        ld      hl,(ld_ptr)
        ld      a,h
        and     $c0
        cp      $40
        call    z,ld_window             ;(the window's part: its block there)
        ld      a,(hl)
        inc     hl
        ld      (ld_ptr),hl
        pop     hl
        ret
_fb_end:
        pop     hl
        ld      a,E_EOF
        jp      error
_fb_file:
        push    bc
        push    de
        push    hl
        call    CAS_IN_CHAR
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        pop     hl
        pop     de
        pop     bc
        ret     c
        cp      $1a
        scf
        ret     z
        ld      a,E_EOF
        jp      error

;;=file text line
;INBUF = the next line of text (CR or LF ends it). NC at the file's end.
file_text_line:
        ld      hl,INBUF
        ld      b,0
_ftl_loop:
        push    hl
        push    bc
        call    CAS_IN_CHAR
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        pop     bc
        pop     hl
        jr      nc,_ftl_end
        cp      $1a
        jr      z,_ftl_end
        cp      13
        jr      z,_ftl_eol
        cp      10
        jr      z,_ftl_lf
        ld      (hl),a
        inc     hl
        inc     b
        jr      nz,_ftl_loop
        ld      a,E_LINE_LONG           ;(more than 255 characters: as BASIC 1.1 says)
        jp      error
_ftl_lf:
        ld      a,b                     ;(an LF straight after a CR: skip it)
        or      a
        jr      z,_ftl_loop
_ftl_eol:
        ld      (hl),0
        scf
        ret
_ftl_end:
        ld      (hl),0
        ld      a,b
        or      a
        ret     z                       ;(NC from the or)
        scf
        ret

;;=cmd new vars
;After a LOAD: no variables, no frames.
cmd_new_vars:
        call    prog_scan
        jp      run_reset

;;=MERGE "name"
cmd_merge:
        call    file_name
        push    hl
        call    open_in
        and     $0e
        cp      2
        ld      a,E_FILETYPE
        jp      z,error
        call    load_program
        call    CAS_IN_CLOSE
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        call    prog_scan
        call    run_reset
        pop     hl
        jp      repl

;;=RUN "name"
run_file:
        call    file_name
        call    skipsp
        cp      ','
        jr      nz,_run_here
        call    romc_need               ;RUN "file",n: in memory slot n (ROM C)
        jp      run_slot
_run_here:
        call    open_in
        call    ld_len_set
        and     $0e
        cp      2
        jr      z,_run_binary
        call    prog_new
        call    load_program_whole
        call    CAS_IN_CLOSE
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        call    prog_scan
        call    run_reset
        call    prog_first
        jp      exec_goto
_run_binary:                            ;a binary file: as BASIC 1.1, through MC BOOT PROGRAM
        ;The firmware shuts everything down (sound, events, the ROMs), calls a loader, then
        ;starts the program at its entry with the machine reset (MC START PROGRAM); if the
        ;load fails it starts BASIC again. The ROMs are off while the loader runs, so it goes
        ;in RAM: num_buf, in BASIC's workspace (&AC00 up). The disc ROM's own RAM is just
        ;below that, so a file can't be loaded across it while the disc ROM loads it; and the
        ;stack area (&BE80 up) is left alone: programs keep things there over a reset.
        ld      hl,run_loader
        push    de
        ld      de,RUN_LOADER
        ld      bc,run_loader_end-run_loader
        ldir
        pop     de
        ld      (RUN_LOADER+1),de
        call    sel_main                ;(main RAM at &4000: the normal 64K)
        ld      hl,RUN_LOADER
        jp      MC_BOOT_PROGRAM
RUN_LOADER      equ     num_buf
run_loader:                             ;(copied to RUN_LOADER: no jumps or calls into itself)
        ld      hl,0                    ;(the load address)
        call    CAS_IN_DIRECT           ;HL = the entry, C if it loaded
        push    hl
        push    af
        call    CAS_IN_CLOSE
        pop     af
        pop     hl
        ret
run_loader_end:
        assert  run_loader_end - run_loader <= 24

;;=CHAIN "name"[, line] / CHAIN MERGE "name"[, line][, DELETE range]
cmd_chain:
        cp      $ab                     ;MERGE
        jr      z,_chain_merge
        call    file_name
        push    bc
        push    de
        call    chain_line              ;chain_to = the line (0: the start)
        pop     de
        pop     bc
        call    open_in
        and     $0e
        cp      2
        ld      a,E_FILETYPE
        jp      z,error
        call    prog_new
        call    load_program
        call    CAS_IN_CLOSE
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        jr      _chain_run
_chain_merge:
        call    nextc
        call    file_name
        push    bc
        push    de
        call    chain_line
        call    skipsp
        cp      ','
        jr      nz,_chain_merge_load
        call    nextc
        cp      $92                     ;DELETE
        jp      nz,syntax_error
        call    nextc
        call    line_range              ;DE..BC
        call    delete_range
_chain_merge_load:
        pop     de
        pop     bc
        call    open_in
        and     $0e
        cp      2
        ld      a,E_FILETYPE
        jp      z,error
        call    load_program
        call    CAS_IN_CLOSE
        call    sel_back                ;(UniDOS may leave main RAM in the window)
_chain_run:                             ;the variables stay; everything that points into the program goes
        call    prog_scan
        ld      hl,0
        ld      (fn_head),hl
        call    reset_stacks
        ld      de,(chain_to)
        ld      a,d
        or      e
        jr      z,_chain_start
        call    find_line_or_error
        jp      exec_goto
_chain_start:
        call    prog_first
        jp      exec_goto

;;=chain line
;An optional ", line" (an expression): chain_to = it (0 if none).
chain_line:
        ld      de,0
        ld      (chain_to),de
        call    skipsp
        cp      ','
        ret     nz
        inc     hl
        call    skipsp
        cp      $92                     ;(", DELETE" with no line)
        jr      z,_chain_line_back
        call    eval_int16
        ld      (chain_to),de
        ret
_chain_line_back:
        dec     hl
        ret

;;=delete range
;The lines DE..BC go.
delete_range:
        push    hl
_dr_loop:
        push    bc
        push    de
        call    find_line
        pop     de
        pop     bc
        jr      c,_dr_done
        push    de
        push    hl
        call    line_number_at
        ld      h,b
        ld      l,c
        or      a
        sbc     hl,de
        pop     hl
        pop     de
        jr      c,_dr_done
        push    bc
        push    de
        call    line_delete
        pop     de
        pop     bc
        jr      _dr_loop
_dr_done:
        call    prog_scan
        pop     hl
        ret

;;========================================================================== SAVE
;;=SAVE "name"[, A | P | B, start, length[, entry]]
cmd_save:
        call    file_name
        push    bc
        push    de
        call    skipsp
        ld      c,0                     ;0 tokenised, 1 protected, 2 ASCII, 3 binary
        cp      ','
        jr      nz,_save_kind
        call    nextc
        ld      c,2
        and     $df
        cp      $0d                     ;(a variable token: its name decides)
        jr      z,_save_letter
        cp      $0b
        jp      c,syntax_error
_save_letter:
        push    hl
        inc     hl
        inc     hl
        inc     hl
        ld      a,(hl)
        and     $5f                     ;(its letter, upper case)
        pop     hl
        push    af
        call    skip_item
        pop     af
        ld      c,2
        cp      'A'+$80-$80
        jr      z,_save_kind
        cp      'A'
        jr      z,_save_kind
        ld      c,1
        cp      'P'
        jr      z,_save_kind
        ld      c,3
        cp      'B'
        jp      nz,syntax_error
_save_kind:
        ld      a,c
        ld      (save_kind),a
        cp      3
        jr      nz,_save_open
        call    comma                   ;binary: start, length[, entry]
        call    eval_int16
        ld      (save_start),de
        call    comma
        call    eval_int16
        ld      (save_len),de
        ld      de,0
        call    skipsp
        cp      ','
        jr      nz,_save_entry
        call    nextc
        call    eval_int16
_save_entry:
        ld      (save_entry),de
_save_open:
        pop     de
        pop     bc
        push    hl
        call    open_out                ;HL = the header
        ld      a,(save_kind)
        cp      3
        jr      z,_save_binary
        cp      2
        jr      z,_save_ascii
        call    save_direct             ;(in one block: written in one go, as BASIC 1.1 does)
        jr      c,_save_close
        push    hl                      ;the header: a BASIC file (type 0, 1 protected), at &170
        ld      de,18                   ;(where BASIC 1.1 keeps a program), its length
        add     hl,de
        ld      (hl),a
        call    prog_scan               ;(code_used: the program's bytes)
        ld      de,(code_used)
        inc     de
        inc     de                      ;(and the 0 word that ends it)
        inc     hl
        ld      (hl),e                  ;19: length
        inc     hl
        ld      (hl),d
        inc     hl
        ld      (hl),$70                ;21: address
        inc     hl
        ld      (hl),$01
        inc     hl
        inc     hl
        ld      (hl),e                  ;24: logical length
        inc     hl
        ld      (hl),d
        pop     hl
        ld      bc,64                   ;64: the file's length (24 bits)
        add     hl,bc
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ld      a,(code_used+2)
        ld      (hl),a
        call    save_program
        jr      _save_close
_save_ascii:
        ld      a,9
        ld      (out_stream),a
        ld      a,1
        ld      (file_out_open),a
        call    prog_first
_save_ascii_line:
        jr      z,_save_ascii_done
        call    detok_line
        call    out_newline
        call    line_next
        jr      _save_ascii_line
_save_ascii_done:
        xor     a
        ld      (file_out_open),a
        call    select_stream_0
        jr      _save_close
_save_binary:
        ld      hl,(save_start)
        ld      de,(save_len)
        ld      bc,(save_entry)
        ld      a,2
        call    sel_main
        call    CAS_OUT_DIRECT
        call    sel_back
        jp      nc,file_error
_save_close:
        call    CAS_OUT_CLOSE
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        jp      nc,file_error
        pop     hl
        ret

;;=save direct
;A = 0 tokenised or 1 protected, the output file open: if the whole program is in its first
;block, it's written from there in one go (CAS OUT DIRECT, as BASIC 1.1 writes from &170):
;C. NC: it isn't (nothing written). HL kept.
save_direct:
        push    hl
        push    af
        call    prog_scan
        ld      hl,(blk_end+2)          ;the second block in use: no
        ld      a,h
        or      l
        jr      nz,_sd_no
        ld      hl,(blk_end)            ;length: up to the first block's 0 word, and it
        ld      de,BLK0_LO-2
        or      a
        sbc     hl,de
        ex      de,hl
        xor     a
        call    sel_blk
        pop     af
        push    af
        ld      bc,0
        ld      hl,BLK0_LO
        call    CAS_OUT_DIRECT
        call    sel_back
        jp      nc,file_error
        pop     af
        pop     hl
        scf
        ret
_sd_no:
        pop     af
        pop     hl
        or      a
        ret

;;=save program
;The program, line by line as it is, then the 0 word that ends it.
save_program:
        call    prog_first
_sp_line:
        jr      z,_sp_end
        ld      c,(hl)
        inc     hl
        ld      b,(hl)
        dec     hl
        push    hl
_sp_byte:
        ld      a,(hl)
        inc     hl
        call    file_out_byte
        dec     bc
        ld      a,b
        or      c
        jr      nz,_sp_byte
        pop     hl
        call    line_next
        jr      _sp_line
_sp_end:
        xor     a
        call    file_out_byte
        xor     a
        jp      file_out_byte

;;=file out byte
file_out_byte:
        push    bc
        push    de
        push    hl
        call    CAS_OUT_CHAR
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        pop     hl
        pop     de
        pop     bc
        ret     c
        jp      file_error

;;========================================================================== streams #9
;;=OPENIN "name" / OPENOUT "name"
cmd_openin:
        call    file_name
        push    hl
        call    open_in
        ld      a,1
        ld      (file_in_open),a
        pop     hl
        ret
cmd_openout:
        call    file_name
        push    hl
        call    open_out
        ld      a,1
        ld      (file_out_open),a
        xor     a
        ld      (pos9),a
        pop     hl
        ret

;;=CLOSEIN / CLOSEOUT
cmd_closein:
        push    hl
        call    close_in
        pop     hl
        ret
cmd_closeout:
        push    hl
        call    close_out
        pop     hl
        ret
close_in:
        ld      a,(file_in_open)
        or      a
        ret     z
        xor     a
        ld      (file_in_open),a
        call    CAS_IN_CLOSE
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        ret
close_out:
        ld      a,(file_out_open)
        or      a
        ret     z
        xor     a
        ld      (file_out_open),a
        call    CAS_OUT_CLOSE
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        ret     c
        jp      file_error

;;=close files
close_files:
        push    hl
        call    close_in
        call    close_out
        pop     hl
        ret

;;=EOF
fn_eof:
        push    hl
        ld      hl,-1
        ld      a,(file_in_open)
        or      a
        jr      z,_eof_set
        call    CAS_TEST_EOF            ;NC: at the end
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        ld      hl,-1
        jr      nc,_eof_set
        inc     hl
_eof_set:
        call    fac_set_int
        pop     hl
        ret

;;=CAT
cmd_cat:
        call    skipsp
        ld      de,ROMA.word_help       ;CAT HELP [keyword]: the online help (ROM D, from the
        call    match_word              ;BASIC5X.DATA ROM)
        jp      z,cat_help
        push    hl
        ld      a,(file_in_open)
        or      a
        ld      a,E_OPEN
        jp      nz,error
        ld      de,FILE_IN_BUF
        call    CAS_CATALOG
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        pop     hl
        ret
