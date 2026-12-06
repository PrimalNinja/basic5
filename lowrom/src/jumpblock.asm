;; jumpblock.asm - the main jumpblock (made at &BB00 by JUMP RESTORE): each entry RST 1 with a
;; low address (the lower ROM on, the upper off): here just the addresses. The indirections
;; (&BDCD-) are jumps: their addresses after.

m_none: ret

;; (Packed: each address as its difference from the one before, a byte, -127..127; or &80 then
;; the address itself. JB_N counts them.)
        macro   JB routine
        if      (routine) - JB_PREV >= -127 && (routine) - JB_PREV <= 127
        defb    ((routine) - JB_PREV) & $ff
        else
        defb    $80
        defw    routine
        endif
JB_PREV = routine
JB_N = JB_N + 1
        endm
        macro   JBAT addr, routine
        assert  JB_N * 3 + JB_BASE == addr
        JB      routine
        endm
JB_PREV = 0
JB_N = 0

JB_IMAGE:
        JBAT    $bb00, km_initialise
        JB      km_reset
        JB      km_wait_char
        JB      km_read_char
        JB      km_char_return
        JB      km_set_expand
        JB      km_get_expand
        JB      km_exp_buffer
        JB      km_wait_key
        JB      km_read_key
        JB      km_test_key
        JB      km_get_state
        JB      km_get_joystick
        JB      km_set_translate
        JB      km_get_translate
        JB      km_set_shift
        JB      km_get_shift
        JB      km_set_control
        JB      km_get_control
        JB      km_set_repeat
        JB      km_get_repeat
        JB      km_set_delay
        JB      km_get_delay
        JB      km_arm_break
        JB      km_disarm_break
        JB      km_break_event
        JBAT    $bb4e, txt_initialise
        JB      txt_reset
        JB      txt_vdu_enable
        JB      txt_vdu_disable
        JB      txt_output
        JB      txt_wr_char
        JB      txt_rd_char
        JB      txt_set_graphic
        JB      txt_win_enable
        JB      txt_get_window
        JB      txt_clear_window
        JB      txt_set_column
        JB      txt_set_row
        JB      txt_set_cursor
        JB      txt_get_cursor
        JB      txt_cur_enable
        JB      txt_cur_disable
        JB      txt_cur_on
        JB      txt_cur_off
        JB      txt_validate
        JB      txt_place_cursor
        JB      txt_remove_cursor
        JB      txt_set_pen
        JB      txt_get_pen
        JB      txt_set_paper
        JB      txt_get_paper
        JB      txt_inverse
        JB      txt_set_back
        JB      txt_get_back
        JB      txt_matrix
        JB      txt_set_matrix
        JB      txt_set_m_table
        JB      txt_get_m_table
        JB      txt_get_controls
        JB      txt_str_select
        JB      txt_swap_streams
        JBAT    $bbba, gra_initialise
        JB      gra_reset
        JB      gra_move_absolute
        JB      gra_move_relative
        JB      gra_ask_cursor
        JB      gra_set_origin
        JB      gra_get_origin
        JB      gra_win_width
        JB      gra_win_height
        JB      gra_get_w_width
        JB      gra_get_w_height
        JB      gra_clear_window
        JB      gra_set_pen
        JB      gra_get_pen
        JB      gra_set_paper
        JB      gra_get_paper
        JB      gra_plot_absolute
        JB      gra_plot_relative
        JB      gra_test_absolute
        JB      gra_test_relative
        JB      gra_line_absolute
        JB      gra_line_relative
        JB      gra_wr_char
        JBAT    $bbff, scr_initialise
        JB      scr_reset
        JB      scr_set_offset
        JB      scr_set_base
        JB      scr_get_location
        JB      scr_set_mode
        JB      scr_get_mode
        JB      scr_clear
        JB      scr_char_limits
        JB      scr_char_position
        JB      scr_dot_position
        JB      scr_next_byte
        JB      scr_prev_byte
        JB      scr_next_line
        JB      scr_prev_line
        JB      scr_ink_encode
        JB      scr_ink_decode
        JB      scr_set_ink
        JB      scr_get_ink
        JB      scr_set_border
        JB      scr_get_border
        JB      scr_set_flashing
        JB      scr_get_flashing
        JB      scr_fill_box
        JB      scr_flood_box
        JB      scr_char_invert
        JB      scr_hw_roll
        JB      scr_sw_roll
        JB      scr_unpack
        JB      scr_repack
        JB      scr_access
        JB      scr_pixels
        JB      scr_horizontal
        JB      scr_vertical
        JBAT    $bc65, cas_initialise
        JB      cas_set_speed
        JB      cas_noisy
        JB      cas_start_motor
        JB      cas_stop_motor
        JB      cas_restore_motor
        JB      cas_in_open
        JB      cas_in_close
        JB      cas_in_abandon
        JB      cas_in_char
        JB      cas_in_direct
        JB      cas_return
        JB      cas_test_eof
        JB      cas_out_open
        JB      cas_out_close
        JB      cas_out_abandon
        JB      cas_out_char
        JB      cas_out_direct
        JB      cas_catalog
        JB      cas_write
        JB      cas_read
        JB      cas_check
        JBAT    $bca7, sound_reset
        JB      sound_queue
        JB      sound_check
        JB      sound_arm_event
        JB      sound_release
        JB      sound_hold
        JB      sound_continue
        JB      sound_ampl_envelope
        JB      sound_tone_envelope
        JB      sound_a_address
        JB      sound_t_address
        JBAT    $bcc8, kl_choke_off
        JB      kl_rom_walk
        JB      kl_init_back
        JB      kl_log_ext
        JB      kl_find_command
        JB      kl_new_frame_fly
        JB      kl_add_frame_fly
        JB      kl_del_frame_fly
        JB      kl_new_fast_ticker
        JB      kl_add_fast_ticker
        JB      kl_del_fast_ticker
        JB      kl_add_ticker
        JB      kl_del_ticker
        JB      kl_init_event
        JB      kl_event
        JB      kl_sync_reset
        JB      kl_del_synchronous
        JB      kl_next_sync
        JB      ev_call
        JB      kl_done_sync
        JB      kl_event_disable
        JB      kl_event_enable
        JB      kl_disarm_event
        JB      kl_time_please
        JB      kl_time_set
        JBAT    $bd13, mc_boot_program
        JB      mc_start_program
        JB      mc_wait_flyback
        JB      mc_set_mode
        JB      mc_screen_offset
        JB      mc_clear_inks
        JB      mc_set_inks
        JB      mc_reset_printer
        JB      mc_print_char
        JB      mc_busy_printer
        JB      mc_send_printer
        JB      mc_sound_register
        JBAT    $bd37, jump_restore
        JBAT    $bd3a, km_set_locks
        JB      km_flush
        JB      txt_ask_state
        JB      gra_default
        JB      gra_set_back
        JB      gra_set_first
        JB      gra_set_line_mask
        JB      gra_from_user
        JB      gra_fill
        JB      scr_set_position
        JB      mc_print_translation
        JB      kl_bank_switch
        JBAT    $bd5e, text_input
        assert  JB_N * 3 + JB_BASE == $bd61
