# tools/lrmtest.py - the lower ROM's maths pack against the original firmware's: every maths
# jumpblock entry with a spread of values, the results (bytes and registers) compared.
# © 2026 Cyborg Unicorn Pty Ltd
#   python3 tools/lrmtest.py [lower.rom]     (no ROM: the core's own firmware) -> results on stdout
#   python3 tools/lrmtest.py --compare a.txt b.txt
#   python3 tools/lrmtest.py [lower.rom] --random N    (N random reals, the same each run, through
#       + - * / compare and the functions: for the rounding's corners)
import sys, os, struct, math, json, subprocess
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

def tor(v):
    """a Python float as the CPC's 5-byte real (rounded)"""
    if v == 0: return bytes(5)
    s = 0x80 if v < 0 else 0; v = abs(v)
    e = math.floor(math.log2(v)) + 1; f = v / 2 ** e
    if f >= 1: f /= 2; e += 1
    if f < .5: f *= 2; e -= 1
    m = round(f * 2 ** 32)
    if m >= 2 ** 32: m //= 2; e += 1
    b = list(struct.pack('<I', m)); b[3] = (b[3] & 0x7f) | s
    return bytes(b + [e + 128])

VALS = [0, 1, -1, 2, 0.5, 3.5, 10, 0.1, 1/3, 2/3, 100, 1e-5, 12345.678, -987.25, 3.14159265, 1e10, 1e-10,
        7, 0.001, 65535, 32767.5, -32768.4, 123456789, 1.5e30, 2.5e-30, 0.7071, 1.4142, 45, 90, 180, 30, 60]
OPS2 = [('add', 0xBD7C), ('rsub', 0xBD82), ('mul', 0xBD85), ('div', 0xBD88), ('pow', 0xBDA0), ('cmp', 0xBD8E)]
OPS1 = [('sqr', 0xBD9D), ('log', 0xBDA3), ('log10', 0xBDA6), ('exp', 0xBDA9), ('sin', 0xBDAC), ('cos', 0xBDAF),
        ('tan', 0xBDB2), ('atn', 0xBDB5), ('neg', 0xBD91), ('sgn', 0xBD94), ('fix', 0xBD70), ('int', 0xBD73),
        ('toint', 0xBD6A), ('dec', 0xBD76)]

def run_random(lower, n):
    import lrcall, random
    rnd = random.Random(5)
    M = lrcall.Machine(lower)
    A, B = 0x9000, 0x9010
    def real():
        e = rnd.choice([0x81, 0x80, 0x7f, 0x82, 0x88, 0x60, 0x98, 0xa0, 0x81 + rnd.randrange(-40, 40)])
        m = rnd.getrandbits(32)
        if rnd.random() < .3: m &= 0xffffff00 if rnd.random() < .5 else 0xffff0000
        return struct.pack('<I', m) + bytes([e])
    out = {}
    for i in range(n):
        x = real(); y = bytearray(real())
        if rnd.random() < .5: y[4] = max(1, min(255, x[4] + rnd.randrange(-34, 35)))
        y = bytes(y)
        for name, addr in OPS2[:4] + OPS2[5:]:
            M.poke(A, x); M.poke(B, y); r = M.call(addr, HL=A, DE=B)
            res = M.peek(A, 5)
            if res[4] == 0: res = bytes(5)
            out['%s(%s,%s)' % (name, x.hex(), y.hex())] = ['%02X' % (r['AF'] >> 8)] if name == 'cmp' else [res.hex(), 'C%d' % (r['AF'] & 1)]
        for name, addr in OPS1:
            if name in ('sin', 'cos', 'tan') and x[4] > 0x90: continue
            M.poke(A, x); r = M.call(addr, HL=A)
            res = M.peek(A, 5)
            if res[4] == 0: res = bytes(5)
            if name in ('fix', 'int', 'dec'): res = M.peek(A, 4)
            extra = {'sgn': '%02X' % (r['AF'] >> 8), 'toint': '%04X %02X %d' % (r['HL'], (r['AF'] >> 8) & 0x80, r['AF'] & 1),
                     'dec': '%02X' % (r['DE'] & 255)}.get(name, 'C%d' % (r['AF'] & 1))
            out['%s(%s)' % (name, x.hex())] = [res.hex(), extra]
    for k, v in sorted(out.items()): print(k, ' '.join(v))

