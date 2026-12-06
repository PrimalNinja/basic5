# BASIC5's GUI: MODE 9

A windowed display for BASIC5, kept apart from BASIC's own windows (WINDOW #n in modes 0 to 2
is as it always was). This is the design as settled and how far it's built.

© 2026 Cyborg Unicorn Pty Ltd

## The design

- **A screen mode.** `MODE 9` is the GUI's mode. It's mode 2's screen: 80 columns, 640 x 200,
  two inks. Inverse does what colour would (a title bar, a selection, the default button);
  frames are the CPC's own line characters (&90-&9F); everything is on the 8 x 8 cells but the
  pointer. Any other MODE leaves it.
- **A screen is objects, not drawing.** The program makes windows and controls and changes
  their text and values; each statement is a record of a few bytes (below). The display keeps
  the objects, draws them and works the pointer.
- **A writer and a display, apart.** BASIC's statements make the records (the writer); the
  display acts on whatever records come to it. Which machine is which is how the stream is
  connected: the CPC writes and the CPC shows; the CPC writes and a Pi or a browser shows; a
  Pi writes and the CPC shows.
- **The objects are kept in R:** (the slot's data memory). That's what's drawn again after a
  Break and when a window goes.
- **Windows are drawn again from the objects** when one closes or moves. Menus and message
  boxes, which come and go on top, have the picture under them saved in R: and put back.
- **Memory slots are the applications.** Each slot has its own program, screen and R:, so
  CONTROL + 1 to 8 goes between whole screens. Nothing runs behind: what must carry on while a
  slot is away is the Pi's or a server's to do, and the slot catches up when it's back.
  `EVERY` and `AFTER` update parts of one program's screen.
- **The pointer:** the cursor keys move it (faster while held), COPY is the left button,
  CONTROL + COPY the right. It goes after 5 seconds without a move and comes back at the next
  key (which only shows it). TAB and RETURN work a form without it. A mouse drives the same
  pointer.

## Built so far (2026-12-07)

In ROM D (`src/v5/d/gui.asm`, about 5.5K; 72 bytes of ROM B for the hooks).

### Windows and controls: the interactive part

The program says what there is; the display draws it and works it. Nothing is drawn by the
program.

| Statement | What it does |
|---|---|
| `MODE 9` | the GUI's mode: mode 2's screen, no objects, the pointer in the middle |
| `WINDOW NEW id,kind,parent,x,y,w,h[,"text"]` | an object (made again in its place if the id is there already) |
| `WINDOW WRITE id,"text"` | its text changed |
| `WINDOW WRITE id,n` | its value changed |
| `WINDOW READ id,v[,t$]` | its value into v, its text into t$ |
| `WINDOW INPUT v[,b]` | waits for a press: v = the object under the pointer (0: none), b = the button: 1 left (COPY), 2 right (CONTROL + COPY), 3 middle |
| `WINDOW ERASE id` | it goes (a window: with everything in it), and the screen is drawn again |

- **Kinds:** 1 a window (frame, title bar with a close gadget, a checkerboard shadow), 2 a button, 3 a tick
  box, 4 a label, 5 a field (the numbers are CyborgOS GUI's), 11 a menu, 12 a menu's item.
- **Places** are character cells. A window's x, y are on the screen (1,1 the top left); a
  control's are from its window's top left (parent = the window's id). w and h matter for a
  window and a field (its width); the others take their size from their text. Text is 30
  characters at most; 24 objects at most; ids 1 to 255.
- **What COPY does:** a button's value counts up; a tick box's goes 0 / 1; a field is typed
  into (DEL takes a character off, RETURN ends); a window's close gadget counts its value up
  (the program decides what closing means). CONTROL + COPY does nothing to the object: the
  program is only told which.
- **The pointer:** the cursor keys, a cell across or 4 lines down a step, quicker while held.
  It goes after 5 seconds still; the next key only brings it back.
- **Menus:** a menu (kind 11) is its title: put it on the screen (parent 0, usually along row
  1) or in a window. Its items (kind 12) have the menu's id as their parent and their line in
  the menu as y (1, 2, 3 ...; a line left out is a gap). Pressing the title drops the menu;
  the line under the pointer is inverse; a press on a line shuts it and `WINDOW INPUT` gives
  that item's id (its value counts up); a press anywhere else just shuts it. What's under the
  open menu is kept in the data memory (`R:GUISAVE`) and put back, so nothing is drawn again.
- **Windows overlap, in an order.** A new window is the front one. A press anywhere on a
  window that isn't in front brings it forward (and then does what was pressed). A control
  changed in a window that's partly covered stays covered. Only the front window under the
  pointer takes a press.
- **Moving a window:** hold its title bar (the left button, or COPY) and move: its outline
  follows, kept on the screen. Let go and the window is there. The program isn't told; nothing
  is needed from it.
- **The front window's background is kept** in the data memory (`R:GUIWSAVE`), taken just
  before the window is drawn. Moving or erasing the front window puts it back, so nothing
  else is drawn again: what was under it is there at once. It's copied a screen line at a
  time (the firmware's KL LDIR reads the screen from under the ROM). One background is kept,
  the front window's. It isn't kept when it would take more than half of R:, or more than R:
  has free, or just after a window was brought forward: then moving or erasing it draws the
  whole screen again (and keeps the new front window's background on the way). When a control
  changes in a window behind, the front window's background is put back first, the control
  drawn, and the background kept afresh before the front window is drawn again, so what's
  kept is never out of date.
- **Leaving MODE 9** (MODE 0, 1 or 2) takes the GUI's entries out of the data memory (`GUI`,
  `GUISAVE`, `GUIWSAVE`) - unless a Break in `WINDOW INPUT` is waiting for CONT.
- **Memory slots:** CONTROL + 1 to 8 goes to another slot from inside `WINDOW INPUT`, and the
  screen is as it was on the way back.
- **Mice:** a SYMBiFACE II's PS/2 mouse (port &FD10) and a MultiPlay's port A and port B
  (&F990-&F995) are all looked at every frame, with nothing to set: whichever moves works
  the pointer, alongside the cursor keys. Left button = COPY, right button = CONTROL + COPY, middle = button 3 (told, like the right)
  (a MultiPlay port set for a joystick: fire picks). The pointer steps half a cell across, so its tip can sit on the middle of a
  character: two counts are a step, a count down is a line (the same distance each way). A port that doesn't answer like its mouse is left out: a SYMBiFACE stream
  that doesn't end within 32 bytes, a MultiPlay button byte with bit 7 set or a move outside
  -8 to 7.
- **Break:** ESC in `WINDOW INPUT` is a Break (LIST, edit, look around). `CONT` goes back into MODE 9 with the screen
  drawn again from the objects (whatever mode was set meanwhile); `MODE 9` typed at Ready
  draws them too.
- **Where the objects are:** a 1K entry of the slot's data memory, `R:GUI` (so each memory
  slot has its own screen). Without a data memory the WINDOW words are "Data memory full".
- WINDOW with a number, `#` or SWAP is BASIC's own WINDOW, as before.

**The protocol.** Each statement makes one record of a few bytes and hands it to the display.
These are the bytes that go down a stream when the display is another machine:

| Record | Bytes |
|---|---|
| an object | `&40 id kind parent x y w h len text` (9 + its text) |
| its text | `&41 id len text` |
| its value | `&42 id lo hi` (4) |
| gone | `&43 id` (2) |

Back the other way (what `WINDOW INPUT` gives): `id button`, and a changed value or text is
read with the same ids.

`examples/gui/WINDOWS.BAS` (`RUN"WINDOWS"` on `gui.dsk`): a form with a field, two tick
boxes, two buttons and a second window. `MOUSE.BAS`: which button was pressed (left, middle,
right) and on what, with a count of each. `MENUS.BAS`: two menus, windows that overlap,
come to the front and move, and windows made and closed from a menu.

### Drawing words

| Statement | What it does |
|---|---|
| `GRAPHICS FRAME x,y,w,h` | an outlined box, x, y its bottom left (any mode; the graphics pen) |
| `GRAPHICS FILL x,y,w,h` | a filled box (on whole cells it's the firmware's fast fill) |
| `GRAPHICS ROUND x,y,r` | a circle |
| `GRAPHICS READ "file"` | a picture drawn from a text file of VDU lines (the current drive, `PI:`, or `"R:tag"` / `"S:tag"` from the data memory) |

`GRAPHICS READ` takes the VDU protocol's lines (CyborgOS's `tools/vdu`), word form or letter
form: MODE m, CLS c, PRINT p, PRINT; t, LOCATE l, PEN f, PAPER a, INK i, BORDER b, STREAM s,
WINDOW w, ORIGIN h, MOVE v, DRAW d, PLOT x, GPEN g, CLG e, BOX r, FILL u, CIRCLE o. TITLE,
ZONE and CHECKPOINT are passed over. A line is 255 characters at most. It's a way to show a
picture made elsewhere; the windowing doesn't use it.

## Next

1. `GRAPHICS WRITE "to"`: the records sent to a Pi or through the M4 as well as (or instead
   of) drawn here; `GRAPHICS READ` taking records live, so the CPC is the display for a
   program somewhere else. (The display moves and orders windows itself: a `move` and a `front`
   record carry that to another display.)
2. TAB and RETURN to work a form without the pointer; a default button.
3. Lists, gauges, sliders, cycle buttons (kinds 6 to 10); a pop-up list for a field.
4. `WINDOW INPUT` letting EVERY and AFTER run while it waits.
