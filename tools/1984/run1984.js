// tools/1984/run1984.js - runs BASIC5 in the 1984 emulator (tools/1984/1984) with no window:
// types at it, and saves the screen as a PNG at a chosen frame. For checking a build on the
// emulator the builds are tried on, beside tools/b5run.py's Caprice32.
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/1984/run1984.js --roms=DIR --out=SHOT.png [options]
//
//   --roms=DIR       1984's roms folder (OS_6128.ROM, BASIC_1.1.ROM, AMSDOS.ROM: Amstrad's, not in
//                    this project; env ROMS1984 the same)
//   --out=SHOT.png   where the screen is saved
//   --model=6128|6128plus   (default 6128)
//   --ram=K          128, 576, 1024 ... (1984 takes up to 1024; default 576)
//   --build=DIR      BASIC5's ROMs from DIR: basic5a-d.rom in ROM slots 0-3, basic5x_data.rom in 9
//                    (default: this project's build folder). Left out when --cart is given.
//   --cart=FILE.cpr  a cartridge instead (a 6128 Plus), e.g. build/basic5.cpr
//   --slot=N:FILE    another ROM in slot N (e.g. --slot=7:AMSDOS.ROM with a cartridge); any number of them
//   --disc=FILE.dsk  the disc in drive A
//   --paste=TEXT     typed once the machine has started (\n is Return)
//   --key=S:TEXT     TEXT typed S seconds after the start (through 1984's --kbd-pty); any number of them
//   --frames=N       the frame the screen is saved at (50 a second; default 900)
//   --exe=FILE       the emulator (default tools/1984/1984)
//   env MYHIT, MYTRACE, MYPC, MYFR, MYEND: 1984_trace.patch's trace (README.md)
'use strict';
var fs = require('fs'), path = require('path'), cp = require('child_process'), os = require('os'), zlib = require('zlib');
var o = { model: '6128', ram: '576', frames: '900', build: path.join(__dirname, '..', '..', 'build'), exe: path.join(__dirname, '1984'), roms: process.env.ROMS1984, paste: ' ' }, slots = [], keys = [];
process.argv.slice(2).forEach(function (a) {
	var m = /^--(\w+)=([\s\S]*)$/.exec(a);
	if (!m) { console.log('not understood: ' + a); process.exit(1); }
	if (m[1] == 'slot') slots.push(m[2]); else if (m[1] == 'key') keys.push(m[2]); else o[m[1]] = m[2];
});
if (!o.roms || !o.out) { console.log('node tools/1984/run1984.js --roms=DIR --out=SHOT.png [--model= --ram= --build= --cart= --slot= --disc= --paste= --key= --frames=]'); process.exit(1); }
var tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'run1984-')), conf = path.join(tmp, 'c.conf'), ppm = path.join(tmp, 's.ppm');
// (the model goes in the settings file: 1984's --6128plus on the command line puts the memory back to 128K)
fs.writeFileSync(conf, '[machine]\nmodel=' + o.model + '\nmemory=' + o.ram + '\n\n[roms]\nos=' + path.join(o.roms, 'OS_6128.ROM') +
	'\nbasic=' + path.join(o.roms, 'BASIC_1.1.ROM') + '\namsdos=' + path.join(o.roms, 'AMSDOS.ROM') + '\n');
var args = ['--config=' + conf, '--headless', '--kbd-pty', '--paste=' + o.paste.replace(/\\n/g, '\n'),
	'--screenshot-at=' + o.frames + ':' + ppm, '--exit-after=' + (+o.frames + 10)];
if (o.disc) args.push('--disk-a=' + path.resolve(o.disc));
if (o.cart) args.push('--cartridge=' + path.resolve(o.cart));
else {
	'abcd'.split('').forEach(function (c, i) { args.push('--rom-slot=' + i + ':' + path.resolve(o.build, 'basic5' + c + '.rom')); });
	args.push('--rom-slot=9:' + path.resolve(o.build, 'basic5x_data.rom'));
}
slots.forEach(function (s) { var k = s.indexOf(':'); args.push('--rom-slot=' + s.slice(0, k) + ':' + path.resolve(s.slice(k + 1))); });
var p = cp.spawn(o.exe, args, { cwd: path.dirname(path.resolve(o.roms)), stdio: ['ignore', 'ignore', 'pipe'] }), pty = null, log = '';
p.stderr.on('data', function (d) {
	log += d; var m = /(\/dev\/pts\/\d+)/.exec(log);
	if (m && !pty) pty = m[1];
	if (process.env.MYHIT || process.env.MYTRACE || process.env.MYFR) process.stderr.write(d);
});
keys.forEach(function (k) {
	var i = k.indexOf(':');
	setTimeout(function () { if (pty) { try { fs.writeFileSync(pty, k.slice(i + 1).replace(/\\n/g, '\r')); } catch (e) { } } }, parseFloat(k.slice(0, i)) * 1000);
});
function crc(buf) { var c, n, k, t = crc.t || (crc.t = (function () { var a = []; for (n = 0; n < 256; n++) { c = n; for (k = 0; k < 8; k++) c = c & 1 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1; a[n] = c >>> 0; } return a; })()); c = 0xFFFFFFFF; for (n = 0; n < buf.length; n++) c = t[(c ^ buf[n]) & 255] ^ (c >>> 8); return (c ^ 0xFFFFFFFF) >>> 0; }
function chunk(type, data) { var b = Buffer.alloc(12 + data.length); b.writeUInt32BE(data.length, 0); b.write(type, 4, 'latin1'); data.copy(b, 8); b.writeUInt32BE(crc(b.slice(4, 8 + data.length)), 8 + data.length); return b; }
p.on('exit', function () {
	if (!fs.existsSync(ppm)) { console.log('1984 saved no screen:\n' + log.split('\n').slice(-8).join('\n')); process.exit(1); }
	// the .ppm (P6) as a PNG
	var d = fs.readFileSync(ppm), pos = 0, f = [];
	while (f.length < 4) { var e = pos; while (d[e] > 32) e++; f.push(d.toString('latin1', pos, e)); pos = e + 1; }
	var w = +f[1], h = +f[2], raw = Buffer.alloc((w * 3 + 1) * h);
	for (var y = 0; y < h; y++) d.copy(raw, y * (w * 3 + 1) + 1, pos + y * w * 3, pos + (y + 1) * w * 3);
	var ih = Buffer.alloc(13); ih.writeUInt32BE(w, 0); ih.writeUInt32BE(h, 4); ih[8] = 8; ih[9] = 2;
	fs.writeFileSync(o.out, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ih), chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]));
	fs.rmSync(tmp, { recursive: true });
	console.log(o.out + ': ' + w + ' x ' + h + ', frame ' + o.frames);
});
