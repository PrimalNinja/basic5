# tools/lrtime.py - how long every firmware entry takes, the new lower ROM against the Amstrad one:
# every jumpblock entry (but those that wait, restart or never come back) called with the same
# registers on each, its time in NOPs (microseconds on a CPC). The ones that matter most are
# also called with real work to do (a long line, a fill, a screen clear, a far call into ROM 0).
# © 2026 Cyborg Unicorn Pty Ltd
#   python3 tools/lrtime.py [lower.rom] > out.txt          (no ROM: the core's own firmware)
#   python3 tools/lrtime.py --compare orig.txt mine.txt    (a table, the slowest against the
#                                                           original first)
# (One firmware a run: two cores in one process don't mix.)
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lrregs import SKIP, entries, REGS_IN

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')      # BASIC5 (its ROMs)
J = dict(entries())
J.setdefault('GRA_LINE_ABSOLUTE', J.get('GRA_LlNE_ABSOLUTE'))      # (spelt so in the jumpblock file)
REAL_A, REAL_B = 0x9000, 0x9010
REPS = 3

def reals(m, a, b):
    m.poke(REAL_A, bytes(a)); m.poke(REAL_B, bytes(b))

# (a name, the calls before it (entry, registers), the entry timed, its registers)
def work():
    w = []
    mv = lambda x, y: ('GRA_MOVE_ABSOLUTE', dict(DE=x, HL=y))
    w.append(('TXT OUTPUT "A"', [], 'TXT_OUTPUT', dict(AF=0x4100)))
    w.append(('TXT OUTPUT 80 chars (each)', [], 'TXT_OUTPUT*80', dict(AF=0x4100)))
    # (a line feed on the bottom line, then a character: the roll comes with the one or the other)
    w.append(('TXT OUTPUT LF + "A" (the roll)', [('TXT_SET_CURSOR', dict(HL=0x0119))], 'TXT_OUTPUT+A', dict(AF=0x0A00)))
    w.append(('TXT WR CHAR "A"', [], 'TXT_WR_CHAR', dict(AF=0x4100)))
    w.append(('TXT RD CHAR', [('TXT_SET_CURSOR', dict(HL=0x0101))], 'TXT_RD_CHAR', {}))
    w.append(('TXT CLEAR WINDOW (whole)', [], 'TXT_CLEAR_WINDOW', {}))
    w.append(('SCR CLEAR', [], 'SCR_CLEAR', {}))
    w.append(('GRA CLEAR WINDOW (whole)', [], 'GRA_CLEAR_WINDOW', {}))
    w.append(('GRA PLOT ABSOLUTE', [], 'GRA_PLOT_ABSOLUTE', dict(DE=320, HL=200)))
    w.append(('GRA TEST ABSOLUTE', [], 'GRA_TEST_ABSOLUTE', dict(DE=320, HL=200)))
    w.append(('GRA LINE 639,399 (diagonal)', [mv(0, 0)], 'GRA_LINE_ABSOLUTE', dict(DE=639, HL=399)))
    w.append(('GRA LINE 639,0 (across)', [mv(0, 0)], 'GRA_LINE_ABSOLUTE', dict(DE=639, HL=0)))
    w.append(('GRA LINE 0,399 (up)', [mv(0, 0)], 'GRA_LINE_ABSOLUTE', dict(DE=0, HL=399)))
    w.append(('GRA LINE 20,10 (short)', [mv(0, 0)], 'GRA_LINE_ABSOLUTE', dict(DE=20, HL=10)))
    w.append(('GRA WR CHAR "A"', [mv(100, 100)], 'GRA_WR_CHAR', dict(AF=0x4100)))
    w.append(('GRA FILL 160x100 box', [('GRA_CLEAR_WINDOW', {}), ('GRA_WIN_WIDTH', dict(DE=200, HL=519)),
              ('GRA_WIN_HEIGHT', dict(DE=299, HL=100)), mv(300, 200)], 'GRA_FILL', dict(AF=0x0300, HL=0x4000, DE=0x3000)))
    w.append(('SCR DOT POSITION', [], 'SCR_DOT_POSITION', dict(DE=100, HL=100)))
    w.append(('SCR CHAR POSITION', [], 'SCR_CHAR_POSITION', dict(HL=0x0505)))
    w.append(('KM READ CHAR (none)', [], 'KM_READ_CHAR', {}))
    w.append(('KM READ KEY (none)', [], 'KM_READ_KEY', {}))
    w.append(('FAR CALL into ROM 0 (RST 3)', [], 'FAR', {}))
    w.append(('KL ROM SELECT + RESTORE', [], 'ROMSEL', {}))
    for nm, a, b in (('2.5, 1.5', [0, 0, 0, 0x20, 0x82], [0, 0, 0, 0x40, 0x81]),
                     ('123.456, 0.789', [0xd5, 0x78, 0xe9, 0x76, 0x87], [0x50, 0x8d, 0x97, 0x49, 0x80])):
        for e in ('REAL_ADDITION', 'REAL_REVERSE_SUBTRACTION', 'REAL_MULTIPLICATION', 'REAL_DIVISION', 'REAL_COMPARISON',
                  'REAL_SQR', 'REAL_POWER', 'REAL_LOG', 'REAL_LOG_10', 'REAL_EXP', 'REAL_SINE', 'REAL_COSINE',
                  'REAL_TANGENT', 'REAL_ARCTANGENT', 'REAL_TO_INTEGER', 'REAL_TO_BINARY', 'REAL_FIX', 'REAL_INT',
                  'REAL_prepare_for_decimal', 'REAL_RND', 'REAL_RANDOMIZE_seed'):
            w.append((e.replace('_', ' ') + ' ' + nm, [('REALS', (a, b))], e, dict(HL=REAL_A, DE=REAL_B)))
    w.append(('INTEGER TO REAL 12345', [], 'INTEGER_TO_REAL', dict(HL=12345, DE=REAL_A)))
    return w

