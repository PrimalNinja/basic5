// tools/lrfont.js - makes src/font.asm (the lower ROM's font, 256 characters of 8 bytes)
// from src/font.txt (32-126, drawn) and patterns made here for the rest: 0-31 boxed
// codes, 127 a checker, 128-143 block graphics (bit 0 top left, 1 top right, 2 bottom left,
// 3 bottom right), 144-159 lines from the middle (bit 0 up, 1 right, 2 down, 3 left), a few
// drawn symbols (£ at &A3, © at &A4, arrows at &F0-&F3) and made shapes. Each is checked to be
// different from every other (but 128, blank like the space).
// © 2026 Cyborg Unicorn Pty Ltd
//   node tools/lrfont.js
'use strict';
var fs = require('fs'), path = require('path');
var dir = path.join(__dirname, '..', 'src');
var g = new Array(256);
function art(rows) { return rows.map(function (r) { var b = 0; for (var i = 0; i < 8; i++) if (r[i] === 'X') b |= 0x80 >> i; return b; }); }
var cur = null, rows = [];
fs.readFileSync(path.join(dir, 'font.txt'), 'latin1').split(/\r?\n/).forEach(function (l) {
	if (l[0] === '#') return;
	if (l[0] === ':' && l.length === 2) { cur = l.charCodeAt(1); rows = []; return; }
	if (cur !== null && /^[.X]{8}$/.test(l)) { rows.push(l); if (rows.length === 8) { g[cur] = art(rows); cur = null; } }
});
for (var c = 0; c < 32; c++) {
	var a = [0x7e]; for (var i = 0; i < 5; i++) a.push(0x42 | ((c >> i) & 1 ? 0x18 : 0)); a.push(0x7e, 0); g[c] = a;
}
g[127] = [0xaa, 0x55, 0xaa, 0x55, 0xaa, 0x55, 0xaa, 0x55];
for (c = 0; c < 16; c++) {
	var t = (c & 1 ? 0xf0 : 0) | (c & 2 ? 0x0f : 0), b = (c & 4 ? 0xf0 : 0) | (c & 8 ? 0x0f : 0);
	g[128 + c] = [t, t, t, t, b, b, b, b];
	var l = [0, 0, 0, 0, 0, 0, 0, 0];
	for (i = 0; i < 8; i++) {
		if ((c & 1) && i <= 4) l[i] |= 0x18;
		if ((c & 4) && i >= 3) l[i] |= 0x18;
		if ((c & 2) && (i === 3 || i === 4)) l[i] |= 0x1f;
		if ((c & 8) && (i === 3 || i === 4)) l[i] |= 0xf8;
	}
	if (c === 0) l = [0, 0, 0, 0x18, 0x18, 0, 0, 0];
	g[144 + c] = l;
}
g[0xa3] = art(['...XXX..', '..X...X.', '..X.....', '.XXXX...', '..X.....', '..X...X.', '.XXXXXX.', '........']);
g[0xa4] = art(['..XXXX..', '.X....X.', 'X..XX..X', 'X.X....X', 'X.X....X', 'X..XX..X', '.X....X.', '..XXXX..']);
g[0xf0] = art(['...X....', '..XXX...', '.X.X.X..', '...X....', '...X....', '...X....', '...X....', '........']);
g[0xf1] = art(['...X....', '...X....', '...X....', '...X....', '.X.X.X..', '..XXX...', '...X....', '........']);
g[0xf2] = art(['........', '..X.....', '.X......', 'XXXXXXX.', '.X......', '..X.....', '........', '........']);
g[0xf3] = art(['........', '.....X..', '......X.', 'XXXXXXXX', '......X.', '.....X..', '........', '........']);
// the rest: shapes made from the number (shades, stripes, frames, diamonds...), kept unique
var used = {};
function key(a) { return a.join(','); }
for (c = 0; c < 256; c++) if (g[c] && c !== 128) { if (used[key(g[c])] !== undefined) throw new Error('character ' + c + ' is the same as ' + used[key(g[c])]); used[key(g[c])] = c; }
var n = 0;
for (c = 160; c < 256; c++) {
	if (g[c]) continue;
	for (;;) {
		var k = n++, a = [], kind = k % 6, p = (k / 6) | 0;
		for (i = 0; i < 8; i++) {
			var v;
			if (kind === 0) v = ((i + p) % (2 + (p % 3)) === 0) ? 0xff : 0;                                 // stripes across
			else if (kind === 1) v = (0x80 >> ((i + p) % 8)) | (p & 4 ? 0x01 << ((i + p) % 8) : 0);          // diagonals
			else if (kind === 2) v = (i === 0 || i === 7) ? 0xff : (0x81 | ((i === 3 || i === 4) && p & 1 ? 0x18 : 0) | (p & 2 ? 0x24 : 0)); // frames
			else if (kind === 3) { var w = Math.abs(3.5 - i) | 0; v = ((0xff >> (4 + w - (p % 4))) & 0xff); v = (v | (v << (8 - (p % 5)))) & 0xff; } // shapes
			else if (kind === 4) v = i % 2 ? (0x55 << (p % 2)) & 0xff : (p & 2 ? 0xaa : 0x00);               // shades
			else v = ((i * (p + 3)) * 37 + p * 11) & 0xff;                                                    // scatter
			a.push(v);
		}
		if (used[key(a)] === undefined) { g[c] = a; used[key(a)] = c; break; }
	}
}
// the whole font as an external file (fonts/cyborg.txt), and another font in its place when one
// is named: node tools/lrbuild.js --font=fonts/cyborg.txt (or env LRFONT; fonts/amstrad.txt if none). A font file: for each
// character a line ":" and its number (0-255), then 8 lines of 8 (X = set); # starts a comment.
var root = path.join(__dirname, '..'), fdir = path.join(root, 'fonts');
function fontText(gl, head) {
	var t = head;
	for (var ch = 0; ch < 256; ch++) {
		t += ':' + ch + (ch > 32 && ch < 127 ? '   ' + String.fromCharCode(ch) : '') + '\n';
		gl[ch].forEach(function (b) { var r = ''; for (var x = 0; x < 8; x++) r += b & (0x80 >> x) ? 'X' : '.'; t += r + '\n'; });
	}
	return t;
}
function fontRead(f) {
	var gl = new Array(256), ch = null, rs = [];
	fs.readFileSync(f, 'latin1').split(/\r?\n/).forEach(function (l) {
		var m;
		if (l[0] === '#') return;
		if ((m = /^:(\d+)/.exec(l))) { ch = +m[1]; rs = []; return; }
		if (ch !== null && /^[.X]{8}$/.test(l)) { rs.push(l); if (rs.length === 8) { gl[ch] = art(rs); ch = null; } }
	});
	for (ch = 0; ch < 256; ch++) if (!gl[ch]) throw new Error(f + ': character ' + ch + ' is missing');
	return gl;
}
fs.mkdirSync(fdir, { recursive: true });
fs.writeFileSync(path.join(fdir, 'cyborg.txt'), fontText(g, '# cyborg.txt - the lower ROM\'s own font, characters 0-255 (made by tools/lrfont.js from\n# src/font.txt and its own shapes: change those, not this). © 2026 Cyborg Unicorn Pty Ltd\n'));
var fontArg = process.env.LRFONT || 'fonts/amstrad.txt';         // the default: the Amstrad character set
process.argv.forEach(function (a) { if (a.indexOf('--font=') === 0) fontArg = a.slice(7); });
var fontName = 'font.txt';
if (fontArg) { g = fontRead(path.resolve(root, fontArg)); fontName = fontArg; }
var out = ';; font.asm - the lower ROM\'s font (made by tools/lrfont.js from ' + fontName + ': don\'t edit).\n\nFONT:\n';
for (c = 0; c < 256; c++) out += '        defb    ' + g[c].map(function (x) { return '$' + ('0' + x.toString(16)).slice(-2); }).join(',') + '   ;' + c + (c > 32 && c < 127 ? ' ' + String.fromCharCode(c) : '') + '\n';
fs.writeFileSync(path.join(dir, 'font.asm'), out);
console.log('font.asm made from ' + fontName);
