// tools/cspc.js - the compiled sprite compiler: a picture as text in, a CPC compiled sprite (.CSP)
// out, for Streamer's CPC target; and a set of them, the file SAVEd to GRAPHICS:CPC/PATTERNS.
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/cspc.js in.txt out.csp
//   node tools/cspc.js --set out.cpc a.csp b.csp ...   a set: each its length (2 bytes, low
//                                                       first) then its bytes, pattern 0 first
//
// in.txt: "mode 0" (or 1 or 2) on the first line, then a row of the picture a line - a pen a
// character, 0-9 and A-F, "." for 0 (left as it is). Mode 0 rows are a multiple of 2 pixels, mode
// 1 of 4, mode 2 of 8.
//
// The .CSP: its width in bytes, its height in lines, then the code. The code is entered with HL
// the screen address of its top left byte and draws the picture by XOR (drawn again where it was,
// it's gone, whatever was under it). It is relocatable - only relative jumps - so it runs wherever
// it is (Streamer keeps it in the memory GRAPHICS:CONFIG's MEMORY gives it). It moves down a
// line as the CPC's screen is laid out (&800 on, and back &3FB0 after the 8th line of a
// character row), for a screen at &4000 or &C000 with no hardware scroll. AF and HL are changed.
'use strict';
var fs = require('fs');
var a = process.argv.slice(2);
if (a[0] === '--set') {
	var parts = [];
	a.slice(2).forEach(function (f) { var d = fs.readFileSync(f); parts.push(Buffer.from([d.length & 255, d.length >> 8]), d); });
	fs.writeFileSync(a[1], Buffer.concat(parts));
	process.exit(0);
}
if (a.length < 2) { console.log('node tools/cspc.js in.txt out.csp'); process.exit(1); }
var lines = fs.readFileSync(a[0], 'latin1').split(/\r?\n/).filter(function (l) { return l.trim() !== ''; });
var mode = 0, m = /^mode\s+(\d)/i.exec(lines[0]);
if (m) { mode = +m[1]; lines.shift(); }
var ppb = [2, 4, 8][mode];
var rows = lines.map(function (l) {
	return l.trim().split('').map(function (c) { return c === '.' ? 0 : parseInt(c, 16); });
});
var w = rows[0].length;
rows.forEach(function (r, i) { if (r.length !== w) throw new Error('row ' + (i + 1) + ' is ' + r.length + ' pixels, not ' + w); });
if (w % ppb) throw new Error('mode ' + mode + ' rows are a multiple of ' + ppb + ' pixels');
// a byte of pixels as the CPC's screen holds them
function pack(px) {
	var b = 0, i;
	if (mode === 0) {
		for (i = 0; i < 2; i++) {
			var p = px[i];
			b |= ((p & 1) << (7 - i)) | (((p >> 1) & 1) << (3 - i)) | (((p >> 2) & 1) << (5 - i)) | (((p >> 3) & 1) << (1 - i));
		}
	} else if (mode === 1) {
		for (i = 0; i < 4; i++) b |= ((px[i] & 1) << (7 - i)) | (((px[i] >> 1) & 1) << (3 - i));
	} else {
		for (i = 0; i < 8; i++) b |= (px[i] & 1) << (7 - i);
	}
	return b;
}
var wb = w / ppb, h = rows.length, code = [];
rows.forEach(function (r, y) {
	var bytes = [];
	for (var x = 0; x < wb; x++) bytes.push(pack(r.slice(x * ppb, x * ppb + ppb)));
	var last = -1;
	bytes.forEach(function (v, i) { if (v) last = i; });
	if (last >= 0) {
		code.push(0xE5);                                    // push hl
		for (var i = 0; i <= last; i++) {
			if (bytes[i]) code.push(0x7E, 0xEE, bytes[i], 0x77); // ld a,(hl): xor n: ld (hl),a
			if (i < last) code.push(0x23);                    // inc hl
		}
		code.push(0xE1);                                    // pop hl
	}
	if (y < h - 1) {
		// down a line: H + 8; past a character row's 8th line (bits 3-5 back to 0): + &50 - &4000
		code.push(0x7C, 0xC6, 0x08, 0x67, 0xE6, 0x38, 0x20, 0x08, 0x7D, 0xC6, 0x50, 0x6F, 0x7C, 0xCE, 0xC0, 0x67);
	}
});
code.push(0xC9);                                            // ret
var out = Buffer.from([wb, h].concat(code));
fs.writeFileSync(a[1], out);
console.log(a[1] + ': ' + wb + ' bytes x ' + h + ' lines, ' + out.length + ' bytes');
