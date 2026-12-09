# CPC hardware: what each device is, how it is programmed, what BASIC5 does with it

A summary of CPCWiki's hardware pages, the M4 and CPC Booster+ manuals and the LambdaSpeak
documents, grouped by what the hardware is for. Each entry gives the ports,
how a program drives it, and where BASIC5 stands: **Supported** (and by what), or **Not yet**.

Ports are 16-bit: `OUT &FE82,n` in BASIC, `ld bc,&FE82 : out (c),a` in assembler.

## What BASIC5 supports so far

| device | what BASIC5 does with it |
|---|---|
| Standard memory expansions (dk'tronics style, 64K to 4MB) | the program's 80K, the data memory (R: and S:), the memory slots |
| 6128 Plus ASIC | `GRAPHICS "asic"`: hardware sprites; a cartridge build |
| SYMBiFACE II PS/2 mouse | MODE 9's pointer (`WINDOW INPUT`) |
| MultiPlay mice (two) | MODE 9's pointer |
| SYMBiFACE II clock | `TIME$`, `DATE$`, read and set (`TIME USING 1`) |
| Nova clock | `TIME$`, `DATE$`, read and set (`TIME USING 2`) |
| M4, Pi and LambdaSpeak 3 clocks | `TIME$`, `DATE$`, read (`TIME USING 3`, `4`, `5`) |
| Multiface II | `DATA FETCH "MF2:"`: the hardware's settings it has recorded |
| M4 board | ZOSCII's network words (`KEY` / `DATA` over its sockets); its files through UniDOS or its own ROM |
| Raspberry Pi (Cyborg Pi, `cyborgpi.rom`) | `PI:` files, the Pi's sprites, ZOSCII's keys, MP3 tracks (`MUSIC`, BASIC5X.MUSIC) |
| PlayCity | `SOUND USING 1` and `2`: its two chips, six more tone channels and two more noise generators |
| Speak&SID's SID | `SOUND USING 3`: three more channels (a voice is tone or noise, not both) |
| LambdaSpeak 3's MP3 module | MP3 tracks from its card (`MUSIC`, BASIC5X.MUSIC) |
| Willy's MIDI, LambdaSpeak 3's MIDI out, Music Machine's MIDI out | MIDI tunes from the data memory (`MUSIC USING 3`, `4`, `5`; `MUSIC PLAY "R:name"`) |
| Music Machine's DAC, Amdrum, the CPC's own sound chip | samples from the data memory (`MUSIC USING 5`, `6`, `7`) |
| Floppy drives A and B (AMSDOS or UniDOS) | files as usual; `FLOPPY` tracks (BASIC5X.FLOPPY); `DATA FETCH "CAT:"` |
| UniDOS and every drive it has a node for (Albireo, X-MASS, M4, Nova) | files; the far entries UniDOS calls in the BASIC ROM; reading a file at a position (`docs/UNIDOS-RANDOM-ACCESS.md`) |
| ROM boards (any slot to 251) | `DATA FETCH "ROM:"`; BASIC5X extension ROMs |

Everything below that is not in this table is **Not yet**.

## Memory

### Standard memory expansions (dk'tronics, Dobbertin, and the rest)

- One port, the Gate Array's: write the configuration to `&7Fxx` (A15 low; use &7F00).
  `&C0` is main RAM only; `&C4` to `&C7` put one of the second 64K's four blocks at
  &4000-&7FFF; `&CC`-`&CF`, `&D4`-`&D7` and so on up to `&FC`-`&FF` reach the rest of 512K.
  Past 512K the port's high byte chooses the 512K: &7F, &7E, &7D ... (to 4MB).
  Through &7B to &78 A10 is low, where the expansion peripherals are, so there the port's low
  byte matters: BASIC5 uses &FD (an SSA-1 decodes only A10, A4 and A0; the disc controller A10
  and A7).
- Dobbertin: 64K to 512K (4164 to 41256 chips), decoded as dk'tronics. On a 464 with ROMs
  enabled its configuration 3 puts the upper ROM at &4000 too.
- **Supported.** BASIC5 runs the program in block 1 and the second 64K, and everything above
  128K is the data memory, as far as the banks go without a gap (a 576K machine starts with
  432K of it; 4032K with 4MB).

### Nova: non-volatile RAM (32K) and clock

- One port, `&FE82`, maps 8K of the NVRAM over any 8K of the CPC's memory (RAM or ROM).
  - High four bits: where. 0 = &0000, 2 = &2000, 4 = &4000 ... E = &E000.
  - Low four bits: which page. 8 = page 0, 9 = page 1, A = page 2, B = page 3. Anything else
    unmaps it.
- Four pages of 8K. The last 8 bytes of page 3 are the clock (see Clocks).
- `OUT &FE82,&68` puts page 0 at &6000-&7FFF; `OUT &FE82,0` takes it away.
- UniDOS keeps its settings there and uses it in place of main memory for FatFs.
- **Supported: its clock** (`TIME$`, `DATE$`, read and set: see Clocks).
- **Not yet: the NVRAM.** Planned:
  - The NVRAM as a drive of the data memory: tagged entries that are still there after the
    power has been off, read and written with the DATA commands. UniDOS's own pages must be
    left alone, so BASIC5 has to know which pages are its to use.

### Multiface II: 8K of RAM and a record of the hardware's settings

- Its ROM appears at &0000-&1FFF and its RAM at &2000-&3FFF, over the lower ROM.
  - Lower ROM on (`OUT &7F00,&89`), then `OUT &FEE8,&E8` puts them in; `OUT &FEEA,&EA` takes
    them out. Decoded as 1111 1110 1110 10ex (e = 0 in, 1 out).
  - Writes to its RAM do not go through to the CPC's RAM.
  - The "2+" version hides itself once its stop button has been used, until a reset.
- It watches the write-only chips and keeps what was last written, in its RAM:
  - &3FCF the Gate Array's pen number; &3FDF the border colour; &3F90-&3F9F the 16 pens' colours
  - &3FEF the Gate Array's mode byte; &3FFF the RAM configuration
  - &3CFF the CRTC's register number; &1DB0-&1DBF the CRTC's registers 0-15
  - &37FF the 8255's control byte
- **Supported: the settings as a table** (`DATA FETCH "MF2:",n,name$,value`, 42 records:
  `docs/BASIC5.md`). To read one byte BASIC5 turns interrupts off, takes the Gate Array's
  byte from the firmware's copy (C'), writes it with the lower ROM on, switches the
  Multiface in, reads, switches it out and writes the Gate Array's byte back. It tells
  there is a Multiface by the lower ROM's first three bytes changing when it is in.
  - The emulator's Multiface keeps the border at &3FD0 (&3F90 + the pen number, the border
    being pen 16) and the CRTC's registers at &3DB0, not &3FDF and &1DB0 as listed above.
    &1DB0 is inside its ROM. The table reads &3FD0 and &3DB0, and its records 41 and 42
    read &3FDF and &1DB1 so a real unit can show which is right.
