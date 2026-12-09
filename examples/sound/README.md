# SOUND USING: more sound chips

`SOUND USING` sends BASIC's `SOUND` to chips beyond the CPC's own: a PlayCity's two (chips 1
and 2, its left and right outputs) and a Speak&SID's SID (chip 3). A chip that is not fitted
is ignored, so these run on any machine. Needs ROM D.

- `CHIPS.BAS` plays the same four notes on each chip in turn with `SOUND USING c`. The
  channel numbers and `SQ()` work on whichever chip is chosen.
- `TWELVE.BAS` lists all four chips (`SOUND USING 0,1,2,3`), which makes channels 1 to 12.
  It queues a note on each with +64 (hold), then `RELEASE 0` starts them together.
- `EFFECT.BAS` plays a tune on the PlayCity from an `EVERY` subroutine while the main
  program makes noise effects on the CPC's own chip. The subroutine's `SOUND USING 1` is
  undone by its `RETURN`, so the main program never has to set the chip back.

`sound.dsk` has them: `RUN "CHIPS"`, `RUN "TWELVE"`, `RUN "EFFECT"`.
