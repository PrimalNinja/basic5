// tools/b5matrix.js - BASIC5 checked on a grid of machines, a build against a reference build.
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/b5matrix.js NEWDIR OLDDIR [OUTDIR]
//
// NEWDIR, OLDDIR: folders with basic5a-d.rom and basic5x_data.rom (the build, and the one it is
// compared with: an older build's build folder, unzipped somewhere). OUTDIR: where the scripts,
// screens and PNGs go (default build/test/matrix). The disc is made here: test/matrix/SPT1.BAS and
// SPT2.BAS (the sprite demo made to run 20 seconds by itself and print its loop count and the
// man's place: SPT1 on the CPC's screen, SPT2 with the ASIC) and examples/sprites' compiled sprites.
// (The loop count moves by 4 or so with what is on the disc and in what order - the 20 seconds
// include the loading - so the disc is always made the same way, and a build is only marked down
// when it is more than a tenth below the reference.)
// In tools/b5run.py's emulator: a CPC 6128 and a 6128 Plus with 128K, 576K, 1MB and 4MB.
// For each: the sign-on, s + Enter, CAT HELP, the memory map, CONTROL+2 and back, CONTROL+9 /
// a change / CONTROL + the slot's own number, and the sprite demo in slot 1 and slot 2 (loops in
// 20 seconds, the man moved with the right arrow held). A line a check; FAIL where it isn't right.
var fs = require('fs'), path = require('path'), cp = require('child_process');
var a = process.argv.slice(2);
if (a.length < 2) { console.log('node tools/b5matrix.js NEWDIR OLDDIR [OUTDIR]'); process.exit(1); }
var ROOT = path.join(__dirname, '..');
var NEW = path.resolve(a[0]), OLD = path.resolve(a[1]), OUT = path.resolve(a[2] || path.join(ROOT, 'build', 'test', 'matrix')), DISC = path.join(OUT, 'spt.dsk');
fs.mkdirSync(OUT, { recursive: true });
cp.execFileSync('node', [path.join(__dirname, 'mkdsk.js'), DISC,
	'SPT1.BAS=' + path.join(ROOT, 'test', 'matrix', 'SPT1.BAS') + '@ascii', 'SPT2.BAS=' + path.join(ROOT, 'test', 'matrix', 'SPT2.BAS') + '@ascii']
	.concat(['BALL', 'MAN', 'ROCK', 'TILE', 'LAMP'].map(function (n) { return n + '.SC0=' + path.join(ROOT, 'examples', 'sprites', n + '.SC0') + '@4000,0'; })), { stdio: 'ignore' });
var RUN = path.join(__dirname, 'b5run.py'), bad = 0, jobs = [], res = {};

function roms(d) { return '--rom=' + [0, 1, 2, 3].map(function (i) { return i + ':' + path.join(d, 'basic5' + 'abcd'[i] + '.rom'); }).join(',') + ',9:' + path.join(NEW, 'basic5x_data.rom'); }
function job(name, dir, model, ram, script) {
	jobs.push(function (done) {
		var tst = path.join(OUT, name + '.tst'), txt = path.join(OUT, name + '.txt');
		fs.writeFileSync(tst, script.join('\n') + '\n');
		cp.execFile('python3', [RUN, tst, txt, roms(dir), '--disc=' + DISC, '--ram=' + ram, '--model=' + model, '--png=' + path.join(OUT, name)],
			{ timeout: 600000 }, function () {
				res[name] = fs.existsSync(txt) ? fs.readFileSync(txt, 'latin1') : '';
				done();
			});
	});
}
function screens(t) { return t.split('---- screen ----').slice(1).map(function (s) { return s.split('\n').map(function (l) { return l.replace(/\s+$/, ''); }).filter(function (l) { return l; }); }); }
function check(what, ok, got) { if (!ok) bad++; console.log((ok ? 'ok   ' : 'FAIL ') + what + (got !== undefined ? '   [' + got + ']' : '')); }