- **Not yet:** its 8K of RAM as extra memory, with what is in it copied to and from R:.

## Clocks

| clock | ports | reading it |
|---|---|---|
| SYMBiFACE II | &FD15 register number, &FD14 value | write the register number, read the value (a PC-style clock: 0 seconds, 2 minutes, 4 hours, 7 day, 8 month, 9 year) |
| Nova | &FE82, then memory | map page 3; set bit 6 of its control byte to hold the registers; read them; clear it; unmap |
| Dk'tronics | &FBE0-&FBE3 (a Z80 PIO), &FBE8 | an HD146818 behind PIO port A; latch details unknown |
| M4 | &FE00, &FC00 | command C_TIME (&4324) returns "hh:mm:ss yyyy-mm-dd" |
| LambdaSpeak 3 | &FBEE | control bytes &D3 hours, &D4 minutes, &D5 seconds, &D6 year, &D7 month, &D8 date, then read |

- **SYMBiFACE II, Nova, M4, the Pi and LambdaSpeak 3: Supported** by `TIME$` and `DATE$`
  (`TIME USING 1` to `5`; `src/v5/c/time.asm`). The SYMBiFACE II's and the Nova's can be set
  (`TIME$=`, `DATE$=`); the other three are read only.
  - SYMBiFACE II, to set: bit 7 of register &0B on, load registers 4, 2, 0 (time) or 9, 8, 7
    (date) in the form register &0B says (bit 2 binary or BCD, bit 1 24 or 12 hours), bit 7 off.
  - The M4's and the Pi's give the text "hh:mm:ss yyyy-mm-dd". The Pi's is its `clock`
    service's `NOW` request.
  - The LambdaSpeak 3's: &D3 to &D8 to &FBEE, each read back about 10ms later (hours,
    minutes, seconds, year, month, date; plain numbers). Only in its Epson or DECtalk mode.
    Its set commands (&DB, &DA) speak a prompt before each byte, so BASIC5 doesn't use them.
