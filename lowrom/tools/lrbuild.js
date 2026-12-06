// tools/lrbuild.js - builds the lower ROM (firmware) from src: build/lowrom.rom (all in lowrom/).
// Makes the constants and font first (tools/lrconst.js, tools/lrfont.js).
// © 2026 Cyborg Unicorn Pty Ltd
//   node tools/lrbuild.js
'use strict';
var fs = require('fs'), path = require('path'), cp = require('child_process');
var ROOT = path.join(__dirname, '..');
var SJ = process.env.SJASMPLUS || '/home/claude/tools/sjasmplus/sjasmplus';
var B = path.join(ROOT, 'build');
fs.mkdirSync(B, { recursive: true });
require('./lrconst.js');
require('./lrfont.js');
// a jr that can't reach: made a jp in the source (as many times as it takes)
for (var it = 0; it < 8; it++) {
	var r = cp.spawnSync(SJ, ['--dirbol', '--nologo', '--msg=err', 'lowrom.asm'], { cwd: path.join(ROOT, 'src'), encoding: 'latin1' });
	var errs = [], re = /^(\S+)\((\d+)\): error: \[JR\] Target out of range/mg, m;
	while ((m = re.exec(r.stdout + r.stderr))) errs.push([m[1], +m[2]]);
	if (!errs.length) break;
	var files = {};
	errs.forEach(function (e) { (files[e[0]] = files[e[0]] || {})[e[1]] = 1; });
	Object.keys(files).forEach(function (f) {
		var fp = path.join(ROOT, 'src', f), L = fs.readFileSync(fp, 'latin1').split('\n');
		Object.keys(files[f]).forEach(function (n) { L[n - 1] = L[n - 1].replace(/\bjr(\s+)/, 'jp$1'); });
		fs.writeFileSync(fp, L.join('\n'));
	});
	console.log('jr made jp: ' + errs.length);
}
var out;
try {
	out = cp.execFileSync(SJ, ['--dirbol', '--nologo', '--msg=war', '--sym=' + path.join(B, 'lowrom.sym'), '--lst=' + path.join(B, 'lowrom.lst'), 'lowrom.asm'],
		{ cwd: path.join(ROOT, 'src'), encoding: 'latin1' });
} catch (e) { console.log((e.stdout + e.stderr).split('\n').slice(0, 80).join('\n')); process.exit(1); }
if (out.trim()) console.log(out.trim());
var sym = {};
fs.readFileSync(path.join(B, 'lowrom.sym'), 'latin1').split('\n').forEach(function (l) {
	var m = /^([A-Za-z_][\w.]*): EQU 0x([0-9A-F]+)/.exec(l); if (m) sym[m[1]] = parseInt(m[2], 16);
});
console.log('lowrom.rom: code to &' + sym.CODE_END.toString(16).toUpperCase() + ', ' + (0x3800 - sym.CODE_END) + ' bytes free before the font; high kernel ' +
	(sym.HK_CODE_END - 0xb900) + ' of 512 bytes; variables to &' + sym.FW_VARS_END.toString(16).toUpperCase());
