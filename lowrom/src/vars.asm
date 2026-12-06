;; vars.asm - the firmware's RAM variables (&B100 up; cleared at boot).

        org     $b100
FW_VARS:
;the kernel
fc_name         ds      2
int_phase       ds      1
;events
ff_head         ds      2
fast_head       ds      2
tick_head       ds      2
sync_head       ds      2
async_head      ds      2
sync_cur        ds      1
sync_floor      ds      1
ev_off          ds      1
;&B118-&B1EC is the 6128's cassette area: left alone. UniDOS and its DOS nodes use it as
;work space (&B13B, &B180) and read the file headers there (&B11A-); the tape's when it's written.
        assert  $ <= $b118
                ds      $b1ed - $
;the machine
prn_table       ds      2
ink_vec         ds      17              ;the inks' first colours (the hardware's numbers: the
                ds      17              ;border, 0-15), then their second colours
;the screen
scr_mode        ds      1
scr_base        ds      1
scr_offset      ds      2
scr_acc         ds      1
flash_per       ds      2
flash_cnt       ds      1
flash_ph        ds      1
inks_new        ds      1
scr_ff_block    ds      9
pl_ink          ds      1
hv_dir          ds      1
sbx_ink         ds      1
roll_dir        ds      1
roll_l          ds      2
roll_r          ds      2
rp_ink          ds      1
exp_buf         ds      4
;the text VDU
cur_str         ds      1
cur_drawn       ds      1
ts_state:                               ;the current stream (STR_SIZE bytes)
ts_left         ds      1
ts_top          ds      1
ts_right        ds      1
ts_bottom       ds      1
ts_col          ds      1
ts_row          ds      1
ts_roll         ds      1
ts_pen          ds      1
ts_paper        ds      1
ts_penenc       ds      1
ts_paperenc     ds      1
ts_flags        ds      1
STR_SIZE        equ     $ - ts_state
str_tab         ds      8 * STR_SIZE
ctl_table       ds      96
ctl_code        ds      1
ctl_need        ds      1
ctl_ptr         ds      2
ctl_buf         ds      10
mtab_on         ds      1
mtab_first      ds      1
mtab_addr       ds      2
rd_buf          ds      8
;the editor
ed_buf          ds      2
ed_len          ds      1
ed_pos          ds      1
ed_ovr          ds      1
ed_flags        ds      1
ed_scol         ds      1
ed_srow         ds      1
ed_roll         ds      1
cp_on           ds      1
cp_drawn        ds      1
cp_col          ds      1
cp_row          ds      1
;keys
key_old         ds      10
key_new         ds      10
km_mods         ds      1
kb_head         ds      1
kb_tail         ds      1
kb_buf          ds      2 * KB_SIZE
km_ret          ds      1
rep_key         ds      1
rep_cnt         ds      1
km_delay        ds      1
km_speed        ds      1
km_caps         ds      1
km_shlock       ds      1
km_repeat       ds      10
km_tab_n        ds      80
km_tab_s        ds      80
km_tab_c        ds      80
brk_armed       ds      1
brk_ev          ds      7
exp_ptr         ds      2
exp_size        ds      2
exp_left        ds      1
exp_at          ds      2
kse_len         ds      1
kse_old         ds      1
kse_src         ds      2
kse_at          ds      2
kse_end         ds      2
km_exp_def      ds      EXP_DEF_SIZE
;graphics
gra_pen         ds      1
gra_paper       ds      1
gra_penenc      ds      1
gra_paperenc    ds      1
gra_ox          ds      2
gra_oy          ds      2
gra_x           ds      2
gra_y           ds      2
gra_wl          ds      2
gra_wr          ds      2
gra_wt          ds      2
gra_wb          ds      2
gra_mask        ds      1
gra_first       ds      1
gra_back        ds      1
gc_y            ds      2
jr_prev         ds      2               ;(jump restore's last address)
gc_acc          ds      1
ln_x            ds      2
ln_y            ds      2
ln_x2           ds      2
ln_y2           ds      2
ln_pm           ds      2               ;-> the long side's (ln_x / ln_y), the other's
ln_pn           ds      2
ln_sm           ds      1               ;the other side's step (1 / -1)
ln_a            ds      2               ;2 * the other side's length, 2 * the long side's
ln_b            ds      2
ln_n            ds      2               ;the points still to go
ln_e            ds      2
ln_plot         ds      1               ;plot this point, the last (first point off)
ln_last         ds      1
ln_clip         ds      1               ;0: the line is all in the window
gw_mat          ds      2
gw_x            ds      2
gw_y            ds      2
gw_bits         ds      1
gf_buf          ds      2
gf_sp           ds      2
gf_end          ds      2
gf_ok           ds      1
gf_xl           ds      2               ;the window's left and right (base pixels)
gf_xr           ds      2
gf_y            ds      2               ;the span's line
gf_uok          ds      1               ;the line above: in the window (&FF), in a run (1),
gf_urun         ds      1               ;its address
gf_ua           ds      2
gf_dok          ds      1               ;the line below: the same
gf_drun         ds      1
gf_da           ds      2
;sound
snd_ch          ds      3 * SND_CH_SIZE
snd_held        ds      1
snd_any         ds      1               ;not 0: a channel may have a sound queued or playing
snd_noise       ds      1
snd_mixer       ds      1
snd_rv          ds      1
snd_rvch        ds      1
snd_cur         ds      1
snd_new         ds      1               ;what a sound's "playing" starts as: 2 in the tick's own starts
snd_aenv        ds      15 * 16
snd_tenv        ds      15 * 16
;cassette
cas_speed       ds      2
cas_precomp     ds      1
cas_quiet       ds      1
cas_motor       ds      1
cas_in_open_f   ds      1
cas_out_open_f  ds      1
;maths
m_ta            ds      X_SIZE          ;the functions' three temporaries
m_tb            ds      X_SIZE
m_tc            ds      X_SIZE
m_y             ds      4               ;(multiply) the second number's mantissa
m_qr            ds      1               ;(divide) the quotient: the bit to round on, its 4 bytes
m_q             ds      4
m_sh            ds      5
m_deg           ds      1
m_seed          ds      4
;the kernel's, where the 6128's firmware has them (ROMs such as UniDOS read and write them)
        assert  $ <= $b8b4
                ds      $b8b4 - $
time            ds      4               ;&B8B4
                ds      $b8c3 - $
fc_buf          ds      16              ;&B8C3 (the 6128's command name buffer: left for ROMs' use)
rsx_head        ds      2               ;&B8D3 the commands' chain: RSX tables and background ROMs
ram_cfg         ds      1
cur_rom         ds      1               ;&B8D6 the upper ROM selected
                ds      2
fg_rom          ds      1               ;&B8D9 the foreground program's ROM
rom_iy          ds      32              ;&B8DA each background ROM's area (its IY)
                ds      6               ;&B8FA (UniDOS's)
FW_VARS_END:
        assert  rsx_head == $b8d3 && cur_rom == $b8d6 && rom_iy == $b8da
        assert  $ == HK_BASE
