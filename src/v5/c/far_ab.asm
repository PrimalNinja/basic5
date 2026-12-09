;; made by tools/v5far.js (do not edit): routines in the other ROMs, called through the gate

assign:                 call    FAR_TO_A
        defw    ROMA.assign
boot_msg:               call    FAR_TO_A
        defw    ROMA.boot_msg
cmd_cont:               call    FAR_TO_A
        defw    ROMA.cmd_cont
cmd_load:               call    FAR_TO_B
        defw    ROMB.cmd_load
cmd_new_all:            call    FAR_TO_B
        defw    ROMB.cmd_new_all
cmd_run:                call    FAR_TO_A
        defw    ROMA.cmd_run
detok_line:             call    FAR_TO_B
        defw    ROMB.detok_line
detok_text:             call    FAR_TO_B
        defw    ROMB.detok_text
detokenise_line_number: call    FAR_TO_B
        defw    ROMB.detokenise_line_number
ds_blk_addr:            call    FAR_TO_A
        defw    ROMA.ds_blk_addr
ds_find:                call    FAR_TO_A
        defw    ROMA.ds_find
ds_find_or_fail:        call    FAR_TO_A
        defw    ROMA.ds_find_or_fail
ds_free_chain:          call    FAR_TO_A
        defw    ROMA.ds_free_chain
ds_need:                call    FAR_TO_A
        defw    ROMA.ds_need
ds_new_entry:           call    FAR_TO_A
        defw    ROMA.ds_new_entry
ds_not_there:           call    FAR_TO_A
        defw    ROMA.ds_not_there
ds_write_start_s:       call    FAR_TO_A
        defw    ROMA.ds_write_start_s
end_or_error:           call    FAR_TO_A
        defw    ROMA.end_or_error
error:                  call    FAR_TO_A
        defw    ROMA.error
eval_byte:              call    FAR_TO_A
        defw    ROMA.eval_byte
eval_str:               call    FAR_TO_A
        defw    ROMA.eval_str
fac_set_int:            call    FAR_TO_A
        defw    ROMA.fac_set_int
find_line:              call    FAR_TO_A
        defw    ROMA.find_line
get_var_ref:            call    FAR_TO_A
        defw    ROMA.get_var_ref
gfx_set:                call    FAR_TO_A
        defw    ROMA.gfx_set
gfx_stop:               call    FAR_TO_A
        defw    ROMA.gfx_stop
improper:               call    FAR_TO_A
        defw    ROMA.improper
line_next:              call    FAR_TO_A
        defw    ROMA.line_next
line_number_at:         call    FAR_TO_A
        defw    ROMA.line_number_at
list_escape:            call    FAR_TO_B
        defw    ROMB.list_escape
m4_time:                call    FAR_TO_D
        defw    ROMD.m4_time
mem_full:               call    FAR_TO_A
        defw    ROMA.mem_full
new_str:                call    FAR_TO_A
        defw    ROMA.new_str
nextc:                  call    FAR_TO_A
        defw    ROMA.nextc
out_char:               call    FAR_TO_A
        defw    ROMA.out_char
out_newline:            call    FAR_TO_A
        defw    ROMA.out_newline
out_space:              call    FAR_TO_A
        defw    ROMA.out_space
out_spaces:             call    FAR_TO_A
        defw    ROMA.out_spaces
out_str:                call    FAR_TO_A
        defw    ROMA.out_str
out_uint:               call    FAR_TO_A
        defw    ROMA.out_uint
pi_there:               call    FAR_TO_D
        defw    ROMD.pi_there
pi_time:                call    FAR_TO_D
        defw    ROMD.pi_time
prog_first:             call    FAR_TO_A
        defw    ROMA.prog_first
program_line:           call    FAR_TO_B
        defw    ROMB.program_line
rd_format:              call    FAR_TO_A
        defw    ROMA.rd_format
rd_page_cfg:            call    FAR_TO_A
        defw    ROMA.rd_page_cfg
rd_probe:               call    FAR_TO_A
        defw    ROMA.rd_probe
rd_s_page:              call    FAR_TO_A
        defw    ROMA.rd_s_page
rd_sel:                 call    FAR_TO_A
        defw    ROMA.rd_sel
repl:                   call    FAR_TO_A
        defw    ROMA.repl
romd_probe:             call    FAR_TO_A
        defw    ROMA.romd_probe
run_reset:              call    FAR_TO_A
        defw    ROMA.run_reset
sel_back:               call    FAR_TO_A
        defw    ROMA.sel_back
sel_blk:                call    FAR_TO_A
        defw    ROMA.sel_blk
skip_item:              call    FAR_TO_A
        defw    ROMA.skip_item
skipsp:                 call    FAR_TO_A
        defw    ROMA.skipsp
snd_swap_in:            call    FAR_TO_D
        defw    ROMD.snd_swap_in
snd_swap_out:           call    FAR_TO_D
        defw    ROMD.snd_swap_out
symbol_after_de:        call    FAR_TO_B
        defw    ROMB.symbol_after_de
syntax_error:           call    FAR_TO_A
        defw    ROMA.syntax_error
tokenise_line:          call    FAR_TO_B
        defw    ROMB.tokenise_line
tokenise_text:          call    FAR_TO_B
        defw    ROMB.tokenise_text
type_mismatch:          call    FAR_TO_A
        defw    ROMA.type_mismatch
upper_case:             call    FAR_TO_A
        defw    ROMA.upper_case
vdp_close_if:           call    FAR_TO_B
        defw    ROMB.vdp_close_if
win_lo:                 call    FAR_TO_A
        defw    ROMA.win_lo
