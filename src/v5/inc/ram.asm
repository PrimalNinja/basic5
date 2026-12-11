;; ram.asm - BASIC5's RAM.
;;
;; The program is in up to five 16K blocks, each seen in the window at &4000-&7FFF. BASIC5
;; numbers them 0 up, and prog_tab says which RAM block each is (its RAM config): at start-up
;; main RAM's own block 1 (&4000-&7FFF, config &C0), then blocks 4-7 (the second 64K, &C4-&C7).
;; GRAPHICS USING takes blocks away (the second screen, R:, S:) and gives them back; a block in
;; use that's taken has its 16K moved to a free one and its entry pointed there, so BASIC5's
;; numbers (and every place kept in the program) stay as they were. A line never crosses a block; a block's lines end with a 0 word (the end of the
;; program) or &FFFF (go on at the next block's start). The program runs straight from the
;; window: everything else BASIC5 uses is outside it.
;;
;; Main RAM (outside the window):
;;   &0040-&016F  TOKBUF: a typed line, tokenised (a direct command runs from here)
;;   &0170-&075F  BASIC5's own variables, the line cache, the value stack, MOVEBUF, SPILLBUF
;;   &0760-&175F  the two file buffers
;;   &1760-&3FFF  the variables, then arrays (they move up when a variable is made)
;;   &8000-HIMEM  arrays that don't fit below, then free space, then the strings (down from HIMEM)
;;   &AC00-&B0FF  the workspace (the firmware keeps this for the foreground program)
;; Where BASIC 1.1 kept a variable programs are known to look at, it is at the same address.

;;---------------------------------------------------------------- low RAM
TOKBUF          equ     $0040           ;the tokenised typed line
TOKBUF_LEN      equ     $012f
WIN_LO          equ     $4000           ;the window: a text pointer in it is program text
WIN_HI          equ     $8000
BLK_LO          equ     WIN_LO + 8      ;a block's first line: its first 8 bytes are kept for the memory
                                        ;  slots' record (c/slots.asm: in each slot's first bank's first block)
HIST_AT         equ     BLK_LO          ;block 0 (BASIC5's first) has the typed lines' history first
HIST_LEN        equ     512             ;  (c/hist.asm)
BLK0_LO         equ     BLK_LO + HIST_LEN ;  and its lines after it
LINE_MAX        equ     300             ;the longest line (its length word included)
LOWV            equ     $0170
win_blk         equ     LOWV + 0        ;the block in the window (0-4: BASIC5's numbers)
cur_blk         equ     LOWV + 1        ;the block of the line running (cur_line)
stmt_pos        equ     LOWV + 2        ;the statement running: block and address (3 bytes)
cont_pos        equ     LOWV + 5        ;where CONT goes on (block 0 and address 0: can't)
cont_lpos       equ     LOWV + 8        ;its line (the line number's address)
err_pos         equ     LOWV + 11       ;the statement that had the error
err_lpos        equ     LOWV + 14       ;its line
data_pos        equ     LOWV + 17       ;READ's place (address 0: the next DATA from the start)
on_err_pos      equ     LOWV + 20       ;ON ERROR GOTO's line (its start), address 0 = none
break_pos       equ     LOWV + 23       ;ON BREAK GOSUB's line
evt_pos         equ     LOWV + 26       ;AFTER/EVERY's lines (4 x 3)
sq_pos          equ     LOWV + 38       ;ON SQ's lines (3 x 3)
dig_buf         equ     LOWV + 47       ;a number's 9 digits (10 bytes)
var_heads       equ     dig_buf + 10    ;the variable lists: one per first letter (26 words)
fn_head         equ     var_heads + 52  ;the DEF FN list
str_new         equ     fn_head + 2     ;FAC's string is new (not a variable's): assignment can take it
vsp             equ     str_new + 1     ;the value stack's next free entry
gc_limit        equ     vsp + 2         ;the garbage collector's work
gc_cb           equ     gc_limit + 2
gc_old          equ     gc_cb + 2
gc_new          equ     gc_old + 2
sub_count       equ     gc_new + 2      ;an array's subscripts: how many, and their values (up to 8)
sub_buf         equ     sub_count + 1
sub_dims        equ     sub_buf + 16    ;a new array's counts (8 words)
var_name        equ     sub_dims + 16   ;the variable being looked up: its name in the text
var_type        equ     var_name + 2    ;its type (2, 3, 5)
var_letter      equ     var_type + 1    ;its first letter (0-25)
hi_arr_end      equ     var_letter + 1  ;the end of the arrays above &8000
blk_end         equ     hi_arr_end + 2  ;each block's terminator word's address (5 words)
arr_walk_end    equ     blk_end + 10    ;(the garbage collector's array walk)
tmp_pos         equ     arr_walk_end + 2 ;a position being built (3 bytes)
next_text       equ     tmp_pos + 3     ;NEXT's text pointer
scan_err        equ     next_text + 2   ;the error if a scan runs off the program's end
using_pos       equ     scan_err + 1    ;PRINT USING: the format's next character
us_flags        equ     using_pos + 1   ;a number field: bit 0 lead +, 1 trail +, 2 trail -, 3 **, 4 $, 5 commas, 6 ^^^^
us_int          equ     us_flags + 1    ;its places before the point
us_frac         equ     us_int + 1      ;and after
us_fill         equ     us_frac + 1
us_point        equ     us_fill + 1
us_neg          equ     us_point + 1
us_intd         equ     us_neg + 1
us_count        equ     us_intd + 1
us_expv         equ     us_count + 1
us_digits       equ     us_expv + 1     ;(20 bytes)
us_text         equ     us_digits + 20  ;(24 bytes)
in_line         equ     us_text + 24    ;INPUT: 1 = LINE INPUT
in_text         equ     in_line + 1     ;the prompt's place (for a redo)
in_vars         equ     in_text + 2     ;the variables' place
in_check        equ     in_vars + 2
in_src          equ     in_check + 1    ;the typed line's next field
in_type         equ     in_src + 2
in_cur          equ     in_type + 1
data_mode       equ     in_cur + 2      ;1: data_pos is in a DATA statement; 0: at a line's start
old_stream      equ     data_mode + 1
bar_addr        equ     old_stream + 1  ;a |command's address, ROM, and parameter count
bar_rom         equ     bar_addr + 2
bar_count       equ     bar_rom + 1
amp_kind        equ     bar_count + 1   ;the last &number: 1 = &X
tok_stmt        equ     amp_kind + 1    ;the tokeniser: a statement starts here
ins_len         equ     tok_stmt + 1    ;a line going into the program: its length, place, block
ins_pos         equ     ins_len + 2
ins_blk         equ     ins_pos + 2
ri_blk          equ     ins_blk + 1     ;raw_insert's work
ri_pos          equ     ri_blk + 1
ri_src          equ     ri_pos + 2
ri_len          equ     ri_src + 2
last_num        equ     ri_len + 2      ;the program's last line number
last_blk        equ     last_num + 2    ;its last block
code_used       equ     last_blk + 1    ;the program's bytes (4)
rn_new          equ     code_used + 4   ;RENUM
rn_old          equ     rn_new + 2
rn_step         equ     rn_old + 2
rn_want         equ     rn_step + 2
inbuf_ptr       equ     rn_want + 2     ;EDIT: out_char into INBUF
out_inbuf       equ     inbuf_ptr + 2
in_type_f       equ     out_inbuf + 1   ;the file opened: its type
load_addr_given equ     in_type_f + 1
load_addr       equ     load_addr_given + 1
chain_to        equ     load_addr + 2
save_kind       equ     chain_to + 2
save_start      equ     save_kind + 1
save_len        equ     save_start + 2
save_entry      equ     save_len + 2
gfx_text        equ     save_entry + 2
key_num         equ     gfx_text + 2
env_num         equ     key_num + 1
env_neg         equ     env_num + 1
FNAME_BUF       equ     env_neg + 1     ;a file's name (up to 20 characters)
loading         equ     FNAME_BUF + 20  ;a program is being loaded from a file
dig_out         equ     loading + 1     ;(number to text: where the next digit goes)
LOWVARS_END     equ     dig_out + 2
        assert  LOWVARS_END <= LC_DUMMY
VSTACK          equ     $0360           ;the value stack: 64 entries of 6 bytes (a type and 5 bytes)
VSTACK_END      equ     $04e0
MOVEBUF         equ     $04e0           ;for moving a line between blocks (320 bytes)
MOVEBUF_LEN     equ     320
SPILLBUF        equ     $0620           ;a line moving to the next block (320 bytes)
FILE_IN_BUF     equ     $0760           ;the file buffers (2K each) for OPENIN/LOAD and OPENOUT/SAVE
FILE_OUT_BUF    equ     $0f60
VARBASE         equ     $1760           ;the variables
VAREND          equ     $4000
HIBASE          equ     $8000           ;arrays that don't fit below VAREND go from here
LINE_CACHE      equ     $02c0           ;GOTO's line cache: 32 entries of 5 bytes (number, block, address)
;(ROM D's, while one of KEY's or DATA's network words runs: MOVEBUF, and the 8 bytes below LC_DUMMY)
ZBUF            equ     MOVEBUF         ;a request to the Pi and its answer; an M4 packet; received bytes (256)
ZCODE           equ     MOVEBUF + 256   ;the routine that reads the M4's ROM (it runs with that ROM in)...
ZMSG            equ     ZCODE           ;...and, at an error, its text (E_KEY: 39 characters and a 0)
ZV              equ     MOVEBUF + 296
z_n             equ     ZV + 0          ;characters in the request; bytes in the chunk being filled
z_sock          equ     ZV + 1          ;the M4 socket in use (0: none)
z_rom           equ     ZV + 2          ;the M4's ROM
z_si            equ     ZV + 3          ;the socket's state from the M4: status, last command, received (2), address (4)
z_ip            equ     ZV + 11         ;the other end's address (as it's written: a, b, c, d)
z_tot           equ     ZV + 15         ;bytes moved (3)
rx_pos          equ     ZV + 18         ;received bytes: the next one's place in ZBUF, and how many are left
rx_left         equ     ZV + 19
ck_left         equ     ZV + 20         ;bytes left in the chunk being read
z_t             equ     ZV + 21         ;(2)
z_kind          equ     ZV + 23         ;what's moving: 'D' data, 'K' a key, 'S' a swap's public values
        assert  z_kind + 1 <= MOVEBUF + MOVEBUF_LEN
;(more, after the M4 ROM's reader at ZCODE: an error's text goes over them - they're done with by then)
ZV3             equ     ZCODE + 26
z_port          equ     ZV3 + 0         ;the port (2)
z_qp            equ     ZV3 + 2         ;the queue's text (the expression; 0: no queue)
z_plen          equ     ZV3 + 4         ;a queue's pointer: its length (it's in FILE_OUT_BUF)
z_nlen          equ     ZV3 + 5         ;the new one's (in FILE_IN_BUF)
z_ph            equ     ZV3 + 6         ;reading an answer's headers: the state, and how far a match has got
z_ix            equ     ZV3 + 7
z_wait          equ     ZV3 + 8         ;frames left to wait for a call (2)
        assert  z_wait + 2 <= ZCODE + 40
ZV2             equ     LOWVARS_END
z_ipp           equ     ZV2 + 0         ;the address's text (the expression: evaluated again when it's wanted)
z_fnp           equ     ZV2 + 2         ;the file's
z_flag          equ     ZV2 + 4         ;bit 0: a file is open for reading, bit 1: for writing (ours);
                                        ;bit 2: the file being read has z_cnt bytes left; bit 3: the Pi's service is open
z_cnt           equ     ZV2 + 5         ;the bytes left of the file being read (3)
        assert  ZV2 + 8 <= LC_DUMMY
LC_N            equ     32
LC_DUMMY        equ     LINE_CACHE-5    ;(an entry nothing reads: line 0 searches write here)
        assert  LOWVARS_END <= LINE_CACHE

;;---------------------------------------------------------------- the workspace
WS              equ     $ac00
INBUF           equ     $ac8a           ;a typed line (256 bytes), as BASIC 1.1
INBUF_LEN       equ     256

;&AC00-&AC89
auto_on         equ     $ac00           ;AUTO: on (non-zero)
auto_line       equ     $ac01           ;the next AUTO line number
auto_step       equ     $ac03
out_stream      equ     $ac05           ;the stream PRINT goes to (0-9)
in_stream       equ     $ac06
pos8            equ     $ac07           ;the printer's column (0 = first)
pos9            equ     $ac08           ;the file's column
width8          equ     $ac09           ;WIDTH (the printer)
zone            equ     $ac0a           ;ZONE
in_handler      equ     $ac17           ;an error is being handled (RESUME expected)
trace           equ     $ac1c           ;TRON
deg_mode        equ     $ac1d           ;DEG (non-zero)
protected       equ     $ac1f           ;the program is protected (LIST not allowed)
tok_state       equ     $ac21           ;the tokeniser: line numbers come next
tok_out         equ     $ac22           ;the tokeniser's output pointer
num_buf         equ     $ac24           ;number to text (24 bytes)
NUM_BUF_LEN     equ     24
ftmp1           equ     $ac3c           ;5-byte reals for the maths
ftmp2           equ     $ac41
ftmp3           equ     $ac46
rnd_seed_set    equ     $ac64
using_ptr       equ     $ac65           ;PRINT USING's format
using_len       equ     $ac67
file_in_open    equ     $ac68
file_out_open   equ     $ac69
break_on        equ     $ac6a           ;ON BREAK: 0 STOP, 1 CONT, 2 GOSUB
events_off      equ     $ac6d           ;DI
event_pending   equ     $ac6e
gc_top          equ     $ac6f           ;garbage collection's work (6 bytes)
gc_best         equ     $ac71
gc_bestd        equ     $ac73
num_parse_e     equ     $ac75           ;number parsing's decimal exponent
num_parse_dig   equ     $ac76           ;its digit count
num_parse_flags equ     $ac77
num_parse_val   equ     $ac78           ;4 bytes
key_char        equ     $ac7f           ;INKEY$'s character
cont_from       equ     $ac80           ;CONT: 1 = run the statement at cont_ptr, 0 = go on after it
in_event        equ     $ac81           ;an event's GOSUB is running
gfx_buf         equ     $ac82           ;GRAPHICS USING 1: main RAM's block 1 (&4000-&7FFF) isn't the program's
rd_pages        equ     $ac83           ;the RAM disc's 16K pages (0: no RAM disc)
gfx_draw        equ     $ac84           ;GRAPHICS START/SWAP: the screen drawn on (&40, &C0), 0: stopped
bi_mode         equ     $ac85           ;block IF's skip: 1 = to ELSE IF/ELSE/END IF, 0 = to END IF
bi_depth        equ     $ac86           ;  the nested blocks met
rd_smask        equ     $ac87           ;the store: which of banks 1-7 are fitted (bit n: bank n)
rd_sbanks       equ     $ac88           ;  how many (they're the store's first banks; S: is their page 3)
prog_n          equ     $ac89           ;the program's blocks: how many (prog_tab)

;&AD8A-&AE6F
ERR             equ     $ad90           ;ERR (as BASIC 1.1)
DERR            equ     $ad91           ;DERR (as BASIC 1.1)
err_line_num    equ     $ad92           ;ERL's line number
def_types       equ     $ad94           ;DEFINT/DEFSTR/DEFREAL: the type of A-Z (26 bytes, to &ADAD)
sound_par       equ     $adae           ;SOUND's 9 bytes
env_par         equ     $adb7           ;ENV/ENT's 16 bytes (to &ADC6)
evt_blocks      equ     $adc8           ;AFTER/EVERY: 4 ticker+event blocks of 16 bytes (to &AE07)
cur_line        equ     $ae1d           ;the line running: address of its line number (as BASIC 1.1), 0 = direct
sq_blocks       equ     $ae2c           ;ON SQ: 3 event blocks of 7 bytes (to &AE40)
;&AE41-&AE5D: the memory slots (MEMORY USING / SWAP: c/slots.asm). Those the running slot
;keeps of its own; slot_used is carried over at a swap; the rest are the same in every slot.
slot_k          equ     $ae41           ;the slots (1, 2, 4, 8)
slot_cur        equ     $ae42           ;this one (0 up)
slot_n          equ     $ae43           ;the 64K banks each has
slot_used       equ     $ae44           ;bit n: slot n has run
;The low byte of the port a RAM bank is selected through. Past 2MB the port's high byte is &7B to
;&78: A10 is low there, where the expansion peripherals live, so the low byte decides who else
;takes the write. &FD is one nothing known answers at: an SSA-1 speech synthesizer decodes only
;A10, A4 and A0 (it would speak the byte), the disc controller A10 and A7, a Dk'tronics one A0.
BANK_LO         equ     $fd
slot_b          equ     $ae45           ;its port (&7F - its first bank / 8): its banks 0-7's
slot_base       equ     $ae46           ;its first bank (its program bank)
slot_c4         equ     $ae47           ;that bank's first page's config (&C4 + 8 x (base & 7))
slot_sp         equ     $ae48           ;the stack at its swap (2)
slot_req        equ     $ae4a           ;a hot key's slot + 1 (0: none)
slot_snd        equ     $ae4b           ;1: its sound was held at the swap
slot_act        equ     $ae4c           ;at the swap back: 1 RUN, 2 CONT
slot_to         equ     $ae4d           ;(the swap's other slot)
slot_fresh      equ     $ae4e           ;(0: it hasn't run)
ram_banks       equ     $ae4f           ;the 64K banks without a gap from bank 0 (bank 0 counted)
probe_sb        equ     $ae50           ;the store's banks as found at start-up (rd_probe)
probe_smask     equ     $ae51           ;  rd_smask
probe_sbanks    equ     $ae52           ;  rd_sbanks
AMS_MOTOR       equ     $be5f           ;the disc ROM's own note of the drive motor (AMSDOS: &FF on, 0 off)
slot_ctl9       equ     $ac10           ;CONTROL with 9 as it was (it's Escape with slots: the slot saved to itself)
slot_res        equ     $ac11           ;1: back at a save to itself (CONTROL + its own number); RUN "file",n,how's how;
                                        ;  in a hidden load's slot: the slot that asked, bit 7 if this one is new
slot_err        equ     $ac12           ;a hidden load's error (0: none)
net_dev         equ     $ac13           ;DATA READ USING: what carries the network words (0 the M4, 1 the Pi)
m3_skip         equ     $ac14           ;MODE 3: a control code's parameters still to come (bit 7: the transparent code's)
m3_flags        equ     $ac1e           ;MODE 3: the text is the firmware's to write while any of bits 0-4 is set: 0 the VDU
                                        ;  is off, 1 transparent, 2 TAG, 3 CURSOR 1, 4 a window has been set since MODE;
                                        ;  bit 5: PEN or PAPER has been used (they're asked for) (c/mode3.asm)
scl_n           equ     $ac15           ;slot_clone: the banks of the smaller of the two slots
slot_trap       equ     $ac16           ;1: a hidden load is going on here: Ready and an error go to slot_hdone
zrom_a          equ     $ae5d           ;ROM A's number, for the BASIC5X.ZOSCII ROM's calls into BASIC5 (z/zgate.asm)
data_rom        equ     $ae62           ;the BASIC5X.DATA ROM's number (the errors' words, the help), 0: none. Set by
zos_rom         equ     $ae63           ;  the BASIC5X ROMs' search (ext_magic), as is the BASIC5X.ZOSCII ROM's
ERRBUF          equ     MOVEBUF + 132   ;an error's words, a line of the help (124)
slot_ctl        equ     $ae53           ;CONTROL with the keys 1-8 as they were (8: they're Escape
                                        ;  with slots, so the line editor ends)
romc_ok         equ     $ae5b           ;1: ROM C is there (the slot after ROM B's)
boot_keep       equ     $ae5c           ;(start-up) 1: the program in the blocks is kept, not NEW
;&AE08-&AE1C: the hot keys' event blocks
slot_ff         equ     $ae08           ;the frame flyback's (9)
slot_sy         equ     $ae11           ;the synchronous event the hot key kicks (7)
HIMEM           equ     $ae5e           ;HIMEM (as BASIC 1.1)
mem_top         equ     $ae60           ;the highest byte MEMORY may set HIMEM to
prog_start      equ     $ae64           ;the program: its first address (a 0 byte; the first line after it)
prog_end        equ     $ae66           ;the address after its end marker
var_start       equ     $ae68           ;variables (and DEF FNs)
arr_start       equ     $ae6a           ;arrays
free_start      equ     $ae6c           ;free space
xstack_ptr      equ     $ae6e           ;the execution stack's next free byte
XSTACK          equ     $ae70           ;the execution stack (FOR, GOSUB, WHILE, FN), up to &B06F
XSTACK_END      equ     $b06f
free_end        equ     $b071           ;the bottom of the strings (strings go from here up to str_end)
str_end         equ     $b073           ;the top of the strings (HIMEM+1)
symbol_after    equ     $b075           ;SYMBOL AFTER's first character
sym_table       equ     $b076           ;its table's address
;&B078-&B092: the BASIC5X block (d/ext.asm). Extension ROMs read it at these addresses: see docs/BASIC5X.md
ext_magic       equ     $b078           ;EXT_MAGIC once the ROMs have been looked through (0 at start-up)
ext_n           equ     $b079           ;how many BASIC5X ROMs were found (up to 8)
ext_roms        equ     $b07a           ;  their ROM numbers (8)
ext_far         equ     $b082           ;3 bytes an extension ROM may use for a far address (RST 3)
ext_ws          equ     $b085           ;a byte for each extension ROM to keep (8), 0 after the search
tab_rom         equ     $b08d           ;DATA's ROM: table: the current record (0: none)...
tab_romn        equ     $b08e           ;  ...and its ROM number
tab_cat         equ     $b08f           ;DATA's CAT: table: the current record (0: none)
cat_n           equ     $b090           ;  the catalogue read into FILE_IN_BUF: its entries...
cat_sum         equ     $b091           ;  ...and their bytes' sum (2): it's read again if they've changed
;&AC0B-&AC0F: the clock (c/time.asm) and the MF2: table (d/ext.asm)
time_dev        equ     $ac0b           ;TIME USING: 0 not looked for yet; &80 + the clock (0 the firmware's timer,
                                        ;  1 SYMBiFACE II, 2 Nova, 3 M4, 4 the Pi, 5 LambdaSpeak 3)
sw_date         equ     $ac0c           ;the date DATE$ was given with no clock fitted: year (0-99), month (0: none), day (3)
tab_mf2         equ     $ac0f           ;MF2: the record it is at (0: none)
;&B093-&B09E: SOUND USING (d/snd.asm)
snd_base        equ     $b093           ;the sound chips' RAM (0: none of chips 1-3 was found) (2)
snd_have        equ     $b095           ;bit n: chip n (1-3) has its RAM
snd_mode        equ     $b096           ;SOUND USING: 0 the CPC's own chip; 1 another, alone; &80 + n: a list of n
snd_list        equ     $b097           ;  the chips: 2 bits each, the first lowest
snd_save        equ     $b098           ;  those two as they were when an event's GOSUB began (2)
sq_mask         equ     $b09a           ;ON SQ's events waiting: bits 0-2 the CPC's channels, 3-11 chips 1-3's (2)
;(&B09C-&B09E: the sound tick's work)
EXT_MAGIC       equ     $5b
EXT_MAX         equ     8
fac_t           equ     $b09f           ;the accumulator: its type (2 int, 3 string, 5 real)
fac             equ     $b0a0           ;its value (5 bytes)
arg_t           equ     $b0a5           ;a second value (for the maths)
arg             equ     $b0a6
gui_m           equ     $b0ab           ;the last MODE's number (9: the GUI's, d/gui.asm)
rd_mini         equ     $b0ac          ;1: the store is the second 64K's top blocks (a 128K machine)
rd_dirn         equ     rd_mini + 1     ;the store's directory: its entries (0: 256)
rd_dir          equ     rd_dirn + 1     ;  its address in the system page (2)
rd_sys          equ     rd_dir + 2      ;the system area's 1K blocks (not for files): 16, or 1
rd_sp0          equ     rd_sys + 1      ;S:'s pages: page n where n & 3 is this (3; 0 on a 128K)
rd_slim         equ     rd_sp0 + 1      ;  and n is below this
rd_ron          equ     rd_slim + 1     ;1: there's an R: drive
rd_big          equ     rd_ron + 1      ;the expansion's pages (0: a 128K machine)
gu_s            equ     rd_big + 1      ;GRAPHICS USING's s and r as set (K on a 128K machine,
gu_r            equ     gu_s + 1        ;  else 0 / 1)
gu_d            equ     gu_r + 1        ;  (its d, while it runs)
prog_tab        equ     gu_d + 1        ;the program's blocks' RAM configs, in order (5)
gl_want         equ     prog_tab + 5    ;GRAPHICS USING's work: the blocks wanted (bit 0-3:
                                        ;  blocks 4-7, bit 4: block 1)
gl_used         equ     gl_want + 1     ;  the program's blocks in use
spr_open        equ     gl_used + 1     ;1: STREAMER: open for the sprite commands (sprite.asm)
spr_type        equ     spr_open + 1    ;SPRITE HITS: the array's type (2 or 5)
spr_at          equ     spr_type + 1    ;  the next element (2)
spr_end         equ     spr_at + 2      ;  the array's end (2)
spr_want        equ     spr_end + 2     ;  the line looked for (2)
ld_ok           equ     spr_want + 2    ;LOAD / RUN "file": the program may be read whole into the variables' space
ld_mem          equ     ld_ok + 1       ;1: the program is being read from memory (ld_ptr, ld_left)
ld_ptr          equ     ld_mem + 1
ld_left         equ     ld_ptr + 2
ld_len          equ     ld_left + 2     ;the file's length (its header's: 3 bytes)
ld_cfg          equ     ld_len + 3      ;the RAM config of the block in the window under &4000-&7FFF of it (0: none)
vdp_kind        equ     ld_cfg + 1      ;BASIC5's own VDP (ROM C): 0 none, 1 "cpc", 2 "asic", +&80 "soft"
vdp_cfg         equ     vdp_kind + 1    ;its table's page (config), and address in the window
vdp_tab         equ     vdp_cfg + 1
vdp_cn          equ     vdp_tab + 2     ;the opcode's bytes held, and how many it has
vdp_need        equ     vdp_cn + 1
vdp_mode        equ     vdp_need + 1    ;the screen mode at the open
vdp_time        equ     vdp_mode + 1    ;the last flyback step (300ths)
vdp_ff          equ     vdp_time + 2    ;the frame flyback event's block (9)
VCMD_LEN        equ     22
vdp_cmd         equ     vdp_ff + 9      ;the opcode being held
vdp_rtn         equ     vdp_cmd + VCMD_LEN
vdp_last        equ     vdp_rtn + 2
vdp_id          equ     vdp_last + 1
vdp_iu          equ     vdp_id + 1
vdp_hi          equ     vdp_iu + 1      ;the highest sprite ID used yet (the loops stop there)
vdp_calls       equ     vdp_hi + 1      ;the flyback event's calls (one a frame flyback)
        assert  vdp_calls + 1 <= $b100
;(the VDP's working bytes while an opcode runs: SPILLBUF from +284; see c/vdp.asm)
vdp_out         equ     SPILLBUF + 284
vdp_rule        equ     vdp_out + 2
vdp_meth        equ     vdp_rule + 1
vdp_rb          equ     vdp_meth + 1    ;(8)
vdp_a           equ     vdp_rb + 8
vdp_b           equ     vdp_a + 1
vdp_bx          equ     vdp_b + 1       ;(8)
vdp_by2         equ     vdp_bx + 8      ;(8)
vdp_meth2       equ     vdp_by2 + 8
        assert  vdp_meth2 + 1 <= SPILLBUF + 320
;(the VDP's HITS / TOUCH answer, for ROM B: a count, then words)
VRES            equ     SPILLBUF + 64
;(drawing's: SPILLBUF's first bytes, which the store's commands use - never at once)
vdp_lp          equ     SPILLBUF + 0
vdp_ln          equ     vdp_lp + 2
vdp_cm          equ     vdp_ln + 1
vdp_d           equ     vdp_cm + 1
vdp_want        equ     vdp_d + 1       ;(5)
vdp_px          equ     vdp_want + 5
vdp_py          equ     vdp_px + 2
vdp_fr          equ     vdp_py + 2
vdp_mag         equ     vdp_fr + 1
vdp_slot        equ     vdp_mag + 1
vdp_sw          equ     vdp_slot + 1
vdp_cy          equ     vdp_sw + 1
vdp_xor         equ     vdp_cy + 1
vdp_ssrc        equ     vdp_xor + 1
vdp_srows       equ     vdp_ssrc + 2
vdp_scx         equ     vdp_srows + 1
vdp_sscfg       equ     vdp_scx + 1
vdp_simg        equ     vdp_sscfg + 1
vdp_st          equ     vdp_simg + 1
vdp_sbase       equ     vdp_st + 1      ;the screen being drawn on (&C0, &40), and its offset
vdp_soff        equ     vdp_sbase + 1   ;(the firmware's: scrolled)
vdp_tnow        equ     vdp_soff + 2    ;the flyback step's time
vdp_dw          equ     vdp_tnow + 2    ;1: v_draw waits for the flyback to swap the screens
vdp_nf          equ     vdp_dw + 1      ;the frames the flyback step moves the sprites by
vdp_wst         equ     vdp_nf + 1      ;v_want for a stamp: 1 (2 back if it's at shift 0)
vdp_area        equ     vdp_wst + 1     ;the flyback step's copy of the area (T_AREA: 8 bytes)
vdp_emin        equ     vdp_area + 8    ;the edge rule's least place (an axis's)
        assert  vdp_emin + 1 < SPILLBUF + 64
;(USE's, finding an image: over VRES, SPILLBUF + 64)
vdp_base        equ     SPILLBUF + 64   ;its header's address in the window
vdp_scfg        equ     vdp_base + 2    ;its page's config
vdp_first       equ     vdp_scfg + 1    ;its S: entry's first block
vdp_xmax        equ     vdp_rb          ;(the flyback's, over HITS's)
vdp_ymax        equ     vdp_rb + 2
vdp_max         equ     vdp_rb + 4
vdp_pp          equ     vdp_rb + 6
        assert  arg + 5 <= $b100

;;---------------------------------------------------------------- types
T_INT           equ     2
T_STR           equ     3
T_REAL          equ     5
