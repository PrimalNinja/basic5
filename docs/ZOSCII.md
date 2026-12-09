# ZOSCII in BASIC5

The ZOSCII family from BASIC5: key exchange, keys, a scheme run over a file, and sending.
The `BASIC5X.ZOSCII` extension ROM (`build/basic5x_zoscii.rom`, any slot from 1 to 251; it
needs ROM D, and must be from the same build as BASIC5's own ROMs: `docs/BASIC5X.md`).
© 2026 Cyborg Unicorn Pty Ltd

## Who does what

- **The Pi** (Cyborg Pi's `zoscii` service, through cyborgpi's `ZOSCII:` device): the
  Diffie-Hellman powers, the keys (on `PI:`, in `KEYS/`), and a whole scheme over a file. That
  service never sends a message or a file on the Pi's network.
- **The M4**: all the network traffic, as BASIC5 starts. It only ever carries what the commands
  give it.
- **Or the Pi's own network**, after `DATA READ USING 1` ("By the Pi", below): Cyborg Pi's `net`
  service carries what the M4 would, the same bytes on the wire. That service is off unless the
  Pi's cosd is started with `--net`.
- **The CPC**: the commands. `DATA READ` and `DATA WRITE` need only the M4 (or, with `USING 1`,
  only the Pi); every `KEY` word needs the Pi.
- The same split is for the ZX Spectrum Next; the Pi's service is the same one.

## The commands

All are existing tokens put together: nothing new is tokenised.

| Command | Needs | |
|---|---|---|
| `KEY SWAP "address","name"` | Pi, M4 | Diffie-Hellman with the other end: both give the command (each naming the other's address), both get the same 256-byte key `name` on their Pi. The key's first and last 16 bytes are shown, to compare by voice. The key is noted as that address's swap key |
| `KEY CHAIN "scheme","in","out","key"[,"key"...]` | Pi | runs a scheme over the file `in`, through interim steps, to one encoded file `out` |
| `KEY RESTORE "scheme","in","out","key"[,"key"...]` | Pi | the scheme backwards: the original |
| `KEY LIST` | Pi | the keys on the Pi: a line each, name and size |
| `KEY LOAD "name"` | Pi | the key `name` from the Pi to a file of that name on the current drive |
| `KEY SAVE "file"` | Pi | a key file on the current drive onto the Pi |
| `KEY DELETE "name"` | Pi | a key on the Pi overwritten (random bytes, then zeros), then removed. No question is asked |
| `KEY WRITE "address","name"` | Pi, M4 | the key `name`, encoded on the Pi (microBRICS2) under that address's swap key, sent |
| `KEY READ "address","name"` | Pi, M4 | a key received from that address and restored under its swap key: `name` on the Pi |
| `DATA WRITE "address","file"[,"queue"]` | M4 | any file sent, encoded or not |
| `DATA READ "address","file"[,"queue"]` | M4 | a file received. Each end names its own file; no name is sent |
| `DATA READ USING n` | | what carries the network words ("M4" in this column): 0 the M4, 1 the Pi. `DATA WRITE USING n` is the same command |

- **A scheme** is letters, a step each, left to right: H rolling hash, Z / z ZOSCII /
  microZOSCII, U / u UNSIGNAL / microUNSIGNAL, B / b BRICS / microBRICS, T / t BRICS2 /
  microBRICS2. "HtT" is jsconnect's. Every letter but H takes the next key; the last is used
  again when they run out. A swap key (256 bytes) is for the micro steps.
- **microBRICS2 is specification version 4.0** (a 16-bit block offset; a decode never refuses).
  It is done by the Pi's zoscii service, so it needs Cyborg Pi build 20261206-3 or later at both
  ends: `KEY WRITE`, `KEY READ` and the scheme letter t use it. What an earlier build encoded
  does not come back as it was. A swap key (256 bytes) still serves; a larger key is used up to
  32K from the position drawn for the message.
- **`in`, `out` and the keys are on the Pi**: `in` and `out` are files on `PI:` (a `PI:` in front
  is allowed), the keys are names in `PI:KEYS/`.
- **A message is a small file.** `KEY CHAIN` it, `DATA WRITE` it; the other end `DATA READ`s it,
  `KEY RESTORE`s it and TYPEs it:

      KEY SWAP "192.168.1.20","BARNEY.DH"                          (once, both ends)
      KEY WRITE "192.168.1.20","BIG.KEY"                           (once: the other end KEY READs it)
      KEY CHAIN "HtT","MSG.TXT","MSG.ZSC","BARNEY.DH","BIG.KEY"
      DATA WRITE "192.168.1.20","PI:MSG.ZSC"

- **Diffie-Hellman is optional.** With keys already shared another way, `KEY SAVE` them and go
  straight to `KEY CHAIN`.
- **An error is 38**, with its own text: the Pi's (`Rolling hash does not match`, `No key X`,
  `No swap key for 192.168.1.20`...) or the command's (`Pi not found`, `M4 not found`, `Bad
  address`, `Network failed`, `Connection lost`, `Not what was expected`, `Nothing new in the
  queue`...). ON ERROR GOTO sees ERR = 38. A disc error is the disc's own (32).
- **Escape** stops a command that is waiting, with a Break; nothing is left open.
- OPENIN's and OPENOUT's files must be closed: the commands use both file buffers (File already
  open if not).
- Without the `BASIC5X.ZOSCII` ROM the words are Unknown command (with one from another build
  of BASIC5: "The ZOSCII ROM is another BASIC5's").

## Straight to the other machine

With no queue, the address is the other machine: `a.b.c.d` (and `:port` to use another port than
6128; both ends then give the same one).

- **`DATA WRITE` and `KEY WRITE` call; `DATA READ` and `KEY READ` wait for the call.** Either can
  be given first: the caller tries twice a second until the other end is there, the receiver waits
  until it's called. The receiver takes a call only from the address it named; any other caller is
  hung up on.
- **`KEY SWAP`** is the same command at both ends: each waits 2 to 4.5 seconds for the other's
  call, then calls it, turn about, until they meet.
- **What's sent** is chunks (a length byte, 1 to 248, and that many bytes), then a 0 and the
  count of all the bytes, which the receiver checks. The first byte says what it is: data, a
  key, or a swap's public values - a `KEY READ` won't take what a `DATA WRITE` sends. When all of
  a file is in, the receiver answers, and only then does the sender's command end: the file is
  there, whole.
- A file that isn't there is said before any call is made.

## By the Pi (`DATA READ USING 1`)

`DATA READ USING n` (or `DATA WRITE USING n`) says what carries `DATA READ`, `DATA WRITE`,
`KEY SWAP`, `KEY WRITE` and `KEY READ`:

| n | carrier |
|---|---|
| 0 | the M4 (as BASIC5 starts) |
| 1 | the Pi's own network (Cyborg Pi's `net` service) |

- Any other number is Improper argument: 2 and up are kept for other carriers.
- The choice is kept (a byte at &AC13) until it is changed, or BASIC5 is started again. Each
  memory slot has its own.
- **The commands are the same**, with the same addresses, files and queues, and the same errors.
  A machine on its Pi and a machine on its M4 send to each other: the bytes on the wire are the
  same.
- **The Pi must allow it.** Cyborg Pi's network is off unless it is asked for: cosd is started
  with `--net` (Cyborg Pi's README, "The network": what that opens, and its risk). Without it
  the error is `The Pi's network is off`. It needs Cyborg Pi build 20261210-1 or later.
- **The Pi does the whole transfer** from and into its store; BASIC5 starts it, asks twice a
  second how it is going, and Escape stops it.
  - A file named with `PI:` is sent from where it is, or received into where it is named.
  - Any other file is copied to `PI:TMP/NET.OUT` first and sent from there; a file received comes
    into `PI:TMP/NET.IN` and is copied to its name after.
  - A queue's pointer file (`.MQP`) is on the current drive, as with the M4.
- An address is numbers (`a.b.c.d`), as with the M4.
- `KEY SWAP`'s private values stay on the Pi, as before; what goes over its network is the
  public values, as the M4 sends them.

## Through a queue (ZOSCII MQ)

With a queue name, `DATA WRITE` publishes the file to the queue and `DATA READ` fetches the next
message from it. The address is the queue server's page: `a.b.c.d[:port][/path]` (port 80 and
`/` if they aren't given), e.g. `"192.168.1.5/mq/index.php"`.

- **A message is the file's bytes as they are**: what any other ZOSCII MQ client publishes or
  fetches. Nothing is added.
- **Publish:** an HTTP POST, multipart/form-data: `action=publish`, `q` the queue, `r` 0007 (days
  kept), `msg` the bytes. The server's answer must have `"error":""`; an error there is the
  command's error text.
- **Fetch:** an HTTP POST, form-urlencoded: `action=fetch&q=...&after=pointer`. The answer's
  bytes are the message; its name (Content-Disposition's `filename="..."`) is the new pointer.
  No such header: `Nothing new in the queue` (error 38), and no file is made.
- **The pointer** (the last message read) is kept by the reader, as ZOSCII MQ leaves it to: a
  small file a queue on the current drive, named with the queue name's first 8 letters and
  digits and `.MQP`. Delete it to read the queue from its start.
- The calls are as the C# client (CyborgUnicorn.UNINTELLIGENCE's `MQClient.cs`) makes them.
  `tools/mqstub.js` is a stand-in server for the tests, written from that client: it is not
  ZOSCII MQ.
- `KEY SWAP`, `KEY WRITE` and `KEY READ` don't take a queue yet (`A queue: DATA READ and WRITE
  only`): which swap key belongs to a queue has to be settled first.

## Files and their lengths

- A file with no AMSDOS header, read by characters, comes from a disc ROM padded to a whole
  128-byte record (AMSDOS's way; UniDOS does the same). For a file on `PI:` the commands ask the
  Pi how long it is and read exactly that. So an encoded file, a key or a message on `PI:` is
  sent and copied to the byte.
- A file on another drive is sent as the disc ROM reads it: to the byte if it has a header (the
  header itself isn't sent), to the end of its last record if it has none.
- A file received or loaded is written with no header.
- `KEY LOAD` to an AMSDOS floppy: the copy there ends at a whole record, so a key that isn't a
  multiple of 128 bytes long comes back from `KEY SAVE` longer. On `PI:`, the M4's card or a
  UniDOS drive it is to the byte.

## How it's made

- `src/v5/z/zos.asm`: the commands and their file handling (the `BASIC5X.ZOSCII` ROM, as are
  the two below). The part ROM D uses itself, and this ROM calls, is `src/v5/d/zcore.asm`:
  the errors and their texts, the Pi's requests and answers, the M4's commands and sockets.
- `src/v5/z/zpi.asm`: the Pi's service: a request is a line written to `ZOSCII:CMD`, its answer
  lines read from `ZOSCII:A` (`OK ...` or `ERR why`). The requests are in Cyborg Pi's
  `docs/zoscii.md`.
- `src/v5/z/znet.asm`: the M4 (commands to &FE00, a kick at &FC00, the answer and the sockets'
  states read from the M4's ROM by a routine in RAM; found as the background ROM named
  "M4 BOARD"), the chunks, and ZOSCII MQ's two calls.
- ROM B checks KEY's second word and ROM A DATA's, and that ROM D is fitted (its mark &5D), then
  call ROM D through the gate; ROM D calls the `BASIC5X.ZOSCII` ROM (its &C006 for KEY, &C00B
  for DATA). The ROM calls back into BASIC5 through the firmware's far call
  (`src/v5/z/zgate.asm`).
- While a command runs it uses MOVEBUF (a request, an M4 packet, received bytes; the M4 ROM's
  reader; a few working bytes), the 8 spare bytes below the line cache, and the two file buffers.
- `tools/ztest.js`: 55 checks on emulated machines (`test/zoscii`): each with a Pi and an M4;
  then the same programs with `DATA READ USING 1` and no M4 (the Pi carries); then one machine
  on its Pi and the other on its M4. Cyborg Pi's `test/zoscii.js`: 36 checks of the zoscii
  service; its `test/netsvc.js`: 23 of the net service.
- The Pi as carrier is `src/v5/z/zpinet.asm`.

## Not done

- **The CPC's own codecs**, for a CPC with no Pi: `KEY CHAIN` and `KEY RESTORE` on the CPC
  itself (64K ROMs, address lists built as zencode-cpm.c builds them, only for the byte values a
  message uses). Every `KEY` word needs the Pi until then.
- **Queues for `KEY SWAP`, `KEY WRITE` and `KEY READ`.**
- **A host name** in place of the address's numbers (the M4 can look one up).
- The NTC BASIC client for the Next.
- **Idea, not scheduled: Diffie-Hellman on the CPC itself, with no Pi** (so a CPC with only an
  M4 can do `KEY SWAP`). The code it is based on is jsconnect (`js/trits.js`: the 2048-bit group
  14 of RFC 3526, generator 2, numbers as trit bytes, a multiply table), which the Pi already
  runs. On the Z80 a 2048-bit power takes 30 to 60 minutes a round, even with the trit multiply.
  What could bring it down (an estimate, not measured: a minute or two a round):
  - Private exponents of about 256 bits (as RFC 7919 allows; jsconnect's are already 32 trit
    bytes, about 253 bits): about 8 times fewer multiplications than a full-length exponent.
  - Karatsuba multiplication; Montgomery reduction (jsconnect's `tritModExp` is already in
    Montgomery form and takes the exponent two trits at a time).
  - Fixed-base tables for g in the banked RAM (the first power of a round is always of g).
  - Run in a background slot, so the CPC is not held while it works.
