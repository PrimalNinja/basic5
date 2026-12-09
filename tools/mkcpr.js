// tools/mkcpr.js - a 6128 Plus cartridge (.cpr) with BASIC5 in it, for a Plus with no ROM board.
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/mkcpr.js OUT.cpr [--sys=SYSTEM.cpr] [--os=FILE] [--amsdos=FILE]
//        [--a=build/basic5a.rom] [--b=build/basic5b.rom] [--c=build/basic5c.rom] [--d=build/basic5d.rom]
//        [--x=FILE,FILE...: BASIC5X extension ROMs for pages 8 up (left out: build/basic5x_data.rom, the
//         errors' words and the help in English; --x= for none; e.g. --x=build/basic5x_data_fr.rom)]
// (With no --sys, --os is needed, and page 2 is empty, as is page 3 without --amsdos: e.g.
// lowrom/build/lowrom.rom and BASIC5 alone, a cartridge with no Amstrad code in it - and no disc.)
//
// The pages (16K each):
//   0  the firmware (the system cartridge's page 0, or --os: e.g. lowrom/build/lowrom.rom)
//   1  BASIC5 ROM A: the foreground program the firmware starts (logical ROM 0)
//   2  the system cartridge's page 2, as it was
//   3  AMSDOS (the system cartridge's page 3, or --amsdos): logical ROM 7
//   4  ROM A again, 5 ROM B, 6 ROM C, 7 ROM D: BASIC5 runs from page 4 (ROM &84) and finds B at
//      &85, C at &86 and D at &87 (ROM A's start-up does this when ROM B isn't the ROM after it:
//      see cart_fix in src/v5/a/main.asm)
//   8 up  BASIC5X extension ROMs (--x): ROMs &88 up
// --c= (empty) leaves ROM C out (BASIC5 without it, as on a machine with two ROM slots), and
// ROM D with it; --d= leaves ROM D out.
// The .cpr: "RIFF", its length, "AMS!", then a chunk a page: "cbNN", 16384, the page.

var fs = require('fs'), path = require('path');
var a = process.argv.slice(2);
if (!a.length || a[0].startsWith('--')) { console.log('node tools/mkcpr.js OUT.cpr [--sys=SYSTEM.cpr] [--os=FILE] [--amsdos=FILE] [--a=..] [--b=..] [--c=..] [--d=..]'); process.exit(1); }
var out = a[0], opt = {};
a.slice(1).forEach(function (x) { var m = x.match(/^--(\w+)=(.*)$/); if (m) opt[m[1]] = m[2]; });
var build = path.join(__dirname, '..', 'build');
if (!opt.a) opt.a = path.join(build, 'basic5a.rom');
if (!opt.b) opt.b = path.join(build, 'basic5b.rom');
if (opt.c === undefined) opt.c = path.join(build, 'basic5c.rom');
if (opt.d === undefined) opt.d = path.join(build, 'basic5d.rom');
if (!opt.sys && !opt.os) { console.log('--sys=SYSTEM.cpr or --os=FILE is needed (the firmware)'); process.exit(1); }

function readCpr(f) {               // the pages of a .cpr, by number
	var d = fs.readFileSync(f), pages = [], i = 12;
	if (d.toString('latin1', 0, 4) !== 'RIFF' || d.toString('latin1', 8, 12) !== 'AMS!') { console.log(f + ' is not a .cpr'); process.exit(1); }
	while (i + 8 <= d.length) {
		var id = d.toString('latin1', i, i + 4), n = d.readUInt32LE(i + 4);
		var m = id.match(/^cb(\d\d)$/);
		if (m) pages[+m[1]] = page(d.slice(i + 8, i + 8 + n));
		i += 8 + n + (n & 1);
	}
	return pages;
}
function page(d) {                  // a 16K page (a shorter one padded with &FF)
	var p = Buffer.alloc(16384, 0xff); d.copy(p, 0, 0, Math.min(d.length, 16384)); return p;
}
function rom(f) {
	var d = fs.readFileSync(f);
	if (d.length > 16384) { console.log(f + ' is ' + d.length + ' bytes: more than 16K'); process.exit(1); }
	return page(d);
}

var sys = opt.sys ? readCpr(opt.sys) : [];
var pages = [
	opt.os ? rom(opt.os) : sys[0],
	rom(opt.a),
	sys[2] || page(Buffer.alloc(0)),
	opt.amsdos ? rom(opt.amsdos) : sys[3] || page(Buffer.alloc(0)),
	rom(opt.a),
	rom(opt.b)
];
if (opt.c) pages.push(rom(opt.c));
if (opt.c && opt.d && fs.existsSync(opt.d)) pages.push(rom(opt.d));
// pages 8 up: BASIC5X extension ROMs (ROMs &88 up: BASIC5 looks through every ROM number for them).
// Left to itself: the English BASIC5X.DATA ROM (the errors' words and CAT HELP), if it's built.
if (opt.x === undefined) opt.x = fs.existsSync(path.join(build, 'basic5x_data.rom')) ? path.join(build, 'basic5x_data.rom') : '';
if (pages.length == 8 && opt.x) opt.x.split(',').forEach(function (f) { pages.push(rom(f)); });
if (!pages[0]) { console.log('the system cartridge has no page 0'); process.exit(1); }

var chunks = [Buffer.from('AMS!', 'latin1')];
pages.forEach(function (p, n) {
	var h = Buffer.alloc(8);
	h.write('cb' + (n < 10 ? '0' : '') + n, 0, 'latin1');
	h.writeUInt32LE(16384, 4);
	chunks.push(h, p);
});
var body = Buffer.concat(chunks), head = Buffer.alloc(8);
head.write('RIFF', 0, 'latin1');
head.writeUInt32LE(body.length, 4);
fs.writeFileSync(out, Buffer.concat([head, body]));
console.log(out + ': ' + pages.length + ' pages (' + (opt.os ? path.basename(opt.os) : 'the system firmware') + ', BASIC5 in 1 and 4-' + (pages.length - 1) + ')');
