;; keys.asm - the key manager: scanning the keyboard (50 times a second), the key buffer,
;; repeats, translations (normal, shift, control), caps and shift lock, expansion strings
;; (tokens &80-&9F), the joysticks, the break (Escape) event.
;;
;; Key numbers: line * 8 + bit of the keyboard matrix (0-79). Shift is 21, Control 23,
;; Escape 66, Caps Lock 70; joystick 0 is 72-77, joystick 1 48-53.

KEY_SHIFT       equ     21
KEY_CTRL        equ     23
KEY_ESC         equ     66
KB_SIZE         equ     32              ;entries in the key buffer (2 bytes each)
EXP_DEF_SIZE    equ     128             ;the expansions' own buffer

;;=KM INITIALISE: everything to its start: translations, repeats, speeds, locks, expansions.
km_initialise:
        ld      hl,km_def_tables
        ld      de,km_tab_n
        ld      bc,80
        ldir
        ld      hl,km_tab_n             ;shift: a letter upper case, a cursor key +4, the rest
        ld      de,km_tab_s             ;as it is; control: a letter its control code, a
        ld      b,80                    ;cursor key +8, a printing character &FF, the rest
_kmd:   ld      a,(hl)                  ;as it is
        ld      c,a
        sub     'a'
        cp      26
        jr      nc,_kmd_nl
        ld      a,c
        sub     32
        ld      (de),a
        and     $1f
        jr      _kmd_c
_kmd_nl:
        sub     $f0 - 'a'
        cp      4
        ld      a,c
        jr      nc,_kmd_ot
        add     a,4
        ld      (de),a
        add     a,4
        jr      _kmd_c
_kmd_ot:
        ld      (de),a
        cp      32
        jr      c,_kmd_c
        cp      $7f
        jr      nc,_kmd_c
        ld      a,$ff
_kmd_c: push    hl
        ld      hl,80
        add     hl,de
        ld      (hl),a
        pop     hl
        inc     hl
        inc     de
        djnz    _kmd
        ld      de,km_def_x             ;and the changes
_kmx:   ld      a,(de)
        inc     de
        cp      $ff
        jr      z,_kmx_done
        ld      hl,km_tab_s
        ld      c,a
        ld      b,0
        add     hl,bc
        ld      a,(de)
        inc     de
        ld      (hl),a
        jr      _kmx
_kmx_done:
        ld      hl,km_def_repeat
        ld      de,km_repeat
        ld      bc,10
        ldir
        ld      a,30
        ld      (km_delay),a
        ld      a,2
        ld      (km_speed),a
        xor     a
        ld      (km_caps),a
        ld      (km_shlock),a
        ld      (brk_armed),a
        ld      hl,km_exp_def
        ld      (exp_ptr),hl
        ld      hl,EXP_DEF_SIZE
        ld      (exp_size),hl
        ld      hl,key_old
        ld      b,20
_kmi:   ld      (hl),0
        inc     hl
        djnz    _kmi

;;=KM RESET: the buffers emptied, the expansions to their start.
km_reset:
        call    km_flush
        jp    km_exp_default

;;=KM FLUSH: no keys waiting, no expansion going, no returned character.
km_flush:
        di
        xor     a
        ld      (kb_head),a
        ld      (kb_tail),a
        ld      (exp_left),a
        ld      a,$ff
        ld      (km_ret),a
        ld      (rep_key),a
        ei
        ret

