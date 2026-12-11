' SPRCOMP - BASIC5's sprite compiler. A .SPR image (the same file the Pi's displays use) made
' into a compiled sprite for one screen mode: NAME.SC0, NAME.SC1 or NAME.SC2. BASIC5's own VDP
' (ROM C: GRAPHICS "cpc" / "asic") draws it straight from S:, after
'   DATA LOAD "S:NAME.SPR","NAME.SC0" : SPRITE USE n,"name"
' The file's layout is in docs/SPRITES.md (BASIC5). This version makes method 0: XOR (each
' frame at each pixel shift in a byte, and a stamp of each frame).
' NTC BASIC, platform cpcfw (CPC firmware, files through AMSDOS). RUN"SPRCOMP.
' (c) 2026 Cyborg Unicorn Pty Ltd
Option PressAnyKeyOnEnd "Press a key"
Option Explicit
Option ROM Enable 7

Const VWRAP = &H508        ' ROM C's row step past a character row (the compiled code calls it)
Const VER = 1              ' the layout's version
Const HOFS = 38            ' the header's size: the code offsets start here
Const MAXOUT = 16384       ' an S: entry is one 16K page

' One array holds the .SPR file and then its pixels a byte each: the file's pixel bytes are moved
' to the array's end and spread out from its start (LoadSpr). A second 8K array for the pixels
' put the program's top at &A529; a machine with many ROMs has their RAM below that, and the
' program must fit under &A000 (tools/sprcompbuild.js stops the build if it doesn't).
Dim sp(8447) As Byte       ' the .SPR file (8192 pixels at 8 bits, its header and sequence); then its pixels, a byte each (the pen)
Dim hd(3) As Byte          ' the file's bytes 8 to 11 (they go into the compiled sprite's header)
Dim ob(16383) As Byte      ' the compiled sprite being made
Dim rw(39) As Byte         ' a row's bytes
Dim sq(15) As Byte         ' the sequence
Dim pw(7) As Integer       ' 1, 2, 4 ... 128
Dim pb(3) As Integer       ' the mode's bit for each pen bit (left pixel)
Dim pm(3) As Integer       ' the mode's pixel masks
Dim w As Integer, h As Integer, n As Integer, bpp As Integer, dly As Integer, nsq As Integer
Dim md As Integer, sh As Integer, wb As Integer, npb As Integer, npm As Integer, pmask As Integer
Dim op As Integer, over As Integer
Dim nm As String, ms As String, c As String
Dim i As Integer, k As Integer, r As Integer, ln As Integer

For i = 0 To 7 : pw(i) = 2 ^ i : Next

Print "SPRCOMP - BASIC5 sprite compiler"
Print "NAME.SPR to NAME.SC0 / SC1 / SC2"
Print
Do
  Input "Image (Enter ends)"; nm
  If nm = "" Then Exit Do
  nm = UCase$(nm)
  If LoadSpr(nm & ".SPR") Then
    Input "Modes (0, 1, 2: e.g. 01)"; ms
    For k = 1 To Len(ms)
      c = Mid$(ms, k, 1)
      If c >= "0" And c <= "2" Then
        ln = Compile(Asc(c) - 48)
        If ln < 0 Then
          Print nm; ".SC"; c; ": more than 16K"
        Else
          r = FileSystem.Save(nm & ".SC" & c, VarPtr(ob), ln)
          If r < 0 Then
            Print nm; ".SC"; c; ": not saved ("; r; ")"
          Else
            Print nm; ".SC"; c; " "; ln; " bytes"
          End If
        End If
      End If
    Next
  End If
  Print
Loop
End

' the .SPR into w, h, n, dly, the sequence and the pixels. False (and why) if it can't be.
Function LoadSpr(fn As String) As Boolean
  Dim r As Integer, p As Integer, cnt As Integer, j As Integer, b As Integer, steps As Integer
  Dim t As Integer, need As Integer, q As Integer
  LoadSpr = False
  r = FileSystem.Load(fn, VarPtr(sp), 8448)
  If r < 0 Then
    Print "Can't load "; fn; " ("; r; ")"
    Exit Function
  End If
  If sp(0) <> 83 Or sp(1) <> 80 Or sp(2) <> 82 Or sp(3) <> 1 Then
    Print fn; " isn't a .SPR file"
    Exit Function
  End If
  w = sp(4) : h = sp(5) : n = sp(6) : bpp = sp(7) : dly = sp(12)
  If w < 1 Or w > 64 Or h < 1 Or h > 64 Or n < 1 Then
    Print fn; ": a bad size"
    Exit Function
  End If
  If bpp <> 1 And bpp <> 4 And bpp <> 8 Then
    Print fn; ": a bad bits a pixel"
    Exit Function
  End If
  cnt = w * h * n
  If cnt > 8192 Or cnt < 0 Then
    Print fn; ": more than 8192 pixels"
    Exit Function
  End If
  steps = sp(13)
  p = 14
  nsq = 0
  For j = 1 To steps
    If nsq < 16 Then
      sq(nsq) = sp(p)
      nsq = nsq + 1
    End If
    p = p + 2
  Next
  If nsq = 0 Then
    b = n
    If b > 15 Then b = 15
    For j = 1 To b : sq(nsq) = j : nsq = nsq + 1 : Next
    sq(nsq) = 255 : nsq = nsq + 1
  End If
  ' the file's bytes the pixels take
  If bpp = 8 Then
    need = cnt
  ElseIf bpp = 4 Then
    need = (cnt + 1) \ 2
  Else
    need = (cnt + 7) \ 8
  End If
  If p + need > r Then
    Print fn; ": the pixels are short"
    Exit Function
  End If
  For j = 0 To 3 : hd(j) = sp(8 + j) : Next
  ' those bytes moved to the array's end (from the last one down: the two places may overlap)...
  q = 8448 - need
  For j = need - 1 To 0 Step -1 : sp(q + j) = sp(p + j) : Next
  ' ...and spread out from its start, a pixel a byte. The pixel being written is always below the
  ' byte being read: 8448 is more than twice 4096 (4 bits) and more than eight times 1024 (1 bit)
  p = q
  j = 0
  Do While j < cnt
    b = sp(p) : p = p + 1
    If bpp = 8 Then
      sp(j) = b And 15 : j = j + 1
    ElseIf bpp = 4 Then
      sp(j) = b \ 16 : j = j + 1
      If j < cnt Then sp(j) = b And 15 : j = j + 1
    Else
      For t = 7 To 0 Step -1
        If j < cnt Then
          If (b And pw(t)) <> 0 Then sp(j) = 1 Else sp(j) = 0
          j = j + 1
        End If
      Next
    End If
  Loop
  LoadSpr = True
End Function

' a byte into the compiled sprite
Sub PutB(ByVal v As Integer)
  If op < MAXOUT Then
    ob(op) = v And 255
    op = op + 1
  Else
    over = 1
  End If
End Sub

Sub PutW(ByVal at As Integer, ByVal v As Integer)
  ob(at) = v And 255
  ob(at + 1) = (v \ 256) And 255
End Sub

' the bits of pen pn's pixel at place pl (0: the left) in a byte of this mode
Function PenBits(ByVal pn As Integer, ByVal pl As Integer) As Integer
  Dim j As Integer, v As Integer
  v = 0
  For j = 0 To npb - 1
    If (pn And pw(j)) <> 0 Then v = v Or pw(pb(j) - pl)
  Next
  PenBits = v
End Function

' the mask of the pixels a byte's bits have (any of a pixel's bits: all of them)
Function PixMask(ByVal bits As Integer) As Integer
  Dim j As Integer, v As Integer
  If md = 2 Then
    PixMask = bits
    Exit Function
  End If
  v = 0
  For j = 0 To npm - 1
    If (bits And pm(j)) <> 0 Then v = v Or pm(j)
  Next
  PixMask = v
End Function

' the image compiled for mode m into ob: its length, or -1 if it's more than 16K
Function Compile(ByVal m As Integer) As Integer
  Dim nofs As Integer, f As Integer, cs As Integer, y As Integer, x As Integer, cx As Integer
  Dim pn As Integer, frst As Integer, lst As Integer, strt As Integer, dr As Integer, en As Integer
  Dim cc As Integer, b As Integer, cend As Integer, ccol As Integer, fpix As Integer, rp As Integer
  Dim stamp As Integer, j As Integer, raw As Integer
  md = m
  If m = 0 Then
    sh = 2 : npb = 4 : pb(0) = 7 : pb(1) = 3 : pb(2) = 5 : pb(3) = 1
    npm = 2 : pm(0) = &HAA : pm(1) = &H55 : pmask = 15
  ElseIf m = 1 Then
    sh = 4 : npb = 2 : pb(0) = 7 : pb(1) = 3
    npm = 4 : pm(0) = &H88 : pm(1) = &H44 : pm(2) = &H22 : pm(3) = &H11 : pmask = 3
  Else
    sh = 8 : npb = 1 : pb(0) = 7 : npm = 0 : pmask = 1
  End If
  wb = (w + 2 * sh - 2) \ sh
  nofs = n * (sh + 1)
  raw = HOFS + nofs * 2
  over = 0
  ' the header
  For j = 0 To raw - 1 : ob(j) = 0 : Next
  ob(0) = w : ob(1) = h : ob(2) = n : ob(3) = wb : ob(4) = sh : ob(5) = m
  If dly = 0 Then ob(6) = 1 Else ob(6) = dly
  ob(7) = nsq
  For j = 0 To nsq - 1 : ob(8 + j) = sq(j) : Next
  For j = 0 To 3 : ob(24 + j) = hd(j) : Next
  PutW 28, raw
  ob(30) = 83 : ob(31) = 67                   ' "SC"
  ob(32) = VER : ob(33) = 0                   ' the version; method 0: XOR (off = on, nothing kept)
  PutW 34, VWRAP
  PutW 36, 0                                  ' bytes kept for each sprite and screen: none
  ' the pixels, a byte each
  op = raw
  fpix = w * h
  For j = 0 To fpix * n - 1 : PutB sp(j) : Next
  ' each frame at each shift, then its stamp
  For f = 0 To n - 1
    For cs = 0 To sh
      If cs = sh Then stamp = 1 Else stamp = 0
      PutW HOFS + (f * (sh + 1) + cs) * 2, op
      cend = op : ccol = 0
      For y = 0 To h - 1
        For j = 0 To 39 : rw(j) = 0 : Next
        If stamp Then cx = 0 Else cx = cs
        rp = f * fpix + y * w
        For x = 0 To w - 1
          pn = sp(rp + x) And pmask
          If pn <> 0 Then rw(cx \ sh) = rw(cx \ sh) Or PenBits(pn, cx Mod sh)
          cx = cx + 1
        Next
        frst = -1 : lst = -1
        For j = 0 To wb - 1
          If rw(j) <> 0 Then
            If frst < 0 Then frst = j
            lst = j
          End If
        Next
        If frst >= 0 Then
          If Abs(ccol - lst) >= Abs(ccol - frst) Then
            strt = frst : dr = 1
          Else
            strt = lst : dr = -1
          End If
          en = frst + lst - strt
          cc = strt
          Do
            b = rw(cc)
            If b <> 0 Then
              Do While ccol <> cc
                If ccol < cc Then
                  PutB &H23 : ccol = ccol + 1      ' INC HL
                Else
                  PutB &H2B : ccol = ccol - 1      ' DEC HL
                End If
              Loop
              If stamp Then
                j = PixMask(b)
                If j = 255 Then
                  PutB &H36 : PutB b               ' LD (HL),n
                Else
                  PutB &H7E : PutB &HE6 : PutB 255 - j : PutB &HF6 : PutB b : PutB &H77
                End If                             ' LD A,(HL) / AND m / OR n / LD (HL),A
              Else
                PutB &H7E : PutB &HEE : PutB b : PutB &H77   ' LD A,(HL) / XOR n / LD (HL),A
              End If
            End If
            If cc = en Then Exit Do
            cc = cc + dr
          Loop
          cend = op
        End If
        ' the step down a line: LD A,H / ADD A,8 / LD H,A / AND &38 / CALL Z,VWRAP
        PutB &H7C : PutB &HC6 : PutB 8 : PutB &H67 : PutB &HE6 : PutB &H38
        PutB &HCC : PutB VWRAP And 255 : PutB VWRAP \ 256
      Next
      op = cend                                    ' RET after the last row with any
      PutB &HC9
    Next
  Next
  If over Then Compile = -1 Else Compile = op
End Function
