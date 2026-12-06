;; ram.asm - constants: the jumpblock addresses, the RAM areas, the hardware ports.

        include "inc/JumpblockMain6128.asm"

HK_BASE         equ     $b900           ;the high kernel (code in RAM)
HK_END          equ     $bb00
HK2_BASE        equ     $b820            ;the high kernel's rest (below &B900)
JB_BASE         equ     $bb00           ;the main jumpblock
STACK_TOP       equ     $c000
FREE_LO         equ     $0040           ;the foreground program's RAM: &0040..&ABFF (&AC00-&B0FF is its workspace)
FREE_HI         equ     $abff

PORT_GA         equ     $7f             ;gate array (B)
PORT_CRTC_SEL   equ     $bc
PORT_CRTC_WR    equ     $bd
PORT_ROM        equ     $df
PORT_PRN        equ     $ef
PORT_PPI_A      equ     $f4
PORT_PPI_B      equ     $f5
PORT_PPI_C      equ     $f6
PORT_PPI_CTL    equ     $f7

GA_CFG0         equ     %10000000       ;mode/ROM command: + mode, +4 lower off, +8 upper off
