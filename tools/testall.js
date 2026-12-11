// tools/testall.js - runs every test suite on the build that is in build/, and writes
// build/test/REPORT.txt: a line a suite, with the tool that produced it.
// It deletes NOTHING. Each suite writes its own files over the ones of the same name; any other
// file in build/test or test/out (another run's, or one put there by hand) is left as it is.
// build/test/MADE.txt lists every file this run wrote, for tools/dropcheck.js: that is how a
// file from this drop's test run is told from one that was already there.
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/testall.js [--unidos=UNIDOS.ROM] [--old=DIR] [--quick]
//
//   --unidos=FILE  a UniDOS ROM (env UNIDOS the same): the suites' UniDOS and Pi parts need it (it is
//                  not in this project); without it those parts are left out and the report says so
//   --old=DIR      an older build's build folder: tools/b5matrix.js compares this build with it
//                  (the grid of machines); left out, the matrix is not run and the report says so
//   --quick        only the main regression
//   The Pi's parts (ztest, and TPI / MPI) need Cyborg Pi beside this project (../cyborg-pi).
//
// The suites:
//   regress v5     tools/regress.js: 38 tests, BASIC5 in ROMs 0-3, the Amstrad firmware
//   regress lr     the same on the new lower ROM (B5LOWER=lowrom/build/lowrom.rom)
//   regress lr11   BASIC 1.1 on the new lower ROM (lowrom/docs/LOWROM.md's 16 tests)
//   xtest          tools/xtest.js: the extension ROMs, the tables, CAT HELP in three languages
//   sprcomp        tools/sprcomptest.js: SPRCOMP run in the emulator - what it compiles against
//                  tools/sprcomp.js's files, that it starts with every ROM fitted, that it ends below &A000
//   m3test         tools/m3test.js: MODE 3 - its screens against MODE 2's on both firmwares, that
//                  BASIC5 starts in it, and its speed (build/test/mode3/speed.txt)
//   timetest       tools/timetest.js: the clocks and MF2:
//   sndtest        tools/sndtest.js: SOUND USING and BASIC5X.MUSIC
//   ztest          tools/ztest.js: the ZOSCII commands
//   matrix         tools/b5matrix.js: 6128 and 6128 Plus at 128K, 576K, 1MB and 4MB
//   bastime        tools/bastime.js: the statement timings, BASIC5 against BASIC 1.1 (a record:
//                  build/test/bastime.txt and its work files; nothing is compared)
'use strict';
var fs = require('fs'), path = require('path'), cp = require('child_process');
var ROOT = path.join(__dirname, '..'), B = path.join(ROOT, 'build'), T = path.join(__dirname);
var unidos = process.env.UNIDOS || '', old = '', quick = false;
process.argv.slice(2).forEach(function (a) {
	if (/^--unidos=/.test(a)) unidos = path.resolve(a.slice(9)); else if (/^--old=/.test(a)) old = path.resolve(a.slice(6)); else if (a == '--quick') quick = true;
});
var ROMS = ['0:build/basic5a.rom', '1:build/basic5b.rom', '2:build/basic5c.rom', '3:build/basic5d.rom'];
var LR = path.join(ROOT, 'lowrom', 'build', 'lowrom.rom');
var stamp = fs.existsSync(path.join(B, 'BUILD.txt')) ? fs.readFileSync(path.join(B, 'BUILD.txt'), 'latin1').split('\n')[0] : 'no build/BUILD.txt: run tools/buildall.js first';
var rep = ['BASIC5 test report', stamp, ''], bad = 0;

var began = Date.now();
fs.mkdirSync(path.join(B, 'test'), { recursive: true });

function run(name, tool, args, env, record) {
	process.stdout.write(name + ' ... ');
	var r = cp.spawnSync('node', [path.join(T, tool)].concat(args), { cwd: ROOT, encoding: 'latin1', env: Object.assign({}, process.env, env || {}), maxBuffer: 1 << 26, timeout: 3600000 });
	var out = (r.stdout || '') + (r.stderr || ''), lines = out.trim().split('\n');
	var fails = lines.filter(function (l) { return /^FAIL|^\?\?\?\?|^BAD|failed/.test(l); });
	var last = lines[lines.length - 1] || '(nothing printed)';
	fs.mkdirSync(path.join(B, 'test'), { recursive: true });
	fs.writeFileSync(path.join(B, 'test', 'log_' + name.replace(/\W+/g, '_') + '.txt'), out);
	console.log(last);
	rep.push(name.padEnd(14) + (record ? 'RECORD ONLY, not counted (' + record + '): ' : '') + last + '   (node tools/' + tool + ' ' + args.join(' ') + (env ? '; ' + Object.keys(env).map(function (k) { return k + '=' + path.relative(ROOT, env[k]); }).join(' ') : '') + ')');
	fails.filter(function (l) { return /^FAIL|^\?\?\?\?|^BAD/.test(l); }).forEach(function (l) { rep.push('    ' + l); });
	return { fails: fails.length, out: out, status: r.status };
}
function left(name, why) { console.log(name + ' ... not run: ' + why); rep.push(name.padEnd(14) + 'NOT RUN: ' + why); }

