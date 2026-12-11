# tools/b5run.py - runs a BASIC5 test script on a CPC 6128 (or 6128 Plus) in the Caprice32
# libretro core, with a chosen set of upper ROMs, typing at the keyboard like a person does,
# and writes what the screen shows (as text) and digests of RAM ranges to an output file.
# © 2026 Cyborg Unicorn Pty Ltd
#
#   python3 tools/b5run.py script.tst out.txt [--rom=slot:file,...] [--model=6128|6128+]
#       [--disc=file.dsk] [--png=prefix] [--core=path] [--ram=64|128|192|576] [--absent=hex]
#       [--cosd=DIR: a CPC-CPLink at &FD80 to a cosd started from DIR (CyborgOS for the Pi)]
#       [--m4=ADDR[,slot]: an M4 board's network side (its sockets, at this machine's ADDR, e.g. 127.0.0.2;
#        its ROM in the slot, 4 if none is given)]
#       [--lots: each 512K lot of an expansion over 512K has its own latch on its own port (&7F down to &78),
#        as the real boards do: a bank left on in one lot stays on until &C0 is written to that lot's port]
#       [--snd=N: sound boards fitted (1 a PlayCity, 2 a Speak&SID, 4 a LambdaSpeak 3, 8 Willy's MIDI, 16 a Music
#        Machine, 32 an Amdrum, 64 the CPC's own sound chip's data logged, 128 none, 256 an Amstrad SSA-1 speech
#        synthesizer (it decodes only A10, A4 and A0); added together)]
#       [--clk=N: clocks fitted (1 a SYMBiFACE II's, 2 a Nova's; added together). Each starts at 12:34:56 on 2026-12-07.
#        The M4's (--m4) and the LambdaSpeak's (--snd=4) give the same]
#       [--mf2: a Multiface II fitted (its ROM empty)]
#       [--linkfloat=HEX: no CPC-CPLink fitted, and its two ports (&FD80, &FD81) read as this value: a real machine's
#        bus where nothing answers isn't always &FF]
#       [--vortex: the disc controller at a Vortex 664/6128 board's ports (&FBF6/&FBF7) instead of the Amstrad ones]
#       [--lower=file: this lower ROM (firmware) in place of the core's own; env B5LOWER the same]
#       (env B5SLOW=N: every wait, and until's limit, N times as long: a slower firmware's timing)
#       [--cart=file.cpr: (6128+) this cartridge in place of the core's system one; env B5CART the same]
#       (the screen's text is read with the font at &3800 of the lower ROM in use)
#
# A script is one command a line (# starts a comment):
#   wait N           run N frames (50 a second)
#   type TEXT        type TEXT: | is Return, ~ is Escape, \| a bar, \\ a backslash; upper case letters are
#                    typed with Shift (BASIC sees them as upper case), lower case without
#   until TEXT [N]   run frames until TEXT shows on the screen (at most N frames, default 3000),
#                    then 10 more
#   text             write the screen's text (40x25, mode 1) to the output
#   text2            the same for a mode 2 screen (80x25)
#   pipng NAME       (with --cosd) the Pi's VDP screen as the viewer page draws it, to PREFIX_NAME.png
#   speech           (with --snd=256) the bytes the SSA-1 has been sent since the last speech: how many, and
#                    how many went to each port (by its high byte)
#   sndlog           (with --snd) the writes to the sound boards since the last sndlog: a line for each frame
#                    that had any, +N the frames since the line before; L and R the PlayCity's left and right
#                    chips (register=value), S the SID (register=value), E a byte to &FBEE, C the PlayCity's CTC
#   sndsum           (with --snd) those writes counted instead: a line for each port (how many, a digest, the
#                    first 12 bytes) and the frames they took. W Willy's MIDI, M the Music Machine's 6850 (Md its
#                    DAC), A an Amdrum, P the CPC's sound chip's data (--snd: 8 Willy, 16 Music Machine, 32 Amdrum, 64 chip)
#   m4log            (with --m4) the M4 commands given since the last m4log (the command's word, its first bytes)
#   pistate          (with --cosd) the Pi's last VDP frame: its sprites (id x y pattern flags), a line
#   ram A B          write a digest (and the length) of the main RAM from A up to B (hex)
#   dump A B         write the main RAM bytes from A up to B (hex) to the output, 32 a line
#                    (past &FFFF: the expansion's banks, 64K each, bank 0 at &10000)
#   poke A BYTES     write BYTES (hex) into the RAM from A (hex, as dump)
#   png NAME         a screenshot (prefix_NAME.png) when --png is given
#   reset            the reset button (WinAPE's CONTROL+F9): the hardware and the processor reset; the RAM is not
#                    cleared (a real CPC's isn't)
#   note TEXT        writes TEXT to the output
#   keydown CODE..   hold those libretro keys (13 Return) until keyup
#   trace N [K [SP [RAM [PC [ROM [WATCH [SEL]]]]]]] single-step N instructions, write the last K
#                    with their ROM and symbol (stopping when the stack pointer goes below SP, PC
#                    goes into RAM from RAM up, PC reaches PC in upper ROM ROM, the main RAM byte at
#                    WATCH changes, or upper ROM SEL (decimal) is selected; hex, - to skip one)
#   prof N [K]       run N instructions and write the top K routines by time (NOPs) and share
#   regs             the Z80's registers, the upper ROM selected and the top of the stack
import os, sys, struct, zlib, hashlib, re, subprocess, time, ctypes as C

class retro_game_info(C.Structure):
    _fields_ = [('path', C.c_char_p), ('data', C.c_void_p), ('size', C.c_size_t), ('meta', C.c_char_p)]
class retro_variable(C.Structure):
    _fields_ = [('key', C.c_char_p), ('value', C.c_char_p)]
