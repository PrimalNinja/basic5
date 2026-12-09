# TIME$ and DATE$: the clocks

`TIME$` is "HH:MM:SS" and `DATE$` "YYYY-MM-DD", from a SYMBiFACE II's clock, a Nova's, the
M4's, the Pi's or a LambdaSpeak 3's. The first use looks for one (not the LambdaSpeak's);
`TIME USING n` says which (1 to 5 in that order, 0 for none). With no clock `TIME$` counts
from the firmware's timer and `DATE$` is empty until it is given one.

- `CLOCK.BAS` prints the date and time once a second, five times.

`clock.dsk` has it: `RUN "CLOCK"`.

To set the SYMBiFACE II's or the Nova's: `TIME$="12:30:00"` and `DATE$="2026-12-07"`. To put
the M4's network time in the Nova:

    TIME USING 3:t$=TIME$:d$=DATE$:TIME USING 2:TIME$=t$:DATE$=d$
