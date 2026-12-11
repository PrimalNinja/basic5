// tools/sprcomptest.js - SPRCOMP (sprcomp/SPRCOMP.BIN, the NTC BASIC program) run on an emulated CPC
// 6128 (tools/b5run.py) and checked:
//   1 every example image (examples/sprites/*.SPR) compiled for modes 0 and 1: the bytes it makes
//     (read from its output array in the CPC's memory: arr_ob in sprcomp/SPRCOMP.sym) must be the
//     file tools/sprcomp.js made (examples/sprites/NAME.SC0, NAME.SC1);
//     and the largest image there can be (8192 pixels) at 4 bits and at 1 bit a pixel, made here;
//   2 it starts with BASIC5's four ROMs and every extension ROM fitted (the lowest the ROMs' RAM
//     gets in this project), and says nothing about room;
//   3 it ends at or below &9FFF (ntc_bss + ntc_bss_size in SPRCOMP.sym): the same rule
//     tools/sprcompbuild.js stops the build on.
// (b5run's "until" looks at the screen's last line: after a compile that is the next "Image" prompt.)
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/sprcomptest.js [UNIDOS.ROM]     (with a UniDOS ROM: it is fitted too in part 2)
'use strict';
var fs = require('fs'), path = require('path'), cp = require('child_process'), os = require('os');
var ROOT = path.join(__dirname, '..'), B = path.join(ROOT, 'build'), EX = path.join(ROOT, 'examples', 'sprites'), SC = path.join(ROOT, 'sprcomp');
var OUT = path.join(B, 'test', 'sprcomp');
var unidos = process.argv[2] || process.env.UNIDOS;
var bad = 0, run = 0;
function check(what, ok, got) { run++; if (!ok) bad++; console.log((ok ? 'ok   ' : 'FAIL ') + what + (ok || !got ? '' : ': ' + got)); }
fs.mkdirSync(OUT, { recursive: true });
var sym = fs.readFileSync(path.join(SC, 'SPRCOMP.sym'), 'latin1'), m = /^arr_ob:\s+EQU\s+0x([0-9A-Fa-f]+)/m.exec(sym);
if (!m) { console.log('arr_ob is not in sprcomp/SPRCOMP.sym'); process.exit(1); }
var OB = parseInt(m[1], 16);
var NAMES = ['BALL', 'MAN', 'ROCK', 'TILE', 'LAMP', 'STAR'];

// 3 where it ends
function symv(n) { var x = new RegExp('^' + n + ':\\s+EQU\\s+0x([0-9A-Fa-f]+)', 'm').exec(sym); return x ? parseInt(x[1], 16) : -1; }
var top = (symv('ntc_bss') < 0 || symv('ntc_bss_size') < 0) ? -1 : Math.max(symv('ntc_end'), symv('ntc_bss') + symv('ntc_bss_size')) - 1;      // (its code, then its arrays)
check('SPRCOMP ends at or below &9FFF (it ends at &' + (top < 0 ? '?' : top.toString(16).toUpperCase()) + ')', top >= 0 && top < 0xA000);

// the disc: SPRCOMP.BIN and the images (as sprcomp.dsk has them)
function script(lines) { var f = path.join(OUT, 'run.tst'); fs.writeFileSync(f, lines.join('\n') + '\n'); return f; }
function emu(tst, out, extra) {
	cp.execFileSync('python3', ['-B', path.join(__dirname, 'b5run.py'), tst, out, '--disc=' + path.join(OUT, 'work.dsk')].concat(extra || []), { stdio: ['ignore', 'ignore', 'inherit'] });
	return fs.readFileSync(out, 'latin1');
}
// 1 each image, each mode: a run each (the disc is made again each time: the .SC files it saves stay off it)
NAMES.forEach(function (n) {
	[0, 1].forEach(function (mode) {
		var want = fs.readFileSync(path.join(EX, n + '.SC' + mode));
		fs.copyFileSync(path.join(SC, 'sprcomp.dsk'), path.join(OUT, 'work.dsk'));
		var end = OB + want.length;
		var text = emu(script(['wait 300', 'type run"sprcomp|', 'until Image 3000', 'wait 20', 'type ' + n.toLowerCase() + '|', 'until Modes 6000', 'wait 20', 'type ' + mode + '|',
			'until Image 90000', 'wait 20', 'text', 'dump ' + OB.toString(16) + ' ' + end.toString(16)]), path.join(OUT, n + mode + '.txt'));
		var hex = text.split('\n').map(function (l) { var d = /^[0-9A-Fa-f]{4,5} ([0-9A-Fa-f]+)\s*$/.exec(l); return d ? d[1] : ''; }).join('');      // (dump's lines: the address, the bytes)
		var got = Buffer.from(hex, 'hex').slice(0, want.length);
		var said = new RegExp(n + '\\.SC' + mode + '\\s+' + want.length + ' bytes').test(text);
		check(n + '.SPR for mode ' + mode + ': ' + want.length + ' bytes, the same as tools/sprcomp.js makes', said && got.equals(want), said ? 'the bytes differ' : 'it did not say ' + want.length + ' bytes');
	});
});

