# tools/lrcall.py - calls firmware routines directly (through their jumpblock entries) on a CPC
# 6128 in the Caprice32 core, for testing a lower ROM: registers in, registers and RAM out.
# Used by tools/lrmtest.py (the maths pack against the original firmware's).
# © 2026 Cyborg Unicorn Pty Ltd
import os, sys, ctypes as C
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
# BASIC5's runner (b5run.py, the Caprice32 core): BASIC5 is the folder lowrom/ is in
B5 = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
sys.path.insert(1, os.path.join(B5, 'tools'))
import b5run

REGS = {'AF': 0, 'BC': 4, 'DE': 8, 'HL': 12, 'PC': 16, 'SP': 20, 'IX': 40, 'IY': 44}
TRAP = 0x8000                   # "jr $" here: where a called routine comes back to

class Machine:
    def __init__(self, lower=None, frames=150, roms=()):
        root = B5
        core = os.environ.get('CAP32CORE', '/home/claude/tools/libretro-cap32/cap32_libretro.so')
        null = os.open(os.devnull, os.O_WRONLY); saved = os.dup(1); os.dup2(null, 1)
        self.m = m = b5run.CPC(os.environ.get('LRDISC') or os.path.join(root, 'examples', 'sprites', 'sprites.dsk'), core,     # (env LRDISC: another disc)
            {'cap32_model': '6128', 'cap32_ram': '576', 'cap32_autorun': 'disabled', 'cap32_lang_layout': 'english',
             'cap32_statusbar': 'disabled', 'cap32_floppy_sound': 'disabled', 'cap32_scr_crop': 'disabled',
             'cap32_gfx_colors': '24bit', 'cap32_scr_tube': 'color', 'cap32_scr_intensity': '8'})
        os.dup2(saved, 1)
        m.rombufs = []
        for slot, f in roms:            # upper ROMs in slots (as b5run's --rom)
            b = C.create_string_buffer(open(f, 'rb').read()[:16384].ljust(16384, b'\xff'), 16384); m.rombufs.append(b)
            C.c_void_p.from_address(m.base + m.syms['memmap_ROM'] + 8 * slot).value = C.addressof(b)
        if lower:
            data = open(lower, 'rb').read()[:16384].ljust(16384, b'\xff')
            C.memmove(C.c_void_p.from_address(m.base + m.syms['pbROM']).value, data, 16384)
        if lower or roms: m.lib.retro_reset()
        for _ in range(frames): m.step()
        self.z = m.base + m.syms['z80']
        step0 = C.CFUNCTYPE(C.c_int)(m.base + m.syms['z80_execute'])
        gsp = C.CFUNCTYPE(C.c_void_p)(m.base + m.syms['retro_getScreenPtr'])
        cpc = m.base + m.syms['CPC']; vdu = m.base + m.syms['VDU']
        def step():
            base = C.c_void_p.from_address(cpc + 96); pos = C.c_void_p.from_address(cpc + 104)
            off = (pos.value or 0) - (base.value or 0)
            scrln = C.c_int.from_address(vdu + 0).value
            lo = C.c_uint.from_address(cpc + 88).value
            nb = gsp() + (scrln * lo * 4 if scrln > 0 else 0)
            base.value = nb; pos.value = nb + off
            step0()
        self.step = step
        self.poke(TRAP, b'\x18\xfe')
    def ramp(self):
        return self.m.lib.retro_get_memory_data(2)
    def poke(self, a, data):
        C.memmove(self.ramp() + a, bytes(data), len(data))
    def peek(self, a, n):
        return C.string_at(self.ramp() + a, n)
    def reg(self, r, v=None):
        p = C.c_uint16.from_address(self.z + REGS[r])
        if v is not None: p.value = v & 0xffff
        return p.value
    def call(self, addr, limit=2000000, **regs):
        """Call addr (a jumpblock entry) with the registers given; back at TRAP. Returns the regs."""
        C.c_ubyte.from_address(self.z + 51).value = 0      # IFF1, IFF2 off: no interrupts
        C.c_ubyte.from_address(self.z + 52).value = 0
        sp = 0xbf00
        self.poke(sp - 2, bytes([TRAP & 255, TRAP >> 8]))
        self.reg('SP', sp - 2)
        for r, v in regs.items(): self.reg(r, v)
        self.reg('PC', addr)
        C.c_uint32.from_address(self.z + 64).value = 1
        self.ring = []
        cyc = C.c_int.from_address(self.m.base + self.m.syms['iCycleCount'])
        self.nops = 0                   # the call's time: NOPs (microseconds), as b5run's prof
        for i in range(limit):
            pc = self.reg('PC')
            if pc == TRAP: break
            self.ring.append(pc)
            if len(self.ring) > 64: self.ring.pop(0)
            C.c_uint32.from_address(self.z + 64).value = 1
            self.step()
            self.nops += cyc.value
        else:
            raise RuntimeError('no return from %04X (PC %04X): %s' % (addr, self.reg('PC'), ' '.join('%04X' % x for x in self.ring)))
        self.nops //= 4
        return dict((r, self.reg(r)) for r in ('AF', 'BC', 'DE', 'HL', 'IX', 'IY'))
