# tools/lrkeep.py - every firmware entry's registers and flags on exit, the lower ROM against the
# original: the entries tools/lrregs.py leaves out too (those that take an event block, a ticker,
# a buffer ...: given real ones here). Lists the registers the original keeps and the lower ROM
# doesn't, and where a value or flag the original gives back is different.
# © 2026 Cyborg Unicorn Pty Ltd
#   python3 tools/lrkeep.py [lower.rom] > out.txt ;  python3 tools/lrkeep.py --compare orig.txt mine.txt
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lrregs import entries
J = dict(entries())
J.update(KL_U_ROM_ENABLE=0xB900, KL_U_ROM_DISABLE=0xB903, KL_L_ROM_ENABLE=0xB906, KL_L_ROM_DISABLE=0xB909, KL_ROM_RESTORE=0xB90C,
         KL_ROM_SELECT=0xB90F, KL_CURR_SELECTION=0xB912, KL_PROBE_ROM=0xB915, KL_ROM_DESELECT=0xB918, KL_LDIR=0xB91B, KL_LDDR=0xB91E,
         KL_POLL_SYNCHRONOUS=0xB921, KL_SCAN_NEEDED=0xB92A)
NEVER = {'KM_WAIT_CHAR', 'KM_WAIT_KEY', 'TEXT_INPUT', 'MC_BOOT_PROGRAM', 'MC_START_PROGRAM', 'KL_CHOKE_OFF', 'KL_ROM_WALK', 'KL_INIT_BACK',
         'CAS_IN_OPEN', 'CAS_OUT_OPEN', 'CAS_IN_CHAR', 'CAS_IN_DIRECT', 'CAS_OUT_CHAR', 'CAS_OUT_DIRECT', 'CAS_IN_CLOSE', 'CAS_OUT_CLOSE',
         'CAS_IN_ABANDON', 'CAS_OUT_ABANDON', 'CAS_CATALOG', 'CAS_WRITE', 'CAS_READ', 'CAS_CHECK', 'CAS_RETURN', 'CAS_TEST_EOF',
         'MC_PRINT_CHAR', 'MC_SEND_PRINTER', 'MC_WAIT_PRINTER', 'KL_FAR_PCHL', 'KL_FAR_ICALL', 'KL_LOW_PCHL', 'KL_SIDE_PCHL',
         'PCBC_INSTRUCTION', 'PCDE_INSTRUCTION', 'PCHL_INSTRUCTION', 'MC_JUMP_RESTORE', 'KM_EXP_BUFFER', 'MC_WAIT_FLYBACK', 'KL_L_ROM_ENABLE',
         'KL_L_ROM_DISABLE', 'KL_U_ROM_ENABLE', 'KL_U_ROM_DISABLE', 'KL_ROM_RESTORE', 'KL_DO_SYNC', 'KM_RESET', 'KM_INITIALISE',
         'JUMP_RESTORE', 'SCR_INITIALISE', 'TXT_INITIALISE', 'GRA_INITIALISE', 'SOUND_RESET', 'SCR_RESET', 'TXT_RESET', 'GRA_RESET',
         'CAS_INITIALISE', 'KL_BANK_SWITCH', 'KL_RAM_SELECT'}
