;; sprite.asm - the display and its sprites: GRAPHICS "text", SPRITE ..., ANIMATE, HIT(a, b).
;; Each SPRITE command is the VDP's opcode bytes (Streamer's sprite-file set, 10-1D), written
;; to STRM: through the firmware's output file: it's opened by the first one and closed
;; (so Streamer sends them) by ANIMATE, SPRITE HITS and HIT(). The Pi does the rest.
;;   GRAPHICS "vdp profile=v9990 game=BALLS"   the display: the line written to GFX:
;;   SPRITE USE a[ TO b],"name"                 11  the IDs show sprite file name (from R to S)
;;   SPRITE UNUSE [a[ TO b]]                    12  (none: every ID)
;;   SPRITE SHOW a[ TO b][,x,y]                 13
;;   SPRITE HIDE a[ TO b]                       14
;;   SPRITE MOVE a[ TO b],dx,dy                 15
;;   SPRITE NEXT a[ TO b],step                  16
;;   SPRITE FREEZE a[ TO b][,frame]             17
;;   SPRITE HIT n,a[ TO b],c[ TO d],method      18  method 0 own, 1 whole, 2 hit boxes; +128 does not pass
;;   SPRITE UNHIT [n]                           19  (none: every rule)
;;   SPRITE HITS h(i)                           1A  the hits into h() from h(i): how many, then
;;                                                  rule, a, b for each (as many as h() holds)
;;   ANIMATE                                    1B
;;   SPRITE BACK a[ TO b]                       1C
;;   SPRITE AUTO a[ TO b],on                    1D
;;   SPRITE HITBOX id,x,y,w,h                   10
;;   HIT(a, b)                                  1E  -1 if sprites a and b touch (their hit boxes), 0 if not
;;   SPRITE SPEED a[ TO b],dx,dy[,edge]         1F  autonomous movement: 16ths of a pixel a frame; at the
;;                                                  screen's edge: 0 nothing, 1 wrap, 2 hide, 3 stop, 5 bounce
;;   SPRITE STAMP a[ TO b]                      0A  their frames drawn into the picture where they are
;;                                                  (used sprites, shown or not)
;;   SPRITE AREA [x0,y0,x1,y1]                  0B  where the edge rules keep autonomous sprites (x1,
;;                                                  y1: the first pixel outside; none: the screen)
;;   SPRITE HOME a[ TO b],target[,speed]        22  they head for sprite target (0: no more) at speed
;;                                                  (16ths of a pixel a frame each axis; 16)
;; GRAPHICS "cpc" / "asic" / "asic soft" opens BASIC5's own VDP (ROM C, c/vdp.asm) instead: the
;; opcodes then go there (held here until each is whole, then one call), and HITS / TOUCH's
;; answers come back in VRES.
;; The output file is the program's one: an OPENOUT of its own while sprite commands are waiting
;; is File already open (ANIMATE first).

