;; made by tools/v5far.js (do not edit): routines in the other ROMs, called through the gate

arm_break:              call    FAR_TO_A
        defw    ROMA.arm_break
assign:                 call    FAR_TO_A
        defw    ROMA.assign
break_now:              call    FAR_TO_A
        defw    ROMA.break_now
comma:                  call    FAR_TO_A
        defw    ROMA.comma
do_events:              call    FAR_TO_A
        defw    ROMA.do_events
ds_alloc:               call    FAR_TO_A
        defw    ROMA.ds_alloc
ds_blk_addr:            call    FAR_TO_A
        defw    ROMA.ds_blk_addr
ds_fat:                 call    FAR_TO_A
        defw    ROMA.ds_fat
ds_find:                call    FAR_TO_A
        defw    ROMA.ds_find
ds_find_or_fail:        call    FAR_TO_A
        defw    ROMA.ds_find_or_fail
ds_free_chain:          call    FAR_TO_A
        defw    ROMA.ds_free_chain
ds_get:                 call    FAR_TO_A
        defw    ROMA.ds_get
ds_need:                call    FAR_TO_A
        defw    ROMA.ds_need
ds_new_entry:           call    FAR_TO_A
        defw    ROMA.ds_new_entry
ds_not_there:           call    FAR_TO_A
        defw    ROMA.ds_not_there
ds_put:                 call    FAR_TO_A
        defw    ROMA.ds_put
ds_read_start:          call    FAR_TO_A
        defw    ROMA.ds_read_start
ds_tag:                 call    FAR_TO_A
        defw    ROMA.ds_tag
ds_write_start:         call    FAR_TO_A
        defw    ROMA.ds_write_start
end_or_error:           call    FAR_TO_A
        defw    ROMA.end_or_error
error:                  call    FAR_TO_A
        defw    ROMA.error
eval:                   call    FAR_TO_A
        defw    ROMA.eval
eval_int:               call    FAR_TO_A
        defw    ROMA.eval_int
eval_str:               call    FAR_TO_A
        defw    ROMA.eval_str
fac_set_int:            call    FAR_TO_A
        defw    ROMA.fac_set_int
fac_to_int:             call    FAR_TO_A
        defw    ROMA.fac_to_int
file_error:             call    FAR_TO_B
        defw    ROMB.file_error
get_var_ref:            call    FAR_TO_A
        defw    ROMA.get_var_ref
improper:               call    FAR_TO_A
        defw    ROMA.improper
new_str:                call    FAR_TO_A
        defw    ROMA.new_str
nextc:                  call    FAR_TO_A
        defw    ROMA.nextc
out_newline:            call    FAR_TO_A
        defw    ROMA.out_newline
out_str:                call    FAR_TO_A
        defw    ROMA.out_str
rd_sel:                 call    FAR_TO_A
        defw    ROMA.rd_sel
sel_back:               call    FAR_TO_A
        defw    ROMA.sel_back
sel_main:               call    FAR_TO_A
        defw    ROMA.sel_main
skipsp:                 call    FAR_TO_A
        defw    ROMA.skipsp
str_alloc:              call    FAR_TO_A
        defw    ROMA.str_alloc
str_too_long:           call    FAR_TO_A
        defw    ROMA.str_too_long
syntax_error:           call    FAR_TO_A
        defw    ROMA.syntax_error
vdp_close_if:           call    FAR_TO_B
        defw    ROMB.vdp_close_if