var MODELS = ['6128', '6128+'], RAMS = [128, 576, 1088, 4160];
var SLOTS = { 128: 1, 576: 1, 1088: 2, 4160: 8 }, DATA = { 128: null, 576: 432, 1088: 368, 4160: 368 };
MODELS.forEach(function (m) {
	RAMS.forEach(function (r) {
		var id = (m == '6128' ? 'cpc' : 'plus') + '_' + r, k = SLOTS[r];
		// the sign-on, an error, the help, the map
		job(id + '_boot', NEW, m, r, ['wait 400', 'text2', 'type s|', 'wait 60', 'text2', 'type cls:cat help|', 'wait 250', 'text2', 'type cls:memory|', 'wait 100', 'text2']);
		if (r == 128) return;
		// two slots at least: over 512K they are there; with 512K MEMORY USING 2 makes them
		var pre = k > 1 ? [] : ['type memory using 2|', 'wait 100'];
		// CONTROL+2 and back; CONTROL+9, a change, CONTROL + own number
		job(id + '_keys', NEW, m, r, ['wait 400'].concat(pre, ['type a=1|', 'wait 30',
			'keydown 306 50', 'wait 20', 'keyup', 'wait 300', 'type cls:memory|', 'wait 100', 'text2',
			'type a=5|', 'wait 30', 'keydown 306 57', 'wait 20', 'keyup', 'wait 150', 'type a=6|', 'wait 30',
			'keydown 306 50', 'wait 20', 'keyup', 'wait 200', 'type cls:print "A IS";a|', 'wait 60', 'text2',
			'keydown 306 49', 'wait 20', 'keyup', 'wait 300', 'type cls:print "A IS";a|', 'wait 60', 'text2']));
		// the sprite demo: this build and the reference, slot 1 and slot 2, the right arrow held a while
		[['new', NEW, pre], ['old', OLD, r > 576 ? ['type memory using ' + k + '|', 'wait 100'] : pre]].forEach(function (b) {
			[1, 2].forEach(function (slot) {
				(m == '6128' ? [1] : [1, 2]).forEach(function (t) {
					job(id + '_spr' + t + '_s' + slot + '_' + b[0], b[1], m, r, ['wait 400'].concat(b[2],
						['type run"spt' + t + '"' + (slot == 2 ? ',2' : '') + '|', 'wait 2600', 'png mid', 'keydown 275', 'wait 400', 'keyup', 'wait 2200', 'text2']));
				});
			});
		});
	});
});

var running = 0, next = 0, PAR = 8;
function pump() {
	while (running < PAR && next < jobs.length) { running++; jobs[next++](function () { running--; pump(); }); }
	if (!running && next >= jobs.length) report();
}
function report() {
	MODELS.forEach(function (m) {
		RAMS.forEach(function (r) {
			var id = (m == '6128' ? 'cpc' : 'plus') + '_' + r, k = SLOTS[r], tag = (m == '6128' ? 'CPC 6128' : '6128 Plus') + ' ' + r + 'K: ';
			var s = screens(res[id + '_boot'] || '');
			var line = (s[0] || []).filter(function (l) { return /Memory slot/.test(l); })[0] || '';
			var want = 'Memory slot 1 of ' + k + ', ';
			check(tag + 'boots from the ROM slots with AMSDOS, sign-on', (s[0] || [])[0] && /^BASIC 5\.0 . Cyborg Unicorn Pty Ltd\.$/.test(s[0][0]) && line.indexOf(want) == 0 && (DATA[r] === null ? !/Data/.test(line) : line.indexOf(' and ' + DATA[r] + 'K Data') > 0), line);
			check(tag + 's + Enter', (s[1] || []).join('|').indexOf('s|Syntax error|Ready') >= 0);
			check(tag + 'CAT HELP', (s[2] || []).join(' ').indexOf('ABS AFTER') >= 0 && (s[2] || []).slice(-1)[0] == 'Ready');
			var map = (s[3] || []).filter(function (l) { return /^P/.test(l); })[0] || '';
			check(tag + 'MEMORY map', /^PPPP/.test(map), map.substr(0, 40));
			if (r == 128) return;
			var kk = k > 1 ? k : 2, t = screens(res[id + '_keys'] || '');
			var l2 = (t[0] || []).filter(function (l) { return /Memory slot/.test(l); })[0] || '';
			check(tag + 'CONTROL+2 swaps to slot 2', l2.indexOf('Memory slot 2 of ' + kk) == 0, l2.substr(0, 60));
			check(tag + 'CONTROL+9, a change, CONTROL+2 in slot 2: back to the save', (t[1] || []).join('|').indexOf('A IS 5') >= 0, (t[1] || []).slice(-2).join(' / '));
			check(tag + 'CONTROL+1 back to slot 1 as it was left', (t[2] || []).join('|').indexOf('A IS 1') >= 0, (t[2] || []).slice(-2).join(' / '));
			[1, 2].forEach(function (slot) {
				(m == '6128' ? [1] : [1, 2]).forEach(function (tt) {
					var g = function (b) { var x = /LOOPS\s+(\d+)\s+MAN\s+(\d+)\s+(\d+)/.exec(res[id + '_spr' + tt + '_s' + slot + '_' + b] || ''); return x ? [+x[1], +x[2], +x[3]] : null; };
					var n = g('new'), o = g('old'), w = tag + 'sprite demo (' + (tt == 1 ? 'CPC' : 'ASIC') + ' sprites) in slot ' + slot + ': ';
					check(w + 'runs, loops in 20 s against the reference', n && o && n[0] >= o[0] - Math.max(2, o[0] * 0.1), 'new ' + (n ? n[0] : '-') + ', 21:37 ' + (o ? o[0] : '-'));
					check(w + 'the man moves with the arrow key', n && n[1] > 80, n ? 'x ' + n[1] + ' (from 80)' : '-');
				});
			});
		});
	});
	console.log(bad ? bad + ' FAILED' : 'all passed');
	process.exit(bad ? 1 : 0);
}
pump();
