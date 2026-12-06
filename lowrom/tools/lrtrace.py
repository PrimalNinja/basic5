# tools/lrtrace.py - what BASIC (the upper ROM) asks of the firmware and what it gets back: types
# a line at BASIC, then single-steps and writes every jumpblock call made from the upper ROM
# (registers in, registers out, the real at HL out for the maths), for two firmwares to compare.
# © 2026 Cyborg Unicorn Pty Ltd
#   python3 tools/lrtrace.py [--lower=rom] [--steps=N] [--esc=N: Escape pressed twice from step N] 'line to type|' > out.txt
#   python3 tools/lrtrace.py --compare orig.txt mine.txt [N]   (the first N differences)
# (No slot ROMs: the core's own BASIC 1.1. One firmware a run.)
import sys, os, ctypes as C
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lrregs import entries
POLL = ('KM_READ_CHAR', 'KM_READ_KEY', 'KM_TEST_BREAK', 'KL_POLL_SYNCHRONOUS', 'KM_WAIT_CHAR', 'KM_WAIT_KEY', 'KL_NEXT_SYNC', 'KL_TIME_PLEASE',
        'TXT_CUR_ON', 'TXT_CUR_OFF', 'TXT_PLACE_CURSOR', 'TXT_REMOVE_CURSOR', 'KM_CHAR_RETURN', 'TXT_DRAW_CURSOR', 'TXT_UNDRAW_CURSOR')

def run(lower, line, steps, frames, esc=0, nest=1, stamp=0):
    from lrcall import Machine
    import b5run
    m = Machine(lower, frames=frames)
    names = dict((a, n) for n, a in entries())
    for a, n in ((0xB900, 'KL_U_ROM_ENABLE'), (0xB903, 'KL_U_ROM_DISABLE'), (0xB906, 'KL_L_ROM_ENABLE'), (0xB909, 'KL_L_ROM_DISABLE'),
                 (0xB90C, 'KL_ROM_RESTORE'), (0xB90F, 'KL_ROM_SELECT'), (0xB912, 'KL_CURR_SELECTION'), (0xB915, 'KL_PROBE_ROM'),
                 (0xB918, 'KL_ROM_DESELECT'), (0xB91B, 'KL_LDIR'), (0xB91E, 'KL_LDDR'), (0xB921, 'KL_POLL_SYNCHRONOUS'), (0xB92A, 'KL_SCAN_NEEDED')):
        names[a] = n
    cpc = m.m
    def typ(ch):
        k = b5run.KEYS.get(ch, (13, 0)) if ch != '|' else (13, 0)
        cpc.keys = set([k[0]] + ([b5run.SHIFT] if k[1] else []))
        for _ in range(3): cpc.step()
        cpc.keys = set()
        for _ in range(3): cpc.step()
    for ch in line[:-1]: typ(ch)
    cpc.keys = set([13])
    for _ in range(2): cpc.step()
    open_calls = []             # (sp after return, name, regs in)
    out = []
    for i in range(steps):
        pc = m.reg('PC')
        if open_calls and pc >= 0xC000 and m.reg('SP') == open_calls[-1][0]:
            sp, n, rin = open_calls.pop()
            ro = [m.reg(r) for r in ('AF', 'BC', 'DE', 'HL')]
            extra = ''
            if n.startswith(('REAL_', 'INTEGER_', 'BINARY_', 'SET_ANGLE')): extra = ' @HL=' + m.peek(ro[3], 5).hex() if ro[3] < 0xBFF0 else ''
            out.append('%s|%04X %04X %04X %04X|%04X %04X %04X %04X%s' % ((n,) + tuple(rin) + tuple(ro) + (extra,)) + ('|@%d' % i if stamp else ''))
        if pc in names and (not open_calls or (nest and open_calls[-1][1] in ('KL_DO_SYNC',))):
            sp = m.reg('SP'); ret = m.peek(sp, 2); ret = ret[0] | (ret[1] << 8)
            if ret >= 0xC000:
                open_calls.append((sp + 2, names[pc], [m.reg(r) for r in ('AF', 'BC', 'DE', 'HL')]))
        if i == 20000: cpc.kb(False, 13, 0, 0); cpc.keys = set(); cpc.down = set()
        if esc and i in (esc, esc + 300000): cpc.kb(True, 27, 0, 0)       # Escape, twice
        if esc and i in (esc + 100000, esc + 400000): cpc.kb(False, 27, 0, 0)
        C.c_uint32.from_address(m.z + 64).value = 1
        m.step()
    print('\n'.join(out))
    print('\n'.join('SCREEN|' + r for r in b5run.screen_text(cpc)))

def compare(fa, fb, n):
    def load(f):
        return [l.rstrip('\n').split('|') for l in open(f) if '|' in l and not l.startswith(('SCREEN',) + POLL)]
    a, b = load(fa), load(fb)
    shown = 0
    for i in range(min(len(a), len(b))):
        x, y = a[i], b[i]
        if x[0] != y[0] or x[1] != y[1]:
            print('#%d the calls part: original %s %s, lower ROM %s %s' % (i, x[0], x[1], y[0], y[1]))
            for j in range(max(0, i - 6), i): print('   before: %s in %s | orig out %s | mine out %s' % (a[j][0], a[j][1], a[j][2], b[j][2]))
            break
        if x[2] != y[2]:
            ro, rm = x[2].split(), y[2].split()
            fl = int(ro[0], 16) ^ int(rm[0], 16)
            what = []
            if fl & 0xFF00: what.append('A')
            if fl & 0x01: what.append('carry')
            if fl & 0x40: what.append('zero')
            if fl & 0x80: what.append('sign')
            if fl & 0x3E: what.append('(other flags)')
            for k, r in ((1, 'BC'), (2, 'DE'), (3, 'HL')):
                if ro[k] != rm[k]: what.append(r)
            if ro[4:] != rm[4:]: what.append('real')
            print('#%d %s in %s\n      orig %s\n      mine %s   <- %s' % (i, x[0], x[1], x[2], y[2], ' '.join(what)))
            shown += 1
            if shown >= n: break
    print('calls: original %d, lower ROM %d' % (len(a), len(b)))

if __name__ == '__main__':
    a = sys.argv[1:]
    if a[:1] == ['--compare']: compare(a[1], a[2], int(a[3]) if len(a) > 3 else 20)
    else:
        lower = None; steps = 400000; frames = 250; esc = 0; stamp = 0
        rest = []
        for x in a:
            if x.startswith('--lower='): lower = x[8:]
            elif x.startswith('--steps='): steps = int(x[8:])
            elif x.startswith('--frames='): frames = int(x[9:])
            elif x.startswith('--esc='): esc = int(x[6:])
            elif x == '--stamp': stamp = 1
            else: rest.append(x)
        run(lower, rest[0], steps, frames, esc, 1, stamp)
