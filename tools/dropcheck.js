// tools/dropcheck.js - checks a drop before it is zipped. Stops (exit 1) on any of:
//   - a file build/BUILD.txt lists that is missing, changed since, or older than that build;
//   - a built-looking file (rom, dsk, cpr, bin, sym, lst, compiled sprite, tune ...) that the
//     builder did not make and that is not a named source file;
//   - a file build/test/MADE.txt lists (this drop's test run wrote it) that is missing or older
//     than the build;
//   - with --prev: ANY file that was in the previous drop and is not in this one (tools/, the
//     tests' files and their work files included);
//   - a built ROM or BIN with no .sym beside it (the table SYMOF below says which .sym is whose);
//   - SPRCOMP ending above &9FFF (ntc_bss + ntc_bss_size in sprcomp/SPRCOMP.sym): a BUILD ALERT - it would
//     not start on a machine whose ROMs' RAM reaches down to &A000;
//   - a tool in tools/ with no entry in tools/README.md.
// It reports (without stopping) every file under build/test and test/out that this drop's test
// run did not write: those are left exactly as they are, for a person to decide about.
// It deletes nothing.
// Writes build/FILES.txt: this drop's file list, for the next drop's --prev.
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/dropcheck.js [--prev=DIR | --prev=FILES.txt]
//     --prev: the previous drop, unzipped (its basic5 folder), or its build/FILES.txt
'use strict';
var fs = require('fs'), path = require('path'), crypto = require('crypto');
var ROOT = path.join(__dirname, '..'), prev = null, stop = 0, notes = 0;
process.argv.slice(2).forEach(function (a) { if (/^--prev=/.test(a)) prev = path.resolve(a.slice(7)); });
function bad(m) { stop++; console.log('STOP  ' + m); }
function note(m) { notes++; console.log('note  ' + m); }
function walk(dir, out, rel) {
	fs.readdirSync(dir).sort().forEach(function (f) {
		var p = path.join(dir, f), r = rel ? rel + '/' + f : f;
		if (r == '_resources' || f == '__pycache__' || f == '.git') return;
		if (fs.statSync(p).isDirectory()) walk(p, out, r); else out.push(r);
	});
	return out;
}
var files = walk(ROOT, [], '');

// 1 what the builder made
var bt = path.join(ROOT, 'build', 'BUILD.txt'), made = {}, started = 0, stamp = '';
if (!fs.existsSync(bt)) bad('build/BUILD.txt is not there: run node tools/buildall.js');
else {
	var L = fs.readFileSync(bt, 'latin1').split('\n');
	stamp = (/build (\d{8}-\d{4})/.exec(L[0]) || [])[1];
	L.forEach(function (l) {
		var m = /^started: (.+)$/.exec(l); if (m) started = Date.parse(m[1]);
		m = /^\s*(\d+)  ([0-9a-f]{32})  (.+?)   \((.+)\)$/.exec(l); if (m) made[m[3]] = { size: +m[1], md5: m[2], tool: m[4] };
	});
	Object.keys(made).forEach(function (f) {
		var p = path.join(ROOT, f);
		if (!fs.existsSync(p)) return bad(f + ': listed in build/BUILD.txt, not in the drop (builder: ' + made[f].tool + ')');
		if (crypto.createHash('md5').update(fs.readFileSync(p)).digest('hex') != made[f].md5) bad(f + ': not the file build ' + stamp + ' made (changed since)');
		else if (fs.statSync(p).mtimeMs < started - 2000) bad(f + ': dated before build ' + stamp);
	});
	console.log('build ' + stamp + ': ' + Object.keys(made).length + ' built files checked against build/BUILD.txt');
}