def run(lower):
    from lrcall import Machine
    roms = [(i, os.path.join(ROOT, 'build', 'basic5%s.rom' % c)) for i, c in enumerate('abc')]
    m = Machine(lower, frames=400, roms=roms)     # (BASIC5 whole, so it starts as it should)
    m.call(0xBC0E, AF=0x0100)                   # mode 1
    # a far call: RST 3 with an address -> (an address in ROM 0 holding a RET, ROM 0)
    rom0 = open(roms[0][1], 'rb').read()
    ret = 0xC000 + rom0.index(b'\xc9', 0x100)
    m.poke(0x9200, bytes([ret & 255, ret >> 8, 0]))
    m.poke(0x9100, bytes([0xdf, 0x00, 0x92, 0xc9]))                    # rst 3: dw &9200: ret
    m.poke(0x9180, bytes([0x0e, 0x00, 0xcd, 0x0f, 0xb9, 0xcd, 0x18, 0xb9, 0xc9]))   # ld c,0: KL ROM SELECT, RESTORE
    out = []
    for name, pre, e, regs in work():
        try:
            best = None
            for rep in range(REPS):         # (the quickest of a few: one with no interrupt in it, if it's short)
                for pe, pr in pre:
                    if pe == 'REALS': reals(m, *pr)
                    else: m.call(J[pe], limit=20000000, **pr)
                if e == 'FAR': m.call(0x9100, **regs)
                elif e == 'ROMSEL': m.call(0x9180, **regs)
                elif e.endswith('+A'):
                    m.call(J[e[:-2]], limit=20000000, **regs); t = m.nops
                    m.call(J[e[:-2]], limit=20000000, AF=0x4100); m.nops += t
                elif e.endswith('*80'):
                    t = 0
                    for _ in range(80): m.call(J[e[:-3]], **regs); t += m.nops
                    m.nops = t // 80
                else: m.call(J[e], limit=20000000, **regs)
                best = m.nops if best is None else min(best, m.nops)
                if best > 20000: break
            out.append('%s|%d' % (name, best))
        except Exception:
            out.append('%s|-' % name)
        print(out[-1]); sys.stdout.flush()
    m.call(0xBC0E, AF=0x0100)
    m.call(J['GRA_WIN_WIDTH'], DE=0, HL=639); m.call(J['GRA_WIN_HEIGHT'], DE=399, HL=0)
    for name, addr in entries():                # every other entry: the same registers on each
        if name in SKIP: continue
        if addr >= 0xBDCD: continue             # (the indirections: jumps into the ROM, for the firmware's own use)
        r = dict(REGS_IN[0])
        if name.startswith(('REAL_', 'INTEGER_', 'BINARY_')):
            reals(m, [0, 0, 0, 0x20, 0x82], [0, 0, 0, 0x40, 0x81]); r['HL'] = REAL_A; r['DE'] = REAL_B
        try:
            best = None
            for rep in range(REPS):
                if name.startswith(('REAL_', 'INTEGER_', 'BINARY_')): reals(m, [0, 0, 0, 0x20, 0x82], [0, 0, 0, 0x40, 0x81])
                m.call(addr, limit=400000, **r)
                best = m.nops if best is None else min(best, m.nops)
                if best > 20000: break
            print('%s|%d' % (name, best))
        except Exception:
            print('%s|-' % name)
        sys.stdout.flush()

def compare(fa, fb):
    def load(f):
        d = {}; order = []
        for l in open(f):
            if '|' in l:
                k, v = l.rstrip('\n').rsplit('|', 1); d[k] = v; order.append(k)
        return d, order
    a, order = load(fa); b, _ = load(fb)
    rows = []
    for k in order:
        if k not in b: continue
        if a[k] == '-' or b[k] == '-': rows.append((0, k, a[k], b[k], '')); continue
        x, y = int(a[k]), int(b[k])
        rows.append((y / x if x else 0, k, x, y, '%.2f' % (y / x) if x else ''))
    ok = [r for r in rows if r[4]]
    slow = sorted([r for r in ok if r[3] > r[2]], key=lambda r: -r[0])
    fast = sorted([r for r in ok if r[3] <= r[2]], key=lambda r: r[0])
    def table(title, rs, lab):
        print(title + '\n')
        print('%-40s %10s %10s %9s' % ('routine', 'Amstrad', 'new', lab)); print('-' * 72)
        for r in rs:
            print('%-40s %10d %10d %9.2f' % (r[1], r[2], r[3], r[3] / r[2] if lab == 'x slower' else r[2] / r[3]))
        print()
    print('The new lower ROM (lowrom) against the Amstrad 6128 lower ROM: microseconds a call (a lower number is faster)\n')
    table('TABLE 1 - where the new ROM is slower than the Amstrad ROM (%d)' % len(slow), slow, 'x slower')
    table('TABLE 2 - where the new ROM is the same or faster (%d)' % len(fast), fast, 'x faster')
    odd = [r for r in rows if not r[4]]
    if odd:
        print('Not comparable (one side never came back with these inputs):')
        for r in odd: print('  %s: Amstrad %s, new %s' % (r[1], r[2], r[3]))
    print('\n(Each is the quickest of %d calls, so a short one has no timer interrupt in it; one longer than\n'
          'the 3.3 ms between interrupts has them in it on both.)' % REPS)

if __name__ == '__main__':
    if sys.argv[1:2] == ['--compare']: compare(sys.argv[2], sys.argv[3])
    else: run(sys.argv[1] if len(sys.argv) > 1 else None)
