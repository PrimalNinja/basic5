// tools/unidostest.js - tests UniDOS's seek / read / write commands from a BASIC5 machine
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/unidostest.js [UNIDOS.ROM] [none]
//
// Assembles test/unidos/tstnode.asm (a DOS node that keeps its files in RAM and logs every
// call UniDOS makes to it) and test/unidos/seektest.asm (the calls), runs them under
// tools/b5run.py with UniDOS in slot 6 and the node in slot 5, and prints each step's result,
// the bytes read, the node's files and the node's log. With "none" UniDOS is left out (the
// plain AMSDOS case). The result is also written to test/unidos/SEEKTEST.txt (or SEEKNONE.txt).
var fs = require('fs'), path = require('path'), cp = require('child_process');
var ROOT = path.join(__dirname, '..'), T = path.join(ROOT, 'test', 'unidos'), B = path.join(ROOT, 'build');
var SJ = process.env.SJASMPLUS || '/home/claude/tools/sjasmplus/sjasmplus';
var args = process.argv.slice(2), none = args.indexOf('none') >= 0;
var unidos = args.filter(function (a) { return a != 'none'; })[0] || process.env.UNIDOS || '/home/claude/udt/unidos.rom';
var tmp = fs.mkdtempSync(path.join(require('os').tmpdir(), 'ut_'));

['tstnode.asm', 'seektest.asm'].forEach(function (f) {
	fs.copyFileSync(path.join(T, f), path.join(tmp, f));
	cp.execFileSync(SJ, ['--nologo', '--msg=war', f], { cwd: tmp, stdio: 'inherit' });
});
var code = fs.readFileSync(path.join(tmp, 'seektest.bin'));
// a disc with T.BAS on it (the floppy file the test opens)
fs.writeFileSync(path.join(tmp, 'T.BAS'), '10 REM SEEKTEST\r\n');
cp.execFileSync('node', [path.join(__dirname, 'mkdsk.js'), 't.dsk', 'T.BAS@ascii'], { cwd: tmp });
var tst = ['wait 250', 'poke 8000 ' + code.toString('hex'), 'type call &8000|', 'wait 400', 'text2',
	'dump 8300 8380', 'dump 8400 84C0', 'dump 9000 9060', 'dump 9100 9A00', 'dump A200 A600'];
fs.writeFileSync(path.join(tmp, 's.tst'), tst.join('\n') + '\n');
var roms = [0, 1, 2, 3].map(function (i) { return i + ':' + path.join(B, 'basic5' + 'abcd'[i] + '.rom'); });
roms.push('5:' + path.join(tmp, 'tstnode.rom'));
if (!none) roms.push('6:' + unidos);
cp.execFileSync('python3', [path.join(__dirname, 'b5run.py'), 's.tst', 's.txt', '--rom=' + roms.join(','), '--disc=t.dsk'],
	{ cwd: tmp, stdio: ['ignore', 'ignore', 'inherit'], env: Object.assign({}, process.env, { B5SYM: path.join(B, 'v5.sym') }) });
var txt = fs.readFileSync(path.join(tmp, 's.txt'), 'latin1').split('\n');

// the dumps: "AAAA: hex hex ..." lines after each dump -> one memory image
var mem = {}, screen = [];
txt.forEach(function (l) {
	var m = /^([0-9A-F]{4,5}):?\s+((?:[0-9A-Fa-f]{2}\s*)+)$/.exec(l.trim());
	if (m) { var a = parseInt(m[1], 16); m[2].trim().split(/\s+/).join('').match(/../g).forEach(function (h, i) { mem[a + i] = parseInt(h, 16); }); }
	else screen.push(l);
});
function rd(a, n) { var r = []; for (var i = 0; i < n; i++) r.push(mem[a + i] === undefined ? -1 : mem[a + i]); return r; }
function hx(a) { return a.map(function (b) { return b < 0 ? '??' : ('0' + b.toString(16)).slice(-2); }).join(' '); }
var out = [];
var steps = ['find the Ctrl-J command', 'OUT OPEN TST:DATA.BIN', 'write 600 bytes (cmd 7)', 'OUT CLOSE',
	'IN OPEN TST:DATA.BIN', 'in seek 500 (cmd 6)', 'read 20 (cmd 5)', 'in seek 50', 'read 20', 'in seek 590', 'read 20 (10 left)',
	'OUT OPEN the same file, input still open', 'out seek 100 (cmd 8)', 'write 10 x EE', 'OUT CLOSE',
	'in seek 95 (input opened before the write)', 'read 20', 'IN CLOSE',
	'IN OPEN again', 'examine (cmd 12): DE = size', 'in seek 95', 'read 20', 'IN CLOSE',
	'IN OPEN DFA:T.BAS (floppy)', 'in seek 0 on the floppy', 'read 20 on the floppy',
	'IN OPEN TST:DATA.BIN', 'CAS IN CHAR (the firmware read)', 'in seek 10 after it', 'IN CLOSE'];
