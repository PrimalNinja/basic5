;; made by tools/v5far.js (do not edit): routines in the other ROMs, called through the gate

break_now:              call    FAR_TO_A
        defw    ROMA.break_now
comma:                  call    FAR_TO_A
        defw    ROMA.comma
end_or_error:           call    FAR_TO_A
        defw    ROMA.end_or_error
error:                  call    FAR_TO_A
        defw    ROMA.error
eval_str:               call    FAR_TO_A
        defw    ROMA.eval_str
file_error:             call    FAR_TO_B
        defw    ROMB.file_error
improper:               call    FAR_TO_A
        defw    ROMA.improper
nextc:                  call    FAR_TO_A
        defw    ROMA.nextc
out_newline:            call    FAR_TO_A
        defw    ROMA.out_newline
out_str:                call    FAR_TO_A
        defw    ROMA.out_str
sel_back:               call    FAR_TO_A
        defw    ROMA.sel_back
skipsp:                 call    FAR_TO_A
        defw    ROMA.skipsp
str_too_long:           call    FAR_TO_A
        defw    ROMA.str_too_long