// 1b the largest images there can be (8192 pixels: 64 x 64, two frames) at 4 bits and at 1 bit a pixel,
// mostly empty so the compiled sprite fits in 16K: the pixels are spread out in the array the file was
// loaded into, and these are the sizes where the two come closest. Made here; tools/sprcomp.js says what
// the answer is.
function edge(bpp) {
	var w = 64, h = 64, n = 2, cnt = w * h * n, px = [], i, pen, hdr = [83, 80, 82, 1, w, h, n, bpp, 1, 2, 3, 4, 5, 0];
	for (i = 0; i < cnt; i++) { pen = (i < 3 || i > cnt - 4 || i % 997 === 0) ? (bpp === 1 ? 1 : 1 + (i % 15)) : 0; px.push(pen); }
	var body = [];
	if (bpp === 4) { for (i = 0; i < cnt; i += 2) body.push(px[i] * 16 + px[i + 1]); }
	else { for (i = 0; i < cnt; i += 8) { var v = 0, k; for (k = 0; k < 8; k++) v = v * 2 + px[i + k]; body.push(v); } }
	return Buffer.from(hdr.concat(body));
}
[4, 1].forEach(function (bpp) {
	var name = 'EDGE' + bpp, spr = path.join(OUT, name + '.SPR'), sc = path.join(OUT, name + '.SC1');
	fs.writeFileSync(spr, edge(bpp));
	cp.execFileSync('node', [path.join(__dirname, 'sprcomp.js'), '1', spr, sc]);
	var want = fs.readFileSync(sc);
	cp.execFileSync('node', [path.join(__dirname, 'mkdsk.js'), path.join(OUT, 'work.dsk'), 'SPRCOMP.BIN=' + path.join(SC, 'SPRCOMP.BIN'), name + '.SPR=' + spr]);
	var text = emu(script(['wait 300', 'type run"sprcomp|', 'until Image 3000', 'wait 20', 'type ' + name.toLowerCase() + '|', 'until Modes 6000', 'wait 20', 'type 1|',
		'until Image 200000', 'wait 20', 'text', 'dump ' + OB.toString(16) + ' ' + (OB + want.length).toString(16)]), path.join(OUT, name + '.txt'));
	var hex = text.split('\n').map(function (l) { var d = /^[0-9A-Fa-f]{4,5} ([0-9A-Fa-f]+)\s*$/.exec(l); return d ? d[1] : ''; }).join('');
	var said = new RegExp(name + '\\.SC1\\s+' + want.length + ' bytes').test(text);
	check('8192 pixels at ' + bpp + ' bit' + (bpp > 1 ? 's' : '') + ' a pixel (64 x 64, 2 frames) for mode 1: ' + want.length + ' bytes, the same as tools/sprcomp.js makes', said && Buffer.from(hex, 'hex').slice(0, want.length).equals(want), said ? 'the bytes differ' : 'it did not say ' + want.length + ' bytes');
});

// 2 with every ROM of the project fitted
var roms = ['a', 'b', 'c', 'd'].map(function (r, i) { return i + ':' + path.join(B, 'basic5' + r + '.rom'); });
['data', 'floppy', 'music', 'zoscii', 'data_fr', 'data_es'].forEach(function (x, i) { roms.push((8 + i) + ':' + path.join(B, 'basic5x_' + x + '.rom')); });
if (unidos && fs.existsSync(unidos)) roms.push('6:' + unidos);
fs.copyFileSync(path.join(SC, 'sprcomp.dsk'), path.join(OUT, 'work.dsk'));
var t2 = emu(script(['wait 400', 'type run"sprcomp|', 'until Image 3000', 'wait 20', 'type ball|', 'until Modes 6000', 'wait 20', 'type 0|', 'until Image 90000', 'wait 20', 'text']),
	path.join(OUT, 'roms.txt'), ['--rom=' + roms.join(',')]);
check('with BASIC5\'s ROMs and its six extension ROMs' + (roms.length > 10 ? ' and UniDOS' : '') + ' fitted: it starts, compiles and saves', /BALL\.SC0\s+\d+ bytes/.test(t2) && !/reaches down/.test(t2), /reaches down[^\n]*/.exec(t2) ? /reaches down[^\n]*/.exec(t2)[0] : 'no BALL.SC0 line');
console.log(run + ' checks, ' + bad + ' failed');
process.exit(bad ? 1 : 0);