ENVCB = C.CFUNCTYPE(C.c_bool, C.c_uint, C.c_void_p)
VIDEOCB = C.CFUNCTYPE(None, C.c_void_p, C.c_uint, C.c_uint, C.c_size_t)
AUDIOCB = C.CFUNCTYPE(None, C.c_int16, C.c_int16)
AUDIOBATCHCB = C.CFUNCTYPE(C.c_size_t, C.c_void_p, C.c_size_t)
POLLCB = C.CFUNCTYPE(None)
INPUTCB = C.CFUNCTYPE(C.c_int16, C.c_uint, C.c_uint, C.c_uint, C.c_uint)
KBCB = C.CFUNCTYPE(None, C.c_bool, C.c_uint, C.c_uint32, C.c_uint16)
LOGCB = C.CFUNCTYPE(None, C.c_int, C.c_char_p, C.c_void_p, C.c_void_p, C.c_void_p, C.c_void_p)

SHIFT = 304     # RETROK_LSHIFT
# a CPC character -> (libretro key, shift): the core maps keys by their place on the keyboard
KEYS = {' ': (32, 0), ',': (44, 0), '<': (44, 1), '.': (46, 0), '>': (46, 1),
        ':': (59, 0), '*': (59, 1), ';': (39, 0), '+': (39, 1), '-': (45, 0), '=': (45, 1),
        '^': (61, 0), '@': (91, 0), '|': (91, 1), '[': (93, 0), '{': (93, 1), ']': (92, 0), '}': (92, 1),
        '\\': (96, 0), '`': (96, 1), '/': (47, 0), '?': (47, 1),
        '!': (49, 1), '"': (50, 1), '#': (51, 1), '$': (52, 1), '%': (53, 1), '&': (54, 1), "'": (55, 1),
        '(': (56, 1), ')': (57, 1), '_': (48, 1)}
for c in '0123456789': KEYS[c] = (ord(c), 0)
for c in 'abcdefghijklmnopqrstuvwxyz': KEYS[c] = (ord(c), 0); KEYS[c.upper()] = (ord(c), 1)

class CPC:
    def __init__(self, disc, core, opts):
        self.opts = dict((k.encode(), C.create_string_buffer(v.encode())) for k, v in opts.items())
        self.lib = C.CDLL(core)
        self.fmt = 0; self.frame = None; self.w = self.h = self.pitch = 0
        d = os.path.dirname(os.path.abspath(disc))
        self.dirbuf = C.create_string_buffer(d.encode())
        self.sysbuf = C.create_string_buffer(os.path.dirname(os.path.abspath(core)).encode())
        self._log = LOGCB(lambda *a: None)
        self._cbs = [ENVCB(self.env), VIDEOCB(self.video), AUDIOCB(lambda l, r: None), AUDIOBATCHCB(lambda d, n: n), POLLCB(lambda: None), INPUTCB(self.inp)]
        self.keys = set(); self.kb = None; self.down = set()
        self.lib.retro_set_environment(self._cbs[0])
        self.lib.retro_set_video_refresh(self._cbs[1])
        self.lib.retro_set_audio_sample(self._cbs[2])
        self.lib.retro_set_audio_sample_batch(self._cbs[3])
        self.lib.retro_set_input_poll(self._cbs[4])
        self.lib.retro_set_input_state(self._cbs[5])
        self.lib.retro_init()
        self._path = os.path.abspath(disc).encode()
        if not self.lib.retro_load_game(C.byref(retro_game_info(self._path, None, 0, None))):
            raise RuntimeError('the core did not load ' + disc)
        self.lib.retro_get_memory_data.restype = C.c_void_p
        self.lib.retro_get_memory_size.restype = C.c_size_t
        self.syms = dict((l.split()[2], int(l.split()[0], 16)) for l in subprocess.check_output(['nm', core]).decode().splitlines() if len(l.split()) == 3)
        self.base = C.cast(self.lib.retro_run, C.c_void_p).value - self.syms['retro_run']
    def env(self, cmd, data):
        cmd &= 0xffff
        if cmd in (9, 31):
            C.cast(data, C.POINTER(C.c_void_p))[0] = C.addressof(self.sysbuf if cmd == 9 else self.dirbuf); return True
        if cmd == 12: self.kb = KBCB(C.cast(data, C.POINTER(C.c_void_p))[0]); return True
        if cmd == 10: self.fmt = C.cast(data, C.POINTER(C.c_int))[0]; return True
        if cmd == 3: C.cast(data, C.POINTER(C.c_bool))[0] = True; return True
        if cmd == 27: C.cast(data, C.POINTER(C.c_void_p))[0] = C.cast(self._log, C.c_void_p).value; return True
        if cmd == 15:
            v = C.cast(data, C.POINTER(retro_variable))
            if v[0].key in self.opts: v[0].value = C.cast(self.opts[v[0].key], C.c_char_p); return True
            v[0].value = None; return False
        return False
    def inp(self, port, dev, idx, key):
        return 1 if dev == 3 and key in self.keys else 0
    def video(self, data, w, h, pitch):
        if data: self.w, self.h, self.pitch = w, h, pitch; self.frame = C.string_at(data, pitch * h)
    def step(self):
        if self.kb:
            for c in self.keys - self.down: self.kb(True, c, 0, 0)
            for c in self.down - self.keys: self.kb(False, c, 0, 0)
            self.down = set(self.keys)
        self.lib.retro_run()
    def ram(self, addr, n):
        p = self.lib.retro_get_memory_data(2)
        return C.string_at(p + addr, n)
    def crtc(self, r):
        return C.c_ubyte.from_address(self.base + self.syms['CRTC'] + 137 + r).value
    def png(self, path):
        w, h = self.w, self.h; rows = []
        for y in range(h):
            line = bytearray([0]); off = y * self.pitch
            for x in range(w):
                if self.fmt == 1:
                    v = struct.unpack_from('<I', self.frame, off + x * 4)[0]; line += bytes([(v >> 16) & 255, (v >> 8) & 255, v & 255])
                else:
                    v = struct.unpack_from('<H', self.frame, off + x * 2)[0]; line += bytes([(v >> 11) << 3, ((v >> 5) & 63) << 2, (v & 31) << 3])
            rows.append(bytes(line))
        def chunk(t, d): c = struct.pack('>I', len(d)) + t + d; return c + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
        open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(b''.join(rows), 6)) + chunk(b'IEND', b''))