// 2 built-looking files nobody made
var SOURCE = {                        // binary files that are source, or come from somewhere named
	'src/orig/Amstrad CPC 6128 BASIC (1986).rom': 'the BASIC 1.1 ROM the phase 1 source is checked against',
	'test/sprites/BALL.SPR': 'a Pi sprite file (Cyborg Pi\'s tools make it)', 'test/sprites/MAN.SPR': 'a Pi sprite file (Cyborg Pi\'s tools make it)',
	'tools/cap32/cap32_libretro.so': 'tools/cap32/build.sh', 'tools/1984/1984': 'tools/1984/build.sh',
	'speech/src/gen/v3data.bin': 'the voice\'s tables (Cyborg Speech\'s builder makes it: its cpc/build/gen/v3data.bin)',      // <--- NEW
	'build/BUILD.txt': 'tools/buildall.js', 'build/FILES.txt': 'tools/dropcheck.js'
};
var BUILT = /\.(rom|dsk|cpr|bin|sym|lst|sna|cdt|sc[012]|spr|b5m|b5s|mid|wav|vdu|csp|cpc|v38|v99|zxn|pi|so|exe|o)$/i;
// each built program and the .sym that holds its labels (the cartridge is the ROMs put together by tools/mkcpr.js: it has none of its own)
var SYMOF = {
	'build/basic5a.rom': 'build/v5.sym', 'build/basic5b.rom': 'build/v5.sym', 'build/basic5c.rom': 'build/v5.sym', 'build/basic5d.rom': 'build/v5.sym',
	'build/basic5x_zoscii.rom': 'build/v5.sym'
};
function isRun(f) { return /^build\/test\//.test(f) || /^test\/out\//.test(f); }
files.forEach(function (f) {
	if (isRun(f) || made[f] || SOURCE[f]) return;
	if (/^build\//.test(f)) return bad(f + ': under build/ and not made by the builder');
	if (BUILT.test(f)) bad(f + ': a built file the builder did not make');
});

// 3 the tests' files: the ones this drop's test run wrote (build/test/MADE.txt), and the rest
var mt = path.join(ROOT, 'build', 'test', 'MADE.txt'), mine = {}, runN = 0, others = {}, otherN = 0;
if (!fs.existsSync(path.join(ROOT, 'build', 'test', 'REPORT.txt'))) bad('build/test/REPORT.txt is not there: run node tools/testall.js');
if (!fs.existsSync(mt)) bad('build/test/MADE.txt is not there: run node tools/testall.js');
else {
	var ML = fs.readFileSync(mt, 'latin1').split('\n');
	if (stamp && ML[0].indexOf(stamp) < 0) bad('build/test/MADE.txt is of another build (' + ML[0] + '): run node tools/testall.js');
	ML.slice(2).filter(function (l) { return l; }).forEach(function (f) {
		mine[f] = 1; runN++;
		var p = path.join(ROOT, f);
		if (!fs.existsSync(p)) return bad(f + ': written by this drop\'s test run (build/test/MADE.txt), not in the drop');
		if (started && fs.statSync(p).mtimeMs < started - 2000) bad(f + ': a test file older than build ' + stamp + ' (run node tools/testall.js)');
	});
}
console.log(runN + ' test run files checked against build/test/MADE.txt');
files.filter(isRun).forEach(function (f) {
	if (mine[f]) return;
	otherN++;
	var m = /^test\/out\/([^\/]+)\//.exec(f), k = m ? 'test/out/' + m[1] : /^build\/test\/[^\/]+\//.test(f) ? f.split('/').slice(0, 3).join('/') : 'build/test (' + (/^build\/test\/([A-Za-z0-9]+)_[^\/]*\.dsk$/.exec(f) || [0, path.basename(f)])[1] + ')';
	others[k] = (others[k] || 0) + 1;
});
Object.keys(others).sort().forEach(function (k) { note(k + ': ' + others[k] + ' file(s) not written by this drop\'s test run (left as they are)'); });

// 4 nothing lost since the previous drop: every file, the tests' and their work files too
if (prev) {
	var was = fs.statSync(prev).isDirectory() ? walk(prev, [], '') : fs.readFileSync(prev, 'latin1').split('\n').filter(function (l) { return l; });
	var now = {}; files.forEach(function (f) { now[f] = 1; });
	var lost = was.filter(function (f) { return !now[f] && f != 'build/FILES.txt'; });   // (FILES.txt is this check's own: written below)
	lost.forEach(function (f) { bad(f + ': in the previous drop, missing from this one'); });
	var wasSet = {}; was.forEach(function (f) { wasSet[f] = 1; });
	var added = files.filter(function (f) { return !wasSet[f]; });
	console.log('previous drop: ' + was.length + ' files, ' + lost.length + ' missing here (' + was.filter(function (f) { return /^tools\//.test(f); }).length + ' of them tools, all looked for); ' + added.length + ' new here');
	added.forEach(function (f) { console.log('new   ' + f); });
} else bad('no previous drop named (--prev=DIR or --prev=FILES.txt): the completeness check cannot be made');

// 4b every built ROM and BIN has its .sym
Object.keys(made).filter(function (f) { return /\.(rom|bin)$/i.test(f); }).forEach(function (f) {
	var sym = SYMOF[f] || f.replace(/\.[^.\/]+$/, '.sym');
	if (!made[sym]) bad(f + ': no ' + sym + ' made by the builder beside it');
});

// 4c BUILD ALERT: a program that has to run under the ROMs' RAM must end at or below &9FFF
(function () {
	var f = path.join(ROOT, 'sprcomp', 'SPRCOMP.sym');
	if (!fs.existsSync(f)) return;      // (said above: a built file that is missing)
	var s = fs.readFileSync(f, 'latin1');
	function v(n) { var x = new RegExp('^' + n + ':\\s+EQU\\s+0x([0-9A-Fa-f]+)', 'm').exec(s); return x ? parseInt(x[1], 16) : -1; }
	if (v('ntc_bss') < 0 || v('ntc_bss_size') < 0) return bad('BUILD ALERT: sprcomp/SPRCOMP.sym does not say where SPRCOMP ends (ntc_bss, ntc_bss_size): the &A000 check cannot be made');
	var top = Math.max(v('ntc_end'), v('ntc_bss') + v('ntc_bss_size')) - 1;
	if (top >= 0xA000) bad('BUILD ALERT: SPRCOMP ends at &' + top.toString(16).toUpperCase() + ', above &9FFF: it will not start on a machine whose ROMs\' RAM reaches down to &A000');
	else console.log('SPRCOMP ends at &' + top.toString(16).toUpperCase() + ' (' + (0x9FFF - top) + ' bytes below &A000)');
})();

// 5 every tool has its README entry
var readme = fs.existsSync(path.join(ROOT, 'tools', 'README.md')) ? fs.readFileSync(path.join(ROOT, 'tools', 'README.md'), 'latin1') : '';
files.filter(function (f) { return /^tools\/[^\/]+$/.test(f) && f != 'tools/README.md'; }).forEach(function (f) {
	if (readme.indexOf('`' + path.basename(f) + '`') < 0) bad(f + ': no entry in tools/README.md');
});
['tools/cap32/README.md', 'tools/1984/README.md', 'tools/fwprobe/README.md'].forEach(function (f) { if (!fs.existsSync(path.join(ROOT, f))) bad(f + ' is not there'); });

fs.writeFileSync(path.join(ROOT, 'build', 'FILES.txt'), files.concat(files.indexOf('build/FILES.txt') < 0 ? ['build/FILES.txt'] : []).sort().join('\n') + '\n');
console.log(stop ? stop + ' problem(s): the drop is not to be zipped' : 'the drop is complete' + (notes ? ' (' + notes + ' note(s) above)' : ''));
process.exit(stop ? 1 : 0);
