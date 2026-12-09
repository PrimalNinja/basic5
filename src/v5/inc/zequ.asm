;; zequ.asm - the ZOSCII code's numbers, for ROM D's part (d/zcore.asm) and the BASIC5X.ZOSCII ROM's (z/).
;; © 2026 Cyborg Unicorn Pty Ltd

M_NOPI          equ     0
M_NOANS         equ     1
M_NOM4          equ     2
M_NET           equ     3
M_LOST          equ     4
M_KIND          equ     5
M_ADDR          equ     6
M_QUEUE         equ     7
M_MQ            equ     8
M_EMPTY         equ     9

NET_PORT        equ     6128
M4_DATA         equ     $fe00
M4_ACK          equ     $fc00