JB_COUNT        equ     JB_N
JB_N = 0
        JB      real_copy               ;&BD61 the maths: RST 5 (FIRM JUMP) with the address
        JB      integer_to_real
        JB      binary_to_real
        JB      real_to_integer
        JB      real_to_binary
        JB      real_fix
        JB      real_int
        JB      real_prepare_decimal
        JB      real_10a
        JB      real_addition
        JB      real_rnd
        JB      real_reverse_sub
        JB      real_multiplication
        JB      real_division
        JB      real_rnd0
        JB      real_comparison
        JB      real_unary_minus
        JB      real_signum
        JB      set_angle_mode
        JB      real_pi
        JB      real_sqr
        JB      real_power
        JB      real_log
        JB      real_log10
        JB      real_exp
        JB      real_sine
        JB      real_cosine
        JB      real_tangent
        JB      real_arctangent
        JB      real_5byte
        JB      real_init_random
        JB      real_randomize
        JB      m_none
        JB      m_none
        JB      m_none
        JB      m_none
        assert  JB_N * 3 + $bd61 == $bdcd
JBM_COUNT       equ     JB_N
JB_N = 0
        JB      txt_draw_cursor         ;&BDCD the indirections
        JB      txt_undraw_cursor
        JB      txt_write_char
        JB      txt_unwrite
        JB      txt_out_action
        JB      gra_plot
        JB      gra_test
        JB      gra_line
        JB      scr_read
        JB      scr_write
        JB      scr_mode_clear
        JB      km_test_break
        JB      mc_wait_printer
        JB      km_scan_keys
IND_COUNT       equ     JB_N