;;=GRAPHICS "text"
;The display: "cpc", "asic" or "asic soft" (BASIC5's own VDP, in ROM C), or else the text, a
;line, written to GFX: (Streamer opens the Pi's VDP with it).
graphics_text:
        call    spr_flush
        call    eval_str
        push    hl
        call    gt_own                  ;A = 1 cpc, 2 asic (+&80 soft), 0 neither
        or      a
        jr      z,_gt_pi
        push    af
        call    gt_romc                 ;(ROM C must be there)
        pop     af
        call    vdp_open
        pop     hl
        ret
_gt_pi:
        call    vdp_close_if
        ld      hl,_spr_gfx_name
        call    spr_open_name
        ld      a,(fac)
        ld      b,a
        ld      hl,(fac+1)
        or      a
        jr      z,_gt_cr
_gt_char:
        ld      a,(hl)
        call    spr_char
        inc     hl
        djnz    _gt_char
_gt_cr:
        ld      a,13
        call    spr_char
        ld      a,10
        call    spr_char
        call    spr_flush
        pop     hl
        ret

;;=gt own
;FAC = GRAPHICS's text: A = 1 if it starts "cpc", 2 "asic" (+&80 if it has "soft" after), else 0.
gt_own:
        ld      a,(fac)
        ld      b,a
        ld      hl,(fac+1)
        ld      de,_gto_cpc
        call    gt_word
        ld      a,1
        ret     z
        ld      de,_gto_asic
        call    gt_word
        ld      a,0
        ret     nz
        ld      c,2                     ;"soft" anywhere after it
_gto_soft:
        ld      a,b
        or      a
        ld      a,c
        ret     z
        ld      de,_gto_softw
        call    gt_word
        jr      z,_gto_s
        inc     hl
        djnz    _gto_soft
        ld      a,c
        ret
_gto_s:
        ld      a,c
        or      $80
        ret
_gto_cpc:   defb    "CP","C"+$80
_gto_asic:  defb    "ASI","C"+$80
_gto_softw: defb    "SOF","T"+$80
;;=gt word
;HL, B = text and its length, DE = a word (last letter + &80): Z if the text starts with it
;(any case): HL, B after it. NZ: HL, B as they were.
gt_word:
        push    hl
        push    bc
_gtw_c:
        ld      a,b
        or      a
        jr      z,_gtw_no
        ld      a,(hl)
        and     $df
        ld      c,a
        ld      a,(de)
        and     $7f
        cp      c
        jr      nz,_gtw_no
        inc     hl
        dec     b
        ld      a,(de)
        inc     de
        bit     7,a
        jr      z,_gtw_c
        pop     af                      ;(its B, HL: after)
        pop     af
        xor     a
        ret
_gtw_no:
        pop     bc
        pop     hl
        or      1
        ret

;;=slot boot
;(rd_boot, at start-up.) romc_ok: is ROM C there? With it, the memory slots start (slot_probe:
;one slot); without, just what the window needs. A = the store's banks (rd_probe).
slot_boot:
        ld      a,$7f
        ld      (slot_b),a
        ld      a,$c4
        ld      (slot_c4),a
        ld      a,1
        ld      (slot_k),a
        xor     a
        ld      (slot_base),a
        ld      (romc_ok),a
        ld      (boot_keep),a
        call    romc_test
        jp      nz,rd_probe
        ld      a,1
        ld      (romc_ok),a
        jp      slot_probe

;;=line in
;HL = INBUF (with a line in it, or empty): the firmware's line editor, with ROM C the typed
;lines' history too (CONTROL + < and >: c/hist.asm). C = Return, NC = Escape.
line_in:
        ld      a,(romc_ok)
        or      a
        jp      z,TEXT_INPUT
        jp      hist_input

;;=boot new
;(At start-up, for NEW.) The program in the blocks kept if start-up found it whole (boot_keep:
;the memory slots' record said so, c/slots.asm), else NEW. A program kept from under a second
;screen has its blocks moved back down (GRAPHICS USING 0: start-up has no second screen).
boot_new:
        ld      a,(boot_keep)
        or      a
        jp      z,cmd_new_all
        call    prog_scan
        ld      a,(gfx_buf)
        or      a
        jr      z,_bn_vars
        xor     a
        ld      (gu_d),a
        call    gu_layout
        xor     a
        ld      (gfx_buf),a
        ld      a,(romc_ok)
        or      a
        call    nz,slot_rec
_bn_vars:
        jp      run_reset

;;=romc need
;Improper argument unless ROM C is there. All registers but AF kept.
romc_need:
        ld      a,(romc_ok)
        or      a
        ret     nz
        jp      improper

;;=romc test
;Z if ROM C (its mark &5C, version 5) is in the slot after ROM B's.
romc_test:
        push    bc
        push    hl
        call    rom_A_number
        add     a,2
        ld      c,a
        call    KL_PROBE_ROM            ;A = its class, L its mark, H its version
        cp      2
        jr      nz,_rct_end
        ld      a,l
        cp      $5c
        jr      nz,_rct_end
        ld      a,h
        cp      $05
_rct_end:
        pop     hl
        pop     bc
        ret

;;=gt romc
;ROM C (BASIC5's VDP) must be in the slot after ROM B's: Improper argument if it isn't.
gt_romc:
        call    rom_A_number
        add     a,2
        ld      c,a
        call    KL_PROBE_ROM            ;A = its class, L its mark, H its version
        cp      2
        jp      nz,improper
        ld      a,l
        cp      $5c
        jp      nz,improper
        ld      a,h
        cp      $05
        jp      nz,improper
        ret

;;=vdp close if
;BASIC5's VDP closed if it's open (the Pi's being opened). All registers kept.
vdp_close_if:
        push    af
        ld      a,(vdp_kind)
        or      a
        call    nz,vdp_close
        pop     af
        ret

;;=ANIMATE
cmd_animate:
        ld      a,$1b
        call    spr_put
        jp      spr_flush

;;=SPRITE ...
;HL at the word after SPRITE, A = it.
cmd_sprite:
        cp      $ae                     ;MOVE
        jr      z,_sp_move
        cp      $cd                     ;SPEED
        jr      z,_sp_speed
        cp      $b0                     ;NEXT
        jr      z,_sp_next
        cp      $81                     ;AUTO
        jr      z,_sp_auto
        cp      $ff                     ;HIT (the function's token)
        jr      z,_sp_hitfn
        cp      $0d
        jp      nz,syntax_error
        ld      de,_spr_words           ;a word: USE, SHOW ...
        call    spr_word_match          ;A = its number, HL after it
        jp      nz,syntax_error
        add     a,a
        ld      e,a
        ld      d,0
        push    hl
        ld      hl,_spr_jump
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        pop     hl
        push    de
        jp      skipsp                  ;(to it: A the next character)
_sp_hitfn:
        inc     hl
        ld      a,(hl)
        cp      $1e
        jp      nz,syntax_error
        inc     hl
        call    skipsp
        jp      _sp_hit
_sp_move:
        call    nextc
        ld      a,$15
        call    spr_range               ;MOVE a[ TO b],dx,dy
        call    spr_comma_word
        jp      spr_comma_word
_sp_next:
        call    nextc
        ld      a,$16
        call    spr_range
        jp      spr_comma_word
_sp_auto:
        call    nextc
        ld      a,$1d
        call    spr_range
        jp      spr_comma_byte
_sp_speed:                              ;SPEED a[ TO b],dx,dy[,edge]
        call    nextc
        ld      a,$1f
        call    spr_range
        call    spr_comma_word
        call    spr_comma_word
        call    skipsp
        cp      ','
        ld      a,5                     ;(bounce)
        jp      nz,spr_put
        jp      spr_comma_byte
_spr_stamp:                             ;STAMP a[ TO b]
        ld      a,$0a
        jp      spr_range
_spr_home:                              ;HOME a[ TO b],target[,speed]
        ld      a,$22
        call    spr_range
        call    spr_comma_word
        call    skipsp
        cp      ','
        ld      a,16                    ;(a pixel a frame)
        jp      nz,spr_put
        jp      spr_comma_byte
_spr_area:                              ;AREA [x0,y0,x1,y1]
        ld      a,$0b
        call    spr_put
        call    spr_at_end
        jr      nz,_sa_four
        ld      b,4                     ;(none: 0s, the screen)
        ld      de,0
_sa_zero:
        call    spr_put_de
        djnz    _sa_zero
        ret
_sa_four:
        call    spr_int16
        call    spr_put_de
        call    spr_comma_word
        call    spr_comma_word
        jp      spr_comma_word

_spr_use:                               ;USE a[ TO b],"name"
        ld      a,$11
        call    spr_range
        call    spr_comma
        call    eval_str
        push    hl
        ld      a,(fac)
        ld      b,a
        call    spr_put                 ;len8
        ld      hl,(fac+1)
        ld      a,b
        or      a
        jr      z,_su_done
_su_char:
        ld      a,(hl)
        call    spr_put
        inc     hl
        djnz    _su_char
_su_done:
        pop     hl
        ret
_spr_unuse:                             ;UNUSE [a[ TO b]]
        call    spr_at_end
        ld      a,$12
        jp      nz,spr_range
        call    spr_put
        ld      de,0
        call    spr_put_de
        ld      de,-1
        jp      spr_put_de
_spr_show:                              ;SHOW a[ TO b][,x,y]
        ld      a,$13
        call    spr_range
        call    skipsp
        cp      ','
        ld      a,0
        jr      nz,_ss_flags
        inc     a
_ss_flags:
        push    af
        call    spr_put                 ;flags8
        pop     af
        or      a
        jr      z,_ss_none
        call    spr_comma_word
        jp      spr_comma_word
_ss_none:
        ld      de,0
        call    spr_put_de
        jp      spr_put_de
_spr_hide:
        ld      a,$14
        jp      spr_range
_spr_back:
        ld      a,$1c
        jp      spr_range
_spr_freeze:                            ;FREEZE a[ TO b][,frame]
        ld      a,$17
        call    spr_range
        call    skipsp
        cp      ','
        jr      nz,_sf_none
        ld      a,1
        call    spr_put
        jp      spr_comma_word
_sf_none:
        xor     a
        call    spr_put
        ld      de,0
        jp      spr_put_de
_spr_unhit:                             ;UNHIT [n]
        ld      a,$19
        call    spr_put
        call    spr_at_end
        ld      a,0
        jp      z,spr_put
        call    eval_byte
        jp      spr_put
_spr_hitbox:                            ;HITBOX id,x,y,w,h
        ld      a,$10
        call    spr_put
        call    eval_int16
        call    spr_put_de
        call    spr_comma_byte
        call    spr_comma_byte
        call    spr_comma_byte
        jp      spr_comma_byte
_sp_hit:                                ;HIT n,a[ TO b],c[ TO d],method
        ld      a,$18
        call    spr_put
        call    eval_byte
        call    spr_put
        call    spr_comma
        call    spr_range_only
        call    spr_comma
        call    spr_range_only
        jp      spr_comma_byte
_spr_hits:                              ;HITS h(i)
        ld      a,$1a
        call    spr_put
        call    spr_flush
        call    skipsp
        cp      $02
        jp      c,syntax_error
        cp      $0e
        jp      nc,syntax_error
        call    get_var_ref             ;DE = h(i), A = its type
        cp      T_STR
        jp      z,type_mismatch
        ld      (spr_type),a
        ld      (spr_at),de
        push    hl
        call    find_array              ;HL = the array's type byte: its end = HL + 3 + size
        jr      z,_sh_arr
        ld      hl,(spr_at)             ;(a plain variable: room for the count only)
        ld      a,(spr_type)
        ld      e,a
        ld      d,0
        add     hl,de
        jr      _sh_end
_sh_arr:
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        add     hl,de
_sh_end:
        ld      (spr_end),hl
        ld      hl,_srh_hits
        call    spr_read_line
        pop     hl
        ret

_spr_words:
        defb    "US","E"+$80, "UNUS","E"+$80, "SHO","W"+$80, "HID","E"+$80, "FREEZ","E"+$80
        defb    "UNHI","T"+$80, "HIT","S"+$80, "BAC","K"+$80, "HITBO","X"+$80, "STAM","P"+$80
        defb    "ARE","A"+$80, "HOM","E"+$80, "ANIMAT","E"+$80, 0
_spr_jump:
        defw    _spr_use, _spr_unuse, _spr_show, _spr_hide, _spr_freeze
        defw    _spr_unhit, _spr_hits, _spr_back, _spr_hitbox, _spr_stamp, _spr_area
        defw    _spr_home, cmd_animate

;;=HIT(a, b)
;-1 if sprites a and b touch (by their hit boxes), else 0: TOUCH a b (1E), and the Pi's answer
;TOUCH a b 1 / 0 read back.
fn_hit:
        call    open_bracket
        call    eval_int16
        push    de
        call    spr_comma
        call    eval_int16
        push    de
        call    close_bracket
        ld      a,$1e
        call    spr_put
        pop     bc
        pop     de
        push    hl
        call    spr_put_de
        ld      d,b
        ld      e,c
        call    spr_put_de
        call    spr_flush
        ld      a,T_INT                 ;its three numbers into sub_buf
        ld      (spr_type),a
        ld      hl,sub_buf
        ld      (spr_at),hl
        ld      hl,sub_buf+6
        ld      (spr_end),hl
        ld      hl,_srh_touch
        call    spr_read_line
        ld      hl,(sub_buf+4)
        ld      a,h
        or      l
        jr      z,_fh_set
        ld      hl,-1
_fh_set:
        call    fac_set_int
        pop     hl
        ret

;;=spr range
;A = an opcode: it, then a[ TO b] as two words (b = a when there's no TO).
spr_range:
        call    spr_put
;;=spr range only
spr_range_only:
        call    spr_int16
        push    de
        call    spr_put_de
        call    skipsp
        pop     de
        cp      $ec                     ;TO
        jp      nz,spr_put_de
        call    nextc
        call    spr_int16
        jp      spr_put_de

;;=spr int16
;DE = a number: an expression, or a line number's token (&1E: after AUTO the tokeniser makes
;the numbers line numbers).
spr_int16:
        call    skipsp
        cp      $1e
        jp      nz,eval_int16
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ret

;;=spr comma word / byte
;",n": n as a word (or a byte).
spr_comma_word:
        call    spr_comma
        call    spr_int16
        jp      spr_put_de
spr_comma_byte:
        call    spr_comma
        call    spr_int16
        ld      a,d
        or      a
        jp      nz,improper
        ld      a,e
        jp      spr_put
spr_comma:
        call    skipsp
        cp      ','
        jp      nz,syntax_error
        jp      nextc

;;=spr at end
;Z if the statement ends here.
spr_at_end:
        call    skipsp
        or      a
        ret     z
        cp      $01                     ;(:)
        ret     z
        cp      $97                     ;ELSE
        ret

;;=spr word match
;HL at a variable (&0D, 2 bytes, name), DE a list of words (the last letter + &80, 0 at the end):
;Z and A = the word's number, HL after it; NZ if none.
spr_word_match:
        ld      c,0
_swm_word:
        ld      a,(de)
        or      a
        jr      z,_swm_none
        push    hl
        inc     hl
        inc     hl
        inc     hl
_swm_char:
        ld      a,(hl)
        and     $df                     ;(any case: bit 7 kept)
        ld      b,a
        ld      a,(de)
        cp      b
        jr      nz,_swm_next
        inc     hl
        inc     de
        bit     7,a
        jr      z,_swm_char
        pop     af                      ;(it: HL after the name)
        ld      a,c
        cp      a                       ;Z
        ret
_swm_next:
        pop     hl
_swm_skip:
        ld      a,(de)
        inc     de
        bit     7,a
        jr      z,_swm_skip
        inc     c
        jr      _swm_word
_swm_none:
        or      1
        ret

;;=spr put de
;DE as a word (low byte first). DE kept.
spr_put_de:
        ld      a,e
        call    spr_put
        ld      a,d
        jp      spr_put

;;=spr put
;A = an opcode byte: to STRM: (its output opened by the first), or BASIC5's own VDP. All
;registers kept.
spr_put:
        push    af
        ld      a,(vdp_kind)
        or      a
        jp      z,_sp_stream
        pop     af
;;=spr vdp
;A = an opcode byte for BASIC5's own VDP: held in vdp_cmd (ROM C's) until its opcode's last, then
;ROM C does it (one call through the gate an opcode, not a byte). All registers kept.
spr_vdp:
        push    af
        push    bc
        push    de
        push    hl
        ld      c,a
        ld      hl,vdp_cn
        ld      a,(hl)
        cp      VCMD_LEN
        jr      nc,_sv_done             ;(too long: dropped)
        inc     (hl)
        ld      e,a
        ld      d,0
        ld      hl,vdp_cmd
        add     hl,de
        ld      (hl),c
        ld      a,e                     ;its length: from the opcode (USE's from its len8)
        or      a
        jr      nz,_sv_more
        ld      a,c
        call    spr_oplen
        ld      (vdp_need),a
        jr      _sv_check
_sv_more:
        cp      5
        jr      nz,_sv_check
        ld      a,(vdp_cmd)
        cp      $11
        jr      nz,_sv_check
        ld      a,c
        add     a,6
        ld      (vdp_need),a
_sv_check:
        ld      a,(vdp_need)
        ld      hl,vdp_cn
        cp      (hl)
        jr      nz,_sv_done
        xor     a
        ld      (hl),a
        call    vdp_run
_sv_done:
        pop     hl
        pop     de
        pop     bc
        pop     af
        ret

;;=spr oplen
;A = an opcode: A = its length (not one: 1, dropped). As ROM C's v_oplen.
spr_oplen:
        cp      $0a
        ld      b,5
        jr      z,_sol_b
        cp      $0b
        ld      b,9
        jr      z,_sol_b
        cp      $22
        ld      b,8
        jr      z,_sol_b
        sub     $10
        jr      c,_sol_one
        cp      $10
        jr      nc,_sol_one
        ld      e,a
        ld      d,0
        ld      hl,_sol_tab
        add     hl,de
        ld      a,(hl)
        ret
_sol_b:
        ld      a,b
        ret
_sol_one:
        ld      a,1
        ret
_sol_tab:
        defb    7, 6, 5, 10, 5, 9, 7, 8          ;10 HITBOX, 11 USE (6 + len), 12 UNUSE, 13 SHOW, 14 HIDE, 15 MOVE, 16 NEXT, 17 FREEZE
        defb    11, 2, 1, 1, 5, 6, 5, 10         ;18 HIT, 19 UNHIT, 1A HITS, 1B ANIMATE, 1C BACK, 1D AUTO, 1E TOUCH, 1F SPEED

_sp_stream:
        ld      a,(spr_open)
        or      a
        jr      nz,_sp_have
        push    hl
        ld      hl,_spr_st_name
        call    spr_open_name
        pop     hl
_sp_have:
        pop     af
;;=spr char
;A out to the open file (Streamer has it). All registers kept.
spr_char:
        push    af
        push    bc
        push    de
        push    hl
        call    CAS_OUT_CHAR
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        pop     hl
        pop     de
        pop     bc
        jr      nc,_sc_err
        pop     af
        ret
_sc_err:
        jp      file_error

;;=spr open name
;HL = a name in this ROM (its length first): the output file opened on it (File already open if
;the program has its own).
spr_open_name:
        push    bc
        push    de
        ld      c,(hl)
        ld      b,0
        inc     hl
        ld      de,FNAME_BUF
        push    bc
        ldir
        pop     bc
        ld      b,c
        ld      de,FNAME_BUF
        call    open_out
        ld      a,1
        ld      (file_out_open),a
        ld      (spr_open),a
        pop     de
        pop     bc
        ret
_spr_st_name:
        defb    6,"STRM:X"              ;(cyborgpi 20261211-2: STREAMER: is STRM:, GRAPHICS: is GFX:)
_spr_gfx_name:
        defb    5,"GFX:X"
_spr_in_name:
        defb    6,"STRM:X"

;;=spr flush
;The sprite commands waiting: sent (the output file closed). All registers but AF kept.
spr_flush:
        ld      a,(vdp_kind)            ;(BASIC5's own VDP: done already)
        or      a
        ret     nz
        ld      a,(spr_open)
        or      a
        ret     z
        xor     a
        ld      (spr_open),a
        push    bc
        push    de
        push    hl
        call    close_out
        pop     hl
        pop     de
        pop     bc
        ret

;;=spr read line
;HL = a line's start (5 characters: "HITS " or "TOUCH"): lines read from STRM: (an OPENIN each
;time it ends) until one starts so; its numbers into the elements from spr_at (spr_type: 2 or 5
;bytes each), as many as fit before spr_end.
spr_read_line:
        ld      (spr_want),hl
        ld      a,(vdp_kind)            ;BASIC5's own VDP: its answer's words in VRES
        or      a
        jr      z,_srh_open
        ld      hl,VRES
        ld      b,(hl)
        inc     hl
_srh_own:
        ld      a,b
        or      a
        ret     z
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        push    hl
        call    spr_store
        pop     hl
        dec     b
        jr      _srh_own
_srh_open:
        ld      hl,_spr_in_name
        ld      c,(hl)
        ld      b,0
        inc     hl
        ld      de,FNAME_BUF
        push    bc
        ldir
        pop     bc
        ld      b,c
        ld      de,FNAME_BUF
        call    open_in
_srh_line:
        ld      hl,(spr_want)           ;the line must start so
        ld      b,5
_srh_head:
        call    spr_in_char
        jr      c,_srh_reopen
        cp      (hl)
        jr      nz,_srh_skip
        inc     hl
        djnz    _srh_head
        ld      de,0                    ;the numbers: DE the one being read
        ld      c,0                     ;(C: digits in it)
_srh_num:
        call    spr_in_char
        jr      c,_srh_last
        cp      13
        jr      z,_srh_last
        sub     '0'
        cp      10
        jr      nc,_srh_sep
        push    af
        ex      de,hl                   ;DE = DE * 10 + the digit
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,hl
        add     hl,de
        add     hl,hl
        pop     af
        ld      e,a
        ld      d,0
        add     hl,de
        ex      de,hl
        inc     c
        jr      _srh_num
_srh_sep:
        ld      a,c
        or      a
        call    nz,spr_store
        ld      de,0
        ld      c,0
        jr      _srh_num
_srh_last:
        ld      a,c
        or      a
        call    nz,spr_store
        jp      close_in_file
_srh_skip:                              ;not a HITS line: on to its end
        cp      13
        jr      z,_srh_line
        call    spr_in_char
        jr      nc,_srh_skip
_srh_reopen:
        call    close_in_file
        jr      _srh_open
_srh_hits:
        defb    "HITS "
_srh_touch:
        defb    "TOUCH"

;;=spr in char
;A = the next character of the input file; C at its end.
spr_in_char:
        push    bc
        push    de
        push    hl
        call    CAS_IN_CHAR
        call    sel_back                ;(UniDOS may leave main RAM in the window)
        pop     hl
        pop     de
        pop     bc
        ccf
        ret     c
        cp      $1a                     ;(the soft end)
        scf
        ret     z
        or      a
        ret

;;=close in file
close_in_file:
        call    CAS_IN_CLOSE
        jp      sel_back

;;=spr store
;DE = a number: into the element at spr_at (an integer, or a real), spr_at on; nothing if it's
;at spr_end. BC kept.
spr_store:
        push    bc
        ld      hl,(spr_end)
        ld      bc,(spr_at)
        or      a
        sbc     hl,bc
        jr      z,_sst_done
        jr      c,_sst_done
        ld      a,(spr_type)
        cp      T_INT
        jr      nz,_sst_real
        ld      h,b
        ld      l,c
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        ld      (spr_at),hl
        jr      _sst_done
_sst_real:
        ex      de,hl                   ;the real at spr_at
        ld      d,b
        ld      e,c
        call    int_to_real
        ld      hl,(spr_at)
        ld      de,5
        add     hl,de
        ld      (spr_at),hl
_sst_done:
        pop     bc
        ret
