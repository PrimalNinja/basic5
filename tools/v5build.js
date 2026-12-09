// tools/v5build.js - builds BASIC5 (the clean-room ROMs) from src/v5: build/basic5a.rom, basic5b.rom, basic5c.rom, basic5d.rom,
// and build/basic5x_zoscii.rom (the BASIC5X.ZOSCII extension ROM, which goes with this build of them).
// Makes the far-call stubs first (tools/v5far.js).
// © 2026 Cyborg Unicorn Pty Ltd
//   node tools/v5build.js
'use strict';
var fs = require('fs'), path = require('path'), cp = require('child_process');
var ROOT = path.join(__dirname, '..');
var SJ = process.env.SJASMPLUS || '/home/claude/tools/sjasmplus/sjasmplus';
var B = path.join(ROOT, 'build');
fs.mkdirSync(B, { recursive: true });
require('./v5far.js');
// jr that can't reach: jp instead (tools/v5jrfix.py edits the source)
cp.execFileSync('python3', [path.join(__dirname, 'v5jrfix.py')], { cwd: path.join(ROOT, 'src', 'v5'), stdio: 'inherit' });
var out;
try {
	out = cp.execFileSync(SJ, ['--dirbol', '--nologo', '--msg=war', '--sym=' + path.join(B, 'v5.sym'), '--lst=' + path.join(B, 'v5.lst'), 'v5.asm'],
		{ cwd: path.join(ROOT, 'src', 'v5'), encoding: 'latin1' });
} catch (e) { console.log((e.stdout + e.stderr).split('\n').slice(0, 60).join('\n')); process.exit(1); }
if (out.trim()) console.log(out.trim());
var sym = {};
fs.readFileSync(path.join(B, 'v5.sym'), 'latin1').split('\n').forEach(function (l) {
	var m = /^([A-Za-z_][\w.]*): EQU 0x([0-9A-F]+)/.exec(l); if (m) sym[m[1]] = parseInt(m[2], 16);
});
console.log('basic5x_zoscii.rom: ' + (sym['ROMZ.ROMZ_END'] - 0xc000) + ' bytes used (BASIC5X.ZOSCII: for this build of BASIC5 only)');
['a', 'b', 'c', 'd'].forEach(function (r) {
	var R = 'ROM' + r.toUpperCase(), end = sym[R + '.' + R + '_END'], low = sym[R + '.' + R + '_LOW_END'];
	if (low === undefined) { console.log('basic5' + r + '.rom: ' + (end - 0xc000) + ' bytes used before the gate, ' + (0xff00 - end) + ' free'); return; }
	// ROM A: code, a gap below the fixed entries at &F56E-&F77x, then more code up to the gate
	var cat = 0xd297 - sym[R + '.' + R + '_CAT_GAP'];
	console.log('basic5' + r + '.rom: ' + cat + ' free below &D297, ' + (0xf56e - low) + ' below &F56E, ' + (0xff00 - end) + ' above the fixed entries (' + (cat + 0xf56e - low + 0xff00 - end) + ' in all)');
});