def run(lower):
    import lrcall
    M = lrcall.Machine(lower)
    A, B = 0x9000, 0x9010
    out = {}
    def put(a, v): M.poke(a, tor(v) if isinstance(v, float) or isinstance(v, int) else v)
    for deg in (0, 1):
        M.call(0xBD97, AF=(0xff if deg else 0) << 8)
        for x in VALS:
            for name, addr in OPS1:
                if deg == 0 and name not in ('sin', 'cos', 'tan', 'atn') and False: pass
                if deg and name not in ('sin', 'cos', 'tan', 'atn'): continue
                put(A, float(x)); r = M.call(addr, HL=A)
                res = M.peek(A, 5)
                if res[4] == 0: res = bytes(5)              # (zero: the mantissa doesn't matter)
                if name in ('fix', 'int', 'dec'): res = M.peek(A, 4)
                extra = {'sgn': '%02X' % (r['AF'] >> 8), 'toint': '%04X %02X %d' % (r['HL'], (r['AF'] >> 8) & 0x80, r['AF'] & 1),
                         'dec': '%02X' % (r['DE'] & 255)}.get(name, 'C%d' % (r['AF'] & 1))
                out['%s%s(%r)' % (name, 'D' if deg else '', x)] = [res.hex(), extra]
    for x in VALS[:20]:
        for y in VALS[:20]:
            for name, addr in OPS2:
                put(A, float(x)); put(B, float(y)); r = M.call(addr, HL=A, DE=B)
                res = M.peek(A, 5)
                if res[4] == 0: res = bytes(5)
                out['%s(%r,%r)' % (name, x, y)] = ['%02X' % (r['AF'] >> 8)] if name == 'cmp' else [res.hex(), 'C%d' % (r['AF'] & 1)]
    for n in (0, 1, 35, 255, 256, 32767, 65535, 100000, 123456789, 4294967295):
        M.poke(A, struct.pack('<I', n) + b'\0'); M.call(0xBD67, HL=A, AF=0)
        out['b2r(%d)' % n] = [M.peek(A, 5).hex()]
    for n in (0, 1, 2, 32767, 32768, 65535):
        r = M.call(0xBD64, HL=n, DE=A, AF=0x8000)
        out['i2r(-%d)' % n] = [M.peek(A, 5).hex()]
    for k in (-40, -10, -1, 1, 5, 20, 38, 40):
        put(A, 3.0); r = M.call(0xBD79, HL=A, AF=(k & 255) << 8)
        out['10a(3,%d)' % k] = [M.peek(A, 5).hex(), '%04X' % (r['AF'] & 1)]
    for k, v in sorted(out.items()): print(k, ' '.join(v))

if __name__ == '__main__':
    if sys.argv[1:2] == ['--compare']:
        a = dict(l.split(' ', 1) for l in open(sys.argv[2]).read().splitlines())
        b = dict(l.split(' ', 1) for l in open(sys.argv[3]).read().splitlines())
        bad = [k for k in a if a[k] != b.get(k)]
        for k in bad: print('%-28s orig %-24s mine %s' % (k, a[k], b.get(k)))
        print('%d of %d differ' % (len(bad), len(a)))
    elif '--random' in sys.argv:
        k = sys.argv.index('--random')
        run_random(sys.argv[1] if k > 1 else None, int(sys.argv[k + 1]))
    else:
        run(sys.argv[1] if len(sys.argv) > 1 else None)
