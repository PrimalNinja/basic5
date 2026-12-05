# BASIC5's store (the data memory)

The store (in BASIC: the data memory) is the expansion RAM above the program's 64K, kept as named ("tagged") data. It is
built into BASIC5 (ROM A, `src/v5/a/ramdisc.asm` and `a/datamem.asm`) and has nothing to do with the disc ROM
(AMSDOS, UniDOS): it isn't a drive, and CAT, LOAD and SAVE don't see it. It's where new
commands will keep their data: sprites, screens, files loaded once and used often.

## Which RAM

- The program uses main RAM's block 1 (&4000-&7FFF) and blocks 4-7 (the second 64K, RAM
  configs &C4-&C7).
- The store is whichever of banks 1-7 are fitted, then banks 8, 9 ... as far as they go
  without a gap, up to bank 63:
  - 576K machine (a 6128 with 512K): banks 1-7, 448K.
  - 256K memory expansion (banks 0-3): banks 1-3, 192K.
  - 256K silicon disc (banks 4-7, no 1-3): banks 4-7, 256K.
  - 4MB expansion: banks 1-63, 4032K.
  - 128K (a plain 6128): none at start-up. The sign-on's memory line leaves it out and
    STOREMEM is 0. GRAPHICS USING can give it a small store in the second 64K's top blocks:
    see "A 128K machine" below.
- Bank b's page p (0-3) is selected with `OUT (&7F - b\8)*256 + &00, &C4 + (b MOD 8)*8 + p`
  (port &7F for banks 0-7, &7E for 8-15 ... &78 for 56-63).
- Store page n (0 up) is page n MOD 4 of the store's bank n\4: its banks in order, those of
  1-7 first. It is seen at &4000-&7FFF. Page 0, the system page, is in the first one.

## Start-up: finding it without losing it

1. **The probe** (interrupts off) saves the first byte (&4000) of each of banks 0-63 and of
   main RAM.
2. It writes a marker in bank 63 down to bank 0, then main RAM. A bank that isn't fitted
   reads back a lower bank's marker, because the hardware ignores the address bits it
   doesn't have.
3. Each of banks 1-7 that reads back its own marker is the store's (any of them may be
   missing), then banks 8 up while they do.
4. It puts every saved byte back. Nothing else is touched.
5. **The store is made empty,** with an R: drive and no S: drive (`GRAPHICS USING 0,0`).
   Nothing on it is kept over a reset.
