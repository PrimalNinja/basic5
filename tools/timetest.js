// tools/timetest.js - tests TIME USING, TIME$ and DATE$ (src/v5/c/time.asm) and the MF2: table
// (src/v5/d/ext.asm)
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/timetest.js [UNIDOS.ROM] [update]
//
// Runs the scripts in test/time under tools/b5run.py, BASIC5 in ROMs 0-3, and compares what
// comes out with the .txt of the same name:
//   T0     no clock fitted (the firmware's timer; what is refused)
//   T1     a SYMBiFACE II's clock and a Nova's (--clk=3), read and set
//   T2     the M4's clock (--m4) and a LambdaSpeak 3's (--snd=4)
//   TPI    with a UniDOS ROM named (or UNIDOS= set) and Cyborg Pi beside this project
//          (../cyborg-pi): the Pi's clock service, cyborgpi.rom in ROM 5, UniDOS in ROM 6
//   MF2    a Multiface II fitted (--mf2): the MF2: table
//   MF0    none fitted
// Every stand-in clock starts at 12:34:56 on 2026-12-07. "update" writes the expected files.
'use strict';
var fs = require('fs'), path = require('path'), cp = require('child_process'), os = require('os');
var ROOT = path.join(__dirname, '..'), B = path.join(ROOT, 'build'), T = path.join(ROOT, 'test', 'time');
var args = process.argv.slice(2), update = args.indexOf('update') >= 0;
var unidos = args.filter(function (a) { return a != 'update'; })[0] || process.env.UNIDOS;
var PI = process.env.CYBORGPI || path.join(ROOT, '..', 'cyborg-pi');
var tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'tt_')), bad = 0;
fs.writeFileSync(path.join(tmp, 'X.BAS'), '10 REM\r\n', 'latin1');
cp.execFileSync('node', [path.join(__dirname, 'mkdsk.js'), 't.dsk', 'X.BAS@ascii'], { cwd: tmp });
var roms = [0, 1, 2, 3].map(function (i) { return i + ':' + path.join(B, 'basic5' + 'abcd'[i] + '.rom'); }).join(',') + ',42:' + path.join(B, 'basic5x_data.rom');      // (the errors' words)
function run(name, extra, moreRoms) {
	cp.execFileSync('python3', [path.join(__dirname, 'b5run.py'), path.join(T, name + '.tst'), 'out.txt', '--rom=' + roms + (moreRoms ? ',' + moreRoms : ''), '--disc=t.dsk'].concat(extra),
		{ cwd: tmp, stdio: ['ignore', 'ignore', 'inherit'], env: Object.assign({}, process.env, { TMPDIR: tmp }) });
	var got = fs.readFileSync(path.join(tmp, 'out.txt'), 'latin1'), want = path.join(T, name + '.txt');
	if (update) { fs.writeFileSync(want, got, 'latin1'); console.log('wrote ' + name + '.txt'); return; }
	if (fs.existsSync(want) && fs.readFileSync(want, 'latin1') == got) console.log('ok   ' + name);
	else { bad++; fs.writeFileSync(path.join(T, name + '.out'), got, 'latin1'); console.log('FAIL ' + name + ' (this run: ' + name + '.out)'); }
}
run('T0', []); run('T1', ['--clk=3']); run('T2', ['--m4=192.168.1.5', '--snd=4']); run('MF2', ['--mf2']); run('MF0', []);
if (unidos && fs.existsSync(path.join(PI, 'cosd.js'))) run('TPI', ['--cosd=' + PI], '5:' + path.join(PI, 'clients', 'unidos', 'build', 'cyborgpi.rom') + ',6:' + unidos);
else console.log('skip TPI (no UniDOS ROM named, or no ../cyborg-pi)');
fs.rmSync(tmp, { recursive: true, force: true });
process.exit(bad ? 1 : 0);
