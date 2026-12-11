;; made by tools/v5far.js (do not edit): routines in the other ROMs, called through the gate

arg_to_fac:             call    FAR_TO_A
        defw    ROMA.arg_to_fac
assign:                 call    FAR_TO_A
        defw    ROMA.assign
break_check:            call    FAR_TO_A
        defw    ROMA.break_check
break_now:              call    FAR_TO_A
        defw    ROMA.break_now
cat_help:               call    FAR_TO_D
        defw    ROMD.cat_help
clear_vars:             call    FAR_TO_A
        defw    ROMA.clear_vars
data_is_cmd:            call    FAR_TO_A
        defw    ROMA.data_is_cmd
drop_vtop:              call    FAR_TO_A
        defw    ROMA.drop_vtop
err_fill:               call    FAR_TO_D
        defw    ROMD.err_fill
error:                  call    FAR_TO_A
        defw    ROMA.error
eval:                   call    FAR_TO_A
        defw    ROMA.eval
eval_byte:              call    FAR_TO_A
        defw    ROMA.eval_byte
eval_int:               call    FAR_TO_A
        defw    ROMA.eval_int
eval_int16:             call    FAR_TO_A
        defw    ROMA.eval_int16
eval_num:               call    FAR_TO_A
        defw    ROMA.eval_num
eval_str:               call    FAR_TO_A
        defw    ROMA.eval_str
eval_stream_needed:     call    FAR_TO_A
        defw    ROMA.eval_stream_needed
exec_goto:              call    FAR_TO_A
        defw    ROMA.exec_goto
ext_cmd:                call    FAR_TO_D
        defw    ROMD.ext_cmd
fac_byte:               call    FAR_TO_A
        defw    ROMA.fac_byte
fac_negate:             call    FAR_TO_A
        defw    ROMA.fac_negate
fac_set_int:            call    FAR_TO_A
        defw    ROMA.fac_set_int
fac_to_int16:           call    FAR_TO_A
        defw    ROMA.fac_to_int16
fac_to_real:            call    FAR_TO_A
        defw    ROMA.fac_to_real
fac_to_text:            call    FAR_TO_A
        defw    ROMA.fac_to_text
fac_whole:              call    FAR_TO_A
        defw    ROMA.fac_whole
find_array:             call    FAR_TO_A
        defw    ROMA.find_array
find_line_or_error:     call    FAR_TO_A
        defw    ROMA.find_line_or_error
fresh_line:             call    FAR_TO_A
        defw    ROMA.fresh_line
garbage_collect:        call    FAR_TO_A
        defw    ROMA.garbage_collect
gc_roots:               call    FAR_TO_A
        defw    ROMA.gc_roots
get_subscripts:         call    FAR_TO_A
        defw    ROMA.get_subscripts
get_var_ref:            call    FAR_TO_A
        defw    ROMA.get_var_ref
gfx_stop:               call    FAR_TO_A
        defw    ROMA.gfx_stop
graphics_start:         call    FAR_TO_A
        defw    ROMA.graphics_start
graphics_stop:          call    FAR_TO_A
        defw    ROMA.graphics_stop
graphics_swap:          call    FAR_TO_A
        defw    ROMA.graphics_swap
graphics_using:         call    FAR_TO_A
        defw    ROMA.graphics_using
gt_romd:                call    FAR_TO_A
        defw    ROMA.gt_romd
gu_layout:              call    FAR_TO_A
        defw    ROMA.gu_layout
gui_graphics:           call    FAR_TO_D
        defw    ROMD.gui_graphics
gui_leave:              call    FAR_TO_D
        defw    ROMD.gui_leave
gui_mode:               call    FAR_TO_D
        defw    ROMD.gui_mode
gui_window:             call    FAR_TO_D
        defw    ROMD.gui_window
hist_input:             call    FAR_TO_C
        defw    ROMC.hist_input
improper:               call    FAR_TO_A
        defw    ROMA.improper
int_to_real:            call    FAR_TO_A
        defw    ROMA.int_to_real
key_cmd:                call    FAR_TO_D
        defw    ROMD.key_cmd
line_ref_num:           call    FAR_TO_A
        defw    ROMA.line_ref_num
line_ref_to_pos:        call    FAR_TO_A
        defw    ROMA.line_ref_to_pos
