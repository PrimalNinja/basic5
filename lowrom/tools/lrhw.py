# tools/lrhw.py - what a BASIC 1.1 program makes the hardware do, for the two firmwares to be
# compared: every change of the sound chip's registers and of the gate array's inks while the
# program runs, each with the time since the change before (in 1/300ths of a second). (The
# program is started as the flashing inks turn over, so both start at the same point.)
# The sounds (tones, envelopes, noise, queues, hold and release, rendezvous) and the inks
# (INK, BORDER, flashing and its speed) are the interrupt's work: this is its test.
# © 2026 Cyborg Unicorn Pty Ltd
#   python3 tools/lrhw.py [lower.rom] > out.txt      (no ROM: the core's own firmware)
#   python3 tools/lrhw.py --compare a.txt b.txt      (a time may differ by 3: the two count their 100ths of a second from different ticks)
import sys, os, ctypes as C
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

# (each starts with a pause: Return is let go, a few frames on, before anything happens)
PROGS = [
    ('tone', ['5 for t=1 to 300:next','10 sound 1,200,30,12:sound 2,300,40,10:sound 4,150,20,15', '20 while sq(1)>127 or sq(2)>127 or sq(4)>127:wend'], 2.0),
    ('envelopes', ['5 for t=1 to 300:next','10 env 1,5,-2,4,3,1,6:ent 1,10,2,2,10,-2,2', '20 sound 1,400,0,15,1,1:sound 2,250,60,12,1,0,5',
                   '30 while sq(1)>127 or sq(2)>127:wend'], 3.0),
    ('queue', ['5 for t=1 to 300:next','10 for i=1 to 6:sound 1,100+i*40,12,10+(i and 3):next', '20 while sq(1)>127:wend'], 2.5),
    ('hold', ['5 for t=1 to 300:next','10 sound 65,300,40,12:sound 1,150,30,14', '20 for t=1 to 300:next:release 1', '30 while sq(1)>127:wend'], 3.0),
    ('rendezvous', ['5 for t=1 to 300:next','10 sound 17,300,40,12:for t=1 to 200:next:sound 10,200,40,12', '20 while sq(1)>127 or sq(2)>127:wend'], 3.0),
    ('noise', ['5 for t=1 to 300:next','10 ent -2,3,4,2,3,-4,2:sound 1,500,80,13,0,2,9', '20 sound 135,0,0,0', '30 for t=1 to 150:next:sound 2,90,30,15'], 3.0),
    ('inks', ['5 for t=1 to 300:next','10 mode 1:ink 0,3:ink 1,6,24:ink 2,20:border 9,2', '20 for t=1 to 900:next:speed ink 3,7',
              '30 for t=1 to 900:next:ink 3,0,26:border 4', '40 for t=1 to 500:next'], 5.0),
]

def compare(a, b):
    def load(f):
        d = {}; cur = None
        for l in open(f).read().splitlines():
            if l.startswith('== '): cur = d.setdefault(l[3:], [])
            elif cur is not None and l: t, v = l.split(' ', 1); cur.append((int(t), v))
        return d
    def settled(l):                     # (the inks: only where they come to rest: the 17 are
        o = []                          # sent one after another, in the firmware's own order)
        for i, (t, v) in enumerate(l):
            if o and i and t == 0: o[-1] = (o[-1][0], v)
            else: o.append((t, v))
        return o
    A, B = load(a), load(b); bad = 0
    for name in A:
        x, y = A[name], B.get(name, [])
        if name == 'inks': x, y = settled(x), settled(y)
        same = len(x) == len(y) and all(p[1] == q[1] and abs(p[0] - q[0]) <= 3 for p, q in zip(x[1:], y[1:])) and \
            (not x or x[0][1] == y[0][1])
        print('%-12s %4d changes: %s' % (name, len(x), 'the same' if same else 'DIFFERENT (%d on the other)' % len(y)))
        if not same:
            bad += 1
            for i, (p, q) in enumerate(zip(x, y)):
                if p[1] != q[1] or (i and abs(p[0] - q[0]) > 3): print('   first at change %d:\n   %s\n   %s' % (i, p, q)); break
    return bad

def main():
    args = sys.argv[1:]
    if args and args[0] == '--compare': sys.exit(1 if compare(args[1], args[2]) else 0)
    lower = args[0] if args else None
    import lrcall, b5run
    for name, lines, secs in PROGS:
        M = lrcall.Machine(lower, frames=250)
        m = M.m
        def typ(s):
            for ch in s:
                code, sh = (13, 0) if ch == '|' else b5run.KEYS[ch]
                m.keys = set([code] + ([b5run.SHIFT] if sh else []))
                for _ in range(3): m.step()
                m.keys = set()
                for _ in range(3): m.step()
        for l in ['new'] + lines: typ(l + '|')
        typ('run')
        psg = m.base + m.syms['PSG']; ga = m.base + m.syms['GateArray']
        cyc = C.c_int.from_address(m.base + m.syms['iCycleCount'])
        inks = lambda: C.string_at(ga + 21, 17).hex()
        state = inks if name == 'inks' else (lambda: C.string_at(psg + 14, 14).hex())
        f0 = inks()                     # Return as the flashing inks turn over to their first
        for _ in range(100):            # colours (the lower of the two states): the same start
            m.step()                    # for both
            if inks() != f0: break
        if inks() > f0:
            f0 = inks()
            for _ in range(100):
                m.step()
                if inks() != f0: break
        m.keys = set([13])
        for _ in range(3): m.step()
        m.keys = set()
        print('== ' + name)
        last = state(); t = 0; since = 0; started = False; limit = int(secs * 4000000); n = 0
        while t < limit:
            C.c_uint32.from_address(M.z + 64).value = 1
            M.step(); c = cyc.value; t += c; since += c; n += 1
            s = state()
            if s != last:
                print('%d %s' % (0 if not started else round(since / 13333.33), s))
                last = s; since = 0; started = True
        sys.stdout.flush()

main()
