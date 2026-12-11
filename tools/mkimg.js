// tools/mkimg.js - makes a disc image of any shape for the FLOPPY ROM's and FLEXDOS's tests:
// a .dsk (the CPC emulators' image, with each sector's header) or a raw .img (the sectors'
// bytes and nothing else: cylinder 0 side 0, cylinder 0 side 1, cylinder 1 ..., each track's
// sectors in the order of their numbers).
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/mkimg.js OUT.dsk|OUT.img [--tracks=40] [--sides=1] [--sectors=9] [--size=512]
//                                       [--first=0xC1] [--fill=mark|HEX]
//
// --fill=mark (the default) makes every sector tell where it is: byte 0 its cylinder, byte 1
// its side, byte 2 its number, and byte i from there (number + i) and 255. --fill=E5 fills
// with that byte, as a formatted disc is.
// It is also a module: require('./mkimg.js').image(shape, sectorFn) and .write(file, image).
'use strict';
var fs = require('fs');

// shape: {tracks, sides, sectors, size, first}. sectorFn(cyl, side, number) gives a sector's
// bytes (a Buffer of shape.size). An image: {shape, data: [cyl][side][index] Buffers}
function image(shape, sectorFn) {
	var data = [];
	for (var c = 0; c < shape.tracks; c++) {
		data.push([]);
		for (var h = 0; h < shape.sides; h++) {
			data[c].push([]);
			for (var s = 0; s < shape.sectors; s++) data[c][h].push(sectorFn(c, h, shape.first + s));
		}
	}
	return { shape: shape, data: data };
}
function mark(shape) {
	return function (c, h, r) { var b = Buffer.alloc(shape.size); for (var i = 0; i < b.length; i++) b[i] = (r + i) & 255; b[0] = c; b[1] = h; b[2] = r; return b; };
}
function nOf(size) { return Math.round(Math.log2(size / 128)); }

// the sector's place round the track, as FORMAT lays them: every second place, then the ones between
function order(n) { var o = []; for (var p = 0; p < n; p++) o.push(p % 2 ? ((n + 1) >> 1) + (p >> 1) : p >> 1); return o; }

function dsk(img) {
	var sh = img.shape, n = nOf(sh.size), tsize = 256 + sh.sectors * sh.size;
	var head = Buffer.alloc(256);
	head.write('EXTENDED CPC DSK File\r\nDisk-Info\r\n', 0, 'latin1');
	head.write('mkimg.js', 0x22, 'latin1');
	head[0x30] = sh.tracks; head[0x31] = sh.sides;
	var parts = [head], gap = sh.sectors <= 9 ? 0x4E : sh.sectors == 10 ? 0x14 : 0x20;
	for (var c = 0; c < sh.tracks; c++) for (var h = 0; h < sh.sides; h++) {
		head[0x34 + c * sh.sides + h] = tsize >> 8;
		var t = Buffer.alloc(256);
		t.write('Track-Info\r\n', 0, 'latin1');
		t[0x10] = c; t[0x11] = h; t[0x14] = n; t[0x15] = sh.sectors; t[0x16] = gap; t[0x17] = 0xE5;
		var ord = order(sh.sectors);
		ord.forEach(function (s, i) {
			var o = 0x18 + i * 8;
			t[o] = c; t[o + 1] = h; t[o + 2] = sh.first + s; t[o + 3] = n; t[o + 6] = sh.size & 255; t[o + 7] = sh.size >> 8;
		});
		parts.push(t);
		ord.forEach(function (s) { parts.push(img.data[c][h][s]); });
	}
	return Buffer.concat(parts);
}
function raw(img) {
	var parts = [];
	img.data.forEach(function (cyl) { cyl.forEach(function (side) { side.forEach(function (b) { parts.push(b); }); }); });
	return Buffer.concat(parts);
}
function write(file, img) { fs.writeFileSync(file, /\.img$/i.test(file) ? raw(img) : dsk(img)); }

module.exports = { image: image, mark: mark, dsk: dsk, raw: raw, write: write, order: order };

if (require.main === module) {
	var args = process.argv.slice(2), out = null, sh = { tracks: 40, sides: 1, sectors: 9, size: 512, first: 0xC1 }, fill = 'mark';
	args.forEach(function (a) {
		var m = /^--(\w+)=(.*)$/.exec(a);
		if (!m) { out = a; return; }
		if (m[1] == 'fill') fill = m[2];
		else if (m[1] in sh) sh[m[1]] = Number(m[2]);
		else { console.log('mkimg: no option --' + m[1]); process.exit(1); }
	});
	if (!out) { console.log('usage: node tools/mkimg.js OUT.dsk|OUT.img [--tracks=40] [--sides=1] [--sectors=9] [--size=512] [--first=0xC1] [--fill=mark|HEX]'); process.exit(1); }
	var fn = fill == 'mark' ? mark(sh) : function () { return Buffer.alloc(sh.size, parseInt(fill, 16)); };
	write(out, image(sh, fn));
	console.log('mkimg: ' + out + ': ' + sh.tracks + ' tracks, ' + sh.sides + ' side(s), ' + sh.sectors + ' sectors of ' + sh.size + ' numbered from &' + sh.first.toString(16).toUpperCase());
}
