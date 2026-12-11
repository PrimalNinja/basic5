// tools/m3test.js - MODE 3 (src/v5/c/mode3.asm: mode 2's screen with the text written straight
// to it) checked against MODE 2 on an emulated CPC 6128 (tools/b5run.py):
//   1 the screens: test/mode3/SCREEN.BAS and EDGE.BAS run in MODE 2 and in MODE 3, and EDIT's keys typed (the mode is
//     POKEd at &BE80, so the program and its listing are the same in both). Every screen read
//     (its text, and its picture: a PNG) must be the same in the two modes. SCREEN: control
//     codes with parameters, LOCATE, POS, a window, inverse, user-defined characters, the VDU
//     off and on, transparent, zones, TAB, PRINT USING, TAG, CURSOR, INPUT, LINE INPUT, SYMBOL
//     AFTER, 60 lines rolling the screen and LIST. EDGE: lines that end at the right edge and at
//     the bottom, where the firmware leaves the cursor off the screen until the next character.
//     EDIT (typed at Ready, no file): lines typed in and listed, a line put right with the
//     cursor keys and DEL before Return, RUN rolling the screen, INPUT with its cursor, EDIT
//     with text put in mid-line, commands typed on the bottom row (the editor rolls the screen,
//     then the writer goes on), an error, a line longer than the screen is wide. The pictures
//     have the cursor in them, so it must be in the same place too.
//     Run on the firmware the emulator has (the 6128's) and on the project's own lower ROM
//     (lowrom/build/lowrom.rom);
//   2 it starts in MODE 3 (gui_m, &B0AB, is 3 after start-up);
//   3 the speed: test/mode3/SPEED.BAS's four timings (4000 characters in 16 strings, 200 numbers,
//     100 short lines, 2000 single characters) and LIST of 60 long lines, in 300ths of a second,
//     in both modes: written to build/test/mode3/speed.txt. Counted: the 4000 characters must be
//     at least 4 times as quick in MODE 3. The rest is a record.
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/m3test.js
'use strict';
var fs = require('fs'), path = require('path'), cp = require('child_process');
var ROOT = path.join(__dirname, '..'), B = path.join(ROOT, 'build'), SRC = path.join(ROOT, 'test', 'mode3');
var OUT = path.join(B, 'test', 'mode3');
var bad = 0, n = 0;
function check(what, ok, got) { n++; if (!ok) bad++; console.log((ok ? 'ok   ' : 'FAIL ') + what + (ok || !got ? '' : ': ' + got)); }
fs.mkdirSync(OUT, { recursive: true });
var ROMS = '--rom=' + [0, 1, 2, 3].map(function (i) { return i + ':' + path.join(B, 'basic5' + 'abcd'[i] + '.rom'); }).join(',');
var LOWER = path.join(ROOT, 'lowrom', 'build', 'lowrom.rom');

// the disc: the three programs, as ASCII
var files = ['SCREEN', 'EDGE', 'SPEED'].map(function (f) {
	var t = path.join(OUT, f + '.BAS');
	fs.writeFileSync(t, fs.readFileSync(path.join(SRC, f + '.BAS'), 'latin1').replace(/\r/g, '').split('\n').filter(function (l) { return l; }).join('\r\n') + '\r\n', 'latin1');
	return f + '.BAS@ascii';
});
var DSK = path.join(OUT, 'mode3.dsk');
cp.execFileSync('node', [path.join(__dirname, 'mkdsk.js'), 'mode3.dsk'].concat(files), { stdio: 'ignore', cwd: OUT });       // (run there: mkdsk names a file as it's given)

function emu(name, lines, extra, env) {
	var tst = path.join(OUT, name + '.tst'), out = path.join(OUT, name + '.txt');
	fs.writeFileSync(tst, lines.join('\n') + '\n');
	var e = Object.assign({}, process.env, env || {});
	cp.execFileSync('python3', ['-B', path.join(__dirname, 'b5run.py'), tst, out, '--disc=' + DSK, ROMS, '--png=' + path.join(OUT, name)].concat(extra || []), { stdio: ['ignore', 'ignore', 'ignore'], env: e });
	return fs.readFileSync(out, 'latin1');
}
function same(a, b) { return fs.existsSync(a) && fs.existsSync(b) && fs.readFileSync(a).equals(fs.readFileSync(b)); }

// 1 the screens
var SCREEN = function (m) { return ['wait 300', 'type poke &be80,' + m + ':run"screen|', 'until END 3000', 'wait 50', 'png a', 'text2', 'type x', 'wait 60', 'type fred|', 'wait 30',
	'type some text, here|', 'wait 100', 'png b', 'text2', 'type x', 'until Ready 3000', 'wait 200', 'png c', 'text2', 'type cls:print 1,2:list 10-30|', 'until Ready 2000', 'wait 50', 'png d', 'text2']; };
