# tools/lrregs.py - the lower ROM's registers on exit against the original firmware's: every
# jumpblock entry (but those that wait, restart or never come back) called with the same
# registers on each; where the original keeps a register and this one doesn't, it's listed.
# © 2026 Cyborg Unicorn Pty Ltd
#   python3 tools/lrregs.py [lower.rom] > out.txt          (no ROM: the core's own firmware)
#   python3 tools/lrregs.py --compare orig.txt mine.txt
# (One firmware a run: two cores in one process don't mix.)
import sys, os, re
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

SKIP = {
    # wait for something, restart, never come back, or take a block (an event, a list, a buffer)
    'KM_WAIT_CHAR', 'KM_WAIT_KEY', 'TXT_RD_CHAR', 'TEXT_INPUT', 'MC_BOOT_PROGRAM', 'MC_START_PROGRAM',
    'MC_WAIT_FLYBACK', 'KL_CHOKE_OFF', 'KL_ROM_WALK', 'KL_INIT_BACK', 'KL_LOG_EXT', 'KL_FIND_COMMAND',
    'CAS_IN_OPEN', 'CAS_OUT_OPEN', 'CAS_IN_CHAR', 'CAS_IN_DIRECT', 'CAS_OUT_CHAR', 'CAS_OUT_DIRECT',
    'CAS_IN_CLOSE', 'CAS_OUT_CLOSE', 'CAS_IN_ABANDON', 'CAS_OUT_ABANDON', 'CAS_CATALOG', 'CAS_WRITE',
    'CAS_READ', 'CAS_CHECK', 'CAS_RETURN', 'CAS_TEST_EOF', 'MC_PRINT_CHAR', 'MC_SEND_PRINTER',
    'MC_WAIT_PRINTER', 'KL_FAR_PCHL', 'KL_FAR_ICALL', 'KL_LOW_PCHL', 'KL_SIDE_PCHL', 'PCBC_INSTRUCTION',
    'PCDE_INSTRUCTION', 'PCHL_INSTRUCTION', 'KL_POLL_SYNCHRONOUS', 'KL_DO_SYNC', 'KL_EVENT',
    'KL_SYNC_RESET', 'KL_NEXT_SYNC', 'KL_DONE_SYNC', 'KL_NEW_FAST_TICKER', 'KL_NEW_FRAME_FLY',
    'KL_ADD_FRAME_FLY', 'KL_ADD_FAST_TICKER', 'KL_ADD_TICKER', 'KL_INIT_EVENT', 'KL_DEL_FRAME_FLY',
    'KL_DEL_FAST_TICKER', 'KL_DEL_TICKER', 'KL_DEL_SYNCHRONOUS', 'KL_DISARM_EVENT', 'KM_SET_EXPAND',
    'KM_EXP_BUFFER', 'TXT_SET_M_TABLE', 'KL_BANK_SWITCH', 'KL_RAM_SELECT', 'MC_JUMP_RESTORE',
    'SOUND_QUEUE', 'SOUND_ARM_EVENT', 'KM_BREAK_EVENT', 'GRA_FILL', 'SCR_SET_BASE', 'MC_SCREEN_OFFSET',
    'SCR_SET_POSITION', 'KL_ROM_SELECT', 'KL_ROM_RESTORE', 'KL_ROM_DESELECTION', 'KL_U_ROM_DISABLE',
    'KL_L_ROM_ENABLE', 'KL_TIME_SET', 'SCR_SET_MODE', 'MC_SET_MODE', 'KM_ARM_BREAK',
}

def entries():
    f = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'src', 'inc', 'JumpblockMain6128.asm')
    out = []
    for l in open(f):
        m = re.match(r'(\w+)\s+EQU\s+\$([0-9A-F]{4})', l)
        if m and 0xBB00 <= int(m.group(2), 16) < 0xBE00: out.append((m.group(1), int(m.group(2), 16)))
    return out

REGS_IN = [dict(AF=0x0112, BC=0x0304, DE=0x0506, HL=0x0708), dict(AF=0x0212, BC=0x1314, DE=0x0020, HL=0x0010)]

def run(lower):
    from lrcall import Machine
    m = Machine(lower)
    m.call(0xBC0E, AF=0x0100)                   # mode 1
    for name, addr in entries():
        if name in SKIP: continue
        res = []
        for regs in REGS_IN:
            # the real-number entries get HL / DE -> reals in RAM
            r = dict(regs)
            if name.startswith('REAL_') or name.startswith('INTEGER_') or name.startswith('BIN_'):
                m.poke(0x9000, bytes([0, 0, 0, 0x20, 0x82]))     # 2.5
                m.poke(0x9010, bytes([0, 0, 0, 0x40, 0x81]))     # 1.5
                r['HL'] = 0x9000; r['DE'] = 0x9010
            try:
                o = m.call(addr, limit=400000, **r)
                res.append(' '.join('%s=%04X' % (k, o[k]) for k in ('AF', 'BC', 'DE', 'HL', 'IX', 'IY')))
            except Exception as e:
                res.append('no return')
        print('%s %04X | %s' % (name, addr, ' | '.join(res)))
        sys.stdout.flush()

def compare(fa, fb):
    def load(f):
        d = {}
        for l in open(f):
            p = l.rstrip('\n').split(' | ')
            d[p[0]] = p[1:]
        return d
    a, b = load(fa), load(fb)
    bad = 0
    for k in a:
        if k not in b: continue
        for n, (ra, rb) in enumerate(zip(a[k], b[k])):
            if 'no return' in (ra, rb):
                if ra != rb: print('%-28s run %d: orig %s, mine %s' % (k, n, ra, rb)); bad += 1
                continue
            da = dict(x.split('=') for x in ra.split()); db = dict(x.split('=') for x in rb.split())
            rin = REGS_IN[n]
            kept = []
            for reg in ('BC', 'DE', 'HL'):
                if int(da[reg], 16) == rin[reg] and int(db[reg], 16) != rin[reg]: kept.append(reg)
            if da['IX'] == 'FFFF' and db['IX'] != 'FFFF': kept.append('IX')    # (IX, IY aren't set: as they were)
            if kept: print('%-28s run %d: the original keeps %s; mine: %s' % (k, n, ','.join(kept), rb)); bad += 1
    print('%d differ' % bad)

if __name__ == '__main__':
    if sys.argv[1:2] == ['--compare']: compare(sys.argv[2], sys.argv[3])
    else: run(sys.argv[1] if len(sys.argv) > 1 and sys.argv[1] else None)