- Nova, with page 3 at &6000 (the bytes are BCD):

      OUT &FE82,&6B
      POKE &7FF8,PEEK(&7FF8) OR &40    ' hold
      sec=PEEK(&7FF9):min=PEEK(&7FFA):hour=PEEK(&7FFB)
      day=PEEK(&7FFD):month=PEEK(&7FFE):year=PEEK(&7FFF)
      POKE &7FF8,PEEK(&7FF8) AND &3F   ' run
      OUT &FE82,0

  &7FF8's low five bits are the clock's calibration: keep them. Bit 7 is "write" (set it,
  load the registers, clear it), bit 7 of &7FF9 stops the oscillator.
- Dk'tronics: its drivers give `|ASKTIME`, `|SETTIME`, `|PEEKRTC`, `|POKERTC`, `|TIMEON`,
  `|ALARMON`. PIO port B (&FBE1) is a free 8-bit port on a 9-way plug.
- BASIC5 puts the memory's own 8 bytes at &7FF8 back after reading or setting the Nova's
  clock, in case a write to the mapped page also reaches the RAM under it.
- **Dk'tronics: Not yet** (how its latch works isn't known).

## Pointing devices

| device | where | how |
|---|---|---|
| SYMBiFACE II PS/2 mouse | &FD10 | read bytes until 0: the top two bits say what (x, y, buttons), the low six the amount |
| MultiPlay | &F990, &F991 buttons; &F992-&F995 movement | buttons bit 4 left, 5 right, 6 middle; movement signed, -8 to 7 |
| AMX Mouse | joystick 0 (keyboard row 9) | a low pulse per step on up, down, left, right; fire 2 left button, fire 1 right, fire 3 middle |
| Dk'tronics mouse | joystick 0 | as AMX, one button (fire 1) |
| Albireo USB mouse | &FE80, &FE81 (CH376) | a USB host: "boot mode" gives 3 buttons and 2 axes |

- **SYMBiFACE II and MultiPlay: Supported.** MODE 9 reads both every frame and moves the
  pointer for whichever moved. 2 counts are half a character across, 1 count a line down.
- AMX and Dk'tronics: the row must be selected, read, then deselected for every read; the
  count only changes on the deselect. Read it at 300 times a second or faster.
- **AMX, Dk'tronics and Albireo mice: Not yet.**

## Light guns

| gun | light sensor | trigger |
|---|---|---|
| Amstrad Magnum Phaser | CRTC light pen input | no line of its own: it switches the light pen input between the sensor and data bit 7 |
| Trojan Light Phazer (Plus, GX4000) | CRTC light pen input | joystick fire 2 (row 9, bit 4) |
| PlayCity's 4-pin connector | CRTC light pen input | as the Magnum, through &FBFE |

- Where the gun points: CRTC registers 16 and 17 (the address latched when the sensor saw
  light). Accuracy is one character line and two bytes across. Games blank the screen and
  light the targets one at a time.
