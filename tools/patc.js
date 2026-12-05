// tools/patc.js - pattern files for Streamer's targets from pictures as text: the same pictures
// cspc.js compiles for the CPC, here in each Pi profile's (and the ASIC's) pattern format.
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/patc.js FORMAT out.file palette.txt pic.txt [pic.txt ...]
//
// FORMAT (the extension the file is given, by convention):
//   V38  16 x 16, 1 bit a pixel (32 bytes a pattern): the V9938 profile - a pixel is on if its pen isn't 0
//   V99  16 x 16, 4 bits a pixel, the left pixel in the high 4 bits (128 bytes): the V9990 and Mega
//        Drive profiles, and the 6128 Plus's ASIC through Streamer
//   ZXN  16 x 16, 8 bits a pixel (256 bytes): the ZX Spectrum Next profile
//   PI   32 x 32 RGBA (4096 bytes): the Pi's own profiles (pi720, pi1080, pi2160) - each pixel twice
//        as wide and high, its colour from the palette (pen 0 clear)
// pic.txt: as cspc.js takes (an optional "mode n" line, then a row a line: a pen a character, 0-9
// and A-F, "." for 0), 16 x 16. palette.txt: a pen a line, "r g b" (0-255), from pen 0.
// The patterns go one after another, in the order given.
'use strict';
var fs = require('fs');
var a = process.argv.slice(2);
if (a.length < 4) { console.log('node tools/patc.js V38|V99|ZXN|PI out.file palette.txt pic.txt ...'); process.exit(1); }
var fmt = a[0].toUpperCase(), out = a[1];
var pal = fs.readFileSync(a[2], 'latin1').split(/\r?\n/).filter(function (l) { return l.trim(); })
	.map(function (l) { return l.trim().split(/\s+/).map(Number); });
function pic(f) {
	var l = fs.readFileSync(f, 'latin1').split(/\r?\n/).filter(function (x) { return x.trim() && !/^mode/i.test(x); });
	var r = l.map(function (x) { return x.trim().split('').map(function (c) { return c === '.' ? 0 : parseInt(c, 16); }); });
	if (r.length !== 16 || r.some(function (x) { return x.length !== 16; })) throw new Error(f + ': 16 x 16, please');
	return r;
}
var bytes = [];
a.slice(3).forEach(function (f) {
	var p = pic(f), x, y;
	if (fmt === 'V38') {
		for (y = 0; y < 16; y++) for (x = 0; x < 16; x += 8) {
			var b = 0; for (var k = 0; k < 8; k++) b = (b << 1) | (p[y][x + k] ? 1 : 0); bytes.push(b);
		}
	} else if (fmt === 'V99') {
		for (y = 0; y < 16; y++) for (x = 0; x < 16; x += 2) bytes.push((p[y][x] << 4) | p[y][x + 1]);
	} else if (fmt === 'ZXN') {
		for (y = 0; y < 16; y++) for (x = 0; x < 16; x++) bytes.push(p[y][x]);
	} else if (fmt === 'PI') {
		for (y = 0; y < 32; y++) for (x = 0; x < 32; x++) {
			var c = p[y >> 1][x >> 1], rgb = pal[c] || [0, 0, 0];
			bytes.push(rgb[0], rgb[1], rgb[2], c ? 255 : 0);
		}
	} else throw new Error('format: V38, V99, ZXN or PI');
});
fs.writeFileSync(out, Buffer.from(bytes));
console.log(out + ': ' + (a.length - 3) + ' patterns, ' + bytes.length + ' bytes');