FONT = {}
GLYPHS = {}
def load_font(core, lower=None):
    if lower: data = lower
    else:
        h = os.path.join(os.path.dirname(os.path.abspath(core)), 'cap32', 'rom', '6128.h')
        if os.path.exists(h): data = bytes(int(x, 16) for x in re.findall(r'0x([0-9a-fA-F]{2})', open(h).read()))
        else:               # (the core without its source beside it, as tools/cap32 has it: the same font is in the new lower ROM, at &3800)
            data = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lowrom', 'build', 'lowrom.rom'), 'rb').read()
    FONT.clear(); GLYPHS.clear()
    for c in range(32, 127):
        g = tuple(data[0x3800 + c * 8:0x3800 + c * 8 + 8])
        FONT[g] = chr(c); GLYPHS[c] = g
        FONT[tuple(255 - b for b in g)] = chr(c)     # the cursor's inverted cell reads the same

# the screen as text (mode 1: 40x25, mode 2: 80x25), following the hardware scroll (CRTC R12/R13)
def screen_text(m, mode=1):
    r12, r13 = m.crtc(12), m.crtc(13)
    page = (r12 & 0x30) << 10
    off = (((r12 & 3) << 8) | r13) * 2
    ram = m.ram(page, 0x4000)
    rows = []
    for y in range(25):
        line = ''
        for x in range(40 if mode == 1 else 80):
            cell = []
            for r in range(8):
                if mode == 2:
                    cell.append(ram[0x800 * r + ((off + 80 * y + x) & 0x7FF)]); continue
                a = 0x800 * r + ((off + 80 * y + 2 * x) & 0x7FF)
                b0, b1 = ram[a], ram[(a & 0x3800) | ((a + 1) & 0x7FF)]
                v = 0
                for i in range(4): v = (v << 1) | (((b0 >> (7 - i)) | (b0 >> (3 - i))) & 1)
                for i in range(4): v = (v << 1) | (((b1 >> (7 - i)) | (b1 >> (3 - i))) & 1)
                cell.append(v)
            cell = tuple(cell)
            line += FONT.get(cell, '?' if any(cell) else ' ')
        rows.append(line.rstrip())
    return rows

SYMS = {}
def load_syms(f):
    import bisect
    for l in open(f):
        mm = re.match(r'^(ROM([ABC])\.)?([A-Za-z_][\w]*): EQU 0x([0-9A-F]+)', l)
        if mm and mm.group(2):
            SYMS.setdefault(mm.group(2), []).append((int(mm.group(4), 16), mm.group(3)))
    for k in SYMS: SYMS[k].sort()
def symname(pc, rom, cfg):
    import bisect
    if ((pc < 0x4000 and not (cfg & 4)) or 0xB800 <= pc < 0xBB00) and 'L' in SYMS: lst = SYMS['L']    # the lower ROM's (--lower; and its high kernel)
    elif pc < 0xC000 or (cfg & 8): return ''
    else: lst = SYMS.get('ABC'[rom] if rom < 3 else '?', [])
    i = bisect.bisect_right(lst, (pc, 'zzzz')) - 1
    return '%s+%d' % (lst[i][1], pc - lst[i][0]) if i >= 0 else ''
def load_lower_syms(f):
    # a --lower ROM's symbols (its .sym beside it, lowrom.sym): the code below &4000, not locals
    for l in open(f):
        mm = re.match(r'^([A-Za-z][\w]*): EQU 0x([0-9A-F]+)', l)
        if mm and (int(mm.group(2), 16) < 0x4000 or 0xB800 <= int(mm.group(2), 16) < 0xBB00): SYMS.setdefault('L', []).append((int(mm.group(2), 16), mm.group(1)))
    SYMS.get('L', []).sort()

