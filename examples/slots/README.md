# Memory slots as tabs

`RUN "TABS"` on `slots.dsk` (BASIC5 with ROMs C and D, 576K or more).

An application made of two programs, each in its own memory slot, used like tabs in a
browser: each has its own menus, windows and variables, and the buttons along the bottom of
the screen go between them.

- `TABS.BAS` is tab 1 (slot 1): a File and a Colour menu, a window with two fields and a tick
  box. As it starts it loads the other tabs into their slots, staying on the screen itself and
  showing how far it has got (`RUN "TAB2",2,2`: the file goes into slot 2 if that slot hasn't
  run yet, and slot 2 runs it the first time it's gone to). Its `Tab 2` button is `MEMORY SWAP 2`.
- `TAB2.BAS` is tab 2 (slot 2): an Edit menu and a window with a counter. Its `Tab 1` button
  is `MEMORY SWAP 1`.
- Each tab is as it was left: what was typed in tab 1's fields, tab 2's count, where each
  one's windows were moved to.
- CONTROL + 1 and CONTROL + 2 go between them too.

TABS makes the two slots itself (`MEMORY USING 2`, after emptying R:) the first time it's run;
after that the lines are passed over (they're refused once slot 2 has run), and a tab that is
already going is left as it is. File, Quit ends tab 1; tab 2 stays in its slot.

More tabs: a slot each (`MEMORY USING 4` or `8`: the windows need data memory, so more than
576K for four slots), `nt%` in line 278 the number of tabs, a `TABn.BAS` for each and a button
for each (`MEMORY SWAP n`).

The disc: `node tools/mkdsk.js slots.dsk TABS.BAS@ascii TAB2.BAS@ascii`.

© 2026 Cyborg Unicorn Pty Ltd
