// tools/build.js - builds the ROMs: build/stock.rom (BASIC 1.1 from src/orig, which must come
// out byte for byte the same as the real ROM) and BASIC5's ROMs (build/basic5a.rom, basic5b.rom)
// from src/basic5, with their symbol files.
// © 2026 Cyborg Unicorn Pty Ltd
//   node tools/build.js
'use strict';
var fs = require('fs'), path = require('path'), cp = require('child_process');
var ROOT = path.join(__dirname, '..');
var SJ = process.env.SJASMPLUS || '/home/claude/tools/sjasmplus/sjasmplus';
var B = path.join(ROOT, 'build');
fs.mkdirSync(B, { recursive: true });
function asm(dir, file, args) {
	try {
		return cp.execFileSync(SJ, ['--dirbol', '--nologo', '--msg=war'].concat(args, [file]), { cwd: dir, encoding: 'latin1' });
	} catch (e) { console.log(e.stdout + e.stderr); process.exit(1); }
}
// stock BASIC 1.1
asm(path.join(ROOT, 'src', 'orig'), 'Main.asm', ['--raw=' + path.join(B, 'stock.rom'), '--sym=' + path.join(B, 'stock.sym')]);
var real = fs.readFileSync(path.join(ROOT, 'src', 'orig', 'Amstrad CPC 6128 BASIC (1986).rom'));
if (!real.equals(fs.readFileSync(path.join(B, 'stock.rom')))) { console.log('build/stock.rom is not the same as the real BASIC 1.1 ROM'); process.exit(1); }
console.log('stock.rom: the same as the real BASIC 1.1 ROM');
// BASIC5
var out = asm(path.join(ROOT, 'src', 'basic5'), 'basic5.asm', ['--sym=' + path.join(B, 'basic5.sym'), '--lst=' + path.join(B, 'basic5.lst')]);
if (out.trim()) console.log(out.trim());
var sym = {};
fs.readFileSync(path.join(B, 'basic5.sym'), 'latin1').split('\n').forEach(function (l) {
	var m = /^([A-Za-z_][\w.]*): EQU 0x([0-9A-F]+)/.exec(l); if (m) sym[m[1]] = parseInt(m[2], 16);
});
['a', 'b'].forEach(function (r) {
	var f = path.join(B, 'basic5' + r + '.rom'), d = fs.readFileSync(f);
	if (d.length !== 16384) { console.log(f + ' is ' + d.length + ' bytes, not 16384'); process.exit(1); }
	var used = 0; for (var i = 0; i < 0x3f00; i++) if (d[i] !== 0xff) used = i + 1;
	console.log('basic5' + r + '.rom: ' + used + ' bytes used before the gate, ' + (0x3f00 - used) + ' free');
});
