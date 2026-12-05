# BASIC5 phase 1: BASIC 1.1 split over two ROMs

Phase 1 moves the parts of BASIC 1.1 that a running program doesn't use into a second ROM. It
changes nothing a program can see, and it passes the same tests as stock BASIC 1.1.

## What goes where

- **ROM A (foreground, `|BASIC5`):**
  - Everything a running program uses: the executor and the expression evaluator.
  - Maths, variables, arrays, strings, text and graphics, sound, events, files and errors.
  - The REPL, AUTO, EDIT, RUN and CHAIN.
  - About 13.5K is used, which leaves about 2.5K free.
- **ROM B (extension ROM, type 2):**
  - The tokeniser, the detokeniser (LIST) and the keyword tables.
  - DELETE, RENUM, LOAD, SAVE, MERGE, and the line-number/line-address conversions.
  - About 3.5K is used, which leaves about 12.5K free.

The token skippers (IF/ELSE, REM, DATA), the line lookup, the RUN/CHAIN code and the line
iterator stay in ROM A. They are on a running program's path, or they take callbacks from it.

## How the split is made

`tools/xref.js` reads the unassembly into chunks: a label and the lines after it. For each chunk
it records what the chunk falls into, calls, jumps to and reads. Chunks that fall into each other
form a segment, and a segment never splits.

`tools/split.json` gives each source file (or routine) a home ROM. For any chunk a ROM needs from
the other ROM, the plan decides between two things:

- **A copy of its own in that ROM.** A copy is forced when:
  - the chunk falls through into the next one
  - it is a `djnz` target
  - it is data that gets read
  - it is a callback (an address loaded with `ld`, which runs wherever it is passed)
  - it is a jump into the middle of a routine (a `_label`)
  - it is in the plan's `copy` list: small helpers such as `get_next_token_skipping_space`,
    `compare_HL_DE` and the inline-data readers (`byte_following_call_is_error_code`,
    `next_token_if_equals_inline_data_byte`, which read the byte after their CALL so must be
    in the caller's ROM)
- **A far call.** Everything else (calls and tail jumps to routine entries).

`tools/split.js` then writes `src/basic5`:

- **The source folders:** `core/` (ROM A only), `edit/` (ROM B only) and `common/` (assembled
  into both).
- **The stubs:** `far_A.asm` / `far_B.asm`, one stub for each routine a ROM calls in the other.
  A stub has the name of the routine it calls, so the source text is the same in both ROMs:
  `call command_LIST` in ROM A reaches the stub, and in ROM B it is the routine itself.
- **The include lists:** `romA.asm` / `romB.asm`, in the original order.

Each ROM is an sjasmplus module (ROMA, ROMB), so a routine in `common/` is assembled once into
each. A relative jump to a label in another output file becomes an absolute one.

The source is tidied as it is written:

- The unassembly's byte comments are gone.
- Each label keeps its BASIC 1.1 address as a comment.
- The command table size no longer comes from the address of the code after it
  (`command_to_code_address_LUT_end`).

## The far call (src/basic5/gate.asm)

The gate sits at &FF00 in every ROM. A stub is `call FAR_TO_B` / `defw ROMB.routine`.

- **The switch:** the gate switches ROMs with the firmware's KL ROM SELECT. That runs in RAM,
  and its RET lands on the next instruction in the newly selected ROM, which is the same gate
  code.
- **Registers:** all registers and flags reach the routine unchanged, and come back unchanged.
- **The caller's ROM:** its index rides in the top two bits of the return address on the
  stack, so the gate uses no RAM and far calls can nest.
- **The firmware's own far calls:** KL ROM SELECT keeps the firmware's note of the selected ROM
  up to date. RSXs, AMSDOS and events therefore come back to whichever BASIC5 ROM called them.
- **Relative ROM numbers:** ROM B is whatever ROM A is plus 1, so the pair works in any two
  slots in a row.

## Events and Break

BASIC 1.1 gave the firmware its event and break routines with ROM select &FD (the current ROM).
In BASIC5 that would be ROM B if an event fired during LIST. So BASIC5 now passes ROM A's number
explicitly (`rom_A_number` in gate.asm).

## Speed

A running program never crosses ROMs, so it runs at the same speed as BASIC 1.1. The benchmark in
`test/bench/BENCH.bas` takes 8034 and 468 ticks on both.

- **Crossings:** only editing and file commands cross ROMs, at roughly 450 T-states per crossing.
- **LIST:** LIST calls ROM A for number formatting once per line; its character output has its
  own copy in ROM B.

## ROM A's calls into ROM B

- **Commands:** DELETE, LIST, LOAD, MERGE, RENUM and SAVE (through the command table).
- **Tokenising:** tokenise_a_BASIC_line (the REPL).
- **Detokenising:** detokenise_line_atHL_to_buffer and detokenise_line_from_line_number (EDIT
  and AUTO).
- **For RUN"file and CHAIN:** LOAD_read_parameters, validate_and_LOAD_BASIC,
  validate_and_MERGE, read_filename_and_open_for_input, do_DELETE_find_first_line and
  do_DELETE_find_last_line.
- **At Ready:** converting line addresses back to line numbers.

## Tests

`node tools/regress.js b5 0:build/basic5a.rom 1:build/basic5b.rom` runs 14 tests; all pass.

- **ARRAYS, EDITOR, ESCAPE, EVENTS, FILES, FLOW, GFX, MATHS, MEMORY, STRINGS, TEXT, TOKENS, TYPED:**
  - Run on BASIC5 in slots 0 and 1.
  - Compared with stock BASIC 1.1 on the screen's text and on RAM digests of the program,
    variables and screen.
- **SLOTS:** BASIC5 in slots 10 and 11.
  - It is started from BASIC 1.1 with `|BASIC5`; LOAD, RENUM, LIST and an error message are
    used, then `|BASIC` goes back.
  - It is checked against `test/expected5`.