EV, FF, FT, TK, SY, BUF = 0x9100, 0x9110, 0x9120, 0x9130, 0x9150, 0x9300
# entries that need real things: (name, registers) in this order, first; then all the rest
SPECIAL = [
    ('KL_INIT_EVENT', dict(HL=EV, BC=0x8100, DE=0x9200)), ('KL_NEW_FRAME_FLY', dict(HL=FF, BC=0x8100, DE=0x9200)),
    ('KL_ADD_FRAME_FLY', dict(HL=FF)), ('KL_DEL_FRAME_FLY', dict(HL=FF)), ('KL_DEL_FRAME_FLY', dict(HL=FF)),
    ('KL_NEW_FAST_TICKER', dict(HL=FT, BC=0x8100, DE=0x9200)), ('KL_ADD_FAST_TICKER', dict(HL=FT)), ('KL_DEL_FAST_TICKER', dict(HL=FT)),
    ('KL_INIT_EVENT', dict(HL=TK + 6, BC=0x8100, DE=0x9200)), ('KL_ADD_TICKER', dict(HL=TK, DE=100, BC=50)),
    ('KL_DEL_TICKER', dict(HL=TK)), ('KL_DEL_TICKER', dict(HL=TK)),
    ('KL_EVENT', dict(HL=EV)), ('KL_DISARM_EVENT', dict(HL=EV)),
    ('KL_INIT_EVENT', dict(HL=SY, BC=0x0200, DE=0x9200)), ('KL_SYNC_RESET', {}), ('KL_POLL_SYNCHRONOUS', {}), ('KL_NEXT_SYNC', {}),
    ('KL_EVENT', dict(HL=SY)), ('KL_POLL_SYNCHRONOUS', {}), ('KL_NEXT_SYNC', {}), ('KL_DONE_SYNC', dict(AF=0, HL=SY)),
    ('KL_EVENT', dict(HL=SY)), ('KL_DEL_SYNCHRONOUS', dict(HL=SY)), ('KL_NEXT_SYNC', {}),
    ('KL_EVENT_DISABLE', {}), ('KL_EVENT_ENABLE', {}), ('KL_TIME_SET', dict(DE=1, HL=2)), ('KL_TIME_PLEASE', {}),
    ('KL_LOG_EXT', dict(BC=0x9400, HL=0x9410)), ('KL_FIND_COMMAND', dict(HL=0x9420)), ('KL_FIND_COMMAND', dict(HL=0x9422)),
    ('KL_PROBE_ROM', dict(BC=0x0007)), ('KL_PROBE_ROM', dict(BC=0x0000)), ('KL_CURR_SELECTION', {}),
    ('KL_ROM_SELECT', dict(BC=0x0007)), ('KL_ROM_DESELECT', dict(BC=0x0000)), ('KL_LDIR', dict(HL=0x9500, DE=0x9520, BC=8)),
    ('KL_LDDR', dict(HL=0x9527, DE=0x9547, BC=8)), ('KL_SCAN_NEEDED', {}),
    ('KM_SET_EXPAND', dict(BC=0x8003, HL=0x9430)), ('KM_GET_EXPAND', dict(AF=0x8000, HL=1)), ('KM_GET_EXPAND', dict(AF=0x8000, HL=9)),
    ('TXT_SET_M_TABLE', dict(DE=0x00F0, HL=BUF)), ('TXT_GET_M_TABLE', {}), ('TXT_SET_MATRIX', dict(AF=0xF100, HL=0x9500)),
    ('TXT_GET_MATRIX', dict(AF=0x4100)), ('TXT_GET_MATRIX', dict(AF=0xF100)),
    ('SOUND_QUEUE', dict(HL=0x9440)), ('SOUND_CHECK', dict(AF=0x0100)), ('SOUND_ARM_EVENT', dict(AF=0x0100, HL=EV)),
    ('SOUND_RELEASE', dict(AF=0x0700)), ('SOUND_HOLD', {}), ('SOUND_CONTINUE', {}), ('SOUND_AMPL_ENVELOPE', dict(AF=0x0100, HL=0x9450)),
    ('SOUND_TONE_ENVELOPE', dict(AF=0x0100, HL=0x9450)), ('SOUND_A_ADDRESS', dict(AF=0x0100)), ('SOUND_T_ADDRESS', dict(AF=0x0100)),
    ('KM_ARM_BREAK', dict(DE=0x9200, BC=0x00FF)), ('KM_BREAK_EVENT', {}), ('KM_DISARM_BREAK', {}),
    ('SCR_SET_MODE', dict(AF=0x0100)), ('MC_SET_MODE', dict(AF=0x0100)), ('SCR_SET_BASE', dict(AF=0xC000)), ('SCR_SET_OFFSET', dict(HL=0)),
    ('MC_SCREEN_OFFSET', dict(AF=0xC000, HL=0)), ('SCR_SET_POSITION', dict(AF=0xC000, HL=0)), ('SCR_GET_LOCATION', {}),
    ('GRA_FILL', dict(AF=0x0100, HL=BUF, DE=200)),
    ('TXT_SET_CURSOR', dict(HL=0x0505)), ('TXT_OUTPUT', dict(AF=0x4100)), ('TXT_WR_CHAR', dict(AF=0x4200)), ('TXT_RD_CHAR', {}),
    ('TXT_SET_CURSOR', dict(HL=0x0505)), ('TXT_RD_CHAR', {}), ('TXT_OUTPUT', dict(AF=0x0700)), ('TXT_OUTPUT', dict(AF=0x0A00)),
    ('TXT_WIN_ENABLE', dict(HL=0x0205, DE=0x0A14)), ('TXT_GET_WINDOW', {}), ('TXT_CLEAR_WINDOW', {}), ('TXT_VALIDATE', dict(HL=0x2020)),
    ('TXT_WIN_ENABLE', dict(HL=0x0027, DE=0x0018)), ('TXT_STR_SELECT', dict(AF=0x0300)), ('TXT_SWAP_STREAMS', dict(BC=0x0003)),
    ('TXT_STR_SELECT', dict(AF=0x0000)), ('TXT_SET_PEN', dict(AF=0x0200)), ('TXT_GET_PEN', {}), ('TXT_SET_PAPER', dict(AF=0x0300)),
    ('TXT_GET_PAPER', {}), ('TXT_INVERSE', {}), ('TXT_INVERSE', {}), ('TXT_SET_PEN', dict(AF=0x0100)), ('TXT_SET_PAPER', dict(AF=0x0000)),
    ('GRA_SET_ORIGIN', dict(DE=0, HL=0)), ('GRA_MOVE_ABSOLUTE', dict(DE=100, HL=100)), ('GRA_PLOT_ABSOLUTE', dict(DE=102, HL=104)),
    ('GRA_TEST_ABSOLUTE', dict(DE=102, HL=104)), ('GRA_TEST_ABSOLUTE', dict(DE=200, HL=104)), ('GRA_LINE_ABSOLUTE', dict(DE=130, HL=140)),
    ('GRA_ASK_CURSOR', {}), ('GRA_MOVE_RELATIVE', dict(DE=5, HL=0xFFFB)), ('GRA_PLOT_RELATIVE', dict(DE=5, HL=5)),
    ('GRA_TEST_RELATIVE', dict(DE=0, HL=0)), ('GRA_LINE_RELATIVE', dict(DE=20, HL=0xFFF0)), ('GRA_WR_CHAR', dict(AF=0x4100)),
    ('GRA_WIN_WIDTH', dict(DE=50, HL=400)), ('GRA_WIN_HEIGHT', dict(DE=300, HL=60)), ('GRA_GET_W_WIDTH', {}), ('GRA_GET_W_HEIGHT', {}),
    ('GRA_CLEAR_WINDOW', {}), ('GRA_WIN_WIDTH', dict(DE=0, HL=639)), ('GRA_WIN_HEIGHT', dict(DE=399, HL=0)),
    ('GRA_SET_PEN', dict(AF=0x0200)), ('GRA_GET_PEN', {}), ('GRA_SET_PAPER', dict(AF=0x0100)), ('GRA_GET_PAPER', {}), ('GRA_SET_PEN', dict(AF=0x0100)),
    ('GRA_SET_PAPER', dict(AF=0x0000)), ('GRA_FROM_USER', dict(DE=100, HL=100)),
    ('SCR_DOT_POSITION', dict(DE=100, HL=50)), ('SCR_CHAR_POSITION', dict(HL=0x0505)), ('SCR_NEXT_BYTE', dict(HL=0xC000)),
    ('SCR_PREV_BYTE', dict(HL=0xC001)), ('SCR_NEXT_LINE', dict(HL=0xC000)), ('SCR_PREV_LINE', dict(HL=0xC800)), ('SCR_NEXT_LINE', dict(HL=0xF800)),
    ('SCR_PREV_LINE', dict(HL=0xC000)), ('SCR_INK_ENCODE', dict(AF=0x0200)), ('SCR_INK_DECODE', dict(AF=0x8000)), ('SCR_SET_INK', dict(AF=0x0100, BC=0x1818)),
    ('SCR_GET_INK', dict(AF=0x0100)), ('SCR_SET_BORDER', dict(BC=0x0101)), ('SCR_GET_BORDER', {}), ('SCR_SET_FLASHING', dict(HL=0x0A0A)),
    ('SCR_GET_FLASHING', {}), ('SCR_FILL_BOX', dict(AF=0x0000, HL=0x0505, DE=0x0A0A)), ('SCR_FLOOD_BOX', dict(BC=0x0000, HL=0xC000, DE=0x0204)),
    ('SCR_CHAR_INVERT', dict(BC=0x00FF, HL=0x0303)), ('SCR_CHAR_INVERT', dict(BC=0x00FF, HL=0x0303)), ('SCR_HW_ROLL', dict(AF=0x0000, BC=0xFF00)),
    ('SCR_HW_ROLL', dict(AF=0x0000, BC=0x0000)), ('SCR_SW_ROLL', dict(AF=0x0000, BC=0xFF00, HL=0x0505, DE=0x0A0A)),
    ('SCR_UNPACK', dict(HL=0x9500, DE=0x9520)), ('SCR_REPACK', dict(AF=0x0100, HL=0x0303, DE=0x9520)), ('SCR_ACCESS', dict(AF=0x0000)),
    ('SCR_PIXELS', dict(BC=0x00C0, HL=0xC050)), ('SCR_HORIZONTAL', dict(AF=0x0100, DE=10, BC=100, HL=20)), ('SCR_VERTICAL', dict(AF=0x0100, DE=10, HL=20, BC=60)),
    ('SCR_SET_OFFSET', dict(HL=0)), ('KM_TEST_KEY', dict(AF=0x2F00)), ('KM_GET_TRANSLATE', dict(AF=0x2F00)), ('KM_GET_SHIFT', dict(AF=0x2F00)),
    ('KM_GET_CONTROL', dict(AF=0x2F00)), ('KM_SET_TRANSLATE', dict(AF=0x2F00, BC=0x2000)), ('KM_GET_REPEAT', dict(AF=0x2F00)),
    ('KM_SET_REPEAT', dict(AF=0x2F00, BC=0xFF00)), ('KM_CHAR_RETURN', dict(AF=0x4100)), ('KM_READ_CHAR', {}), ('KM_READ_CHAR', {}),
    ('KM_READ_KEY', {}), ('KM_FLUSH', {}), ('KM_SET_LOCKS', dict(HL=0x00FF)), ('KM_GET_STATE', {}), ('KM_SET_LOCKS', dict(HL=0x0000)),
    ('KM_GET_JOYSTICK', {}), ('KM_SET_DELAY', dict(HL=0x1E02)), ('KM_GET_DELAY', {}), ('MC_SET_INKS', dict(DE=0x9460)), ('MC_CLEAR_INKS', dict(DE=0x9460)),
    ('MC_RESET_PRINTER', {}), ('MC_BUSY_PRINTER', {}), ('MC_SOUND_REGISTER', dict(AF=0x0800, BC=0x0000)), ('MC_PRINT_TRANSLATION', dict(HL=0x9480)),
    ('CAS_SET_SPEED', dict(HL=167, AF=0x3200)), ('CAS_NOISY', dict(AF=0x0000)), ('CAS_STOP_MOTOR', {}), ('CAS_RESTORE_MOTOR', dict(AF=0x0000)),
]
BASE = dict(AF=0x0112, BC=0x1234, DE=0x5678, HL=0x9ABC, IX=0x1357, IY=0x2468)
def run(lower):
    from lrcall import Machine
    m = Machine(lower)
    m.call(0xBC0E, AF=0x0100)                   # mode 1
    m.poke(0x9100, bytes(0x500))
    m.poke(0x9200, b'\xc9')
    m.poke(0x9400, bytes([0x08, 0x94, 0xc3, 0x00, 0x92, 0, 0, 0, ord('X') | 0x80, 0]))
    m.poke(0x9420, bytes([ord('Q') | 0x80, 0, ord('X') | 0x80]))
    m.poke(0x9430, b'ABC')
    m.poke(0x9440, bytes([1, 0, 0, 200, 0, 0, 5, 20, 0]))
    m.poke(0x9450, bytes([1, 10, 1, 10] + [0] * 12))
    m.poke(0x9460, bytes([4] * 17))
    m.poke(0x9480, bytes([0]))
    done = set()
    seq = list(SPECIAL)
    for name, addr in entries():
        if name not in NEVER and name not in [s[0] for s in SPECIAL] and not name.startswith(('REAL_', 'INTEGER_', 'BINARY_')): seq.append((name, {}))
    n = {}
    for name, regs in seq:
        if name not in J: continue
        r = dict(BASE); r.update(regs)
        k = n.get(name, 0); n[name] = k + 1
        try:
            o = m.call(J[name], limit=3000000, **r)
            s = ' '.join('%s=%04X' % (x, o[x] & (0xFFC1 if x == 'AF' else 0xFFFF)) for x in ('AF', 'BC', 'DE', 'HL', 'IX', 'IY'))
        except Exception:
            s = 'no return'
        print('%s#%d|%s|%s' % (name, k, ' '.join('%s=%04X' % (x, r[x]) for x in ('AF', 'BC', 'DE', 'HL', 'IX', 'IY')), s))
        sys.stdout.flush()
