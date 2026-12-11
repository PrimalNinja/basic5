;; main.asm - ROM A's header, starting BASIC5, and Ready (the REPL).

;;=the ROM header
        defb    $80                     ;a foreground ROM
        defb    1, 2, 0                 ;mark, version, modification (same as BASIC 1.1, UniDOS checks it)
        defw    rom_names
        jp      start                   ;&C006: where the firmware starts a foreground ROM

rom_names:
        defb    "BASIC","5"+$80         ;|BASIC5
        defb    0

;;=out banner
;The sign-on's first line and the blank line after it (a new memory slot shows it too).
out_banner:
        ld      hl,banner
        jp      out_str
banner: defb    "BASIC 5.0 ",$a4," Cyborg Unicorn Pty Ltd.",13,10,13,10,0   ;(&A4 is the CPC's copyright sign)
msg_ready: defb "Ready",13,10,0

;;=start
;From MC START PROGRAM: DE = the first byte of free RAM, HL = the last.
start:
        ld      sp,$c000
        push    de
        push    hl
        call    cart_fix                ;(a 6128 Plus cartridge: ROM A goes on from page 4's copy)
        pop     hl
        pop     de
        ld      a,$7f                   ;(the window's port: memory slot 1's, until slot_probe)
        ld      (slot_b),a
        call    KL_ROM_WALK             ;the background ROMs (AMSDOS...) take their RAM from the top
        call    snd_boot                ;then the sound chips found (d/snd.asm)
        ld      (HIMEM),hl
        ld      (mem_top),hl
        inc     hl
        ld      (str_end),hl
        ld      (free_end),hl
        xor     a
        ld      (out_inbuf),a
        ld      (sym_table),a
        ld      (sym_table+1),a
        ld      (auto_on),a
        ld      (trace),a
        ld      (deg_mode),a
        ld      (protected),a
        ld      (in_handler),a
        ld      (break_on),a
        ld      (events_off),a
        ld      (file_in_open),a
        ld      (file_out_open),a
        ld      (out_stream),a
        ld      (in_stream),a
        ld      (ext_magic),a           ;(the BASIC5X ROMs are looked for when first wanted)
        ld      (pos8),a
        ld      (pos9),a
        ld      a,132
        ld      (width8),a
        ld      a,13
        ld      (zone),a
        ld      a,2                     ;mode 2's screen (MODE 3 once ROM C is known to be there)
        call    SCR_SET_MODE
        call    out_banner
        call    rd_boot                 ;the store, if there's RAM for one
        call    m3_start                ;BASIC5 starts in MODE 3
        call    REAL_init_random_number_generator
        call    boot_new                ;(NEW, unless the program from before a reset is kept)
        ld      de,240                  ;SYMBOL AFTER 240, as BASIC 1.1 starts
        call    symbol_after_de
        call    boot_msg                ;the memory line
        jp      repl

;;=cart fix
;BASIC5 finds ROMs B and C from its own number (the next two up). On a 6128 Plus cartridge with
;no ROM board, logical ROM 1 is the cartridge's page 1 again (ROM A itself, as ROM 0), so ROM B
;isn't next: then if cartridge page 5 (ROM &85) has ROM B, ROM A goes on from its copy in page 4
;(ROM &84), so B is &85 and C &86. (A .cpr: page 0 the firmware, 1 ROM A, 3 AMSDOS, 4 ROM A
;again, 5 ROM B, 6 ROM C: tools/mkcpr.js.)
cart_fix:
        call    KL_CURR_SELECTION
        cp      $80
        ret     nc                      ;(running from a cartridge page already)
        inc     a
        call    _cf_b
        ret     z                       ;ROM B is next: as it is
        ld      a,$85
        call    _cf_b
        ret     nz
        ld      c,$84
        jp      KL_ROM_SELECT           ;(back in page 4's copy: the same code, from here on)
_cf_b:                                  ;A = a ROM: Z if ROM B (class 2, mark 5, version 0) is it
        ld      c,a
        call    KL_PROBE_ROM
        cp      2
        ret     nz
        ld      a,l
        cp      5
        ret     nz
        ld      a,h
        or      a
        ret

;;=repl
;Ready: show it, then read and run typed lines.
repl:
        ld      sp,$c000
        call    trap_ready              ;(reset_temps, unless a hidden load is going on: a/ramdisc.asm)
        call    select_stream_0
        ld      hl,$0000
        ld      (cur_line),hl
        call    gfx_stop                ;(GRAPHICS STOP: Ready is seen where it's typed)
        call    fresh_line
        ld      hl,msg_ready
        call    out_str
repl_quiet:                             ;(no Ready: after a line was typed into the program)
        ld      sp,$c000
        ld      hl,$0000
        ld      (cur_line),hl
        call    arm_break
        call    do_events               ;(an Escape still waiting is forgotten)
        ld      a,(event_pending)
        and     $7f
        ld      (event_pending),a
        ld      a,(auto_on)
        or      a
        jr      z,_repl_read
        call    auto_prompt             ;AUTO: the next line number (and the line, if it exists)
        jr      _repl_have_line
_repl_read:
        ld      hl,INBUF
        ld      (hl),0
_repl_edit:
        ld      hl,INBUF
        call    line_in                 ;the line editor (with the history): C = Return, NC = Escape
        jr      c,_repl_have_line
        xor     a
        ld      (auto_on),a             ;Escape ends AUTO
        call    out_newline
        jp      repl
_repl_have_line:
        call    out_newline
        ld      hl,INBUF
        call    skipsp
        or      a
        jr      z,repl_quiet
        call    tokenise_line           ;TOKBUF; C: it had a line number (DE), BC = the tokens' length
        jr      nc,_repl_direct
        call    program_line            ;into the program (or delete the line)
        jr      repl_quiet
_repl_direct:
        xor     a
        ld      (auto_on),a
        ld      hl,$0000
        ld      (cur_line),hl
        ld      hl,TOKBUF
        jp      exec_stmt

;;=repl edit line
;HL = a line number: that line, in the line editor (as after a Syntax error in a program).
repl_edit_line:
        ld      sp,$c000
        ex      de,hl
        call    detokenise_line_number  ;INBUF = the line as text
        jr      _repl_edit

;;=auto prompt
auto_prompt:
        ld      de,(auto_line)
        push    de
        call    detokenise_line_number
        pop     de
        ld      hl,(auto_step)
        add     hl,de
        ld      (auto_line),hl
        jr      nc,_auto_prompt_ok
        xor     a
        ld      (auto_on),a
_auto_prompt_ok:
        ld      hl,INBUF
        call    line_in
        ret     c
        xor     a
        ld      (auto_on),a
        call    out_newline
        jp      repl