make_array:             call    FAR_TO_A
        defw    ROMA.make_array
match_word:             call    FAR_TO_A
        defw    ROMA.match_word
mem_clear:              call    FAR_TO_C
        defw    ROMC.mem_clear
mem_copy:               call    FAR_TO_C
        defw    ROMC.mem_copy
mem_full:               call    FAR_TO_A
        defw    ROMA.mem_full
mem_new:                call    FAR_TO_C
        defw    ROMC.mem_new
mem_save:               call    FAR_TO_C
        defw    ROMC.mem_save
mem_show:               call    FAR_TO_C
        defw    ROMC.mem_show
mem_swap:               call    FAR_TO_C
        defw    ROMC.mem_swap
mem_using:              call    FAR_TO_C
        defw    ROMC.mem_using
name_length:            call    FAR_TO_A
        defw    ROMA.name_length
need_number:            call    FAR_TO_A
        defw    ROMA.need_number
need_string:            call    FAR_TO_A
        defw    ROMA.need_string
new_str:                call    FAR_TO_A
        defw    ROMA.new_str
opt_stream:             call    FAR_TO_A
        defw    ROMA.opt_stream
out_bytes:              call    FAR_TO_A
        defw    ROMA.out_bytes
out_char_a:             call    FAR_TO_A
        defw    ROMA.out_char_a
out_newline:            call    FAR_TO_A
        defw    ROMA.out_newline
out_space:              call    FAR_TO_A
        defw    ROMA.out_space
out_spaces:             call    FAR_TO_A
        defw    ROMA.out_spaces
out_uint:               call    FAR_TO_A
        defw    ROMA.out_uint
parse_amp:              call    FAR_TO_A
        defw    ROMA.parse_amp
parse_number:           call    FAR_TO_A
        defw    ROMA.parse_number
pop_arg:                call    FAR_TO_A
        defw    ROMA.pop_arg
print_stream:           call    FAR_TO_A
        defw    ROMA.print_stream
push_fac:               call    FAR_TO_A
        defw    ROMA.push_fac
rd_probe:               call    FAR_TO_A
        defw    ROMA.rd_probe
real_digits:            call    FAR_TO_A
        defw    ROMA.real_digits
ref_restore:            call    FAR_TO_A
        defw    ROMA.ref_restore
ref_save:               call    FAR_TO_A
        defw    ROMA.ref_save
repl:                   call    FAR_TO_A
        defw    ROMA.repl
repl_edit_line:         call    FAR_TO_A
        defw    ROMA.repl_edit_line
repl_quiet:             call    FAR_TO_A
        defw    ROMA.repl_quiet
reset_stacks:           call    FAR_TO_A
        defw    ROMA.reset_stacks
romd_probe:             call    FAR_TO_A
        defw    ROMA.romd_probe
run_reset:              call    FAR_TO_A
        defw    ROMA.run_reset
run_slot:               call    FAR_TO_C
        defw    ROMC.run_slot
select_stream_0:        call    FAR_TO_A
        defw    ROMA.select_stream_0
set_out_stream:         call    FAR_TO_A
        defw    ROMA.set_out_stream
skip_name:              call    FAR_TO_A
        defw    ROMA.skip_name
slot_probe:             call    FAR_TO_C
        defw    ROMC.slot_probe
slot_rec:               call    FAR_TO_C
        defw    ROMC.slot_rec
string_literal:         call    FAR_TO_A
        defw    ROMA.string_literal
syntax_error:           call    FAR_TO_A
        defw    ROMA.syntax_error
tool_cmd:               call    FAR_TO_C
        defw    ROMC.tool_cmd
txt_end:                call    FAR_TO_A
        defw    ROMA.txt_end
txt_stream:             call    FAR_TO_A
        defw    ROMA.txt_stream
type_mismatch:          call    FAR_TO_A
        defw    ROMA.type_mismatch
var_type_of:            call    FAR_TO_A
        defw    ROMA.var_type_of
vdp_close:              call    FAR_TO_C
        defw    ROMC.vdp_close
vdp_open:               call    FAR_TO_C
        defw    ROMC.vdp_open
vdp_run:                call    FAR_TO_C
        defw    ROMC.vdp_run
vtop:                   call    FAR_TO_A
        defw    ROMA.vtop
zero_caches:            call    FAR_TO_A
        defw    ROMA.zero_caches
