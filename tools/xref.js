// tools/xref.js - reads the BASIC 1.1 source (src/orig, Bread80's unassembly: Main.asm and the
// files it includes) into chunks (a label and the lines after it up to the next label), works out
// which chunks fall through into the next one and what each chunk refers to (calls, jumps,
// relative jumps, addresses and data), so the source can be split over several ROMs.
// © 2026 Cyborg Unicorn Pty Ltd
//
//   var X = require('./xref.js'); var src = X.read(dir);
//   src.chunks[i] = { name, file, lines: [text...], size, falls, refs: [{to, kind}], code }
//   kinds: 'call' (call/call cc), 'jp' (jp/jp cc/jr/jr cc: a jr can be made a jp), 'jr' (djnz),
//   'addr' (anything else)
//   node tools/xref.js            a summary of the chunks, per file
'use strict';
var fs = require('fs'), path = require('path');

var SIZES = null;    // instruction sizes come from the assembler's listing (see sizes())

function stripComment(l) {
	var out = '', q = false;
	for (var i = 0; i < l.length; i++) {
		var c = l[i];
		if (c === '"') q = !q;
		if (c === ';' && !q) break;
		out += c;
	}
	return out;
}

// the include order of Main.asm (only the program files: the Includes folder is symbols)
function files(dir) {
	var main = fs.readFileSync(path.join(dir, 'Main.asm'), 'latin1').split(/\r?\n/), list = [];
	main.forEach(function (l) {
		var m = /^\s*include\s+"([^"]+)"/i.exec(stripComment(l));
		if (m && !/^Includes\//i.test(m[1])) list.push(m[1]);
	});
	return list;
}

function read(dir) {
	var chunks = [], byName = {}, cur = null, order = files(dir);
	order.forEach(function (f) {
		var lines = fs.readFileSync(path.join(dir, f), 'latin1').split(/\r?\n/);
		// a file starts a chunk of its own (any lines before its first label)
		cur = { name: null, file: f, lines: [], refs: [], code: 0, data: 0 };
		chunks.push(cur);
		lines.forEach(function (l) {
			var s = stripComment(l);
			var m = /^([A-Za-z_][A-Za-z0-9_]*):(.*)$/.exec(s);
			if (m) {
				cur = { name: m[1], file: f, lines: [], refs: [], code: 0, data: 0 };
				chunks.push(cur); byName[m[1]] = cur;
			}
			cur.lines.push(l);
		});
	});
	// what each line is and what it refers to
	chunks.forEach(function (c) {
		c.last = null;
		c.lines.forEach(function (l) {
			var s = stripComment(l).replace(/^[A-Za-z_][A-Za-z0-9_]*:/, '').trim();
			if (!s) return;
			var m = /^([a-zA-Z]+)\s*(.*)$/.exec(s);
			if (!m) return;
			var op = m[1].toLowerCase(), args = m[2];
			if (/^(org|include|equ|write|align)$/.test(op)) return;
			if (/^(defb|defw|defs|db|dw|ds|defm)$/.test(op)) c.data++; else c.code++;
			c.last = { op: op, args: args.trim() };
			var names = args.replace(/"[^"]*"/g, '').match(/[A-Za-z_][A-Za-z0-9_]*/g) || [];
			names.forEach(function (n) {
				var kind = op === 'call' ? 'call' : (op === 'jp' || op === 'jr') ? 'jp' : op === 'djnz' ? 'jr' : 'addr';
				c.refs.push({ to: n, kind: kind, op: op, args: args });
			});
		});
		// does it fall into the next chunk?
		var L = c.last;
		c.falls = true;
		if (!L) c.falls = true;      // only comments / a label: falls into the next
		else if (/^(defb|defw|defs|db|dw|ds|defm)$/.test(L.op)) c.falls = false;
		else if (L.op === 'ret' && !L.args) c.falls = false;
		else if (L.op === 'reti' || L.op === 'retn') c.falls = false;
		else if ((L.op === 'jp' || L.op === 'jr') && !/,/.test(L.args)) c.falls = false;
	});
	for (var i = 0; i < chunks.length; i++) chunks[i].next = chunks[i + 1] || null;
	// keep only references to chunk labels
	chunks.forEach(function (c) {
		c.refs = c.refs.filter(function (r) { return byName[r.to]; });
	});
	return { chunks: chunks, byName: byName, order: order };
}

module.exports = { read: read, stripComment: stripComment, files: files };

if (require.main === module) {
	var src = read(path.join(__dirname, '..', 'src', 'orig'));
	var per = {};
	src.chunks.forEach(function (c) { (per[c.file] = per[c.file] || []).push(c); });
	Object.keys(per).forEach(function (f) { console.log(f + ': ' + per[f].length + ' chunks'); });
	console.log(src.chunks.length + ' chunks');
}