class PiLink:
    # a CPC-CPLink to a cosd: the core's two queues (cap32_link_*: its test hook) moved to and from
    # cosd's TCP link after every frame; the vdp viewer feed (the page's /events) kept, to draw it
    def __init__(self, m, cosdir):
        import socket, subprocess, threading, tempfile
        self.m = m
        def free():
            t = socket.socket(); t.bind(('127.0.0.1', 0)); n = t.getsockname()[1]; t.close(); return n
        port, vdu = free(), free()
        self.store = os.environ.get('B5COSDSTORE')      # the Pi's store folder: a named one (tools/ztest.js keeps it), or a temporary one
        if self.store: os.makedirs(self.store, exist_ok=True)
        else: self.store = tempfile.mkdtemp(prefix='b5cosd')
        self.proc = subprocess.Popen(['node', os.path.join(cosdir, 'cosd.js'), '--link=tcp:%d' % port, '--store=' + self.store, '--vdu=%d' % vdu, '--clock=2026-12-07T12:34:56'] + os.environ.get('B5COSDARGS', '').split(),   # (B5COSDARGS: more of cosd's options, e.g. --net=127.0.0.2)
                                     stdout=subprocess.DEVNULL, stderr=open(os.path.join(self.store, 'cosd.log'), 'w'))
        import atexit; atexit.register(self.proc.kill)
        for _ in range(50):
            try: self.sock = socket.create_connection(('127.0.0.1', port)); break
            except OSError: time.sleep(0.1)
        self.sock.setblocking(False)
        b = m.base; sy = m.syms
        self.on = C.c_uint32.from_address(b + sy['cap32_link_on']); self.on.value = 1
        self.out = b + sy['cap32_link_out']; self.out_n = C.c_uint32.from_address(b + sy['cap32_link_out_n'])
        self.inb = b + sy['cap32_link_in']; self.in_r = C.c_uint32.from_address(b + sy['cap32_link_in_r']); self.in_w = C.c_uint32.from_address(b + sy['cap32_link_in_w'])
        self.pats = {}; self.frame = None; self.size = (256, 212); self.lock = threading.Lock()
        def feed():
            import urllib.request, json
            for _ in range(50):
                try: r = urllib.request.urlopen('http://127.0.0.1:%d/events' % vdu); break
                except Exception: time.sleep(0.1)
            for line in r:
                line = line.decode('latin1').strip()
                if not line.startswith('data: '): continue
                o = json.loads(line[6:])
                if o.get('kind') != 'vdp': continue
                with self.lock:
                    if 'open' in o and 'width' in o: self.size = (o['width'], o['height']); self.pats = {}; self.bmp = None   # (as the page: opened again, clean)
                    if 'bitmap' in o:
                        import base64
                        self.bmp = (o['bitmap']['w'], o['bitmap']['h'], base64.b64decode(o['bitmap']['rgba']))
                    if 'patterns' in o:
                        import base64
                        for p in o['patterns']: self.pats[p['id']] = (p['w'], p['h'], base64.b64decode(p['rgba']))
                    if 'frame' in o: self.frame = o
        threading.Thread(target=feed, daemon=True).start()
        time.sleep(0.3)
    def pump(self):
        n = self.out_n.value
        if n:
            self.sock.setblocking(True); self.sock.sendall(C.string_at(self.out, n)); self.sock.setblocking(False)
            self.out_n.value = 0
        try:
            while self.in_w.value - self.in_r.value < 60000:
                d = self.sock.recv(60000 - (self.in_w.value - self.in_r.value))
                if not d: break
                w = self.in_w.value
                for k, ch in enumerate(d): C.c_ubyte.from_address(self.inb + ((w + k) & 0xFFFF)).value = ch
                self.in_w.value = w + len(d)
        except BlockingIOError: pass
    def state(self):
        time.sleep(0.2)
        with self.lock:
            f = self.frame
            return ('frame %d sprites %s' % (f['frame'], ' '.join('%d:%d,%d,p%d' % tuple(s[:4]) for s in f['spr']))) if f else 'no frame'
    def png(self, path):
        from PIL import Image
        time.sleep(0.2)
        with self.lock:
            w, h = self.size; img = Image.new('RGBA', (w, h), (0, 0, 0, 255)); f = self.frame
            bmp = getattr(self, 'bmp', None)
            if bmp and bmp[0] == w and bmp[1] == h: img.alpha_composite(Image.frombytes('RGBA', (w, h), bmp[2]))   # the bitmap layer (STAMP draws there)
            if f:
                for sid, x, y, pat, flags in f['spr']:
                    if pat in self.pats:
                        pw, ph, rgba = self.pats[pat]; sc = 1 << ((flags >> 4) & 3)
                        im = Image.frombytes('RGBA', (pw, ph), rgba)
                        if sc > 1: im = im.resize((pw * sc, ph * sc), Image.NEAREST)
                        if x < 0 or y < 0: im = im.crop((max(0, -x), max(0, -y), im.width, im.height)); x, y = max(0, x), max(0, y)
                        if x < w and y < h: img.alpha_composite(im, (x, y))
                for k, ch in (f.get('text') or {}).items():
                    c, r = [int(t) for t in k.split(',')]
                    glyph = GLYPHS.get(ch)
                    if glyph:
                        for gy in range(8):
                            for gx in range(8):
                                if glyph[gy] & (0x80 >> gx) and c * 8 + gx < w and r * 8 + gy < h: img.putpixel((c * 8 + gx, r * 8 + gy), (255, 255, 0, 255))
            sc = max(1, 640 // w)
            img.resize((w * sc, h * sc), Image.NEAREST).convert('RGB').save(path)

class M4:
    # an M4 board's network side (spinpoint.org/cpc/m4info.txt): the command ports (the core's test hook:
    # bytes to &FExx, a kick at &FCxx), a ROM of its own (a background ROM whose first name is "M4 BOARD",
    # the link table at &FF00, the answer buffer, the sockets' states), and TCP sockets at ADDR on this
    # machine. An address in a command has its last number first; a port its low byte first.
    RESP = 0xE800; INFO = 0xF800
    def __init__(self, m, addr, slot):
        import socket
        self.m = m; self.addr = addr; self.socks = {}
        rom = bytearray(b'\xff' * 16384)
        rom[0:4] = bytes([1, 2, 0, 7])
        rom[4:6] = struct.pack('<H', 0xC00B)                    # the names
        rom[6:9] = bytes([0xC3, 0x09, 0xC0])                    # jp init
        rom[9:11] = bytes([0x37, 0xC9])                         # init: scf / ret
        rom[11:20] = b'M4 BOAR' + bytes([ord('D') | 0x80, 0])
        rom[0x3F00:0x3F0A] = struct.pack('<5H', 0x0207, self.RESP, 0xF700, self.INFO, 0)
        for i in range(self.INFO - 0xC000, self.INFO - 0xC000 + 80): rom[i] = 0
        self.rom = C.create_string_buffer(bytes(rom), 16384); m.rombufs.append(self.rom)
        C.c_void_p.from_address(m.base + m.syms['memmap_ROM'] + 8 * slot).value = C.addressof(self.rom)
        self.buf = m.base + m.syms['cap32_m4_buf']; self.n = C.c_uint32.from_address(m.base + m.syms['cap32_m4_n'])
        self._cb = C.CFUNCTYPE(None)(self.kick)
        C.c_void_p.from_address(m.base + m.syms['cap32_m4_kick']).value = C.cast(self._cb, C.c_void_p).value
        C.c_uint32.from_address(m.base + m.syms['cap32_m4_on']).value = 1
        self.log = []
    def put(self, a, data):
        C.memmove(C.addressof(self.rom) + a - 0xC000, bytes(data), len(data))
    def info(self, n):
        k = self.socks.get(n)
        if not k: self.put(self.INFO + n * 16, bytes(16)); return
        ip = bytes(reversed([int(x) for x in k['peer'][0].split('.')])) if k.get('peer') else bytes(4)
        self.put(self.INFO + n * 16, bytes([k['st'], k.get('last', 0)]) + struct.pack('<H', min(len(k['rx']), 0xFFFF)) + ip + struct.pack('<H', k['peer'][1] if k.get('peer') else 0) + bytes(6))
    def kick(self):
        import socket
        try:
            d = C.string_at(self.buf, self.n.value)
            if len(d) < 3: return
            cmd = d[1] | d[2] << 8; a = d[3:]; r = [0]
            self.log.append('%04X %s' % (cmd, a[:12].hex()))
            if cmd == 0x4324: r = list(b'12:34:56 2026-12-07\0')  # C_TIME
            elif cmd == 0x4331:                                 # C_NETSOCKET
                n = next((i for i in range(1, 5) if i not in self.socks), None)
                if n is None: r = [0xFF]
                else: self.socks[n] = {'st': 0, 'rx': b'', 's': None, 'mode': ''}; r = [n]; self.info(n)
            elif cmd in (0x4332, 0x4338):                       # C_NETCONNECT / C_NETBIND
                k = self.socks.get(a[0]); port = a[5] | a[6] << 8
                ip = '%d.%d.%d.%d' % (a[4], a[3], a[2], a[1])
                if not k: r = [0xFF]
                else:
                    s = socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
                    try:
                        if cmd == 0x4338: s.bind((self.addr, port)); k['mode'] = 'bound'
                        else:
                            s.bind((self.addr, 0)); s.setblocking(False); k['mode'] = 'calling'; k['st'] = 1
                            try: s.connect((ip, port))
                            except BlockingIOError: pass
                        k['s'] = s
                    except OSError: s.close(); r = [0xFF]
                    self.info(a[0])
            elif cmd == 0x4333:                                 # C_NETCLOSE
                k = self.socks.pop(a[0], None)
                if k and k['s']: k['s'].close()
                self.info(a[0])
            elif cmd == 0x4339:                                 # C_NETLISTEN
                k = self.socks.get(a[0])
                if not k or k['mode'] != 'bound': r = [0xFF]
                else: k['s'].listen(1); k['s'].setblocking(False); k['mode'] = 'listening'
            elif cmd == 0x433A:                                 # C_NETACCEPT
                k = self.socks.get(a[0])
                if not k or k['mode'] != 'listening': r = [0xFF]
                else: k['mode'] = 'accepting'; k['st'] = 4; self.info(a[0])
            elif cmd == 0x4334:                                 # C_NETSEND
                k = self.socks.get(a[0]); size = a[1] | a[2] << 8
                if not k or k['mode'] != 'open': r = [0xFF]
                else:
                    try: k['s'].setblocking(True); k['s'].sendall(a[3:3 + size]); k['s'].setblocking(False); k['last'] = 1
                    except OSError: k['st'] = 240
                    self.info(a[0])
            elif cmd == 0x4335:                                 # C_NETRECV
                k = self.socks.get(a[0]); size = min(a[1] | a[2] << 8, 0x800)
                if not k: r = [0xFF]
                else:
                    self.poll(a[0])
                    got = k['rx'][:size]; k['rx'] = k['rx'][size:]; k['last'] = 5
                    r = [0] + list(struct.pack('<H', len(got))) + list(got); self.info(a[0])
            else: r = [0xFF]
            self.put(self.RESP + 3, r)
        except Exception as e:
            self.log.append('!! %r' % (e,))
    def poll(self, n):
        import select, socket
        k = self.socks.get(n)
        if not k or not k['s']: return
        s = k['s']
        if k['mode'] == 'calling':
            if select.select([], [s], [], 0)[1]:
                e = s.getsockopt(socket.SOL_SOCKET, socket.SO_ERROR)
                if e: k['st'] = 240; k['mode'] = 'failed'
                else: k['st'] = 0; k['mode'] = 'open'; k['peer'] = s.getpeername()
        elif k['mode'] == 'accepting':
            try:
                c, peer = s.accept(); s.close(); c.setblocking(False)
                k['s'] = c; k['mode'] = 'open'; k['st'] = 0; k['peer'] = peer
            except BlockingIOError: pass
        elif k['mode'] == 'open':
            try:
                while len(k['rx']) < 16384:
                    d = s.recv(4096)
                    if not d: k['st'] = 3; break
                    k['rx'] += d
            except BlockingIOError: pass
            except OSError: k['st'] = 240
    def pump(self):
        for n in list(self.socks): self.poll(n); self.info(n)

# a .cpr (RIFF "AMS!", chunks cbNN of up to 16K each): its pages in order, each 16K
def read_cpr(f):
    d = open(f, 'rb').read(); pages = []; i = 12
    while i + 8 <= len(d):
        n = struct.unpack_from('<I', d, i + 4)[0]
        pages.append(d[i + 8:i + 8 + min(n, 16384)].ljust(16384, b'\x00'))
        i += 8 + n + (n & 1)
    return pages

def main():
    a = sys.argv[1:]
    script, outname = a[0], a[1]
    roms, model, disc, pngp, ram = [], '6128', None, None, '576'
    absent = 0
    cosdir = None; m4arg = None; snd = 0; clk = 0; mf2 = False; vortex = False; linkfloat = None; lots = False; fill = None
    lowerf, cartf = os.environ.get('B5LOWER'), os.environ.get('B5CART')
    core = os.environ.get('CAP32CORE', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'cap32', 'cap32_libretro.so'))   # (tools/cap32: its build.sh makes it)
    for x in a[2:]:
        k, _, v = x.partition('=')
        if k == '--rom': roms += [(int(y.split(':')[0]), y.split(':', 1)[1]) for y in v.split(',') if y]
        elif k == '--model': model = v
        elif k == '--disc': disc = v
        elif k == '--png': pngp = v
        elif k == '--core': core = v
        elif k == '--ram': ram = v
        elif k == '--cosd': cosdir = v
        elif k == '--m4': m4arg = v
        elif k == '--lower': lowerf = v
        elif k == '--cart': cartf = v
        elif k == '--snd': snd = int(v)
        elif k == '--lots': lots = True
        elif k == '--clk': clk = int(v)
        elif k == '--mf2': mf2 = True
        elif k == '--vortex': vortex = True
        elif k == '--linkfloat': linkfloat = int(v, 16)
        elif k == '--fill': fill = v             # the RAM at power-on: a hex byte in every byte, or 'rand' (not all zero, as the core leaves it)
        elif k == '--absent': absent = int(v, 16)   # banks not fitted (bit n: bank n), e.g. E for a silicon disc's 4-7 only
    lower = open(lowerf, 'rb').read()[:16384].ljust(16384, b'\xff') if lowerf else None
    cart = read_cpr(cartf) if cartf else None
    if cart is not None: model = '6128+'
    load_font(core, lower or (cart[0] if cart else None))
    symf = os.environ.get('B5SYM') or os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'build', 'basic5.sym')
    if os.path.exists(symf): load_syms(symf)
    if lowerf and os.path.exists(os.path.splitext(lowerf)[0] + '.sym'): load_lower_syms(os.path.splitext(lowerf)[0] + '.sym')
    out = []
    null = os.open(os.devnull, os.O_WRONLY); saved = os.dup(1); os.dup2(null, 1)
    m = CPC(disc, core, {'cap32_model': model, 'cap32_ram': ram, 'cap32_autorun': 'disabled', 'cap32_lang_layout': 'english',
                         'cap32_statusbar': 'disabled', 'cap32_floppy_sound': 'disabled', 'cap32_scr_crop': 'disabled',
                         'cap32_gfx_colors': '24bit', 'cap32_scr_tube': 'color', 'cap32_scr_intensity': '8'})
    m.rombufs = []
    for slot, f in roms:
        data = open(f, 'rb').read()[:16384].ljust(16384, b'\xff')
        b = C.create_string_buffer(data, 16384); m.rombufs.append(b)
        C.c_void_p.from_address(m.base + m.syms['memmap_ROM'] + 8 * slot).value = C.addressof(b)
        if slot == 0:   # the core falls back on its own BASIC when ROM 0 is not in the map: point that at ours too
            C.c_void_p.from_address(m.base + m.syms['pbROMhi']).value = C.addressof(b)
    if lower:           # the firmware: the core's lower ROM buffer (pbROM's first 16K)
        p = C.c_void_p.from_address(m.base + m.syms['pbROM']).value
        C.memmove(p, lower, 16384)
    if cart:            # the cartridge: its pages over the core's system cartridge image
        p = C.c_void_p.from_address(m.base + m.syms['pbCartridgeImage']).value
        for i, pg in enumerate(cart): C.memmove(p + i * 16384, pg, 16384)
    m4 = M4(m, m4arg.split(',')[0], int(m4arg.split(',')[1]) if ',' in m4arg else 4) if m4arg else None
    if 'cap32_bank_absent' in m.syms: C.c_uint32.from_address(m.base + m.syms['cap32_bank_absent']).value = absent
    if snd: C.c_uint32.from_address(m.base + m.syms['cap32_snd_on']).value = snd
    if lots: C.c_int.from_address(m.base + m.syms['cap32_lots']).value = 1
    C.memmove(m.base + m.syms['cap32_lsclk'], bytes([12, 34, 56, 26, 12, 7]), 6)
    if clk:
        C.c_uint32.from_address(m.base + m.syms['cap32_clk_on']).value = clk
        rtc = bytearray(64); rtc[0] = 0x56; rtc[2] = 0x34; rtc[4] = 0x12; rtc[7] = 0x07; rtc[8] = 0x12; rtc[9] = 0x26; rtc[10] = 0x20; rtc[11] = 0x02
        C.memmove(m.base + m.syms['cap32_rtc'], bytes(rtc), 64)
        C.memmove(m.base + m.syms['cap32_nova'] + 4 * 8192 - 8, bytes([0x05, 0x56, 0x34, 0x12, 0x01, 0x07, 0x12, 0x26]), 8)
    if mf2: C.CFUNCTYPE(None)(m.base + m.syms['cap32_test_mf2'])()
    if vortex: C.CFUNCTYPE(None)(m.base + m.syms['cap32_test_vortex'])()
    if linkfloat is not None: C.CFUNCTYPE(None, C.c_int)(m.base + m.syms['cap32_test_linkfloat'])(linkfloat)
    sndlog = []; sndsel = {0x84: None, 0x88: None}
    m.lib.retro_reset()
    if fill is not None:
        n = m.lib.retro_get_memory_size(2); ptr = m.lib.retro_get_memory_data(2)
        if fill == 'rand':
            import random; random.seed(1); d = bytes(random.getrandbits(8) for _ in range(n))
        else: d = bytes([int(fill, 16)]) * n
        C.memmove(ptr, d, n)
    for slot, f in roms:     # again: a reset may set the core's own pointers back
        if slot == 0: C.c_void_p.from_address(m.base + m.syms['pbROMhi']).value = C.addressof(m.rombufs[[s for s, _ in roms].index(0)])
    frame = [0]
    SLOW = float(os.environ.get('B5SLOW', '1'))   # waits and until's limits times this (to tell timing from a fault)
    pi = PiLink(m, cosdir) if cosdir else None
    def run(n):
        for _ in range(n):
            m.step(); frame[0] += 1
            if pi: pi.pump()
            if m4: m4.pump()
            if snd:
                n = C.c_uint32.from_address(m.base + m.syms['cap32_snd_n'])
                if n.value:
                    sndlog.append((frame[0], C.string_at(m.base + m.syms['cap32_snd_log'], n.value))); n.value = 0
    for line in open(script):
        line = line.rstrip('\n')
        if not line.strip() or line.lstrip().startswith('#'): continue
        cmd, _, arg = line.strip().partition(' ')
        if cmd == 'wait': run(int(int(arg) * SLOW))
        elif cmd == 'type':
            i = 0
            while i < len(arg):
                ch = arg[i]
                if ch == '\\' and i + 1 < len(arg):          # \| a bar, \~ a tilde, \\ a backslash
                    i += 1; code, sh = KEYS[arg[i]] if arg[i] in KEYS else (0, 0)
                elif ch == '|': code, sh = 13, 0
                elif ch == '~': code, sh = 27, 0
                else: code, sh = KEYS[ch]
                m.keys = set([code] + ([SHIFT] if sh else [])); run(3)
                m.keys = set(); run(3)
                i += 1
        elif cmd == 'until':
            # the last line with anything on it (either mode) holds TEXT
            p = arg.rsplit(' ', 1)
            want, lim = (p[0], int(p[1])) if len(p) == 2 and p[1].isdigit() else (arg, 3000)
            lim = int(lim * SLOW)
            def last():
                r = [x for x in screen_text(m) if x.strip()]; r2 = [x for x in screen_text(m, 2) if x.strip()]
                return (r[-1] if r else '') + '\n' + (r2[-1] if r2 else '')
            n = 0
            while n < lim:
                run(1); n += 1
                if n % 5 == 1 and want in last(): break
            else:
                out.append('!! until "%s" timed out' % want)
            if os.environ.get('B5RUN_FRAMES'): sys.stderr.write('until "%s": %d frames\n' % (want, n))
            run(10)                 # (a few frames more: what follows TEXT, like Ready's new line, is out too)
        elif cmd in ('text', 'text2'):
            out.append('---- screen ----')
            out += screen_text(m, 2 if cmd == 'text2' else 1)
        elif cmd == 'poke':
            # poke A BYTES: write the bytes (hex) into the RAM from A (hex; past &FFFF is the expansion's banks)
            p = arg.split(); a0 = int(p[0], 16); d = bytes.fromhex(''.join(p[1:]))
            C.memmove(m.lib.retro_get_memory_data(2) + a0, d, len(d))
        elif cmd in ('ram', 'dump'):
            s, e = [int(x, 16) for x in arg.split()]
            d = m.ram(s, e - s)
            if cmd == 'ram': out.append('ram %04X-%04X %s' % (s, e, hashlib.md5(d).hexdigest()))
            else:
                for k in range(0, len(d), 32): out.append('%04X %s' % (s + k, d[k:k + 32].hex()))
        elif cmd == 'png':
            if pngp: m.png('%s_%s.png' % (pngp, arg))
        elif cmd == 'reset':         # the reset button: the hardware and the processor reset, the RAM as it was
            n = m.lib.retro_get_memory_size(2); ptr = m.lib.retro_get_memory_data(2)
            keep = C.string_at(ptr, n)
            m.lib.retro_reset()
            C.memmove(ptr, keep, n)
            for slot, f in roms:
                if slot == 0: C.c_void_p.from_address(m.base + m.syms['pbROMhi']).value = C.addressof(m.rombufs[[s for s, _ in roms].index(0)])
        elif cmd == 'speech':        # (with --snd=256) what the SSA-1 was sent since the last speech
            n = C.c_uint32.from_address(m.base + m.syms['cap32_ssa_n'])
            d = C.string_at(m.base + m.syms['cap32_ssa_log'], min(n.value, 1024) * 3)
            out.append('---- speech ----')
            out.append('the SSA-1 was sent %d byte(s)' % n.value)
            cnt = {}                     # how many to each port high byte, in the order first seen
            for i in range(0, len(d), 3): cnt['&%02Xxx' % d[i]] = cnt.get('&%02Xxx' % d[i], 0) + 1
            if cnt: out.append('to ports: ' + ', '.join('%s %d' % (k_, v_) for k_, v_ in cnt.items()))
            n.value = 0
        elif cmd == 'sndlog':        # (with --snd) the sound boards' writes since the last sndlog
            last = None
            for fr, d in sndlog:
                w = []
                for i in range(0, len(d), 3):
                    hi, lo, v = d[i], d[i + 1], d[i + 2]
                    if hi == 0xf9 and lo in (0x84, 0x88): sndsel[lo] = v
                    elif hi == 0xf8 and lo in (0x84, 0x88): w.append('%s%d=%02X' % ('R' if lo == 0x84 else 'L', sndsel[lo] if sndsel[lo] is not None else 99, v))
                    elif hi == 0xfe: w.append('%s=%02X' % ('W' if lo == 0xac else 'Wc', v))
                    elif hi == 0xf8 and lo in (0xec, 0xed, 0xf0): w.append('%s=%02X' % ({0xec: 'Mc', 0xed: 'M', 0xf0: 'Md'}[lo], v))
                    elif hi == 0xff: w.append('A=%02X' % v)
                    elif hi == 0xf4: w.append('P=%02X' % v)
                    elif hi == 0xf8: w.append('C%d=%02X' % (lo & 3, v))
                    elif hi == 0xfa: w.append('S%d=%02X' % (lo - 0xc0, v))
                    else: w.append('E=%02X' % v)
                out.append('+%d: %s' % (0 if last is None else fr - last, ' '.join(w))); last = fr
            if not sndlog: out.append('(no sound board writes)')
            del sndlog[:]
        elif cmd == 'sndsum':        # (with --snd) the same writes counted: a line for each port, with a digest of its bytes
            ports = {}; first = last = None
            for fr, d in sndlog:
                if first is None: first = fr
                last = fr
                for i in range(0, len(d), 3):
                    ports.setdefault((d[i], d[i + 1]) if d[i] not in (0xff, 0xf4) else (d[i], 0), bytearray()).append(d[i + 2])
            for k in sorted(ports):
                b = bytes(ports[k]); out.append('&%02X%02X: %d writes, digest %s, first %s' % (k[0], k[1], len(b), hashlib.md5(b).hexdigest()[:12], b[:12].hex()))
            out.append('(no sound board writes)' if not sndlog else 'over %d frames' % (last - first + 1))
            del sndlog[:]
        elif cmd == 'm4log':         # (with --m4) the M4 commands given since the last m4log
            out.extend('m4 ' + x for x in m4.log); m4.log = []
        elif cmd == 'note': out.append(arg)
        elif cmd == 'pipng':
            if pi and pngp: pi.png('%s_%s.png' % (pngp, arg))
        elif cmd == 'pistate':
            out.append('pi ' + (pi.state() if pi else 'no link'))
        elif cmd == 'linkstat':
            if pi: out.append('link in %d read %d: %s' % (pi.in_w.value, pi.in_r.value, bytes(C.c_ubyte.from_address(pi.inb + (k & 0xFFFF)).value for k in range(pi.in_r.value, pi.in_w.value))[:200]))
        elif cmd == 'trace':
            # trace N [K]: single-step N instructions; write the last K (default 60) PCs, with the
            # upper ROM and the nearest symbol (from build/basic5.sym when it is there)
            p = arg.split(); n = int(p[0]); k = int(p[1]) if len(p) > 1 else 60
            z = m.base + m.syms['z80']; g = m.base + m.syms['GateArray']
            step0 = C.CFUNCTYPE(C.c_int)(m.base + m.syms['z80_execute'])
            gsp = C.CFUNCTYPE(C.c_void_p)(m.base + m.syms['retro_getScreenPtr'])
            cpc = m.base + m.syms['CPC']; vdu = m.base + m.syms['VDU']
            def step():
                # what the core's frame loop does before each run of the Z80: the screen pointers
                base = C.c_void_p.from_address(cpc + 96); pos = C.c_void_p.from_address(cpc + 104)
                off = (pos.value or 0) - (base.value or 0)
                scrln = C.c_int.from_address(vdu + 0).value
                lo = C.c_uint.from_address(cpc + 88).value
                nb = gsp() + (scrln * lo * 4 if scrln > 0 else 0)
                base.value = nb; pos.value = nb + off
                step0()
            ring = []
            watch = None
            if len(p) > 6 and p[6] != '-': wa = int(p[6], 16); watch = m.ram(wa, 1)
            for ti in range(n):
                if pi and (ti & 4095) == 0: pi.pump()   # (the Pi's link kept moving while stepping)
                if watch is not None and m.ram(wa, 1) != watch: break   # or the RAM byte at WATCH changes
                pc = C.c_uint16.from_address(z + 16).value
                ring.append((pc, C.c_ubyte.from_address(g + 9).value, C.c_ubyte.from_address(g + 4).value,
                             C.c_uint16.from_address(z + 20).value, C.c_uint16.from_address(z + 0).value, C.c_uint16.from_address(z + 12).value))
                if len(ring) > k: ring.pop(0)
                if len(p) > 2 and p[2] != '-' and C.c_uint16.from_address(z + 20).value < int(p[2], 16): break   # stop when SP < that
                if len(p) > 3 and p[3] != '-' and int(p[3], 16) <= pc < 0xB000: break      # or PC goes into RAM from that up
                if len(p) > 7 and p[7] != '-' and C.c_ubyte.from_address(g + 9).value == int(p[7]): break   # or that upper ROM is selected
                if len(p) > 4 and p[4] != '-' and pc == int(p[4], 16) and (len(p) < 6 or p[5] == '-' or C.c_ubyte.from_address(g + 9).value == int(p[5])): break   # or PC reaches that (in that upper ROM)
                C.c_uint32.from_address(z + 64).value = 1   # z80.trace (after 12 regs and 9 bytes, aligned)
                step()
            for pc, rom, cfg, sp, af, hl in ring:
                out.append('%04X rom%d cfg%02X SP=%04X AF=%04X HL=%04X %s' % (pc, rom, cfg, sp, af, hl, symname(pc, rom, cfg)))
        elif cmd == 'prof':
            # prof N [K]: run N instructions, timing them (NOPs) by routine (ROM symbol, or RAM by 256
            # bytes); writes the top K (default 30) with their share
            p = arg.split(); n = int(p[0]); k = int(p[1]) if len(p) > 1 else 30
            z = m.base + m.syms['z80']; g = m.base + m.syms['GateArray']
            step0 = C.CFUNCTYPE(C.c_int)(m.base + m.syms['z80_execute'])
            gsp = C.CFUNCTYPE(C.c_void_p)(m.base + m.syms['retro_getScreenPtr'])
            cpc = m.base + m.syms['CPC']; vdu = m.base + m.syms['VDU']
            import collections
            cnt = collections.Counter(); ins = collections.Counter(); ent = collections.Counter()
            cyc = m.base + m.syms['iCycleCount']
            for _ in range(n):
                pc = C.c_uint16.from_address(z + 16).value
                rom = C.c_ubyte.from_address(g + 9).value; cfg = C.c_ubyte.from_address(g + 4).value
                nm = symname(pc, rom, cfg)
                if nm.endswith('+0'): ent[nm[:-2]] += 1
                if nm: nm = nm.split('+')[0]
                elif pc < 0x4000 and not (cfg & 4): nm = 'lowROM %02X' % (pc >> 8)
                else: nm = 'RAM %02X00' % (pc >> 8)
                ins[nm] += 1
                base = C.c_void_p.from_address(cpc + 96); pos = C.c_void_p.from_address(cpc + 104)
                off = (pos.value or 0) - (base.value or 0)
                scrln = C.c_int.from_address(vdu + 0).value
                lo = C.c_uint.from_address(cpc + 88).value
                nb = gsp() + (scrln * lo * 4 if scrln > 0 else 0)
                base.value = nb; pos.value = nb + off
                C.c_uint32.from_address(z + 64).value = 1
                step0()
                cnt[nm] += C.c_int.from_address(cyc).value
            tot = sum(cnt.values()) or 1
            out.append('prof %d instructions, %d NOPs (%.1f frames)' % (n, tot // 4, tot / 4 / 19968.0))
            for nm, c in cnt.most_common(k):
                out.append('prof %7d NOPs %5.1f%% %6d ins %5d calls  %s' % (c // 4, 100.0 * c / tot, ins[nm], ent[nm], nm))
        elif cmd in ('keydown', 'keyup'):
            m.keys = set(int(x) for x in arg.split()) if cmd == 'keydown' else set()
            if m.kb:
                for c in m.keys - m.down: m.kb(True, c, 0, 0)
                for c in m.down - m.keys: m.kb(False, c, 0, 0)
                m.down = set(m.keys)
        elif cmd == 'regs':
            z = m.base + m.syms['z80']; g = m.base + m.syms['GateArray']
            rd = lambda o: C.c_uint16.from_address(z + o).value
            pc, sp = rd(16), rd(20)
            stk = m.ram(sp, 16)
            out.append('regs PC=%04X SP=%04X AF=%04X BC=%04X DE=%04X HL=%04X upperROM=%d ROMcfg=%02X stack=%s' % (
                pc, sp, rd(0), rd(4), rd(8), rd(12), C.c_ubyte.from_address(g + 9).value, C.c_ubyte.from_address(g + 4).value,
                ' '.join('%04X' % struct.unpack_from('<H', stk, k)[0] for k in range(0, 16, 2))))
        else: raise SystemExit('unknown script command: ' + line)
    os.dup2(saved, 1)
    open(outname, 'w').write('\n'.join(out) + '\n')
if __name__ == "__main__": main()