def compare(fa, fb):
    a = [l.rstrip('\n').split('|') for l in open(fa) if '|' in l]
    b = dict((l.split('|')[0], l.rstrip('\n').split('|')[2]) for l in open(fb) if '|' in l)
    kept = []; diff = []
    for k, rin, ro in a:
        rm = b.get(k)
        if rm is None: continue
        if 'no return' in (ro, rm):
            if ro != rm: kept.append('%-26s orig: %s; mine: %s' % (k, ro, rm))
            continue
        i = dict(x.split('=') for x in rin.split()); o = dict(x.split('=') for x in ro.split()); mm = dict(x.split('=') for x in rm.split())
        kk = [r for r in ('BC', 'DE', 'HL', 'IX', 'IY') if o[r] == i[r] and mm[r] != i[r]]
        if int(o['AF'], 16) >> 8 == int(i['AF'], 16) >> 8 and int(mm['AF'], 16) >> 8 != int(i['AF'], 16) >> 8: kk.append('A')
        if kk: kept.append('%-26s the original keeps %s (in %s): mine %s' % (k, ','.join(kk), ' '.join(i[r] for r in ('BC', 'DE', 'HL')), ' '.join('%s=%s' % (r, mm[r]) for r in kk if r != 'A')))
        dd = [r for r in ('BC', 'DE', 'HL') if o[r] != i[r] and mm[r] != o[r]]
        fo, fm = int(o['AF'], 16), int(mm['AF'], 16)
        fl = ''.join(n for bit, n in ((1, 'C'), (0x40, 'Z'), (0x80, 'S')) if (fo ^ fm) & bit)
        if (fo ^ fm) & 0xFF00 and (fo >> 8) != (int(i['AF'], 16) >> 8): dd.append('A')
        if dd or fl: diff.append('%-26s gives %s: orig %s | mine %s' % (k, ','.join(dd + ([fl] if fl else [])), ro[:31], rm[:31]))
    print('Registers the original keeps and the lower ROM does not (%d):' % len(kept)); print('\n'.join(kept))
    print('\nValues or flags given back that differ (%d):' % len(diff)); print('\n'.join(diff))
if __name__ == '__main__':
    if sys.argv[1:2] == ['--compare']: compare(sys.argv[2], sys.argv[3])
    else: run(sys.argv[1] if len(sys.argv) > 1 else None)
