// tools/split.js - makes the BASIC5 phase 1 source from the BASIC 1.1 source (src/orig): the
// chunks are shared out over ROMs by a plan (tools/split.json, worked out with splitplan.js),
// and written as src/basic5/core (ROM A only), edit (ROM B only) and common (in both). A ROM
// that uses a chunk it doesn't have gets a far-call stub with the chunk's name (far_A.asm,
// far_B.asm), so the source text is the same in every ROM. Relative jumps to a chunk that is
// not in every ROM the jumping code is in become absolute ones. The address and byte comments
// of the unassembly are cut down to the BASIC 1.1 address.
// © 2026 Cyborg Unicorn Pty Ltd
//   node tools/split.js
'use strict';
var fs = require('fs'), path = require('path');
var X = require('./xref.js'), P = require('./splitplan.js');
var ROOT = path.join(__dirname, '..');
var plan = JSON.parse(fs.readFileSync(path.join(__dirname, 'split.json'), 'utf8'));
var src = X.read(path.join(ROOT, 'src', 'orig'));
var syms = P.loadSyms(path.join(ROOT, 'build', 'stock.sym'));
var info = P.apply(src, plan, syms);
var roms = info.roms;
var OUT = path.join(ROOT, 'src', 'basic5');
var GROUP = { 'A': 'core', 'B': 'edit', 'AB': 'common' };

// tidy one line: the unassembly's address/byte comments go, the label's 1.1 address stays
function tidy(l) {
	var m = /^(\S+:)\s*;\{\{Addr=\$([0-9a-fA-F]{4})[^}]*\}\}\s*(.*)$/.exec(l);
	if (m) return m[1] + (m[3] ? '  ; ' + m[3] + ' (1.1: &' + m[2].toUpperCase() + ')' : '  ; 1.1: &' + m[2].toUpperCase());
	l = l.replace(/;\{\{[0-9a-fA-F]{4}:[0-9a-fA-F]*\}\}\s*/, ';');
	l = l.replace(/\s*;\s*$/, '');
	return l.replace(/\s+$/, '');
}

function rewrite(c, lines) {
	// relative jumps to chunks in another output file: absolute
	return lines.map(function (l) {
		var s = X.stripComment(l);
		var m = /^(\s*)jr(\s+)(?:(nz|z|nc|c)\s*,\s*)?([A-Za-z_][A-Za-z0-9_]*)\s*$/.exec(s);
		if (!m) return l;
		var t = src.byName[m[4]];
		if (!t) return l;
		// the same output file (same source file, same set of ROMs): the distance is no longer
		var same = t.file === c.file && t.copies.slice().sort().join('') === c.copies.slice().sort().join('');
		if (same) return l;
		return l.replace(/\bjr(\s+)/, 'jp$1');
	});
}

var edits = plan.edits || [];
function applyEdits(c, lines) {
	edits.forEach(function (e) {
		if (e.chunk !== c.name) return;
		if (e.find) {
			var hit = false;
			lines = lines.map(function (l) { if (l.indexOf(e.find) >= 0) { hit = true; return l.split(e.find).join(e.replace); } return l; });
			if (!hit) throw new Error('edit not found in ' + c.name + ': ' + e.find);
		}
		if (e.append) lines = lines.concat(e.append);
	});
	return lines;
}

// write the groups
['core', 'edit', 'common'].forEach(function (g) { fs.rmSync(path.join(OUT, g), { recursive: true, force: true }); });
['core', 'edit', 'common'].forEach(function (g) { fs.mkdirSync(path.join(OUT, g), { recursive: true }); });
var byGroup = { core: [], edit: [], common: [] };      // [file, ...] in source order
src.order.forEach(function (f) {
	var parts = { core: [], edit: [], common: [] };
	src.chunks.filter(function (c) { return c.file === f; }).forEach(function (c) {
		var key = c.copies.slice().sort().join('');
		var g = GROUP[key];
		if (!g) throw new Error('no group for ' + key);
		var lines = c.lines.filter(function (l) { return !/^\s*(org|include)\b/i.test(X.stripComment(l)); });
		lines = applyEdits(c, rewrite(c, lines)).map(tidy);
		parts[g] = parts[g].concat(lines);
	});
	Object.keys(parts).forEach(function (g) {
		var body = parts[g].join('\n').replace(/\n{3,}/g, '\n\n').trim();
		if (!body) return;
		var head = ';; ' + f + ' - ' + { core: 'in ROM A (the core) only', edit: 'in ROM B (editor and files) only', common: 'in both ROMs (each has its own copy)' }[g] + '\n';
		fs.writeFileSync(path.join(OUT, g, f), head + body + '\n', 'latin1');
		byGroup[g].push(f);
	});
});

// the stubs: a ROM's uses of chunks it doesn't have
var stubs = {};
roms.forEach(function (r) { stubs[r] = {}; });
src.chunks.forEach(function (c) {
	c.copies.forEach(function (r) {
		c.refs.forEach(function (ref) {
			var t = src.byName[ref.to];
			if (t.copies.indexOf(r) >= 0) return;
			if (ref.kind === 'addr' && t.data && !t.code) throw new Error(c.name + ' in ' + r + ' reads data ' + t.name + ' it does not have');
			stubs[r][t.name] = t.rom;
		});
	});
});
roms.forEach(function (r) {
	var names = Object.keys(stubs[r]).sort();
	var txt = ';; far_' + r + '.asm - ROM ' + r + "'s far calls: each is called by the name of the routine in the other ROM\n" +
		';; (made by tools/split.js)\n\n' +
		names.map(function (n) { return n + ':\n        call    FAR_TO_' + stubs[r][n] + '\n        defw    ROM' + stubs[r][n] + '.' + n; }).join('\n') + '\n';
	fs.writeFileSync(path.join(OUT, 'far_' + r + '.asm'), txt, 'latin1');
});

// the include lists, in the original order: a file's parts go where the file was
var lists = {};
roms.forEach(function (r) { lists[r] = []; });
src.order.forEach(function (f) {
	['core', 'common', 'edit'].forEach(function (g) {
		if (byGroup[g].indexOf(f) < 0) return;
		roms.forEach(function (r) {
			if (g === 'common' || (g === 'core' && r === 'A') || (g === 'edit' && r === 'B')) lists[r].push(g + '/' + f);
		});
	});
});
roms.forEach(function (r) {
	fs.writeFileSync(path.join(OUT, 'rom' + r + '.asm'), ';; rom' + r + '.asm - the files in ROM ' + r + ', in order (made by tools/split.js)\n\n' +
		lists[r].map(function (f) { return '        include "' + f + '"'; }).join('\n') + '\n        include "far_' + r + '.asm"\n', 'latin1');
});
var n = {};
roms.forEach(function (r) { n[r] = Object.keys(stubs[r]).length; });
console.log('written: ' + roms.map(function (r) { return 'ROM ' + r + ' ' + lists[r].length + ' files, ' + n[r] + ' far calls'; }).join('; '));
