# MODE 9: windows, and pictures from lines

## WINDOWS.BAS

`RUN"WINDOWS"` on `gui.dsk` (BASIC5 with ROM D and a data memory): a Settings window with a
field, two tick boxes, a label and two buttons, and a second window that says what was last
picked. Cursor keys or a mouse (SYMBiFACE II, MultiPlay) move the pointer, COPY or the left button picks, CONTROL + COPY only reports, ESC breaks
(`CONT` comes back). OK counts clicks; Cancel or the Settings close gadget ends and prints
what the form held. `docs/GUI.md` has the statements.

## MOUSE.BAS

`RUN"MOUSE"`: press any button anywhere. It says which (left, middle, right), what it was on
(an object's number, or the screen) and counts each. Left on the close gadget ends.
`WINDOW INPUT i%,b%` is all it takes: b% is 1 left, 2 right, 3 middle.

## MENUS.BAS

`RUN"MENUS"`: a File and a Sound menu along the top and two overlapping windows. Press a
menu's title to drop it; hold a window's title bar to move it; press on a window to bring it
to the front. File has New window, Close window and Quit.

## GUI.BAS

`RUN"GUI"` on `gui.dsk` (BASIC5 with ROM D):

1. `DEMO.VDU` drawn by `GRAPHICS READ`: a menu bar, two windows, a status line, a box, a
   circle and a line. The file is the VDU protocol's word form, a command a line.
2. `DEMOL.VDU`: the same picture from the letter form, several commands a line.
3. `GRAPHICS FRAME`, `GRAPHICS FILL` and `GRAPHICS ROUND` from BASIC.

| File | What it is |
|---|---|
| `WINDOWS.BAS` | the windows program (ASCII) |
| `MOUSE.BAS` | the buttons program (ASCII) |
| `MENUS.BAS` | the menus and moving windows program (ASCII) |
| `GUI.BAS` | the pictures program (ASCII) |
| `DEMO.VDU`, `DEMOL.VDU` | the screens: text files, made by `node tools/guidemo.js` |
| `gui.dsk` | the six, on a disc: `node tools/mkdsk.js gui.dsk GUI.BAS@ascii WINDOWS.BAS@ascii MOUSE.BAS@ascii MENUS.BAS@ascii DEMO.VDU@ascii DEMOL.VDU@ascii` |

A screen file can be written in any editor. `docs/GUI.md` lists the commands.

© 2026 Cyborg Unicorn Pty Ltd
