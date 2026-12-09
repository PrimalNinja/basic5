// tools/sndtest.js - tests SOUND USING (the sound chips beyond the CPC's own: src/v5/d/snd.asm)
// © 2026 Cyborg Unicorn Pty Ltd
//
// and BASIC5X.MUSIC (src/x/music.asm)
//
//   node tools/sndtest.js [UNIDOS.ROM] [update]
//
// Runs the scripts in test/snd under tools/b5run.py, BASIC5 in ROMs 0-3 and
// build/basic5x_music.rom in ROM 41, and compares what comes out with the .txt of the same name:
//   S1, S2, S3   a PlayCity and a Speak&SID fitted (--snd=3: what is written to them is logged)
//   S0           neither fitted
//   M1           a LambdaSpeak 3 fitted (the bytes MUSIC sends its MP3 module)
//   M0           no player fitted
//   SSA          an Amstrad SSA-1 speech synthesizer fitted on a 4MB machine (--snd=256 --ram=4160): it
//                must be sent nothing at start-up or by the memory slots behind ports &7B to &78
//   MPI          with a UniDOS ROM named (or UNIDOS= set) and Cyborg Pi beside this project
//                (../cyborg-pi): cyborgpi.rom in ROM 5, UniDOS in ROM 6, a cosd on the link;
//                each MUSIC request's answer is read back from the Pi
// "update" writes the expected files from this run.
'use strict';
var fs = require('fs'), path = require('path'), cp = require('child_process'), os = require('os');
var ROOT = path.join(__dirname, '..'), B = path.join(ROOT, 'build'), T = path.join(ROOT, 'test', 'snd');
var args = process.argv.slice(2), update = args.indexOf('update') >= 0;
var unidos = args.filter(function (a) { return a != 'update'; })[0] || process.env.UNIDOS;
var PI = process.env.CYBORGPI || path.join(ROOT, '..', 'cyborg-pi');
var tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'st_')), bad = 0;
var files = ['SNDENV.BAS', 'SNDSQ.BAS', 'SNDFW.BAS'];
files.forEach(function (f) { fs.writeFileSync(path.join(tmp, f), fs.readFileSync(path.join(T, f), 'latin1').replace(/\r?\n/g, '\r\n'), 'latin1'); });
// a tune and a sample for MUSIC PLAY "R:name": made here from the example's .MID and .WAV
var mk = require('./mkmusic.js'), X = path.join(ROOT, 'examples', 'music');
fs.writeFileSync(path.join(tmp, 'TUNE.B5M'), mk.tune(fs.readFileSync(path.join(X, 'TUNE.MID'))).data);
fs.writeFileSync(path.join(tmp, 'DRUM.B5S'), mk.sample(fs.readFileSync(path.join(X, 'DRUM.WAV')), 8000).data);
cp.execFileSync('node', [path.join(__dirname, 'mkdsk.js'), 't.dsk'].concat(files.map(function (f) { return f + '@ascii'; })).concat(['TUNE.B5M@0', 'DRUM.B5S@0']), { cwd: tmp });
var roms = [0, 1, 2, 3].map(function (i) { return i + ':' + path.join(B, 'basic5' + 'abcd'[i] + '.rom'); }).join(',') + ',41:' + path.join(B, 'basic5x_music.rom') + ',42:' + path.join(B, 'basic5x_data.rom');      // (and the errors' words)
function run(name, snd, extra) {
	cp.execFileSync('python3', [path.join(__dirname, 'b5run.py'), path.join(T, name + '.tst'), 'out.txt', '--rom=' + roms + (extra ? ',' + extra[0] : ''), '--disc=t.dsk', '--snd=' + snd].concat(extra ? extra.slice(1) : []),
		{ cwd: tmp, stdio: ['ignore', 'ignore', 'inherit'], env: Object.assign({}, process.env, { TMPDIR: tmp }) });
	var got = fs.readFileSync(path.join(tmp, 'out.txt'), 'latin1'), want = path.join(T, name + '.txt');
	if (update) { fs.writeFileSync(want, got, 'latin1'); console.log('wrote ' + name + '.txt'); return; }
	if (fs.existsSync(want) && fs.readFileSync(want, 'latin1') == got) console.log('ok   ' + name);
	else { bad++; fs.writeFileSync(path.join(T, name + '.out'), got, 'latin1'); console.log('FAIL ' + name + ' (this run: ' + name + '.out)'); }
}
run('S1', 3); run('S2', 3); run('S3', 3); run('S0', 8); run('M1', 4); run('M0', 128); run('M3', 8); run('M4', 4); run('M5', 16); run('M6', 32); run('M7', 64);
run('SSA', 256, ['43:' + path.join(B, 'basic5x_floppy.rom'), '--ram=4160']);
if (unidos && fs.existsSync(path.join(PI, 'cosd.js'))) run('MPI', 8, ['5:' + path.join(PI, 'clients', 'unidos', 'build', 'cyborgpi.rom') + ',6:' + unidos, '--cosd=' + PI]);
else console.log('skip MPI (no UniDOS ROM named, or no ../cyborg-pi)');
fs.rmSync(tmp, { recursive: true, force: true });
process.exit(bad ? 1 : 0);
