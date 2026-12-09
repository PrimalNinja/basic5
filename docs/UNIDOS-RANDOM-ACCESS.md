# UniDOS random access: what it can and cannot do

Tested 7 December 2026 with `node tools/unidostest.js` (UniDOS in slot 6, BASIC5 in 0-3, the
test node `test/unidos/tstnode.asm` in slot 5). The run's output is `test/unidos/SEEKTEST.txt`;
without UniDOS it is `test/unidos/SEEKNONE.txt`. The UniDOS, M4, Albireo and FatFs node sources
were read alongside.

## The short answer

- Reading at any position in a file works, and is exact.
- Writing at a position works only inside a file that is being written new. An existing file
  cannot be opened and have 50 bytes changed in the middle.
- Floppies (DFA:, DFB:) have neither. The call says so, cleanly.
- Without UniDOS the command is not there at all, and a program can tell.

## How a program reaches it

UniDOS adds one hidden command, the character &8A (Ctrl-J), beside AMSDOS's hidden &81 to &89.
`KL FIND COMMAND` (&BCD4) with HL at a byte holding &8A finds it; then a far call to it with
the command number in C:

| C | does | in | out |
|---|---|---|---|
| 5 | read from the input file | HL where to, DE how many | DE how many were read |
| 6 | set the input file's position | DEHL the position | |
| 7 | write to the output file | HL where from, DE how many | DE how many were written |
| 8 | set the output file's position | DEHL the position | |
| 12 | does a file exist, and how big | HL the name, B its length, IX 7 bytes for the date | A its attributes, BCDE its size |

For all of them: carry set means the drive can do it, and then Z means it worked (NZ: A is the
error). Carry clear means that drive cannot. The file is opened and closed with the firmware's
own CAS IN OPEN / CAS OUT OPEN / CLOSE as usual.

## What the test showed

1. **Finding the command.** With UniDOS: found, in ROM 6. Without UniDOS: not found (carry
   clear). So one call at start-up tells the database ROM which way to work.
2. **Random read.** A 600-byte file; 20 bytes read at 500, at 50, and at 590. All three came
   back byte for byte. The read at 590 gave back a count of 10, the bytes that were left.
3. **Write at a position.** Open the same file for output, seek to 100, write 10 bytes, close.
   The calls all said they worked. But the file afterwards was 110 bytes: nothing of the old
   file, only what was written. The old file had become DATA.BAK.
4. **Why.** The node's log shows what UniDOS asked for:

       examine DATA.BIN
       out open DATA.$$$
       out seek to 100
       out write 10 bytes at 100
       out close
       examine DATA.BIN
       examine DATA.BAK
       rename DATA.BIN to DATA.BAK
       rename DATA.$$$ to DATA.BIN

   UniDOS never opens the existing file for output. It always makes NAME.$$$, and at the close
   renames the old file to .BAK and the new one into its place, the way AMSDOS does. The M4,
   Albireo and FatFs nodes also all open an output file as "create, emptying any that is
   there", so there is no way through from the node's side either.
5. **Input open while the file is replaced.** The input side kept reading the old bytes.
   That depends on the node, so do not rely on it: close the input before writing.
6. **Floppy.** Seek and read on DFA: came back with carry clear: not supported.
7. **Mixing.** After one CAS IN CHAR on a file, a seek is refused (error &0E). A file is read
   either the firmware's way or with commands 5 and 6, not both.
8. **Every input open reads the first 128 bytes** (UniDOS looking for an AMSDOS header). A
   table file should be saved without a header, or the layer must allow for one.

## What it means for the data records

- **A table on a UniDOS drive can be read in place**, any size, one record a call. Finding and
  listing do not need the table in memory.
- **Changes cannot go straight to the file.** They have to be kept in the data memory (R:) and
  the file written out again on a save: read the old file through, write the new one with the
  changed records put in. UniDOS's own .BAK then keeps the last version.
- **The 20K limit is beaten either way**, because nothing passes through BASIC's variables.
- **Three levels, picked at start-up:**
  1. UniDOS and a drive that can seek: read in place, changes held in R: until saved.
  2. UniDOS on a floppy, or no UniDOS: the whole table in R:, loaded and saved with the
     ordinary file calls.
  3. The Pi: it holds the table and does reads, writes and sorts at its end.
- **The Pi's own node** (cyborgpi.rom) has seek switched off at the moment (both entries
  answer "not supported"). For records on the Pi that does not matter, since they would go as
  requests. For a plain file on PI: read at a position, it would need switching back on.

## Not tested here

- Speed on real devices. OffseT's figure is that Albireo seeks much faster than FatFs/X-MASS.
- A file bigger than 64K (positions are 32-bit; the test node only keeps 16).
- Whether a buffer under the upper ROM or in the screen (&C000 up) is handled by each node.
  The database ROM should keep its record buffer below &C000.