var r = run('regress v5', 'regress.js', ['v5'].concat(ROMS, ['9:build/basic5x_data.rom', '--noram', '--alt=test/expected-v5']));
if (r.fails) bad++;
if (!quick) {
	// on the new lower ROM: lowrom/docs/LOWROM.md says which differ (ESCAPE; SLOTKEY5 with BASIC5), so these two are a record, not a pass / fail
	var LRNOTE = 'the new lower ROM is not finished; lowrom/docs/LOWROM.md lists ESCAPE and SLOTKEY5 as differing';
	run('regress lr', 'regress.js', ['lr'].concat(ROMS, ['9:build/basic5x_data.rom', '--noram', '--alt=test/expected-v5']), { B5LOWER: LR }, LRNOTE);
	run('regress lr11', 'regress.js', ['lr11', '0:src/orig/Amstrad CPC 6128 BASIC (1986).rom', '--noram', '--',
		'ARRAYS', 'EDITOR', 'ESCAPE', 'EVENTS', 'FILES', 'FLOW', 'FORSKIP', 'GFX', 'MATHS', 'MEMORY', 'ONERROR', 'REMBAR', 'STRINGS', 'TEXT', 'TOKENS', 'TYPED'], { B5LOWER: LR }, LRNOTE);
	var u = unidos && fs.existsSync(unidos) ? [unidos] : [];
	if (!u.length) rep.push('(no UniDOS ROM given: the UniDOS and Pi parts of xtest, timetest and sndtest are left out)');
	if (run('xtest', 'xtest.js', u).status) bad++;
	if (run('sprcomp', 'sprcomptest.js', u).status) bad++;
	if (run('m3test', 'm3test.js', []).status) bad++;
	if (run('timetest', 'timetest.js', u).status) bad++;
	if (run('sndtest', 'sndtest.js', u).status) bad++;
	if (u.length && fs.existsSync(path.join(ROOT, '..', 'cyborg-pi'))) { if (run('ztest', 'ztest.js', [], { UNIDOS: unidos }).status) bad++; }
	else left('ztest', 'it needs a UniDOS ROM (--unidos=) and Cyborg Pi beside this project (../cyborg-pi)');
	if (old) { r = run('matrix', 'b5matrix.js', [B, old]); if (r.fails || r.status) bad++; }
	else left('matrix', 'no older build named (--old=DIR)');
	run('bastime', 'bastime.js', ['build/test/bastime.txt'], null, 'the statement timings: a table, nothing is compared');
}
rep.push('', bad ? bad + ' counted suite(s) with failures' : 'no counted suite failed');
fs.writeFileSync(path.join(B, 'test', 'REPORT.txt'), rep.join('\n') + '\n');
// build/test/MADE.txt: every file under build/test and test/out that this run wrote
function walk(dir, rel, out) {
	if (!fs.existsSync(dir)) return out;
	fs.readdirSync(dir).sort().forEach(function (f) {
		var p = path.join(dir, f), r = rel + '/' + f, s = fs.statSync(p);
		if (s.isDirectory()) walk(p, r, out); else if (s.mtimeMs >= began - 2000) out.push(r);
	});
	return out;
}
var mine = walk(path.join(B, 'test'), 'build/test', []).concat(walk(path.join(ROOT, 'test', 'out'), 'test/out', []));
if (mine.indexOf('build/test/MADE.txt') < 0) mine.push('build/test/MADE.txt');
fs.writeFileSync(path.join(B, 'test', 'MADE.txt'), stamp + '\nEvery file under build/test and test/out written by this test run (node tools/testall.js), ' + mine.length + ' files:\n' + mine.sort().join('\n') + '\n');
console.log(rep[rep.length - 1] + '; build/test/REPORT.txt and MADE.txt written (' + mine.length + ' files made by this run)');
process.exit(bad ? 1 : 0);
