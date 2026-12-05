;; fixed_buf.asm - an entry at a fixed address, for disc ROMs written for BASIC 1.1.
;; UniDOS far-calls &F763 in the BASIC ROM before it borrows memory below HIMEM. Placed by v5.asm.

bas_freebuffer:                         ;&F763: A = &FE (the input file) or &FD (the output file)
        ;BASIC5's file buffers are fixed (they're never taken from below HIMEM), so there's no
        ;memory to give back. The caller has abandoned the file, so BASIC forgets it was open.
        push    hl
        ld      hl,file_in_open
        cp      $fe
        jr      z,_freebuf
        inc     hl                      ;file_out_open
        cp      $fd
        jr      nz,_freebuf_done
_freebuf:
        ld      (hl),0
_freebuf_done:
        pop     hl
        ret