6. **The sign-on's memory line** ends `and nK Data Memory Available.`, where n is the
   K free (that part is left out when there's no store).

## The system page (page 0)

| at | size | what |
|---|---|---|
| &4000 | 6 | (zero) |
| &4006 | 2 | R:'s free blocks (1K each) |
| &4008 | 2 | (zero) |
| &400A | 2 | S:'s free blocks (0: no S: drive) |
| &400C | 1 | 1: there's an S: drive |
| &400D | 115 | (zero, kept for later) |
| &4080 | 2 x blocks | the FAT: a word for each 1K block (pages x 16 of them, at most 4032 = 8064 bytes, to &5FFF) |
| &6000 | 8K | the directory: 256 entries of 32 bytes |

- **Blocks** are 1K. Block k is in page k\16, at &4000 + (k MOD 16) x 1024.
- **FAT words:**
  - 0: the block is free.
  - &FFFF: the last block of an entry.
  - &FFFE: not for data (the system page's own blocks, 0-15).
  - Anything else: the entry's next block.
- **A directory entry (32 bytes):**

| at | size | what |
|---|---|---|
| +0 | 1 | 0 free, 1 in use on R:, 2 in use on S: |
| +1 | 11 | the tag: name (8) and extension (3), in capitals, padded with spaces |
| +12 | 1 | type (as an AMSDOS header's: 0 BASIC, 2 binary ...) |
| +13 | 2 | load address |
| +15 | 2 | run address |
| +17 | 3 | length in bytes |
| +20 | 2 | first block (0: none) |
| +22 | 10 | (zero, kept for later) |

## The two drives: R: and S:

The data memory is one or two drives over the same banks.

| | R: (the data drive) | S: (the compiled sprites' drive) |
|---|---|---|
| `GRAPHICS USING d,0` (start-up, and after every reset) | all the store's pages | none |
| `GRAPHICS USING d,s` (s = 16, 32 ... 112) | everything else | page 3 (the fourth, RAM config &C7/&C1 + 8 x bank) of the first s/16 of banks 1-7 |

- **S: is page 3 of banks 1-7 only** (those fitted), s/16 of them. That's port &7F's banks: 112K on a 512K
  expansion or bigger, 48K on a 256K memory expansion, 64K on a 256K silicon disc. A sprite
  there can run in place, at &4000 under the &C7-type config (drawing on the &C000 screen)
  or at &C000 under the &C1-type one (drawing on the &4000 screen). The sprite code space is
  the same on every 512K-or-more machine, and the call is always on port &7F.

  With all of them (s at its most):

  | expansion | S: | R: |
  |---|---|---|
  | 256K memory expansion | 48K | 128K |
  | 256K silicon disc | 64K | 176K |
  | 512K | 112K | 320K |
  | 1MB | 112K | 832K |
  | 4MB | 112K | 3904K |

  R:'s figures are after its 16K system page.
- **An S: entry is in one piece:** consecutive blocks in one page, so up to 16K. Its length
  must be known before it's written: a file with a header, or a copy of an entry. An ASCII
  file can't go to S: (Improper argument), and a bigger one gives Data memory full. The free
  figure is the total; a long entry also needs that many blocks in a row in one page.
- **s is S:'s size in K** with an expansion: a multiple of 16 (Improper argument if not),
  Memory full past the banks fitted (16K each, 112K at most). R: is always there: the rest of
  the store; r isn't used (but must be a multiple of 16 too). Left out, s stays as it is. A
  reset puts it back to 0: no S:.
- **Changing S:'s size** only happens while S: is empty, and its new pages must hold nothing
  of R:'s. Otherwise it's Data memory in use (error 37). Nothing is moved or lost.
- **STOREMEM** is R:'s K free and **SPRITEMEM** S:'s (0 with no S:).

## A 128K machine

With no expansion, `GRAPHICS USING d,s,r` gives the store blocks of the second 64K, from the
top: s and r are sizes in K.

- **S:** block 7 (s: 0 or 16). Its code runs in place at &4000 under config &C7.
- **R:** the blocks below S: (r: 0, 16, 32, 48 or 64): block 6, then 5, then 4; or from block
  7 down when there's no S:.
- **Store page n is block 7-n** (config &C7-n). Page 0 starts with a small system area, its
  first 1K block: the same fields as above to &40FF (the FAT has at most 64 words), then the
  directory at &4100 with 24 entries. So the drive in block 7 has 15K.
- **The program loses the blocks** (see BASIC5.md, "The second screen and the memory's
  layout"). Changing s or r makes the store again, empty: what it had is lost.
- **Start-up, and every reset:** `GRAPHICS USING 0,0,0`: no store, 80K for the program.

## In BASIC

The store is called the data memory in BASIC. Its entries are named by a tag: a drive, then a
file name (`R:` or `S:`, then up to 8 characters, a dot, up to 3), in any case (kept in
capitals). The drive must always be given.

| command | what it does |
|---|---|
| `DATA` | lists each drive's entries (tag and length in bytes, as many to a row as the window takes), each with "nK free on R:" |
| `DATA CLEAR "R:"` / `DATA CLEAR "S:"` | empties that drive |
| `DATA LOAD "R:tag", "file"` | reads a file from the current device (disc or tape, as LOAD) into the data memory as "tag", with its type, load and run addresses; a tag already there is replaced |
| `DATA SAVE "R:tag", "file"` | writes "tag" to a file on the current device, with its type and addresses (an ASCII file as it is) |
| `DATA DELETE "R:tag"` | takes "tag" out |
| `DATA COPY "R:from", "S:to"` | makes a copy of "from" called "to", from either drive to either (RAM to RAM: no disc) |
| `DATA RENAME "R:old", "R:new"` | renames "old" to "new" (on the same drive: Improper argument across drives) |
| `STOREMEM` | R:'s K free (0 when there's no R: drive) |
| `SPRITEMEM` | S:'s K free (0 when there's no S: drive) |

- **Between levels,** for example: `DATA LOAD` a game's sprites into R: once, then
  `DATA COPY "R:LEVEL2.SPR","S:LEVEL2.SPR"` and `DATA DELETE "S:LEVEL1.SPR"` as each level
  starts.
- **Tags and file names** can be any string expressions (`DATA LOAD t$, f$`).
- **The tokeniser:**
  - After DATA, the words are kept as DATA's items (text), as in BASIC 1.1.
  - If the first word is CLEAR, LOAD, SAVE, DELETE, COPY or RENAME, the rest is tokenised as
    a statement instead.
  - COPY and RENAME aren't keywords, so LIST shows them as typed.
- **Running:**
  - These DATA statements run, in a program or as a direct command.
  - DATA on its own lists the data memory.
- **READ** passes over these DATA statements. DATA on its own is still an empty item to READ,
  as in BASIC 1.1.
- **The errors** are BASIC5's own numbers:

| ERR | message | when |
|---|---|---|
| 33 | Tag not found | DATA SAVE, DELETE, COPY or RENAME of a tag that isn't there |
| 34 | Tag already exists | DATA COPY or RENAME to a tag that's there |
| 35 | Data memory full | no blocks or directory entries left (or no run of blocks in one page, for S:), no data memory at all, or S: with no S: drive, or R: with no R: (128K) |
| 37 | Data memory in use | `GRAPHICS USING d,s` (with an expansion) changing S:'s size while S: isn't empty, or while its new pages hold R:'s data |
| 5 | Improper argument | not a tag (no R: or S:, an empty name, a name over 8, an extension over 3, a second dot), RENAME across drives, an ASCII file to S: |

  A disc or tape error is error 32, with AMSDOS's (or UniDOS's) own message, as for LOAD and
  SAVE.
- **A full data memory part way through a DATA LOAD or DATA COPY** gives back what was taken
  so far, so nothing is left half written.
- **Speed:** each byte goes through the firmware's CAS IN CHAR or CAS OUT CHAR, one at a
  time.
- **The sign-on's memory line** ends `and nK Data Memory Available.`.
- `|R` (the free K) is commented out in the source (`b/moved.asm`, `a/ramdisc.asm`).
  STOREMEM does its job, without an RSX name to clash with a disc ROM's.

## With cyborgpi (the Pi)

DATA SAVE and DATA LOAD go through the firmware's CAS calls, as SAVE and LOAD do. So any device
UniDOS has, the cyborgpi node's included, gets the bytes. The data memory is then a staging
area: assets loaded once from disc, or built in BASIC, go to the Pi with no file on disc in
between.

| command | what it does |
|---|---|
| `DATA SAVE "R:sprites","PI:GAME/SPRITES"` | puts the entry in the Pi's tagged store |
| `DATA LOAD "R:sprites","PI:GAME/SPRITES"` | brings it back into the data memory |
| `DATA SAVE "R:ball","PI:BALLS/R/BALL.SPR"` | installs a sprite file in a game's library on the Pi |

The entry's type and load and run addresses go in the file's header as for a disc (an ASCII
entry goes as it is). What cyborgpi does with the bytes is its own: see its docs
(`cyborg-pi/clients/unidos/docs/streamer.md`).

A file name is cut at 20 characters at the moment (BASIC5's name buffer, for every file
command).

## Based on

CyborgOS's RAM discs (RAMDISC.CYB): 16K pages, a block chain (FAT), a directory, and a
signature, magic word and checksum on the driver's page, so the boot probe can tell the RAM
disc outlived a reset (BASIC5 doesn't keep its store over a reset). NTC's Memory class's bank probe (markers from bank 63 down, every byte
saved first) finds the banks.
