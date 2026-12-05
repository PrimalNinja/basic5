// tools/splitplan.js - works out a split of BASIC 1.1 over several ROMs: each chunk (label) has
// a home ROM; a ROM that needs a chunk from another ROM gets its own copy of it, unless the
// chunk is in that ROM's far list (then it is called across, through the gate). A copy takes
// its whole fall-through segment, its relative-jump targets and the data it reads.
// © 2026 Cyborg Unicorn Pty Ltd
//   node tools/splitplan.js plan.json [--detail]
// plan.json: { "default": "A", "roms": { "B": { "files": [...] } }, "chunks": { "name": "B" },
//              "far": { "B": ["chunk called from B in its home ROM", ...] },
//              "farAll": true, "copy": [...] }  farAll: every use across is a far call, except
//              relative jumps, data and the chunks in copy (those are copied)
'use strict';
var fs = require('fs'), path = require('path');
var X = require('./xref.js');
var ROOT = path.join(__dirname, '..');

function loadSyms(f) {
	var s = {};
	fs.readFileSync(f, 'latin1').split('\n').forEach(function (l) {
		var m = /^([A-Za-z_][A-Za-z0-9_]*): EQU 0x([0-9A-F]+)/.exec(l);
		if (m) s[m[1]] = parseInt(m[2], 16);
	});
	return s;
}

function segments(src) {
	var segs = [], cur = null;
	src.chunks.forEach(function (c) {
		if (!cur) { cur = []; segs.push(cur); }
		cur.push(c); c.seg = cur;
		if (!c.falls) cur = null;
	});
	return segs;
}

function apply(src, plan, syms) {
	var segs = segments(src);
	var def = plan.default || 'A';
	var roms = [def].concat(Object.keys(plan.roms).filter(function (r) { return r !== def; }));
	src.chunks.forEach(function (c) {
		var r = null;
		Object.keys(plan.roms).forEach(function (k) { if ((plan.roms[k].files || []).indexOf(c.file) >= 0) r = k; });
		c.rom = r || def;
		c.addr = c.name ? syms[c.name] : null;
	});
	// a chunk named in plan.chunks takes its routine with it: the chunks after it up to the next
	// label that doesn't start with _ (the unassembly's labels inside a routine do)
	Object.keys(plan.chunks || {}).forEach(function (n) {
		var c = src.byName[n];
		if (!c) throw new Error('no chunk ' + n);
		var list = [c];
		for (var k = c.next; k && (!k.name || k.name[0] === '_') && k.file === c.file; k = k.next) list.push(k);
		list.forEach(function (x) { x.seg.forEach(function (y) { y.rom = plan.chunks[n]; }); });
	});
	segs.forEach(function (s) { s.forEach(function (c) { c.rom = s[0].rom; }); });
	var named = src.chunks.filter(function (c) { return c.name && c.addr != null; });
	for (var i = 0; i < named.length; i++) named[i].size = (named[i + 1] ? named[i + 1].addr : 0x10000) - named[i].addr;
	var far = plan.far || {};
	src.chunks.forEach(function (c) { c.has = {}; c.has[c.rom] = true; });
	var changed = true;
	while (changed) {
		changed = false;
		src.chunks.forEach(function (c) {
			roms.forEach(function (r) {
				if (!c.has[r]) return;
				function need(t) {
					if (t.has[r]) return;
					t.seg.forEach(function (x) { x.has[r] = true; });
					changed = true;
				}
				c.refs.forEach(function (ref) {
					var t = src.byName[ref.to];
					if (t.has[r]) return;
					if (ref.kind === 'jr' || (ref.kind === 'addr' && t.data && !t.code)) return need(t);
					if (ref.kind === 'addr' && ref.op === 'ld') return need(t);     // a callback: it runs where it is passed
					if (ref.kind === 'jp' && t.name[0] === '_') return need(t);     // a jump inside a routine: not a far call
					if ((far[r] || []).indexOf(t.name) >= 0) return;
					if (plan.farAll && (plan.copy || []).indexOf(t.name) < 0) return;
					need(t);
				});
			});
		});
	}
	src.chunks.forEach(function (c) { c.copies = roms.filter(function (r) { return c.has[r]; }); });
	return { segs: segs, roms: roms };
}

// the uses that cross (ROM r uses chunk t that has no copy in r)
function crossings(src) {
	var used = {};
	src.chunks.forEach(function (c) {
		c.copies.forEach(function (r) {
			c.refs.forEach(function (ref) {
				var t = src.byName[ref.to];
				if (t.copies.indexOf(r) < 0) {
					var k = r + '->' + t.rom + ' ' + t.name;
					(used[k] = used[k] || []).push(c.name + ':' + ref.op);
				}
			});
		});
	});
	return used;
}

module.exports = { loadSyms: loadSyms, apply: apply, crossings: crossings, segments: segments };

if (require.main === module) {
	var plan = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
	var detail = process.argv.indexOf('--detail') >= 0;
	var src = X.read(path.join(ROOT, 'src', 'orig'));
	var syms = loadSyms(path.join(ROOT, 'build', 'stock.sym'));
	var info = apply(src, plan, syms);
	var size = {}, extra = {};
	src.chunks.forEach(function (c) {
		c.copies.forEach(function (r) { size[r] = (size[r] || 0) + (c.size || 0); if (r !== c.rom) extra[r] = (extra[r] || 0) + (c.size || 0); });
	});
	console.log('sizes: ' + info.roms.map(function (r) { return r + ' ' + size[r] + ' (' + (extra[r] || 0) + ' copied in)'; }).join(', '));
	var used = crossings(src);
	console.log('far calls:');
	Object.keys(used).sort().forEach(function (k) { console.log('  ' + k + ' <- ' + used[k].join(', ')); });
	if (detail) src.chunks.forEach(function (c) { if (c.copies.length > 1 && c.name) console.log('copy ' + c.name + ' [' + (c.size || 0) + '] home ' + c.rom + ', in ' + c.copies.join('')); });
	var odd = [];
	src.chunks.forEach(function (c) { c.refs.forEach(function (ref) { if (ref.kind === 'addr' && !/^(ld|defw|dw)$/.test(ref.op)) odd.push(c.name + ': ' + ref.op + ' ' + ref.args); }); });
	console.log('label arithmetic: ' + odd.length); odd.forEach(function (x) { console.log('  ' + x); });
}