var EDGE = function (m) { return ['wait 300', 'type poke &be80,' + m + ':run"edge|', 'until Ready 3000', 'wait 50', 'png a', 'text2', 'type list|', 'until Ready 3000', 'wait 50', 'png b', 'text2']; };
// (typed at Ready, no program on the disc: the line editor, the cursor, the screen rolling under it)
function keys(code, n) { var o = []; for (var i = 0; i < n; i++) o.push('keydown ' + code, 'wait 3', 'keyup', 'wait 3'); return o; }
var LEFT = 276, RIGHT = 275, UP = 273, DEL = 8;
var EDIT = function (m) { return [].concat(['wait 300', 'type mode ' + m + '|', 'wait 20', 'type cls|', 'wait 20',
	'type 10 print "hello"|', 'type 20 for i=1 to 30:print i,i*i:next|', 'type 30 input "name";a$:print "hi ";a$|', 'type list|', 'until Ready 600', 'wait 20', 'png a', 'text2',
	'note a line typed wrong, put right with the cursor keys: back 3, DEL, a letter in; then to its end and on',
	'type 40 print "wrxong"'], keys(LEFT, 4), keys(DEL, 1), keys(RIGHT, 4), ['type ;1+1|', 'wait 20', 'png b', 'text2',
	'note RUN: 30 lines roll the screen, INPUT waits with the cursor showing', 'type run|', 'until name? 1500', 'wait 30', 'png c', 'text2', 'type Fred|', 'until Ready 600', 'wait 20', 'png d', 'text2',
	'note EDIT 10: the line in the editor at the bottom, a word put into its text, Return in the middle of the line',
	'type edit 10|', 'wait 30'], keys(LEFT, 6), ['type oh ', 'wait 10', 'png e', 'text2', 'type |', 'wait 20',
	'note typing at the bottom: the editor rolls the screen, then the writer goes on from where the firmware left it',
	'type print 1|', 'type print "two";:print "three"|', 'type goto 999|', 'type list|', 'until Ready 600', 'wait 20', 'png f', 'text2',
	'note a line longer than the screen is wide, typed on the bottom row, then listed',
	'type 50 rem ' + 'abcdefghij'.repeat(9) + '|', 'type list 40-|', 'until Ready 600', 'wait 20', 'png g', 'text2',
	'note the copy cursor: SHIFT + up to line 40 on the screen... and the line as typed is kept', 'type cls:list 10|', 'until Ready 600', 'type run 40|', 'until Ready 600', 'wait 20', 'png h', 'text2']); };
[['6128', [], null], ['lowrom', ['--lower=' + LOWER], { B5SLOW: '3' }]].forEach(function (fw) {
	[['screen', SCREEN, 'abcd'], ['edge', EDGE, 'ab'], ['edit', EDIT, 'abcdefgh']].forEach(function (t) {
		var r2 = emu(t[0] + '_' + fw[0] + '_m2', t[1](2), fw[1], fw[2]), r3 = emu(t[0] + '_' + fw[0] + '_m3', t[1](3), fw[1], fw[2]);
		var where = t[0].toUpperCase() + ' on the ' + (fw[0] === '6128' ? "6128's firmware" : "project's lower ROM");
		check(where + ': no wait ran out', !/!! until/.test(r2 + r3), (r2 + r3).split('\n').filter(function (l) { return /!!/.test(l); }).join('; '));
		check(where + ': the ' + (r3.split('---- screen ----').length - 1) + ' screens\' text is the same in MODE 3 as in MODE 2 (and there is text)', r2 === r3 && /[A-Za-z]{4}/.test(r3));
		t[2].split('').forEach(function (x) {
			var p = function (m) { return path.join(OUT, t[0] + '_' + fw[0] + '_m' + m + '_' + x + '.png'); };
			check(where + ': picture ' + x + ' is the same in MODE 3 as in MODE 2', same(p(2), p(3)));
		});
	});
});

// 2 it starts in MODE 3
var r = emu('start', ['wait 300', 'type print "gui_m";peek(&b0ab)|', 'wait 60', 'text2']);
check('BASIC5 starts in MODE 3', /gui_m 3/.test(r), (/gui_m\s*\d+/.exec(r) || ['not read'])[0]);

// 3 the speed
function speed(m) {
	var r = emu('speed_m' + m, ['wait 300', 'type poke &be80,' + m + ':load"speed|', 'until Ready 3000', 'type mode ' + m + ':t=time:list -600|', 'until Ready 9000', 'type print "L";time-t|', 'wait 60', 'text2',
		'type goto 2000|', 'until END 9000', 'text2']);
	var l = /^L\s*(\d+)/m.exec(r), t = /^T\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)/m.exec(r);
	return l && t ? [+t[1], +t[2], +t[3], +t[4], +l[1]] : null;
}
var s2 = speed(2), s3 = speed(3);
var NAMES = ['4000 characters in 16 strings', '200 numbers, one a PRINT', '100 short lines', '2000 single characters, one a PRINT', 'LIST of 60 long lines (typed: the typing is in the figure)'];
var txt = ['MODE 3 against MODE 2: 300ths of a second (tools/m3test.js, test/mode3/SPEED.BAS)', ''];
if (s2 && s3) NAMES.forEach(function (nm, i) { txt.push(nm.padEnd(60) + ('MODE 2 ' + s2[i]).padEnd(14) + ('MODE 3 ' + s3[i]).padEnd(14) + (s2[i] / s3[i]).toFixed(1) + ' times'); });
else txt.push('the timings were not read');
fs.writeFileSync(path.join(OUT, 'speed.txt'), txt.join('\n') + '\n');
console.log(txt.join('\n'));
check('4000 characters are written at least 4 times as quickly in MODE 3', !!(s2 && s3) && s2[0] >= 4 * s3[0], s2 && s3 ? s2[0] + ' against ' + s3[0] : 'not read');

console.log(n + ' checks, ' + bad + ' failed');
process.exit(bad ? 1 : 0);
