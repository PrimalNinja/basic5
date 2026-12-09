// tools/v5far.js - makes BASIC5's far-call stubs (src/v5/a/far_b.asm, src/v5/b/far_a.asm).
// For each ROM: every routine it calls, jumps to or lists in a defw table that isn't its own but
// is the other ROM's gets a stub of the same name that goes through the gate.
// © 2026 Cyborg Unicorn Pty Ltd
'use strict';
var fs = require('fs'), path = require('path');
var SRC = path.join(__dirname, '..', 'src', 'v5');
var top = fs.readFileSync(path.join(SRC, 'v5.asm'), 'latin1').split('\n');

// the files of each module (not the stub files themselves)
var mods = {}, cur = null;
top.forEach(function (l) {
	var m = /^\s+module\s+(\w+)/.exec(l);
	if (m) { cur = m[1]; mods[cur] = []; return; }
	if (/^\s+endmodule/.test(l)) { cur = null; return; }
	m = /^\s+include\s+"([^"]+)"/.exec(l);
	if (m && cur && !/far_/.test(m[1])) mods[cur].push(m[1]);
});

function scan(files) {
	var defs = {}, refs = {};
	files.forEach(function (f) {
		fs.readFileSync(path.join(SRC, f), 'latin1').split('\n').forEach(function (line) {
			var l = line.replace(/;.*$/, '');
			var m = /^([A-Za-z_][\w]*):/.exec(l) || /^([A-Za-z_]\w*)\s+equ\b/i.exec(l);
			if (m) defs[m[1]] = f;
			m = /^\s+(call|jp|jr|djnz)\s+(?:(?:nz|z|nc|c|po|pe|p|m)\s*,\s*)?([A-Za-z_]\w*)\s*$/i.exec(l);
			if (m) refs[m[2]] = (refs[m[2]] || []).concat(f + ': ' + line.trim());
			m = /^\s+defw\s+(.+)$/i.exec(l);
			if (m) m[1].split(',').forEach(function (w) {
				w = w.trim();
				if (/^[A-Za-z_]\w*$/.test(w)) refs[w] = (refs[w] || []).concat(f + ': ' + line.trim());
			});
		});
	});
	return { defs: defs, refs: refs };
}

var NAMES = Object.keys(mods);                  // ROMA, ROMB, ROMC ...
var S = {};
NAMES.forEach(function (n) { S[n] = scan(mods[n]); });
// a name another ROM has: the first of them (A before B before C)
function stubs(me) {
	var out = [], bad = [];
	Object.keys(S[me].refs).sort().forEach(function (n) {
		if (S[me].defs[n]) return;
		var other = null;
		NAMES.forEach(function (o) { if (!other && o !== me && S[o].defs[n]) other = o; });
		if (!other) return;
		if (n[0] === '_') { bad.push(n + '  (' + S[me].refs[n][0] + ')'); return; }
		S[me].refs[n].forEach(function (r) { if (/\bjr\b|\bdjnz\b/i.test(r)) bad.push(n + ' by jr: ' + r); });
		out.push(n + ':' + Array(Math.max(1, 24 - n.length)).join(' ') + 'call    FAR_TO_' + other.slice(3) + '\n        defw    ' + other + '.' + n);
	});
	return { text: out.join('\n'), n: out.length, bad: bad };
}
var head = ';; made by tools/v5far.js (do not edit): routines in the other ROMs, called through the gate\n\n';
var FILES = { ROMA: 'a/far_b.asm', ROMB: 'b/far_a.asm', ROMC: 'c/far_ab.asm', ROMD: 'd/far_abc.asm', ROMZ: 'z/far_abcd.asm' };
var msg = [], allbad = [];
NAMES.forEach(function (n) {
	var r = stubs(n);
	var text = head + r.text + '\n';
	if (n === 'ROMZ') {
		// the BASIC5X.ZOSCII ROM calls these by their addresses in this build: ZSTAMP is the build's mark
		// (every address it calls, added up), and ROM D only calls a ROM whose mark is its own
		var sum = r.text.split('\n').filter(function (l) { return /defw/.test(l); }).map(function (l) { return l.replace(/^\s*defw\s+/, ''); });
		text += '\n;this build\'s mark: every address above added up\nZSTAMP  equ     (' + sum.join(' + ') + ') & $ffff\n';
	}
	fs.writeFileSync(path.join(SRC, FILES[n]), text, 'latin1');
	msg.push(n + ' ' + r.n); allbad = allbad.concat(r.bad);
});
console.log('far stubs: ' + msg.join(', '));
allbad.forEach(function (b) { console.log('  problem: ' + b); });
var A = S.ROMA, B = S.ROMB;

// anything called that neither ROM has (and isn't a firmware or RAM name)
var all = {};
NAMES.forEach(function (k) { Object.keys(S[k].refs).forEach(function (n) { all[n] = S[k].refs[n][0]; }); });
var glob = {};
['inc/JumpblockLow.asm', 'inc/JumpblockMain6128.asm', 'inc/ram.asm'].forEach(function (f) {
	fs.readFileSync(path.join(SRC, f), 'latin1').split('\n').forEach(function (l) {
		var m = /^([A-Za-z_]\w*)\s+equ\b/i.exec(l);
		if (m) glob[m[1]] = 1;
	});
});
Object.keys(all).sort().forEach(function (n) {
	if (!NAMES.some(function (k) { return S[k].defs[n]; }) && !glob[n]) console.log('  missing: ' + n + '  (' + all[n] + ')');
});
