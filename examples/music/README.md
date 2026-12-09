# MUSIC: MP3 tracks under a program's own sound

`build/basic5x_music.rom` goes in any ROM slot from 1 to 251 (`docs/BASIC5X.md`). Its `MUSIC`
commands tell a player that already holds the files which track to play:

- a LambdaSpeak 3's MP3 module, from the microSD card in it, or
- the Pi, with `cyborgpi.rom` under UniDOS.

The card (or the Pi's store, under `MUSIC/MP3/`) has folders `01` to `99`, each with files
`001.MP3` to `255.MP3`. `MUSIC PLAY 3,2` is folder `02`'s `003.MP3`. A game keeps to one
folder number, so several games' music can share a card.

- `MUSIC.BAS` sets the volume, loops folder 01's track 1, plays five notes on the CPC's own
  chip over it and stops the track.

`music.dsk` has it: `RUN "MUSIC"`. With no player fitted the `MUSIC` commands do nothing and
the notes still play.

## Tunes and samples from the data memory

`MUSIC PLAY "R:name"` plays a file the CPC holds itself (`docs/BASIC5X.md`):

- a MIDI tune on Willy's MIDI (`MUSIC USING 3`), a LambdaSpeak 3's MIDI out (4) or the Music
  Machine (5). The program waits while it plays; ESC stops it.
- a sample on the Music Machine's DAC (5), an Amdrum (6) or the CPC's own sound chip (7).

The files are made on a PC and loaded into the data memory:

- `node tools/mkmusic.js TUNE.MID TUNE.B5M`
- `node tools/mkmusic.js DRUM.WAV DRUM.B5S --rate=8000`
- `DATA LOAD "R:TUNE","TUNE.B5M"`

`TUNES.BAS` (`RUN "TUNES"`) loads both, plays the drum four times on the CPC's own chip and
then the tune on Willy's MIDI: change lines 40 and 70 for other devices. It needs expansion
memory for the data memory. `TUNE.MID` and `DRUM.WAV` are the sources
(`node tools/mkmusicdemo.js` makes them again).
