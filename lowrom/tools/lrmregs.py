# tools/lrmregs.py - the maths entries' registers and flags on exit (and the reals at HL and DE),
# for a spread of values: what a program like BASIC 1.1 gets back besides the result.
# © 2026 Cyborg Unicorn Pty Ltd
#   python3 tools/lrmregs.py [lower.rom] > out.txt ;  python3 tools/lrmregs.py --compare a.txt b.txt [--flags=HEX]
import sys, os, struct
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lrmtest import tor
E = [('MOVE', 0xBD61, 2), ('I2R', 0xBD64, 9), ('B2R', 0xBD67, 8), ('R2I', 0xBD6A, 1), ('R2B', 0xBD6D, 1), ('FIX', 0xBD70, 1),
     ('INT', 0xBD73, 1), ('DEC', 0xBD76, 1), ('10A', 0xBD79, 7), ('ADD', 0xBD7C, 2), ('RND', 0xBD7F, 1), ('RSUB', 0xBD82, 2),
     ('MUL', 0xBD85, 2), ('DIV', 0xBD88, 2), ('RND0', 0xBD8B, 1), ('CMP', 0xBD8E, 2), ('NEG', 0xBD91, 1), ('SGN', 0xBD94, 1),
     ('DEG', 0xBD97, 6), ('PI', 0xBD9A, 1), ('SQR', 0xBD9D, 1), ('POW', 0xBDA0, 2), ('LOG', 0xBDA3, 1), ('LOG10', 0xBDA6, 1),
     ('EXP', 0xBDA9, 1), ('SIN', 0xBDAC, 1), ('COS', 0xBDAF, 1), ('TAN', 0xBDB2, 1), ('ATN', 0xBDB5, 1), ('B5R', 0xBDB8, 8),
     ('RNDINIT', 0xBDBB, 0), ('RANDOMIZE', 0xBDBE, 1)]
V1 = [0, 1, -1, 2.5, -0.3, 100000, 1e-20, 32767, -32768, 32768, 65535.4, -65536, 1e30, 0.5, 4294967295.0, -4294967296.0, 3e9, 0.49999, -0.5, 7.99999999]
V2 = [(2.5, 1.5), (1.5, 2.5), (0, 3), (3, 0), (0, 0), (-2, 2), (2, -2), (-2, -2), (1e30, 1e30), (1e-30, 1e30), (1, 1e-12), (3, 3), (-1, 0), (0, -1),
      (1.7e38, 1.7e38), (-1.7e38, 1.7e38), (1e-30, 1e-30), (5, -5), (1, 3), (0.1, 0.2)]
def run(lower):
    import lrcall
    M = lrcall.Machine(lower)
    A, B = 0x9000, 0x9010
    for name, addr, kind in E:
        cases = []
        if kind == 1: cases = [(v, None, {}) for v in V1]
        elif kind == 2: cases = [(x, y, {}) for x, y in V2]
        elif kind == 9: cases = [(None, None, dict(HL=n, AF=s << 8)) for n in (0, 1, 255, 256, 32767, 32768, 65535) for s in (0, 0x80, 0xff)]
        elif kind == 8: cases = [(struct.pack('<I', n) + b'\x55', None, dict(AF=s << 8)) for n in (0, 1, 255, 65536, 0x80000000, 0xffffffff, 0x12345678) for s in (0, 0x80, 0x7f)]
        elif kind == 7: cases = [(v, None, dict(AF=(k & 255) << 8)) for v in (3, 0, -2.5, 1e30) for k in (-40, -13, -1, 0, 1, 5, 12, 13, 20, 38, 40, 100, -100)]
        elif kind == 6: cases = [(None, None, dict(AF=a << 8)) for a in (0, 1, 0xff)]
        else: cases = [(None, None, {})]
        for x, y, regs in cases:
            M.poke(A - 4, b'\xee' * 32); M.poke(B - 4, b'\xdd' * 16)
            if x is not None: M.poke(A, x if isinstance(x, bytes) else tor(float(x)))
            if y is not None: M.poke(B, tor(float(y)))
            r = dict(AF=0x00ff, BC=0x1234, DE=B, HL=A, IX=0x5678, IY=0x9abc); r.update(regs)
            if kind in (9,): r['DE'] = A
            try:
                o = M.call(addr, limit=3000000, **r)
                s = 'AF=%04X BC=%04X DE=%04X HL=%04X IX=%04X IY=%04X A:%s B:%s' % (o['AF'] & 0xffd7, o['BC'], o['DE'], o['HL'], o['IX'], o['IY'], M.peek(A - 4, 16).hex(), M.peek(B - 4, 13).hex())
            except Exception as e:
                s = 'no return'
            print('%s(%s,%s,%s)|%s' % (name, x.hex() if isinstance(x, bytes) else x, y, ' '.join('%s=%04X' % kv for kv in sorted(regs.items())), s))
    # the random numbers: a run of them
    M.call(0xBDBB)
    for i in range(6):
        o = M.call(0xBD7F, HL=A); print('RNDSEQ%d|%s AF=%04X' % (i, M.peek(A, 5).hex(), o['AF'] & 0xffd7))
def compare(fa, fb, mask):
    a = [l.rstrip('\n').split('|') for l in open(fa)]; b = dict(l.rstrip('\n').split('|') for l in open(fb))
    bad = 0; per = {}
    for k, v in a:
        w = b.get(k, '')
        va, vb = v.split(), w.split()
        if va[:1] != ['no'] and vb[:1] != ['no'] and len(va) == len(vb) and va[0].startswith('AF='):
            fa_, fb_ = int(va[0][3:], 16), int(vb[0][3:], 16)
            va[0] = 'AF=%04X' % (fa_ & mask); vb[0] = 'AF=%04X' % (fb_ & mask)
        if va != vb:
            bad += 1; n = k.split('(')[0]; per[n] = per.get(n, 0) + 1
            if per[n] <= 4: print('%s\n   orig %s\n   mine %s' % (k, v, w))
    print('%d of %d differ: %s' % (bad, len(a), ' '.join('%s:%d' % kv for kv in per.items())))
if __name__ == '__main__':
    if sys.argv[1:2] == ['--compare']:
        mask = 0xffd7
        for x in sys.argv[4:]:
            if x.startswith('--flags='): mask = 0xff00 | int(x[8:], 16)
        compare(sys.argv[2], sys.argv[3], mask)
    else: run(sys.argv[1] if len(sys.argv) > 1 else None)
