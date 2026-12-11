;; ramdisc.asm - the store (the expansion RAM kept as tagged data) and GRAPHICS USING / START /
;; STOP / SWAP (the second screen).
;; See docs/STORE.md. (Its routines are still named rd_: it began as a RAM disc.)
;;
;; The store is every 64K bank above the program's (bank 0: RAM configs &C4-&C7): those of
;; banks 1-7 that are fitted (all of them with 512K; only 4-7 with a 256K silicon disc), then
;; banks 8 up as far as they go without a gap: 448K on a 576K machine, up to 4032K with a 4MB
;; expansion. Its 16K pages are seen at &4000-&7FFF like the program's blocks; page n is page
;; n&3 of the store's bank n/4 (rd_sel).
;; On a 128K machine (no expansion) there's no store unless GRAPHICS USING d,s,r gives it the
;; second 64K's top blocks: page 0 is block 7 (config &C7), page 1 block 6, and so on.
;; Page 0 starts with the system area:
;;   &4006  R:'s free blocks (1K each)
;;   &400A  S:'s free blocks (0: no S: drive)
;;   &400C  1: there's an S: drive (the compiled sprites': page 3 of banks 1-7 fitted, port &7F
;;          only; on a 128K machine, page 0)
;;   &4080  the FAT: a word a block (pages x 16 of them): 0 free, &FFFF a file's last block,
;;          &FFFE not for files (the system area's own blocks), else the file's next block
;;   rd_dir the directory: rd_dirn entries of 32 bytes (0 = free, else the drive; the tag
;;          (8 + 3), type, load address, run address, length (3), first block). &6000 and 256
;;          entries (the system area is all of page 0: 16 blocks); on a 128K machine &4100 and
;;          24 (the system area is page 0's first 1K block).
;; The store isn't kept over a reset: start-up makes it empty (the running slot's, with memory
;; slots), with an R: drive and no S:
;; (GRAPHICS USING 0,0,1), or on a 128K machine none (GRAPHICS USING 0,0,0).

RD_FREE         equ     $4006
RD_SFREE        equ     $400a
RD_SPR          equ     $400c
RD_FAT          equ     $4080           ;(up to 252 pages x 16 words: it ends at &6000 at most)
RD_DIR          equ     $6000
RD_DIR_128      equ     $4100           ;(a 128K machine's: 24 entries, to &4400)
RD_MAXBANKS     equ     63              ;banks 1-63

;;=rd boot
;At start-up (ROM A's banner is out): find the store and make it empty. The program has all
;its blocks and the second screen is off (GRAPHICS USING 0, STOP).
rd_boot:
        xor     a
        ld      (spr_open),a            ;(no sprite file, no VDP of BASIC5's own, no LOAD going on)
        ld      (vdp_kind),a
        ld      (MOVEBUF),a             ;(ROM C's runner there from before the reset: copied again)
        ld      (ld_ok),a
        ld      (ld_mem),a
        ld      (win_blk),a             ;(the program's block 0 is what sel_back puts back)
        ld      (gfx_buf),a
        ld      (gfx_draw),a
        ld      (rd_mini),a
        ld      (rd_ron),a
        ld      (rd_pages),a
        ld      (gu_s),a                ;(GRAPHICS USING 0,0,0 on a 128K machine)
        ld      (gu_r),a
        ld      hl,blk_start            ;the program's blocks: 1, then 4-7
        ld      de,prog_tab
        ld      bc,5
        ldir
        ld      a,5
        ld      (prog_n),a
        call    slot_boot               ;A = the store's banks (rd_probe; the slots: one)
        add     a,a
        add     a,a
        ld      (rd_big),a              ;(its pages: 0 on a 128K machine)
        or      a
        ret     z                       ;no store
        ld      (rd_pages),a
        ld      a,1
        ld      (rd_ron),a
        ld      (gu_r),a                ;(GRAPHICS USING 0,0,1 with an expansion)
        ld      a,16                    ;the system area: all of page 0
        ld      (rd_sys),a
        ld      hl,RD_DIR
        ld      (rd_dir),hl
        xor     a
        ld      (rd_dirn),a             ;(256)
        ld      a,3                     ;S:'s pages: page 3 of banks 1-7
        ld      (rd_sp0),a
        ld      a,(rd_sbanks)
        add     a,a
        add     a,a
        ld      (rd_slim),a
        call    rd_format
        jp      sel_back

blk_start:
        defb    $c0,$c4,$c5,$c6,$c7

;;=boot msg
;The sign-on's memory line (once the program and HIMEM are set up), each to the nearest K:
;  [Memory slot n of k, ]nK Code, nK Variable[ and nK Data] Memory Available.
;Code = CODEMEM, Variable = FRE(0), Data = STOREMEM (only when there's a store).
boot_msg:
        call    slot_pre                ;("Memory slot n of k, " with more than one: ROM C)
        call    codemem_bytes
        ld      hl,(fac+1)              ;(bytes + 512) / 1024: the top two bytes + 2, / 4
        inc     hl
        inc     hl
        srl     h
        rr      l
        srl     h
        rr      l
        call    out_uint
        ld      hl,msg_bm_code
        call    out_str
        call    fre_space
        ld      de,512
        add     hl,de
        ld      a,0
        adc     a,a
        ld      l,h
        ld      h,a
        srl     h
        rr      l
        srl     h
        rr      l
        call    out_uint
        ld      hl,msg_bm_var
        call    out_str
        ld      a,(rd_pages)
        or      a
        jr      z,_bm_end
        ld      hl,msg_bm_and
        call    out_str
        call    rd_free_kb
        call    out_uint
        ld      hl,msg_bm_store
        call    out_str
_bm_end:
        ld      hl,msg_bm_end
        jp      out_str
msg_bm_code:
        defb    "K Code, ",0
msg_bm_var:
        defb    "K Variable",0
msg_bm_and:
        defb    " and ",0
msg_bm_store:
        defb    "K Data",0
msg_bm_end:
        defb    " Memory Available.",13,10,13,10,0

;;=rd probe
;The 64K banks fitted, found without losing a byte: interrupts off, each bank's first byte
;saved, a marker written in bank 63 down to bank 0 (then main RAM), so a bank the hardware
;doesn't have reads back a lower bank's marker; then every byte put back.
;A = the store's banks: those of banks 1-7 fitted (rd_smask: bit n = bank n; rd_sbanks: how
;many), then banks 8 up as far as they go without a gap. (A 256K silicon disc is banks 4-7.)
rd_probe:
        ld      a,i                     ;P/V = interrupts were on
        di
        push    af
        call    sel_main
        ld      a,($4000)
        ld      (MOVEBUF+64),a
        ld      hl,MOVEBUF              ;save: bank 0 up to 63
        ld      e,0
_rp_save:
        call    rd_bank_out
        ld      a,($4000)
        ld      (hl),a
        inc     hl
        inc     e
        ld      a,e
        cp      64
        jr      nz,_rp_save
        ld      e,64                    ;mark: bank 63 down to 0, then main RAM
_rp_mark:
        dec     e
        call    rd_bank_out
        ld      a,e
        add     a,$40
        ld      ($4000),a
        ld      a,e
        or      a
        jr      nz,_rp_mark
        call    sel_main
        ld      a,$a5
        ld      ($4000),a
        ld      hl,$4000
        ld      de,$0700                ;read banks 7 down to 1: D = the bank, E = the mask
_rp_low:
        push    de
        ld      e,d
        call    rd_bank_out
        pop     de
        ld      a,d
        add     a,$40
        cp      (hl)
        scf
        jr      z,_rp_got
        or      a
_rp_got:
        rl      e                       ;(bit 7-D: shifted to bit D by the end)
        dec     d
        jr      nz,_rp_low
        sla     e                       ;E = banks 1-7 fitted: bit n = bank n
        ld      a,e
        ld      (rd_smask),a
        ld      d,0                     ;D = how many
_rp_count:
        add     a,a
        jr      nc,_rp_c0
        inc     d
_rp_c0:
        or      a
        jr      nz,_rp_count
        ld      a,d
        ld      (rd_sbanks),a
        ld      e,8                     ;then banks 8 up, while they're there
_rp_read:
        call    rd_bank_out
        ld      a,e
        add     a,$40
        cp      (hl)
        jr      nz,_rp_end
        inc     d
        inc     e
        ld      a,e
        cp      RD_MAXBANKS+1
        jr      nz,_rp_read
_rp_end:
        ld      hl,MOVEBUF+64           ;put back: bank 63 down to 0, then main RAM
        ld      e,64
_rp_back:
        dec     e
        dec     hl
        call    rd_bank_out
        ld      a,(hl)
        ld      ($4000),a
        ld      a,e
        or      a
        jr      nz,_rp_back
        call    sel_main
        ld      a,(MOVEBUF+64)
        ld      ($4000),a
        pop     af
        jp      po,_rp_di
        ei
_rp_di:
        ld      a,d
        ret

;;=rd bank out
;E = a bank (0-63) of this memory slot's: its first page selected. A, BC changed, E = the bank itself.
rd_bank_out:
        call    rd_bank_bc
;;=bank out
;BC = a bank's port (its high byte) and config: selected, through the port's low byte BANK_LO.
;A = the config, C = BANK_LO.
bank_out:
        ld      a,c
        ld      c,BANK_LO
        out     (c),a
        ret

;;=rd bank bc
;E = a bank (0-63) of this memory slot's (slot_base on: MEMORY USING): BC = what selects its
;first page (bank_out). A changed, E = the bank itself.
rd_bank_bc:
        ld      a,(slot_base)
        add     a,e
        ld      e,a
        rrca
        rrca
        rrca
        and     7
        ld      b,a
        ld      a,$7f
        sub     b
        ld      b,a                     ;the 512K block: &7F, &7E ... &78
        ld      a,e
        and     7
        add     a,a
        add     a,a
        add     a,a
        add     a,$c4
        ld      c,a                     ;&C4 + 8 x the bank in the block
        ret

;;=rd sel
;A = a RAM disc page: it goes into the window (sel_back puts the program back). AF changed.
rd_sel:
        push    bc
        call    rd_page_cfg
        call    bank_out
        pop     bc
        ret

;;=rd page cfg
;A = a store page: BC = what selects it (bank_out). AF changed.
rd_page_cfg:
        push    de
        push    af
        ld      a,(rd_mini)             ;a 128K machine: page n is block 7-n (config &C7-n)
        or      a
        jr      z,_rds_big
        pop     af
        ld      e,a
        ld      a,$c7
        sub     e
        ld      c,a
        ld      b,$7f
        pop     de
        ret
_rds_big:
        pop     af
        push    af
        rrca
        rrca
        and     $3f                     ;the store's bank (0 up): the rd_sbanks of banks 1-7
        ld      e,a                     ;fitted come first, then banks 8 up
        ld      a,(rd_sbanks)
        ld      d,a
        ld      a,e
        sub     d
        jr      c,_rds_low
        add     a,8
        ld      e,a
        jr      _rds_bank
_rds_low:
        ld      a,(rd_smask)            ;the (E+1)th bit set, from bit 1
        ld      d,0
_rds_bit:
        inc     d
        rrca                            ;(bit 0, bank 0, is never set)
        bit     0,a
        jr      z,_rds_bit
        dec     e
        jp      p,_rds_bit
        ld      e,d
_rds_bank:
        call    rd_bank_bc
        pop     af
        and     3
        add     a,c
        ld      c,a
        pop     de
        ret

;;=rd format
;An empty store (rd_pages, rd_sys, rd_dir, rd_dirn set): its system area made (page 0 in the
;window), with no S: drive.
rd_format:
        xor     a
        call    rd_sel
        ld      a,(rd_sys)              ;the system area: all zeros (no files, every block free)
        add     a,a
        add     a,a
        ld      b,a
        ld      c,0
        dec     bc
        ld      hl,$4000
        ld      de,$4001
        ld      (hl),0
        ldir
        ld      a,(rd_pages)            ;blocks = pages x 16, less the system area's
        ld      l,a
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      a,(rd_sys)
        ld      b,a
        ld      e,a
        ld      d,0
        or      a
        sbc     hl,de
        ld      (RD_FREE),hl
        ld      hl,RD_FAT               ;the system area's blocks aren't for files
_rf_sys:
        ld      (hl),$fe
        inc     hl
        ld      (hl),$ff
        inc     hl
        djnz    _rf_sys
        ret

;;=rd s blocks
;HL = the blocks an S: drive has: 16 for each of its banks (page 3 of each: rd_slim is 4 x
;them); on a 128K machine 15 (page 0, less its system block).
rd_s_blocks:
        ld      hl,15
        ld      a,(rd_mini)
        or      a
        ret     nz
        ld      a,(rd_slim)
        ld      l,a
        ld      h,0
        add     hl,hl
        add     hl,hl
        ret

;;=rd s page
;A = a store page: Z if it's one of S:'s and there's an S: drive (the system page in the
;window). S:'s pages are those below rd_slim with n & 3 = rd_sp0: page 3 of banks 1-7, or
;page 0 on a 128K machine.
rd_s_page:
        push    hl
        ld      hl,rd_slim
        cp      (hl)
        jr      nc,_rsp_no
        and     3
        ld      hl,rd_sp0
        cp      (hl)
        jr      nz,_rsp_out
        ld      a,(RD_SPR)              ;(Z if there's an S:: it's not 0)
        sub     1
        sbc     a,a
_rsp_out:
        pop     hl
        ret
_rsp_no:
        ld      a,1
        or      a                       ;NZ
        pop     hl
        ret

;;=rd free kb
;HL = the RAM disc's free K (0 if there's no RAM disc). The program's block goes back in the
;window.
rd_free_kb:
        ld      hl,0
        ld      a,(rd_ron)
        or      a
        ret     z
        xor     a
        call    rd_sel
        ld      hl,(RD_FREE)
        jp      sel_back

;;(|R is out for now: STOREMEM gives the free K)
;;=|R [,@n%]
;(Only when there's a RAM disc.) With @n%: n% = the K free on drive R. On its own: says it.
;IX, A: the parameters (as for a |command).
;rsx_r:
;        or      a
;        jr      z,_rsx_r_say
;        dec     a
;        jp      nz,improper
;        call    rd_free_kb
;        ld      e,(ix+0)
;        ld      d,(ix+1)
;        ex      de,hl
;        ld      (hl),e
;        inc     hl
;        ld      (hl),d
;        ret
;_rsx_r_say:
;        call    rd_free_kb
;        call    out_uint
;        ld      hl,msg_rd_free
;        jp      out_str
;msg_rd_free:
;        defb    "K free on drive R",13,10,0

;;=SPRITEMEM
;S:'s free K (0: no S: drive).
fn_spritemem:
        push    hl
        ld      hl,0
        ld      a,(rd_pages)
        or      a
        jr      z,_fsm_set
        xor     a
        call    rd_sel
        ld      a,(RD_SPR)
        or      a
        jr      z,_fsm_back
        ld      hl,(RD_SFREE)
_fsm_back:
        call    sel_back
_fsm_set:
        call    fac_set_int
        pop     hl
        ret

;;=STOREMEM
;R:'s free K (0: no R: drive).
fn_storemem:
        push    hl
        call    rd_free_kb
        call    fac_set_int
        pop     hl
        ret

;;=gt romd
;(Here in ROM A, for room in ROM B.) ROM D (ZOSCII: its mark &5D, version 5) must be in the slot after ROM C's: Unknown command if
;it isn't. All registers kept.
gt_romd:
        push    af
        call    romd_probe
        jr      nz,_grd_none
        pop     af
        ret
;Z if ROM D is there. BC, DE, HL kept.
romd_probe:
        push    bc
        push    hl
        call    rom_A_number
        add     a,3
        ld      c,a
        call    KL_PROBE_ROM            ;A = its class, L its mark, H its version
        cp      2
        jr      nz,_rp_x
        ld      a,l
        cp      $5d
        jr      nz,_rp_x
        ld      a,h
        cp      $05
_rp_x:
        pop     hl
        pop     bc
        ret
_grd_none:
        ld      a,E_UNKNOWN_CMD
        jp      error

;;========================================================================== SOUND USING
;(Here in ROM A: the statements' first step. The chips beyond the CPC's own are ROM D's: d/snd.asm.)
;;=SOUND
cmd_sound:
        cp      $ed                     ;USING
        jr      z,_snd_using
        call    sound_parse
        ld      a,(snd_mode)
        or      a
        jp      z,sound_fw
        jp      snd_send
_snd_using:
        call    gt_romd
        jp      snd_using
;;=RELEASE / ON SQ / SQ
cmd_release:
        call    snd_plain
        jp      z,cmd_release_fw
        jp      snd_release
cmd_on_sq:
        call    snd_plain
        jp      z,cmd_on_sq_fw
        jp      snd_on_sq
fn_sq:
        call    snd_plain
        jp      z,fn_sq_fw
        jp      snd_sq
;Z: SOUND USING 0 (the CPC's own chip, the firmware's way). A kept.
snd_plain:
        push    bc
        ld      b,a
        ld      a,(snd_mode)
        or      a
        ld      a,b
        pop     bc
        ret

;;=snd boot
;Start-up (HL = the top of memory): SOUND USING 0, and ROM D takes RAM for the chips it finds.
;;=trap ready / trap error
;(Ready's and an error's reset_temps.) While a hidden load is going on in this slot (RUN
;"file",n,1: slot_trap, c/slots.asm) neither is shown: Ready means the load is done, and an
;error (on the stack) goes back to the slot that asked.
trap_ready:
        ld      a,(slot_trap)
        or      a
        jp      z,reset_temps
        xor     a
        jp      slot_hdone
trap_error:
        ld      a,(slot_trap)
        or      a
        jp      z,reset_temps
        pop     hl
        pop     af
        jp      slot_hdone

snd_boot:
        push    hl
        ld      hl,0
        ld      (snd_base),hl
        ld      (snd_mode),hl
        ld      (sq_mask),hl
        xor     a
        ld      (snd_have),a
        ld      (slot_trap),a           ;(no hidden load going on)
        ld      (time_dev),a            ;(and no clock looked for yet, no date kept)
        ld      (sw_date+1),a
        pop     hl
        call    romd_probe
        ret     nz
        jp      snd_init

;;=snd stop
;RUN, NEW, CLEAR: SOUND USING 0 again, chips 1-3 silent with nothing waiting, no ON SQ events.
snd_stop:
        ld      hl,0
        ld      (sq_mask),hl
        ld      (snd_mode),hl
        ld      hl,(snd_base)
        ld      a,h
        or      l
        call    nz,e_reset
        jp      stop_timers

;;=ev begin / ev end
;An event's GOSUB begins, and its RETURN: SOUND USING's choice is kept and put back, so the
;subroutine can send its sounds anywhere and the program's next SOUND still goes where it meant.
ev_begin:
        push    hl
        ld      a,1
        ld      (in_event),a
        ld      hl,(snd_mode)
        ld      (snd_save),hl
        pop     hl
        ret
ev_end:
        push    af
        push    hl
        xor     a
        ld      (in_event),a
        ld      hl,(snd_save)
        ld      (snd_mode),hl
        pop     hl
        pop     af
        ret

;;=sq take
;An ON SQ event is waiting (sq_mask): the lowest channel's GOSUB.
sq_take:
        ld      hl,(sq_mask)
        ld      a,h
        or      l
        jr      z,_sqt_none
        ld      b,0
        ld      de,1
_sqt_bit:
        ld      a,l
        and     e
        jr      nz,_sqt_got
        ld      a,h
        and     d
        jr      nz,_sqt_got
        sla     e
        rl      d
        inc     b
        jr      _sqt_bit
_sqt_got:
        ld      a,e
        cpl
        and     l
        ld      l,a
        ld      a,d
        cpl
        and     h
        ld      h,a
        ld      (sq_mask),hl
        ld      c,0
        or      l
        jr      nz,_sqt_more
        ld      c,%00010000             ;the last one waiting: BASIC's flag off too
_sqt_more:
        ld      a,b
        cp      3
        jr      nc,_sqt_ours
        add     a,a
        add     a,b
        add     a,sq_pos & 255
        ld      l,a
        ld      h,sq_pos >> 8
        jp      _event_take
_sqt_ours:
        sub     3
        call    snd_sqpos               ;(ROM D) HL = its line's place
        jp      _event_take
_sqt_none:
        ld      hl,event_pending
        res     4,(hl)
        ret

;;========================================================================== TIME USING, TIME$ =, DATE$ =
;;=time using
;TIME USING n (the statement began with a function: HL at its &FF): the clock TIME$ and DATE$ use.
time_using:
        inc     hl
        ld      a,(hl)
        cp      $46                     ;TIME
        jp      nz,syntax_error
        inc     hl
        call    skipsp
        cp      $ed                     ;USING
        jp      nz,syntax_error
        call    nextc
        call    eval_byte
        cp      6
        jp      nc,improper
        or      $80
        ld      (time_dev),a
        ret
;;=time stmt
;TIME$ = string, DATE$ = string (HL at the second set's number, A = it).
time_stmt:
        sub     $80
        cp      2
        jp      nc,syntax_error
        ld      b,a
        inc     hl
        call    skipsp
        cp      $ef                     ;=
        jp      nz,syntax_error
        call    nextc
        call    romc_need
        jp      time_set

;;========================================================================== MODE 3's output
;(out.asm's: here for room)
;;=out char m3
;out_char in MODE 3 (AF on the stack): the character goes to c/mode3.asm's writer from where
;it is on the stack (BC, HL, AF).
out_char_m3:
        push    hl
        push    bc
        ld      hl,5
        add     hl,sp
        ld      b,1
        call    m3_out
        pop     bc
        pop     hl
        pop     af
        ret

;;=out to inbuf
;out_char while out_inbuf is set (AF on the stack).
out_to_inbuf:                        ;(EDIT: a line's text into INBUF, 255 at most)
        pop     af
        push    hl
        push    de
        ld      hl,(inbuf_ptr)
        ld      de,INBUF+INBUF_LEN-1
        ex      de,hl
        or      a
        sbc     hl,de
        ex      de,hl
        jr      z,out_inbuf_full
out_inbuf_put:
        ld      (hl),a
        inc     hl
        ld      (inbuf_ptr),hl
out_inbuf_done:
        pop     de
        pop     hl
        ret

;;=out inbuf full
;out_char with INBUF full (HL, DE on the stack; A the character). LIST in MODE 3 gathers a
;line there (out_inbuf = 2): what's there is written and the character starts it again.
out_inbuf_full:
        ld      e,a
        ld      a,(out_inbuf)
        cp      2
        ld      a,e
        jr      nz,out_inbuf_done
        call    list_flush
        ld      hl,(inbuf_ptr)
        jr      out_inbuf_put

;;=m3 is
;Z: text goes to MODE 3's writer (MODE 3, a screen stream, not gathered in INBUF). A lost.
m3_is:
        ld      a,(gui_m)
        cp      3
        ret     nz
        ld      a,(out_inbuf)
        or      a
        ret     nz
        ld      a,(out_stream)
        cp      8
        jr      nc,_m3_is_no
        xor     a
        ret
_m3_is_no:
        or      a
        ret

;;=out str m3, out bytes m3
;out_str and out_bytes in MODE 3: the text goes to the writer in one go. ROM C can't see
;ROM A's own text (the messages), so that goes by way of 16 bytes on the stack, 16 characters
;at a time (out_str), or a character at a time as before (out_bytes).
out_str_m3:
        ld      a,h
        cp      $c0
        jp      c,m3_outz
_osm_chunk:
        push    de
        push    bc
        ex      de,hl                   ;DE = the text
        ld      hl,-16
        add     hl,sp
        ld      sp,hl
        push    hl
        ld      b,0
_osm_copy:
        ld      a,(de)
        or      a
        jr      z,_osm_send
        ld      (hl),a
        inc     hl
        inc     de
        inc     b
        bit     4,b
        jr      z,_osm_copy
_osm_send:
        pop     hl
        push    de
        ld      a,b
        or      a
        call    nz,m3_out
        pop     de
        ld      hl,16
        add     hl,sp
        ld      sp,hl
        ex      de,hl
        pop     bc
        pop     de
        ld      a,(hl)
        or      a
        jr      nz,_osm_chunk
        inc     hl
        ret
out_bytes_m3:
        ld      a,h
        cp      $c0
        jp      c,m3_out
        jp      _out_bytes_loop
