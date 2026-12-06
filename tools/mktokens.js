// tools/mktokens.js - makes src/v5/inc/keywords.asm from tools/keywords.txt: the keyword tables
// the tokeniser (by first letter, longest first) and LIST (by token) use.
// © 2026 Cyborg Unicorn Pty Ltd
'use strict';
var fs = require('fs'), path = require('path');
var ROOT = path.join(__dirname, '..');
var kws = fs.readFileSync(path.join(__dirname, 'keywords.txt'), 'latin1').split('\n')
	.filter(function (l) { return l.trim() && l[0] !== '#'; })
	.map(function (l) {
		var m = /^(FF:|E9:)?([0-9A-F]{2})\s+(.+)$/.exec(l.trim());
		return { ff: m[1] === 'FF:' ? 1 : m[1] === 'E9:' ? 2 : 0, tok: parseInt(m[2], 16), name: m[3] };   // 1: an &FF function, 2: an &E9 statement (the second set)
	});
function db(bytes) { return '        defb    ' + bytes.map(function (b) { return typeof b === 'string' ? b : '$' + ('0' + b.toString(16)).slice(-2); }).join(','); }
function nameBytes(s) {        // chars, the last with bit 7 set
	var b = [];
	for (var i = 0; i < s.length; i++) b.push(s.charCodeAt(i) | (i === s.length - 1 ? 0x80 : 0));
	return b;
}
var out = [';; keywords.asm - made by tools/mktokens.js from tools/keywords.txt (do not edit)', ''];
// by first letter: entries = rest of the name (last char | $80, or a lone $80 when the name is one letter), flags (1 = &FF prefix, 2 = &E9 prefix), token
out.push('kw_by_letter:');
for (var c = 65; c <= 90; c++) out.push('        defw    kw_' + String.fromCharCode(c));
for (c = 65; c <= 90; c++) {
	var L = String.fromCharCode(c);
	var list = kws.filter(function (k) { return k.name[0] === L; }).sort(function (a, b) { return b.name.length - a.name.length; });
	out.push('kw_' + L + ':');
	list.forEach(function (k) {
		var rest = k.name.slice(1);
		out.push(db((rest.length ? nameBytes(rest) : [0x80]).concat([k.ff, k.tok])) + '   ; ' + k.name);
	});
	out.push('        defb    0');
}
// by token: token, flags, name (last char | $80); end with flags $ff
out.push('', 'kw_by_token:');
kws.forEach(function (k) { out.push(db([k.tok, k.ff].concat(nameBytes(k.name)))); });
out.push('        defb    0,$ff');
fs.writeFileSync(path.join(ROOT, 'src', 'v5', 'inc', 'keywords.asm'), out.join('\n') + '\n', 'latin1');
console.log('keywords.asm: ' + kws.length + ' keywords');