- The Magnum's trigger, in the frame flyback: select CRTC register 17 (`OUT &BC00,17`), read
  it (`INP(&BF00)`), `OUT &FBFE,&7F` then `OUT &FBFE,&80`, read it again. Unchanged means the
  trigger is pressed.
- **Not yet.**

## Storage

### Floppy drives on the CPC's own controller

- uPD765A at `&FB7E` (status) and `&FB7F` (data); motor at `&FA7E` (bit 0).
- Double density only. Drive A: 40 tracks, one side. Drive B can be 80 tracks, two sides.
- AMSDOS and UniDOS give hidden commands (found with KL FIND COMMAND on one character):
  &81 messages on/off, &84 read sector, &85 write sector, &86 format track, &87 move track.
- **Supported:** files through the DOS; `FLOPPY d`, `FLOPPY TRACK READ / WRITE / FORMAT`
  (9 sectors of 512 bytes, through the hidden commands); `DATA FETCH "CAT:"`.
  **Not yet:** other sector sizes and counts, side 2, 80 tracks, GAP3, files on other
  machines' discs (`docs/BASIC5X.md`).

### Vortex F1 / M1 drives: a second controller, four drives

- F1-S/D and M1-S/D have their own uPD765 and drive DS0 to DS3: four drives, 80 tracks, two
  sides, 720K (704K usable in the Vortex format). 5.25" (F1) or 3.5" (M1).
- Ports:
  - 664/6128 version: `&FBF6` status, `&FBF7` data. Decoded as xxxx x0x1 xxxx 0xxr.
  - 464 version: `&FB7E`, `&FB7F` (the same as Amstrad's controller, so in its place).
  - Motor for both: `&FA7E`, bit 0.
  - The 2024 reproduction (Hans Hübner, MX4, no ROM) decodes both fully and picks one with a
    link. The original 6128-specific board's decoding is not known.
- F1-Z and M1-Z have no controller: drive B on AMSDOS, 40 tracks, one side. F1-X and M1-X
  have no controller either but come with VDOS 2.0-X in a ROM module. ParaDOS supports the
  X drives.
- LambdaSpeak 4 can stand in for a drive on either port (`&FB7E` or `&FBF6`).
- **Not yet.** Planned: a UniDOS node for the controller at &FBF6, sharing its 765 code and
  disc formats with BASIC5X.FLOPPY.

### X-MASS (IDE)

- Ports `&FD08`-`&FD0F`, fully decoded; the ATA device's own registers pass straight through.
  The same ports as the SYMBiFACE II's IDE.
- Select the device with `&FD0E` first. 8-bit transfers only (it sets that at power-on).
- **Supported through UniDOS** (its FatFs node). Nothing of BASIC5's own talks to it.

### Albireo (microSD and USB)

- A CH376 at `&FE80` (data) and `&FE81` (command write, status read). It does FAT32 itself:
  a program asks for files, not sectors, though sectors can be read too.
- Version 2.0 can be moved to `&FE40` / `&FE41`, so two can be fitted.
- Versions 1.x also have a 16C650 UART at `&FEB0`-`&FEB7` (to a PC over USB, 1.5 Mbaud).
- Seeks faster than FatFs/X-MASS under UniDOS.
- **Supported through UniDOS** (its node). Its mouse and UART: **Not yet.**

### M4 board (microSD, WiFi, ROM board)

- A command goes out a byte at a time to `&FE00`: a count, the command's two bytes, its data.
  Then any write to `&FC00` runs it. The answer is in the M4 ROM at the address held at
  `&FF02` in that ROM.
- Files: C_OPEN &4301 (mode OR &80 for real FAT mode with 10 files), C_READ &4302, C_WRITE
  &4303, C_CLOSE &4304, C_SEEK &4305, C_READDIR &4306, C_EOF &4307, C_CD &4308, C_FTELL
  &430A, C_ERASEFILE &430E, C_RENAME &430F, C_MAKEDIR &4310, C_FSIZE &4311, C_FSTAT &4316.
- Sectors: C_READSECTOR &430B and C_WRITESECTOR &430C (inside a .DSK), C_SDREAD &4314 and
  C_SDWRITE &4315 (the card itself).
- Network: C_NETSOCKET &4331, C_NETCONNECT &4332, C_NETCLOSE &4333, C_NETSEND &4334,
  C_NETRECV &4335, C_NETHOSTIP &4336, C_NETBIND &4338, C_NETLISTEN &4339, C_NETACCEPT &433A.
  Four sockets; their state is read from the table whose address is at `&FF06` in the ROM.
- Others: C_TIME &4324, C_HTTPGET &4320, C_HTTPGETMEM &4328, C_ROMWRITE &43FD, C_ROMLOW &433D.
- A ROM board of 32 slots, and it can replace the lower ROM.
- **Supported:** its sockets carry ZOSCII's `KEY` and `DATA` network words (the `BASIC5X.ZOSCII`
  ROM, `docs/ZOSCII.md`). Its files work through its own ROM or UniDOS's M4 node.
  Its clock is read by `TIME$` and `DATE$` (`TIME USING 3`: see Clocks).
  **Not yet:** HTTP, and its files driven directly.