out.push('UniDOS: ' + (none ? 'not fitted' : path.basename(unidos)));
out.push('');
out.push('step  carry zero  A    DE    what');
steps.forEach(function (s, i) {
	var r = rd(0x8300 + i * 4, 4);
	if (r[0] == 255 && r[1] == 255 && r[2] == 255 && r[3] == 255) { out.push(('  ' + i).slice(-3) + '   (not reached)        ' + s); return; }
	out.push(('  ' + i).slice(-3) + '   ' + (r[0] & 1 ? 'C ' : 'NC') + '    ' + (r[0] & 64 ? 'Z ' : 'NZ') + '    ' + hx([r[1]]) + '   ' + hx([r[3], r[2]]).replace(' ', '') + '  ' + s);
});
function expect(pos, n) { var r = []; for (var i = 0; i < n; i++) r.push((3 + 7 * (pos + i)) & 255); return r; }
out.push('');
out.push('the reads (20 bytes each; "want" is the file as first written):');
[[0, 500, 'at 500'], [32, 50, 'at 50'], [64, 590, 'at 590'], [96, 95, 'at 95, input opened before the write'], [128, 95, 'at 95, opened again'], [160, 0, 'floppy at 0']].forEach(function (x) {
	out.push('  ' + x[2]); out.push('    got  ' + hx(rd(0x8400 + x[0], 20))); if (x[1] != 0 || x[0] != 160) out.push('    want ' + hx(expect(x[1], 20)));
});
out.push('');
out.push("the node's files after the run:");
for (var i = 0; i < 3; i++) {
	var e = rd(0x9000 + i * 16, 16); if (e[0] <= 0) continue;
	var len = e[12] + 256 * e[13], nm = e.slice(1, 12).map(function (c) { return String.fromCharCode(c); }).join('');
	out.push('  ' + nm.slice(0, 8).trim() + '.' + nm.slice(8).trim() + '  ' + len + ' bytes; bytes 95-114: ' + hx(rd(0x9100 + i * 0x300 + 95, 20)));
}
out.push('');
out.push("the node's log (every call UniDOS made to it):");
var p = 0xA200, names = { I: 'in open', O: 'out open', E: 'examine', D: 'delete', N: 'rename', R: 'in read', W: 'out write', S: 'in seek', s: 'out seek', i: 'in close', o: 'out close', e: 'examine a folder' };
function nm11(a) { var s = rd(a, 11).map(function (c) { return String.fromCharCode(c); }).join(''); return s.slice(0, 8).trim() + '.' + s.slice(8).trim(); }
function w(a) { return mem[a] + 256 * mem[a + 1]; }
while (mem[p] !== undefined && names[String.fromCharCode(mem[p])]) {
	var c = String.fromCharCode(mem[p]); p++;
	if ('IOED'.indexOf(c) >= 0) { out.push('  ' + names[c] + ' ' + nm11(p)); p += 11; }
	else if (c == 'N') { out.push('  rename ' + nm11(p) + ' to ' + nm11(p + 11)); p += 22; }
	else if (c == 'R' || c == 'W') { out.push('  ' + names[c] + ' ' + w(p) + ' bytes at ' + w(p + 2)); p += 4; }
	else if (c == 'S' || c == 's') { out.push('  ' + names[c] + ' to ' + w(p)); p += 2; }
	else out.push('  ' + names[c]);
}
out.push('');
out.push('the screen:');
screen.filter(function (l) { return l.trim() && !/^----/.test(l); }).forEach(function (l) { out.push('  ' + l.replace(/\s+$/, '')); });
var res = out.join('\n') + '\n';
fs.writeFileSync(path.join(T, none ? 'SEEKNONE.txt' : 'SEEKTEST.txt'), res);
process.stdout.write(res);
fs.rmSync(tmp, { recursive: true, force: true });
