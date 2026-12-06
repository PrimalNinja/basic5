# tools/lrmexact.py - the lower ROM's maths functions against the original firmware's, bit for
# bit: many random values through every function (and powers of ten, number-to-text, FIX, INT),
# in radians and in degrees; the result's 5 bytes, the flags (carry, zero, sign) and HL compared.
# © 2026 Cyborg Unicorn Pty Ltd
#   python3 tools/lrmexact.py [lower.rom] [--n N] [--seed S] [--only name,name]   -> results on stdout
#       (no ROM: the core's own firmware)
#   python3 tools/lrmexact.py --compare a.txt b.txt      -> the lines that differ, and a count
import sys, os, struct, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

F1 = [('sqr', 0xBD9D), ('log', 0xBDA3), ('log10', 0xBDA6), ('exp', 0xBDA9), ('sin', 0xBDAC), ('cos', 0xBDAF),
      ('tan', 0xBDB2), ('atn', 0xBDB5)]
ANGLE = 0xBD97

def compare(a, b):
    A = dict(l.split(' ', 1) for l in open(a).read().splitlines() if ' ' in l)
    B = dict(l.split(' ', 1) for l in open(b).read().splitlines() if ' ' in l)
    bad = {}; n = 0
    for k in A:
        if k not in B: print('missing', k); continue
        n += 1
        if A[k] != B[k]:
            name = k.split('(')[0]; bad[name] = bad.get(name, 0) + 1
            if bad[name] <= 6: print(k, '|', A[k], '|', B[k])
    tot = {}
    for k in A: tot[k.split('(')[0]] = tot.get(k.split('(')[0], 0) + 1
    for name in sorted(tot): print('%-8s %6d compared, %d differ' % (name, tot[name], bad.get(name, 0)))
    print('%d compared, %d differ' % (n, sum(bad.values())))
    return sum(bad.values())

def main():
    args = sys.argv[1:]
    if args and args[0] == '--compare': sys.exit(1 if compare(args[1], args[2]) else 0)
    lower = None; n = 300; seed = 7; only = None
    while args:
        a = args.pop(0)
        if a == '--n': n = int(args.pop(0))
        elif a == '--seed': seed = int(args.pop(0))
        elif a == '--only': only = args.pop(0).split(',')
        else: lower = a
    import lrcall
    rnd = random.Random(seed)
    M = lrcall.Machine(lower)
    X, Y = 0x9000, 0x9010
    def real(lo, hi, neg=.5, sparse=.25):
        """a random real with its exponent from lo to hi"""
        m = rnd.getrandbits(32)
        r = rnd.random()
        if r < sparse / 2: m &= 0xff000000
        elif r < sparse: m &= 0xffff0000
        if rnd.random() < neg: m |= 0x80000000
        else: m &= 0x7fffffff
        return struct.pack('<I', m) + bytes([rnd.randrange(lo, hi + 1)])
    def whole(v):
        """a whole number as a real"""
        if v == 0: return bytes(5)
        s = 0x80 if v < 0 else 0; v = abs(v); e = v.bit_length(); m = v << (32 - e)
        b = bytearray(struct.pack('<I', m)); b[3] = (b[3] & 0x7f) | s
        return bytes(b) + bytes([128 + e])
    def out(key, r, extra='', whole=False):
        f = r['AF'] & 0xc1; res = M.peek(X, 5)
        if res[4] == 0 and not whole:   # a zero: only its exponent says so (the rest, and the
            res = bytes(5); f &= 1      # flags that come of it, are whatever was left there)
        print('%s %s F%02X HL%04X%s' % (key, res.hex(), f, r['HL'], extra))
    def want(name): return not only or name in only
    ZERO = bytes(5)
    for i in range(n):
        # the one-number functions
        sets = {
            'sqr': [real(1, 255, neg=.1), real(0x70, 0x90, neg=0)],
            'log': [real(1, 255, neg=.05), real(0x7f, 0x82, neg=0), real(0x80, 0x81, neg=0, sparse=0)],
            'exp': [real(0x60, 0x88), real(0x78, 0x87), real(0x86, 0x87, sparse=0)],
            'sin': [real(0x60, 0x94), real(0x7c, 0x84), real(0x80, 0x83, sparse=0)],
            'atn': [real(1, 255), real(0x70, 0x90), real(0x7f, 0x82, sparse=0)],
        }
        sets['log10'] = sets['log']; sets['cos'] = sets['tan'] = sets['sin']
        for name, addr in F1:
            if not want(name): continue
            modes = (0, 1) if name in ('sin', 'cos', 'tan', 'atn') else (0,)
            for x in sets[name] + ([ZERO] if i == 0 else []):
                for mode in modes:
                    if len(modes) > 1: M.call(ANGLE, AF=mode << 8)
                    M.poke(X, x); r = M.call(addr, HL=X)
                    out('%s%s(%s)' % (name, 'd' if mode else '', x.hex()), r)
        M.call(ANGLE, AF=0)
        # power: whole powers, halves, anything; a zero either side
        if want('pow'):
            ys = [whole(rnd.randrange(-45, 46)), whole(rnd.randrange(-300, 300)), real(0x7a, 0x86), real(0x60, 0xa2),
                  bytes([0, 0, 0, rnd.choice((0, 0x80)), 0x80])]
            xs = [real(0x78, 0x88), real(0x40, 0xc0, neg=.3), whole(rnd.randrange(-12, 13))]
            for x in xs + ([ZERO] if i < 4 else []):
                for y in ys + ([ZERO] if i < 4 else []):
                    M.poke(X, x); M.poke(Y, y); r = M.call(0xBDA0, HL=X, DE=Y)
                    out('pow(%s,%s)' % (x.hex(), y.hex()), r)
        # times a power of ten
        if want('ten'):
            for x in [real(0x40, 0xc0), real(1, 255)]:
                a = rnd.randrange(-45, 46) if rnd.random() < .8 else rnd.randrange(-128, 128)
                M.poke(X, x); r = M.call(0xBD79, HL=X, AF=(a & 255) << 8)
                out('ten(%s,%d)' % (x.hex(), a), r)
        # number-to-text's first step
        if want('dec'):
            for x in [real(1, 255), real(0x70, 0xa0), whole(rnd.randrange(-100000, 100000))]:
                M.poke(X, x); r = M.call(0xBD76, HL=X)
                out('dec(%s)' % x.hex(), r, ' BC%04X DE%04X' % (r['BC'], r['DE']), whole=True)
        # FIX, INT, to a 4-byte whole number: the bytes, B and C, A
        for name, addr in (('fix', 0xBD70), ('int', 0xBD73), ('bin', 0xBD6D)):
            if not want(name): continue
            for x in [real(0x70, 0xa4), real(1, 255), whole(rnd.randrange(-70000, 70000))]:
                M.poke(X, x); r = M.call(addr, HL=X)
                out('%s(%s)' % (name, x.hex()), r, ' BC%04X A%02X' % (r['BC'], r['AF'] >> 8), whole=True)

main()
