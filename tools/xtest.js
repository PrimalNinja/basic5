// tools/xtest.js - tests the BASIC5X extension ROMs and DATA's read-only tables (ROM:, CAT:)
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/xtest.js [UNIDOS.ROM] [update]
//
// Runs test/ext/EXT.tst under tools/b5run.py with BASIC5 in ROMs 0-3 and
// build/basic5x_floppy.rom in ROM 40, on a disc of the examples (examples/tables,
// examples/floppy), and compares the screens with test/ext/EXT.txt. With a UniDOS ROM named
// (or UNIDOS= set) it runs again with UniDOS in ROM 6 and compares with test/ext/EXTU.txt.
// Then test/ext/FLOP1.tst to FLOP4.tst (FLOPPY on discs of other shapes, and at the Vortex interface's ports),
// each compared with its .txt.
// Then test/ext/HELP.tst with each BASIC5X.DATA ROM in ROM 41 (HELP.txt English, HELPFR.txt French,
// HELPES.txt Spanish) and with none (GURU.txt: the errors as numbers). EXT's runs have the English one.
// "update" writes the expected files from this run.
'use strict';
var fs = require('fs'), path = require('path'), cp = require('child_process'), os = require('os');
var ROOT = path.join(__dirname, '..'), B = path.join(ROOT, 'build'), T = path.join(ROOT, 'test', 'ext');
var args = process.argv.slice(2), update = args.indexOf('update') >= 0;
var unidos = args.filter(function (a) { return a != 'update'; })[0] || process.env.UNIDOS;
var tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'xt_')), bad = 0;
var files = ['examples/tables/ROMS.BAS', 'examples/tables/CAT.BAS', 'examples/floppy/TRACK0.BAS'];
files.forEach(function (f) {
	fs.writeFileSync(path.join(tmp, path.basename(f)), fs.readFileSync(path.join(ROOT, f), 'latin1').replace(/\r?\n/g, '\r\n'), 'latin1');
});
function run(name, extra, tst, data, disc, more) {      // disc: tools/mkimg.js's options for a disc of that shape in place of the examples' one; more: other b5run.py options
	if (disc) cp.execFileSync('node', [path.join(__dirname, 'mkimg.js'), 't.dsk'].concat(disc), { cwd: tmp, stdio: 'ignore' });
	else cp.execFileSync('node', [path.join(__dirname, 'mkdsk.js'), 't.dsk'].concat(files.map(function (f) { return path.basename(f) + '@ascii'; })), { cwd: tmp });
	var roms = [0, 1, 2, 3].map(function (i) { return i + ':' + path.join(B, 'basic5' + 'abcd'[i] + '.rom'); });
	roms.push('40:' + path.join(B, 'basic5x_floppy.rom'));
	if (data !== '') roms.push('41:' + path.join(B, 'basic5x_data' + (data || '') + '.rom'));      // (the errors' words: English unless said)
	if (extra) roms.push(extra);
	cp.execFileSync('python3', [path.join(__dirname, 'b5run.py'), path.join(T, (tst || 'EXT') + '.tst'), 'out.txt', '--rom=' + roms.join(','), '--disc=t.dsk'].concat(more || []),
		{ cwd: tmp, stdio: ['ignore', 'ignore', 'inherit'] });
	var got = fs.readFileSync(path.join(tmp, 'out.txt'), 'latin1'), want = path.join(T, name);
	if (update) { fs.writeFileSync(want, got, 'latin1'); console.log('wrote ' + name); return; }
	if (fs.existsSync(want) && fs.readFileSync(want, 'latin1') == got) console.log('ok   ' + name);
	else { bad++; fs.writeFileSync(path.join(T, name.replace('.txt', '.out')), got, 'latin1'); console.log('FAIL ' + name + ' (this run: ' + name.replace('.txt', '.out') + ')'); }
}
run('EXT.txt');
if (unidos) run('EXTU.txt', '6:' + unidos);
// BASIC5X.FLOPPY's own controller code on discs of other shapes (tools/mkimg.js makes them, every sector marked with
// where it is): both sides of 80 tracks; the controller at the Vortex interface's ports; 16 sectors of 256; 10 of 512
var DS80 = ['--tracks=80', '--sides=2', '--sectors=9', '--size=512', '--first=0x01'];
run('FLOP1.txt', null, 'FLOP1', null, DS80);
run('FLOP2.txt', null, 'FLOP2', null, DS80, ['--vortex']);
run('FLOP3.txt', null, 'FLOP3', null, ['--tracks=40', '--sides=1', '--sectors=16', '--size=256', '--first=0x01']);
run('FLOP4.txt', null, 'FLOP4', null, ['--tracks=80', '--sides=2', '--sectors=10', '--size=512', '--first=0x11']);
// BASIC5X.SPEECH (speech/build): a voice made into the data memory and said, saved and loaded, played by MUSIC, and what it
// refuses; then with no BASIC5X.SAYDATA ROM
var SP = path.join(ROOT, 'speech', 'build');
run('SPEECH.txt', '42:' + path.join(SP, 'speech3x.rom') + ',43:' + path.join(SP, 'saydatax.rom') + ',44:' + path.join(B, 'basic5x_music.rom'), 'SPEECH', null, null, ['--snd=64']);
run('SPEECH0.txt', '42:' + path.join(SP, 'speech3x.rom'), 'SPEECH0', null, null, ['--snd=64']);
// the BASIC5X.DATA ROMs (test/ext/HELP.tst): each language's, and none
run('HELP.txt', null, 'HELP');
run('HELPFR.txt', null, 'HELP', '_fr');
run('HELPES.txt', null, 'HELP', '_es');
run('GURU.txt', null, 'HELP', '');
// a ROM board that shows its ROMs again higher up (the same ROM at 9 and 41): the search for the BASIC5X ROMs has to
// tell the second from the first (x_probe's compare), and the errors' words and the help come from the first
run('HELPREP.txt', '9:' + path.join(B, 'basic5x_data.rom'), 'HELP');
fs.rmSync(tmp, { recursive: true, force: true });
process.exit(bad ? 1 : 0);
