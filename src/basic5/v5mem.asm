;; v5mem.asm - BASIC5's memory layout (phase 2): the program is kept in the second 64K
;; (expansion RAM blocks 4-7, seen one 16K block at a time through &4000-&7FFF with RAM
;; configs &C4-&C7), and main RAM (config &C0) holds everything else.
;;
;; A program address is "flat": the address in the second 64K (block = top two bits). The
;; program starts at flat PBASE (a 0 byte; the first line at PBASE+1), so a program address is
;; never below PBASE. RAM below PBASE holds the line buffers, so the interpreter can tell
;; the two kinds of pointer apart by value: below PBASE it points into RAM (a line buffer, or
;; the direct-mode line at &0040), PBASE and up it is a program address.
;;
;; Running a line: the line is copied into the line buffer (LBUF) and executed from there.
;; Scans that cross lines (FOR looking for NEXT, WHILE for WEND, READ for DATA, a DEF FN
;; body) use the scan buffer (SBUF), so the line being executed stays where it is.
;; Variables, arrays and strings start at VARBASE in main RAM and go up to HIMEM.

PBASE           equ     $0500           ; the first program address (flat); also the first RAM byte for variables
VARBASE         equ     PBASE

LBMAX           equ     320             ; the longest line a buffer holds
LBUF            equ     $0171           ; the line buffer (LBUF-1 is kept 0: "the byte before the line")
SBUF            equ     LBUF + LBMAX + 1 ; the scan buffer (SBUF-1 is kept 0 too)
BOUNCE          equ     SBUF + LBMAX    ; 128 bytes for copying inside the second 64K
BOUNCE_LEN      equ     128
V5VARS          equ     BOUNCE + BOUNCE_LEN
lb_line         equ     V5VARS + 0      ; flat address of the line in LBUF (its length bytes), 0 = none
lb_len          equ     V5VARS + 2      ; its length
sb_line         equ     V5VARS + 4      ; the same for SBUF
sb_len          equ     V5VARS + 6
mv_src          equ     V5VARS + 8      ; bank_move's work
mv_dst          equ     V5VARS + 10
mv_rem          equ     V5VARS + 12
V5VARS_END      equ     V5VARS + 16

        assert  V5VARS_END <= PBASE