;;---------------------------------------------------------------------- scanning
;;=km scan keys (the indirection's routine)
;(In the interrupt.) The keyboard read; new presses (and repeats) into the buffer.
km_scan_keys:
        ld      hl,key_new
        ld      bc,$f40e
        out     (c),c
        ld      bc,$f6c0
        out     (c),c
        ld      bc,$f600
        out     (c),c
        ld      bc,$f792
        out     (c),c
        ld      c,$40
_ksk_line:
        ld      b,PORT_PPI_C
        out     (c),c
        ld      b,PORT_PPI_A
        in      a,(c)
        cpl
        ld      (hl),a
        inc     hl
        inc     c
        ld      a,c
        cp      $4a
        jr      c,_ksk_line
        ld      bc,$f782
        out     (c),c
        ld      bc,$f600
        out     (c),c
        ;the modifiers
        ld      a,(key_new + 2)
        ld      c,0
        bit     5,a                     ;21: shift
        jr      z,_ksk_ns
        ld      c,$20
_ksk_ns:
        bit     7,a                     ;23: control
        jr      z,_ksk_nc
        set     7,c
_ksk_nc:
        ld      a,c
        ld      (km_mods),a
        ;new presses
        ld      hl,key_new
        ld      de,key_old
        ld      b,0                     ;the key number
_ksk_byte:
        ld      a,(de)
        cpl
        and     (hl)                    ;pressed now, not before
        ld      c,a
        ld      a,(hl)
        ld      (de),a
        ld      a,c
        or      a
        jr      nz,_ksk_some
        ld      a,b                     ;(none: the next 8)
        add     a,8
        ld      b,a
        jr      _ksk_next
_ksk_some:
        push    hl
        push    de
        ld      e,8
_ksk_bit:
        srl     c
        jr      nc,_ksk_nobit
        push    bc
        push    de
        ld      a,b
        call    ksk_new_key
        pop     de
        pop     bc
_ksk_nobit:
        inc     b
        dec     e
        jr      nz,_ksk_bit
        pop     de
        pop     hl
_ksk_next:
        inc     hl
        inc     de
        ld      a,b
        cp      80
        jr      c,_ksk_byte
        ;the repeat
        ld      a,(rep_key)
        cp      $ff
        ret     z
        call    km_key_down
        jr      z,_ksk_rep_off
        ld      hl,rep_cnt
        dec     (hl)
        ret     nz
        ld      a,(km_speed)
        ld      (hl),a
        ld      a,(rep_key)
        jr      kb_put
_ksk_rep_off:
        ld      a,$ff
        ld      (rep_key),a
        ret

;;=ksk new key: A = a key just pressed.
ksk_new_key:
        cp      KEY_SHIFT
        ret     z
        cp      KEY_CTRL
        ret     z
        push    af
        call    kb_put
        pop     af
        cp      KEY_ESC                 ;Escape: into the buffer first, then the break
        jr      nz,_knk
        push    af
        ld      a,(km_mods)
        call    KM_TEST_BREAK
        pop     af
_knk:   ld      c,a
        call    km_get_repeat
        ret     z
        ld      a,c
        ld      (rep_key),a
        ld      a,(km_delay)
        ld      (rep_cnt),a
        ret

;;=km key down: A = a key: NZ if it's down (in the last scan). (HL, DE kept.)
km_key_down:
        push    hl
        push    bc
        ld      c,a
        srl     a
        srl     a
        srl     a
        ld      hl,key_new
        add     a,l
        ld      l,a
        jr      nc,_kkd
        inc     h
_kkd:   ld      a,c
        and     7
        ld      b,a
        ld      a,1
        jr      z,_kkd_b
_kkd_s: add     a,a
        djnz    _kkd_s
_kkd_b: and     (hl)
        pop     bc
        pop     hl
        ret

;;=kb put: A = a key (or &FF with km_put_ch: a character): into the buffer with the modifiers.
kb_put:
        ld      c,a
        ld      a,(km_mods)
        ld      b,a
kb_put_bc:                              ;C = the key, B = the second byte
        ld      a,(kb_tail)
        ld      e,a
        inc     a
        and     KB_SIZE - 1
        ld      hl,kb_head
        cp      (hl)
        ret     z                       ;full
        ld      (kb_tail),a
        ld      d,0
        ld      hl,kb_buf
        add     hl,de
        add     hl,de
        ld      (hl),c
        inc     hl
        ld      (hl),b
        ret

;;=km test break (the indirection's routine)
;A = the modifiers when Escape was pressed: Shift and Control as well: a reset. Else the break
;event (if it's armed).
km_test_break:
        and     $a0
        cp      $a0
        jr      nz,km_break_event
        di
        rst     0

;;=KM BREAK EVENT: if the break is armed: &EF into the buffer, the break event kicked, and the
;;break disarmed. BC, DE kept.
km_break_event:
        ld      a,(brk_armed)
        or      a
        ret     z
        push    bc
        push    de
        ld      a,i
        push    af
        di
        xor     a
        ld      (brk_armed),a           ;(one break: the program arms it again)
        ld      bc,$efff
        call    kb_put_bc
        ld      hl,brk_ev
        call    ev_kick
        pop     af
        pop     de
        pop     bc
        ret     po
        ei
        ret

;;=KM ARM BREAK: DE = a routine, C = its ROM byte: run when Escape is pressed.
km_arm_break:
        ld      hl,brk_ev
        ld      b,%01000000             ;synchronous, express, far (the program takes it when it polls)
        call    kl_init_event
        ld      a,1
        ld      (brk_armed),a
        ret
;;=KM DISARM BREAK
km_disarm_break:                        ;(and a break that's waiting is dropped)
        xor     a
        ld      (brk_armed),a
        push    de
        ld      hl,brk_ev
        call    kl_del_synchronous
        pop     de
        ret

;;---------------------------------------------------------------------- reading
;;=KM READ KEY: C if a key was waiting: A = its character (translated, no expansion); NC if not.
km_read_key:                            ;(HL kept)
        push    hl
        call    _krk
        pop     hl
        ret
_krk:   di
        ld      a,(kb_tail)
        ld      hl,kb_head
        cp      (hl)
        jr      z,_krk_none
        ld      a,(hl)
        ld      e,a
        inc     a
        and     KB_SIZE - 1
        ld      (hl),a
        ld      d,0
        ld      hl,kb_buf
        add     hl,de
        add     hl,de
        ld      a,(hl)
        inc     hl
        ld      c,(hl)                  ;the modifiers (or the character)
        ei
        cp      $ff
        jr      z,_krk_char
        call    km_translate
        cp      $ff
        jr      z,_krk                  ;(nothing)
        cp      $fd
        jr      z,_krk_caps
        cp      $fe
        jr      z,_krk_shl
        scf
        ret
_krk_char:
        ld      a,c
        scf
        ret
_krk_caps:
        ld      hl,km_caps
        ld      a,(hl)
        cpl
        ld      (hl),a
        jr      _krk
_krk_shl:
        ld      hl,km_shlock
        ld      a,(hl)
        cpl
        ld      (hl),a
        jr      _krk
_krk_none:
        ei
        or      a
        ret

;;=km translate: A = a key, C = the modifiers: A = its character.
km_translate:
        ld      e,a
        ld      d,0
        bit     7,c
        jr      nz,_kt_ctrl
        bit     5,c
        jr      nz,_kt_shift
        ld      a,(km_shlock)
        or      a
        jr      nz,_kt_shift
        ld      hl,km_tab_n
        add     hl,de
        ld      a,(hl)
        jr      _kt_caps
_kt_shift:
        ld      hl,km_tab_s
        add     hl,de
        ld      a,(hl)
        jr      _kt_caps_s
_kt_ctrl:
        ld      hl,km_tab_c
        add     hl,de
        ld      a,(hl)
        ret
_kt_caps:                               ;caps lock: letters in capitals
        ld      c,a
        ld      a,(km_caps)
        or      a
        ld      a,c
        ret     z
        cp      'a'
        ret     c
        cp      'z' + 1
        ret     nc
        sub     $20
        ret
_kt_caps_s:                             ;caps lock and shift: letters small
        ld      c,a
        ld      a,(km_caps)
        or      a
        ld      a,c
        ret     z
        cp      'A'
        ret     c
        cp      'Z' + 1
        ret     nc
        add     a,$20
        ret

;;=KM READ CHAR
;C if a character is waiting: A = it (a returned one first, then an expansion's, then a key's;
;an expansion token starts its string). NC if none.
km_read_char:
        push    bc
        push    de
        push    hl
        call    _krc
        pop     hl
        pop     de
        pop     bc
        ret
_krc:   ld      a,(km_ret)
        cp      $ff
        jr      z,_krc_exp
        ld      b,a
        ld      a,$ff
        ld      (km_ret),a
        ld      a,b
        scf
        ret
_krc_exp:
        ld      a,(exp_left)
        or      a
        jr      z,_krc_key
        dec     a
        ld      (exp_left),a
        ld      hl,(exp_at)
        ld      a,(hl)
        inc     hl
        ld      (exp_at),hl
        scf
        ret
_krc_key:
        call    km_read_key
        ret     nc
        cp      $80
        jr      c,_krc_have
        cp      $a0
        jr      nc,_krc_have
        call    exp_find                ;HL -> its string, B = its length
        ld      a,b
        or      a
        jr      z,_krc_key              ;(an empty one: nothing)
        ld      (exp_left),a
        ld      (exp_at),hl
        jr      _krc_exp
_krc_have:
        scf
        ret

;;=KM WAIT CHAR / KM WAIT KEY: as READ, waiting until there is one.
km_wait_char:
        call    km_read_char
        jr      nc,km_wait_char
        ret
km_wait_key:
        call    km_read_key
        jr      nc,km_wait_key
        ret

;;=KM CHAR RETURN: A = a character: the next one KM READ CHAR gives.
km_char_return:
        ld      (km_ret),a
        ret

;;---------------------------------------------------------------------- expansions
;;=exp find: A = a token (&80-&9F, or 0-31): HL -> its string, B = its length.
exp_find:
        and     $1f
        ld      c,a
        ld      hl,(exp_ptr)
        inc     c
_ef:    ld      b,(hl)
        inc     hl
        dec     c
        ret     z
        ld      e,b
        ld      d,0
        add     hl,de
        jr      _ef

;;=km exp default: the expansions to their start (0-9 the digits, 10 ".", 11 Return, 12
;;RUN" Return, the rest empty).
km_exp_default:
        ld      hl,(exp_ptr)
        ld      a,'0'                   ;0-9: the digits
_kexn:  ld      (hl),1
        inc     hl
        ld      (hl),a
        inc     hl
        inc     a
        cp      '9'+1
        jr      nz,_kexn
        ex      de,hl
        ld      hl,exp_defaults
        ld      bc,exp_defaults_end - exp_defaults
        ldir
        ld      b,19
        xor     a
_kexd:  ld      (de),a
        inc     de
        djnz    _kexd
        ret
exp_defaults:
        defb    1,".",1,13,5,"RUN",$22,13
exp_defaults_end:

;;=KM SET EXPAND
;B = a token (&80-&9F or 0-31), C = the length, HL -> the string: set (the strings after it
;moved up or down). C if it fitted.
km_set_expand:
        ld      a,c
        ld      (kse_len),a
        ld      (kse_src),hl
        ld      a,b
        call    exp_find                ;HL -> the old string, B = its length
        dec     hl
        ld      (kse_at),hl             ;-> its length byte
        ld      a,b
        ld      (kse_old),a
        ld      a,31                    ;the end of the strings
        call    exp_find
        ld      e,b
        ld      d,0
        add     hl,de
        ld      (kse_end),hl
        ld      de,(exp_ptr)            ;room: used - old + new <= size
        or      a
        sbc     hl,de
        ld      a,(kse_old)
        ld      e,a
        ld      d,0
        or      a
        sbc     hl,de
        ld      a,(kse_len)
        ld      e,a
        add     hl,de
        ex      de,hl
        ld      hl,(exp_size)
        or      a
        sbc     hl,de
        ccf
        ret     nc                      ;too big
        ;the tail: from after the old string to the end, moved by new - old
        ld      hl,(kse_at)
        ld      a,(kse_old)
        inc     a
        ld      e,a
        ld      d,0
        add     hl,de                   ;HL -> the tail
        push    hl
        ex      de,hl
        ld      hl,(kse_end)
        or      a
        sbc     hl,de
        ld      b,h
        ld      c,l                     ;BC = its length
        pop     hl
        ld      a,(kse_old)
        ld      e,a
        ld      a,(kse_len)
        sub     e
        ld      e,a
        sbc     a,a
        ld      d,a                     ;DE = new - old
        ex      de,hl
        add     hl,de
        ex      de,hl                   ;DE -> where it goes
        ld      a,b
        or      c
        jr      z,_kse_put
        push    hl
        sbc     hl,de
        pop     hl
        jr      nc,_kse_dn              ;down: from its start
        add     hl,bc                   ;up: from its end
        dec     hl
        ex      de,hl
        add     hl,bc
        dec     hl
        ex      de,hl
        lddr
        jr      _kse_put
_kse_dn:
        ldir
_kse_put:
        ld      hl,(kse_at)
        ld      a,(kse_len)
        ld      (hl),a
        inc     hl
        ex      de,hl
        or      a
        jr      z,_kse_done
        ld      c,a
        ld      b,0
        ld      hl,(kse_src)
        call    $b91b                   ;(KL LDIR: the string can be anywhere in RAM)
_kse_done:
        xor     a
        ld      (exp_left),a
        scf
        ret

;;=KM GET EXPAND: A = a token, L = a character's number: A = that character, C; NC if none.
km_get_expand:                          ;(BC, HL kept)
        push    bc
        push    hl
        push    hl
        call    exp_find
        pop     de
        ld      a,e
        cp      b
        jr      nc,_kge_x
        ld      d,0
        add     hl,de
        ld      a,(hl)
        scf
_kge_x: pop     hl
        pop     bc
        ret

;;=KM EXP BUFFER: DE = a buffer, HL = its length: the expansions there (at their start). C if
;;it was big enough (49 bytes).
km_exp_buffer:
        push    de
        ld      de,49
        or      a
        sbc     hl,de
        add     hl,de
        pop     de
        jr      nc,_keb
        or      a
        ret
_keb:   ld      (exp_ptr),de
        ld      (exp_size),hl
        call    km_exp_default
        scf
        ret

;;---------------------------------------------------------------------- settings
;;=KM SET TRANSLATE / SHIFT / CONTROL: A = a key, B = its character.
km_set_translate:
        ld      hl,km_tab_n
        jr      _kst
km_set_shift:
        ld      hl,km_tab_s
        jr      _kst
km_set_control:
        ld      hl,km_tab_c
_kst:   cp      80
        ret     nc
        call    add_hl_a                 ;(DE kept)
        ld      (hl),b
        ret
;;=KM GET TRANSLATE / SHIFT / CONTROL: A = a key: A = its character.
km_get_translate:
        ld      hl,km_tab_n
        jr      _kgt
km_get_shift:
        ld      hl,km_tab_s
        jr      _kgt
km_get_control:
        ld      hl,km_tab_c
_kgt:   call    add_hl_a
        ld      a,(hl)
        ret
add_hl_a:                                ;HL += A
        add     a,l
        ld      l,a
        ret     nc
        inc     h
        ret

;;=KM SET REPEAT: A = a key, B = &FF it repeats / 0 not.
km_set_repeat:
        call    _ksr_bit                ;HL -> the byte, C = its mask
        ld      a,b
        or      a
        ld      a,c
        jr      z,_ksr_off
        or      (hl)
        ld      (hl),a
        ret
_ksr_off:
        cpl
        and     (hl)
        ld      (hl),a
        ret
_ksr_bit:
        ld      c,a
        srl     a
        srl     a
        srl     a
        ld      hl,km_repeat
        call    add_hl_a                 ;(DE kept)
        ld      a,c
        and     7
        ld      c,1
        ret     z
        push    bc
        ld      b,a
_ksrb:  sla     c
        djnz    _ksrb
        ld      a,c
        pop     bc
        ld      c,a
        ret
;;=KM GET REPEAT: A = a key: NZ if it repeats.
km_get_repeat:
        push    bc
        call    _ksr_bit
        ld      a,c
        and     (hl)
        pop     bc
        ret

;;=KM SET DELAY: H = the delay before repeating, L = between repeats (scans).
km_set_delay:
        ld      a,h
        ld      (km_delay),a
        ld      a,l
        ld      (km_speed),a
        ret
;;=KM GET DELAY: H, L.
km_get_delay:
        ld      a,(km_delay)
        ld      h,a
        ld      a,(km_speed)
        ld      l,a
        ret

;;=KM SET LOCKS: H = caps lock, L = shift lock (0 off / &FF on).  GET STATE: the same.
km_set_locks:
        ld      a,h
        ld      (km_caps),a
        ld      a,l
        ld      (km_shlock),a
        ret
km_get_state:
        ld      a,(km_caps)
        ld      h,a
        ld      a,(km_shlock)
        ld      l,a
        ret

;;=KM TEST KEY: A = a key: NZ if it's down; C = Shift (&20) and Control (&80) now.
km_test_key:
        call    km_key_down
        ld      a,(km_mods)
        ld      c,a
        ld      a,0
        ret     z
        dec     a
        or      a
        ret

;;=KM GET JOYSTICK: H = joystick 0, L = joystick 1 (bits: up, down, left, right, fire 2,
;;fire 1). A = H.
km_get_joystick:
        ld      a,(key_new + 6)
        and     $3f
        ld      l,a
        ld      a,(key_new + 9)
        and     $3f
        ld      h,a
        ret

;;---------------------------------------------------------------------- tables
km_def_repeat:                          ;(a bit a key, key 0 the first byte's bit 0)
        defb    $07, $03, $4b, $ff, $ff, $ff, $ff, $ff, $ab, $8f

km_def_tables:
km_def_n:
        defb    $f0,$f3,$f1,$89,$86,$83,$8b,$8a, $f2,$e0,$87,$88,$85,$81,$82,$80
        defb    $10,"[",13,"]",$84,$ff,"\\",$ff, "^","-","@","p",";",":","/","."
        defb    "0","9","o","i","l","k","m",",", "8","7","u","y","h","j","n"," "
        defb    "6","5","r","t","g","f","b","v", "4","3","e","w","s","d","c","x"
        defb    "1","2",$fc,"q",9,"a",$fd,"z", $0b,$0a,$08,$09,"X","Z",$ff,$7f
;the shift and control tables: made from the normal one (km def tables), then these
;changes: (place, value), the place 0-79 in the shift table, 80-159 in the control one; &FF ends
km_def_x:
        defb    17,$7b, 19,$7d, 22,$60, 24,$a3, 25,$3d, 26,$7c, 28,$2b, 29,$2a
        defb    30,$3f, 31,$3e, 32,$5f, 33,$29, 39,$3c, 40,$28, 41,$27, 48,$26
        defb    49,$25, 56,$24, 57,$23, 64,$21, 65,$22, 86,$8c, 97,$1b
        defb    99,$1d, 102,$1c, 104,$1e, 106,$00, 112,$1f, 145,$7e, 148,$e1, 150,$fe
        defb    152,$ff, 153,$ff, 154,$ff, 155,$ff
        defb    $ff
