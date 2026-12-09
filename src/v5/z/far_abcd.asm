;; made by tools/v5far.js (do not edit): routines in the other ROMs, called through the gate

break_now:              call    FAR_TO_A
        defw    ROMA.break_now
comma:                  call    FAR_TO_A
        defw    ROMA.comma
end_or_error:           call    FAR_TO_A
        defw    ROMA.end_or_error
eval_byte:              call    FAR_TO_A
        defw    ROMA.eval_byte
eval_str:               call    FAR_TO_A
        defw    ROMA.eval_str
f_fail:                 call    FAR_TO_D
        defw    ROMD.f_fail
f_open_in:              call    FAR_TO_D
        defw    ROMD.f_open_in
improper:               call    FAR_TO_A
        defw    ROMA.improper
m4_cmd:                 call    FAR_TO_D
        defw    ROMD.m4_cmd
m4_r1:                  call    FAR_TO_D
        defw    ROMD.m4_r1
m4_rd:                  call    FAR_TO_D
        defw    ROMD.m4_rd
m4_resp:                call    FAR_TO_D
        defw    ROMD.m4_resp
net_begin:              call    FAR_TO_D
        defw    ROMD.net_begin
net_close:              call    FAR_TO_D
        defw    ROMD.net_close
net_fail:               call    FAR_TO_D
        defw    ROMD.net_fail
net_lost:               call    FAR_TO_D
        defw    ROMD.net_lost
net_socket:             call    FAR_TO_D
        defw    ROMD.net_socket
nextc:                  call    FAR_TO_A
        defw    ROMA.nextc
out_newline:            call    FAR_TO_A
        defw    ROMA.out_newline
out_str:                call    FAR_TO_A
        defw    ROMA.out_str
pi_ask:                 call    FAR_TO_D
        defw    ROMD.pi_ask
pi_begin:               call    FAR_TO_D
        defw    ROMD.pi_begin
pi_end:                 call    FAR_TO_D
        defw    ROMD.pi_end
pi_line:                call    FAR_TO_D
        defw    ROMD.pi_line
pi_send:                call    FAR_TO_D
        defw    ROMD.pi_send
sel_back:               call    FAR_TO_A
        defw    ROMA.sel_back
skipsp:                 call    FAR_TO_A
        defw    ROMA.skipsp
sock_cmd:               call    FAR_TO_D
        defw    ROMD.sock_cmd
str_too_long:           call    FAR_TO_A
        defw    ROMA.str_too_long
z_cleanup:              call    FAR_TO_D
        defw    ROMD.z_cleanup
z_enter:                call    FAR_TO_D
        defw    ROMD.z_enter
z_error:                call    FAR_TO_D
        defw    ROMD.z_error
z_error_hl:             call    FAR_TO_D
        defw    ROMD.z_error_hl
z_ferr:                 call    FAR_TO_D
        defw    ROMD.z_ferr
z_files_free:           call    FAR_TO_D
        defw    ROMD.z_files_free

;this build's mark: every address above added up
ZSTAMP  equ     (ROMA.break_now + ROMA.comma + ROMA.end_or_error + ROMA.eval_byte + ROMA.eval_str + ROMD.f_fail + ROMD.f_open_in + ROMA.improper + ROMD.m4_cmd + ROMD.m4_r1 + ROMD.m4_rd + ROMD.m4_resp + ROMD.net_begin + ROMD.net_close + ROMD.net_fail + ROMD.net_lost + ROMD.net_socket + ROMA.nextc + ROMA.out_newline + ROMA.out_str + ROMD.pi_ask + ROMD.pi_begin + ROMD.pi_end + ROMD.pi_line + ROMD.pi_send + ROMA.sel_back + ROMA.skipsp + ROMD.sock_cmd + ROMA.str_too_long + ROMD.z_cleanup + ROMD.z_enter + ROMD.z_error + ROMD.z_error_hl + ROMD.z_ferr + ROMD.z_files_free) & $ffff
