// tools/dsklist.js - lists the files on a CPC data format disc image (.dsk, as tools/mkdsk.js
// makes): name, bytes on the disc, AMSDOS header (type, load, run, length) or "no header", and
// an MD5 of the file's bytes as they are on the disc. For checking a rebuilt disc against another.
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/dsklist.js FILE.dsk [FILE.dsk ...]
//   node tools/dsklist.js --same A.dsk B.dsk     says whether the two hold the same files (exit 1 if not)
'use strict';
var fs = require('fs'), crypto = require('crypto');

// the sectors of a CPCEMU / extended .dsk, by track and sector id
function sectors(img) {
	var ext = img.toString('latin1', 0, 8) == 'EXTENDED', nt = img[0x30], ns = img[0x31], map = {}, pos = 0x100, t, s;
	for (t = 0; t < nt * ns; t++) {
		var len = ext ? img[0x34 + t] * 256 : img.readUInt16LE(0x32);
		if (!len) continue;
		var n = img[pos + 0x15], data = pos + 0x100;
		for (s = 0; s < n; s++) {
			var e = pos + 0x18 + s * 8, size = ext ? img.readUInt16LE(e + 6) || (128 << img[e + 3]) : 128 << img[e + 3];
			map[img[e] + ':' + img[e + 2]] = img.slice(data, data + size);
			data += size;
		}
		pos += len;
	}
	return map;
}
function files(file) {
	var sec = sectors(fs.readFileSync(file));
	function block(b) {                               // a 1K block: two sectors (data format: ids &C1-&C9, no reserved tracks)
		var out = [];
		for (var i = 0; i < 2; i++) { var n = b * 2 + i, s = sec[Math.floor(n / 9) + ':' + (0xC1 + n % 9)]; out.push(s || Buffer.alloc(512, 0xE5)); }
		return Buffer.concat(out);
	}
	var dir = Buffer.concat([block(0), block(1)]), ext = {};
	for (var i = 0; i < 64; i++) {
		var e = dir.slice(i * 32, i * 32 + 32);
		if (e[0] > 15) continue;
		var name = '';
		for (var j = 1; j < 12; j++) name += String.fromCharCode(e[j] & 127);
		name = (name.slice(0, 8).trim() + '.' + name.slice(8).trim()).replace(/\.$/, '');
		(ext[name] = ext[name] || []).push({ n: e[12] + e[14] * 32, rc: e[15], blocks: Array.prototype.filter.call(e.slice(16, 32), function (b) { return b; }) });
	}
	return Object.keys(ext).sort().map(function (name) {
		var parts = ext[name].sort(function (a, b) { return a.n - b.n; }), data = [], recs = 0;
		parts.forEach(function (p) { p.blocks.forEach(function (b) { data.push(block(b)); }); recs += p.rc; });
		var d = Buffer.concat(data).slice(0, recs * 128), head = 'no header', sum = 0;
		for (var k = 0; k < 67; k++) sum += d[k] || 0;
		if (d.length >= 128 && sum && sum == d.readUInt16LE(67)) {
			var len = d.readUInt16LE(64);
			head = 'type ' + d[18] + ' load &' + d.readUInt16LE(21).toString(16).toUpperCase() + ' run &' + d.readUInt16LE(26).toString(16).toUpperCase() + ' length ' + len;
			d = d.slice(0, 128 + len);
		} else {
			var z = d.indexOf(0x1A); if (z >= 0) d = d.slice(0, z);       // text ends at &1A
		}
		return { name: name, bytes: d.length, head: head, md5: crypto.createHash('md5').update(d).digest('hex') };
	});
}
function show(f) { return f.name.padEnd(13) + String(f.bytes).padStart(7) + '  ' + f.md5 + '  ' + f.head; }
module.exports = files;
if (require.main === module) {
	var a = process.argv.slice(2);
	if (!a.length) { console.log('node tools/dsklist.js FILE.dsk ...   |   --same A.dsk B.dsk'); process.exit(1); }
	if (a[0] == '--same') {
		var x = files(a[1]).map(show).join('\n'), y = files(a[2]).map(show).join('\n');
		console.log(x == y ? 'the same files' : 'different:\n' + a[1] + '\n' + x + '\n' + a[2] + '\n' + y);
		process.exit(x == y ? 0 : 1);
	}
	a.forEach(function (f) { console.log(f); files(f).forEach(function (x) { console.log('  ' + show(x)); }); });
}