### USIfAC II and ULIfAC

- A PIC 18F47Q10. USB stick, serial (TTL, or an ESP8266 for WiFi), DSK images (four at once,
  AMSDOS and ParaDOS formats, read and write), SNA snapshots; about 30 KB a second.
- ULIfAC adds 512K RAM and a 32-slot ROM board (256K and 16 slots together on a 664/6128,
  192K and 16 slots on a 464).
- The wiki pages give no ports. The detection method is in a forum post
  (https://www.cpcwiki.eu/forum/index.php?msg=213269) and the schematics in another
  (https://www.cpcwiki.eu/forum/index.php?msg=212833).
- **Not yet** as a device. Its RAM and ROM board are standard, so those work as any others.

## Sound

| device | ports | how |
|---|---|---|
| PlayCity | CTC &F880-&F883; right &F884 data, &F984 register; left &F888 data, &F988 register; reset &F8FF | two YMZ294s (AY compatible, no I/O registers, write only): 6 more channels. **Supported** (`SOUND USING 1` and `2`) |
| Willy OPL3 | &FEBC and &FEBE register select, &FEBD data | Yamaha OPL3: 18 FM channels |
| Willy MIDI | &FEAC data, &FEAD control and status | a SAM2695 wavetable synth. &3F to &FEAD puts it in UART mode (it answers &FE at &FEAC, status bit 6 saying a byte waits); a MIDI byte is written to &FEAC when status bit 7 is set. **Supported** for tunes (`MUSIC USING 3`) |
| AMSDAP (MSX cards) | &FFxx = the MSX card's port xx | OPL4, V9990 graphics, MP3 player, SID at &FF2A / &FF2B |
| Amdrum | &FFxx, write only | an 8-bit DAC: write unsigned samples. **Supported** for samples (`MUSIC USING 6`) |
| Digiblaster, Soundplayer | the printer port (&EFxx) | an 8-bit DAC (7 bits on a standard port): write samples |
| Music Machine | &F8F0 DAC, &F8F4 ADC read, &F8F8 ADC start, &F8EC-&F8EF MIDI (6850), &F8E8 interrupt select | sampler, DAC and MIDI. The 6850: 3 then &15 to &F8EC (reset; 8 bits, no parity, 1 stop, clock / 16), a byte to &F8ED when bit 1 of &F8EE is set. **Supported**: MIDI out for tunes and the DAC for samples (`MUSIC USING 5`) |
| Speak&SID | SID registers at &FAC0-&FADC; &FBEE control | a real SID (6581, 8580, SwinSID, ARMSID): turn it on with `OUT &FBEE,255 : OUT &FBEE,4`, then write its registers directly. **Supported** (`SOUND USING 3`) |
| CPC Booster+ | &FF02, &FF03 PWM; &FF26 stereo pair; &FF27 both | two 8-bit outputs; also two 8-bit inputs (&FF0F rate, &FF10 channel, &FF11 read) |

- PlayCity's CTC: channel 0 is the sound chips' clock (`OUT &F880,&7F : OUT &F880,1` makes
  them sound like the CPC's; 4 like a Spectrum's; left alone, like an Atari ST's). Channel 1
  counts the CRTC's CURSOR signal and raises NMI (raster interrupts). Channels 2 and 3 are
  free timers and can raise mode 2 interrupts. Use RETN and RETI.
- Speak&SID's SID: register n is port &FAC0 + n, written straight to the chip (its 1MHz clock
  comes from the card). While the SID is on, a byte to &FBEE sets the four output pins and
  their LEDs, and 255 to &FBEE turns the SID off again. A 6581 needs 12V and an 8580 9V at
  the card's own power socket; SwinSID and ARMSID need neither.
- AMSDAP and Amdrum both use &FFxx, so not together. The CPC Booster+ is at &FFxx too.
- **PlayCity and Speak&SID's SID: Supported** by `SOUND USING` (ROM D, `src/v5/d/snd.asm`).
  - `SOUND USING 1` is the PlayCity's left chip, `2` its right, `3` the SID. `SOUND`, `SQ`,
    `ON SQ`, `RELEASE`, `ENV` and `ENT` then work on that chip. `SOUND USING 0,1,2,3` makes
    twelve plain channels.
  - Counted up: twelve tone channels and three noise generators. The CPC's own chip and
    each PlayCity chip has one noise generator, shared by its three channels. The SID has
    none of its own: a voice given a noise period plays noise in place of its tone.
  - BASIC5 sets the PlayCity's clock to the CPC's (1MHz), so a tone period gives the same
    note on every chip.
  - The SID gets a pulse wave (half and half) at 1048576 / the tone period, noise in its
    place when the `SOUND` has a noise period, attack and decay 0 and the volume as the
    sustain level. The filter is off and the master volume 15. Waveforms, pulse width and
    the filter are not reached by `SOUND`.
  - The SID is switched on by the first `SOUND USING` that names chip 3, and off (the board
    back to speech) by `RUN`, `NEW` and `CLEAR`.
  - **At start-up** BASIC5 reads &FBDE (a Speak&SID answers 0 or 1) and &FBEE. With no
    speech board, or a Speak&SID, it then starts the PlayCity's timer channel 2 (&07 and 0
    to &F882), reads it twice and stops it (&03): a count that moves is a PlayCity. With
    another speech board at &FBEE it reads &F882 first: the same byte as &FBEE is the speech
    board answering there too (an SSA-1 decodes only A10, A4 and A0, and would speak whatever
    is written), so there is no PlayCity and nothing is written; any other byte and the
    PlayCity is looked for in the same way.
  - An SSA-1 and a PlayCity can not share a machine for the same reason. A Speak&SID and a
    PlayCity can: the Speak&SID decodes more of the address.
- **Not yet**, the others.

## Speech

| device | port | status | write |
|---|---|---|---|
| Amstrad SSA-1 (SP0256-AL2) | &FBEE | bit 7 = 1 idle; bit 6 = 0 ready for an allophone | allophone 0-63 |
| Dk'tronics (SP0256-AL2) | &FBFE | bit 7 = 0 ready | allophone 0-63 (6 bits wired) |
| TMPI (MEA8000) | &FBFE data, &FBFF command/status | | only A0-A7 decoded: it clashes with much else |
| Speak&SID (SpeakJet) | &FBEE; status at &FBDE in its own mode | as the SSA-1 in SSA-1 mode; at &FBDE bit 0 ready, bit 1 speaking, bit 3 buffer half full | SpeakJet allophones, or SP0256 allophones in SSA-1 mode |
| LambdaSpeak 3 | &FBEE and &FBFE (the same to it) | a "ready" byte that differs by mode (128 SSA-1, 32 its own modes, 16 serial) | bytes below 128 are speech; 128 and up are commands |

- SSA-1 and Dk'tronics: wait for ready, write the allophone, repeat. In BASIC for Dk'tronics:
  `WHILE INP(&FBFE)>127:WEND:OUT &FBFE,a`. The Dk'tronics unit runs the chip from the CPC's
  4MHz, so it speaks faster and higher than the SSA-1 (3.12MHz).
- LambdaSpeak 3 starts as an SSA-1. Commands: &FF reset, &E3 Amdrum mode (then &FFxx is a
  DAC until the power goes off), &F1 serial mode, &C9 firmware version, &C3 says which mode
  it is in, &E8 no spoken confirmations, and the clock (see Clocks). It also plays samples
  from its EEPROM and has a UART and an MP3 module.
- Speak&SID: a command is 255 then a number, sent to &FBEE (255 twice sends a real 255).
  0 reset, 2 SpeakJet mode (every byte goes to the SpeakJet), 3 SSA-1 mode, 4 SID on, 5
  serial mode, 8 the four input and output pins, 9 echo test, 11 MIDI in with the SID on.
  10 speaks a test phrase; 20, 21, 22 and 23 with a value set volume, speed, pitch and bend;
  30 reads the mode back and 99 the version, both from &FBEE.
- **LambdaSpeak 3's MIDI out: Supported** for tunes (`MUSIC USING 4`). &F1 to &FBEE (serial mode),
  &FF 30 6 (31,250 baud), &FF 16 (send each byte straight on), the MIDI bytes, then &FF 20.
  A MIDI board (TX and RX) goes on its serial pins.
- **LambdaSpeak 3's MP3 module: Supported** (`MUSIC`, `build/basic5x_music.rom`). It is a Catalex
  serial MP3 player on the board's serial port, with its own microSD card. To send it a
  command: &F1 to &FBEE (serial mode; wait for 16 to be read back after each byte), &FF then
  16 (send each byte straight on), the command's 8 bytes (a 255 sent as two), then &FF and
  20 to leave serial mode. A command is &7E, &FF, 6, the command, 0, two data bytes, &EF:
  &0F folder, file plays a file; &19, 0, 0 repeats the one playing; &16 stops; &0E pauses;
  &0D goes on; &06, 0, n is the volume (0 to 30); &09, 0, 2 selects the card.
- Speak&SID and LambdaSpeak 3 both answer at &FBEE. Fitting both needs the change to the
  boards described in their READMEs. Speak&SID's reads also overlap the USIfAC's.
- LambdaSpeak 4 (a Pico) adds the disc drive stand-in on &FB7E or &FBF6 and ROM slots.
- **Not yet.** (CPC SPEECH is a separate project.)

## Serial and network

| device | ports | how |
|---|---|---|
| M4 | &FE00, &FC00 | TCP sockets (above). **Supported** (ZOSCII) |
| Raspberry Pi, Cyborg Pi | through `cyborgpi.rom` (a UniDOS node) | **Supported** |
| CPC Booster+ | &FF04 rate, &FF05 data, &FF06-&FF07 and &FF0B settings and flags, &FF08 send, &FF1C and &FF1D its 255-byte receive buffer | RS232 and RS485 to 230400 baud. **Not yet** |
| Albireo 1.x | &FEB0-&FEB7 | a 16C650 UART to a PC. **Not yet** |
| LambdaSpeak 3 | &FBEE in serial mode | a UART behind control sequences starting &FF. **Supported** for its MP3 module (`MUSIC`); **Not yet** as a serial port |
| Speak&SID | &FBEE in serial mode (255, 5) | every byte goes out; 255,50,n sets the rate (2 is 9600, 10 is 115200), 255,51 the bits, 255,52 parity, 255,53 stop bits; 255,40 then a read gives how many bytes wait, 255,41 then a read gives one (128-byte buffer). In MIDI mode (255, 11) a read of &FBEE gives 0 for nothing or 1, and then the next read is the MIDI byte. **Not yet** |
| Music Machine | &F8EC-&F8EF | MIDI on a 6850. **Not yet** |
| USIfAC | not documented in the wiki | **Not yet** |

- CPC Booster+ rate: the value at &FF04 is 11059200 / (16 x baud) - 1, so 11 is 57600 and 5 is
  115200. With its buffer on (`OUT &FF0B,16`), `INP(&FF1C)` is how many bytes wait and
  `INP(&FF1D)` reads one. `OUT &FF08,n` sends and waits for the flags itself.

## Other

### CPC Booster+ (the rest of it)

- All at &FFxx. `INP(&FF00)` is 170 and `INP(&FF01)` is 85 when it is there.
- 512 bytes of EEPROM: &FF0C and &FF0D the address, &FF0E the byte (address 0 is its own).
- 256 bytes of RAM: &FF28 address, &FF29 byte, &FF2A byte then next address.
- A 5-bit TTL port: &FF1E direction, &FF1F output, &FF20 input.
- A multiplier: `OUT &FF21,a : OUT &FF22,b`, then `INP(&FF23)*256+INP(&FF24)` is a x b.
- A keyboard decoder: send the 10 keyboard rows to &FF12, read back one key number.
- `OUT &FF25,0` then reading &FF25 until 0 gives its version text.
- **Not yet.**

### PlayCity's timers

- A Z80 CTC is the only way on a CPC to get interrupts at a chosen rate and at a chosen
  screen line. `OUT &F880,0` first sets the low byte of the mode 2 vector.
- `OUT &F8FF,n` resets expansion hardware (the firmware does it in MC BOOT PROGRAM and MC
  START PROGRAM).
- **Not yet.** It would give EVERY and AFTER finer timing and raster-timed effects.

## Ports at a glance

| port | device |
|---|---|
| &7Fxx (and &7Exx down) | Gate Array, memory expansions |
| &BCxx-&BFxx | CRTC |
| &DFxx | upper ROM number |
| &EFxx | printer port; Digiblaster |
| &F4xx-&F7xx | 8255: AY, keyboard, joysticks (AMX and Dk'tronics mice) |
| &F880-&F883, &F884, &F888, &F984, &F988, &F8FF | PlayCity |
| &F8E8-&F8F8 | Music Machine |
| &F990-&F995 | MultiPlay |
| &FA7E | disc motor |
| &FAC0-&FADC | Speak&SID's SID |
| &FB7E, &FB7F | disc controller (Amstrad; Vortex 464 version) |
| &FBDE | Speak&SID's SpeakJet status |
| &FBE0-&FBE3, &FBE8 | Dk'tronics clock |
| &FBEE | SSA-1; LambdaSpeak; Speak&SID |
| &FBF6, &FBF7 | Vortex disc controller (664/6128) |
| &FBFE | Dk'tronics speech; TMPI data; LambdaSpeak; Magnum Phaser's trigger |
| &FBFF | TMPI command/status |
| &FC00, &FE00 | M4 |
| &FD08-&FD0F | X-MASS / SYMBiFACE II IDE |
| &FD10 | SYMBiFACE II mouse |
| &FD14, &FD15 | SYMBiFACE II clock |
| &FE40, &FE41 | a second Albireo |
| &FE80, &FE81 | Albireo |
| &FE82 | Nova |
| &FEAC, &FEAD | Willy MIDI |
| &FEB0-&FEB7 | Albireo 1.x UART |
| &FEBC-&FEBE | Willy OPL3 |
| &FEE8, &FEEA | Multiface II |
| &FFxx | Amdrum; AMSDAP; CPC Booster+ |

Clashes to know about: &FBFE is used by four things; &FBEE and &FFxx by three each; TMPI decodes so little
that it can answer to almost any port ending &FE or &FF.
