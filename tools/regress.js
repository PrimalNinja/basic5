// tools/regress.js - the regression tests: runs every test/tst/*.tst on a CPC 6128 in the
// Caprice32 core with a set of upper ROMs and compares what the screen showed and the RAM
// digests with test/expected (made from the stock BASIC 1.1 ROM).
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/regress.js --expect                    the expected results, from stock BASIC 1.1
//   node tools/regress.js NAME slot:rom.bin ...        run with those ROMs, compare, report
//   node tools/regress.js NAME slot:rom.bin ... -- TEST TEST    only those tests
//   node tools/regress.js --expect5 NAME slot:rom.bin ...  expected results of the BASIC5-only tests
//   [--model=6128+] [--png] [--noram: don't compare main RAM below the screen]
//   [--cart=FILE.cpr: a 6128 Plus with that cartridge and no ROM board (no slot:rom.bin needed;
//    the tests that put BASIC5 in other slots are left out): tools/mkcpr.js makes one]
//   [--alt=DIR: a test with DIR/NAME.txt is compared with that instead (where BASIC5 is meant to
//    differ from BASIC 1.1: see that folder's README.md)]
'use strict';
var fs = require('fs'), path = require('path'), cp = require('child_process');
var ROOT = path.join(__dirname, '..');
var T = path.join(ROOT, 'test');
var a = process.argv.slice(2), only = null, k = a.indexOf('--');
if (k >= 0) { only = a.slice(k + 1); a = a.slice(0, k); }
var expect = a[0] === '--expect';
var model = '6128', png = false, noram = false, alt = null, cart = null;
a = a.filter(function (x) {
	if (/^--cart=/.test(x)) { cart = path.resolve(x.slice(7)); model = '6128+'; return false; }
	if (/^--alt=/.test(x)) { alt = path.resolve(x.slice(6)); return false; }
	if (x === '--noram') { noram = true; return false; }
	if (/^--model=/.test(x)) { model = x.slice(8); return false; }
	if (x === '--png') { png = true; return false; }
	return true;
});
var name = expect ? 'stock' : a[0];
var roms = expect ? ['0:' + path.join(ROOT, 'build', 'stock.rom')] : a.slice(1);
if (expect && !fs.existsSync(path.join(ROOT, 'build', 'stock.rom'))) {
	console.log('build/stock.rom is missing: run node tools/build.js first'); process.exit(1);
}

// the test disc: every test/bas/*.bas as an ASCII file (CR LF line ends, &1A at the end); the
// BASIC5-only tests (#slots) get a disc with test/bas5/*.bas on it too
function makeDisc(disc, dirs) {
	fs.mkdirSync(path.dirname(disc), { recursive: true });
	var dargs = [disc];
	dirs.forEach(function (dir) {
		if (!fs.existsSync(path.join(T, dir))) return;
		fs.readdirSync(path.join(T, dir)).filter(function (f) { return /\.bas$/i.test(f); }).forEach(function (f) {
			var src = fs.readFileSync(path.join(T, dir, f), 'latin1').replace(/\r/g, '').replace(/\n+$/, '');
			var tmp = path.join(ROOT, 'build', 'test', f.toUpperCase());
			fs.writeFileSync(tmp, Buffer.from(src.split('\n').join('\r\n') + '\r\n\x1a', 'latin1'));
			dargs.push(f.replace(/\.bas$/i, '.BAS').toUpperCase() + '=' + tmp + '@ascii');
		});
		// other files (text for TYPE): as they are, with no header
		fs.readdirSync(path.join(T, dir)).filter(function (f) { return !/\.bas$/i.test(f); }).forEach(function (f) {
			dargs.push(f.toUpperCase() + '=' + path.join(T, dir, f) + '@ascii');
		});
	});
	cp.execFileSync('node', [path.join(__dirname, 'mkdsk.js')].concat(dargs), { stdio: 'ignore' });
}
var disc = path.join(ROOT, 'build', 'test', 'tests.dsk'), disc5 = path.join(ROOT, 'build', 'test', 'tests5.dsk');
makeDisc(disc, ['bas']);
makeDisc(disc5, ['bas', 'bas5']);
// the tests for a smaller machine (#ram) get test/bas128/*.bas instead of test/bas5's
var disc128 = path.join(ROOT, 'build', 'test', 'tests128.dsk');
makeDisc(disc128, ['bas', 'bas128']);

// a test with a "#slots N,N" line is for BASIC5 only: its ROMs go in those slots, and its expected
// result is test/expected5/NAME.txt (made by hand from a checked run: --expect5)
function slotsOf(t) {
	var m = /^#slots\s+([\d,]+)/m.exec(fs.readFileSync(path.join(T, 'tst', t + '.tst'), 'latin1'));
	return m ? m[1].split(',').map(Number) : null;
}
// "#absent HEX": banks not fitted (bit n: bank n), e.g. #absent E for a silicon disc's banks 4-7 only
function absentOf(t) {
	var m = /^#absent\s+([0-9A-Fa-f]+)/m.exec(fs.readFileSync(path.join(T, 'tst', t + '.tst'), 'latin1'));
	return m ? m[1] : null;
}
// "#ram N": the machine's RAM in K (64, 128, 192 or 576, the default), e.g. #ram 128 for a plain 6128
function ramOf(t) {
	var m = /^#ram\s+(\d+)/m.exec(fs.readFileSync(path.join(T, 'tst', t + '.tst'), 'latin1'));
	return m ? m[1] : null;
}
var expect5 = a[0] === '--expect5';
if (expect5) { name = a[1]; roms = a.slice(2); }
var tests = fs.readdirSync(path.join(T, 'tst')).filter(function (f) { return /\.tst$/.test(f); })
	.map(function (f) { return f.replace(/\.tst$/, ''); })
	.filter(function (t) { return !only || only.indexOf(t) >= 0; })
	.filter(function (t) { return expect ? !slotsOf(t) : expect5 ? !!slotsOf(t) : true; })
	.filter(function (t) { return !cart || !slotsOf(t) || slotsOf(t)[0] === 0; });   // (a cartridge: BASIC5 is the foreground program)
var outdir = path.join(T, 'out', name);
fs.mkdirSync(outdir, { recursive: true });
var expdir = path.join(T, 'expected');
fs.mkdirSync(expdir, { recursive: true });

// run them several at a time
var pending = tests.slice(), running = 0, results = {}, MAX = 6;
function next() {
	while (running < MAX && pending.length) {
		(function (t) {
			running++;
			var sl = slotsOf(t);
			var out = path.join(expect ? expdir : expect5 ? path.join(T, 'expected5') : outdir, t + '.txt');
			fs.mkdirSync(path.dirname(out), { recursive: true });
			var mydisc = path.join(ROOT, 'build', 'test', name + '_' + t + '.dsk');      // each test its own disc
			fs.copyFileSync(ramOf(t) ? disc128 : sl ? disc5 : disc, mydisc);
			var args = [path.join(__dirname, 'b5run.py'), path.join(T, 'tst', t + '.tst'), out, '--disc=' + mydisc, '--model=' + model];
			var rl = sl ? roms.map(function (r, i) { return (i < sl.length ? sl[i] : sl[sl.length - 1] + i - sl.length + 1) + ':' + r.split(':').slice(1).join(':'); }) : roms;   // (ROMs past those #slots names: the slots after)
			if (rl.length && !cart) args.push('--rom=' + rl.join(','));
			if (cart) args.push('--cart=' + cart);
			if (absentOf(t)) args.push('--absent=' + absentOf(t));
			if (ramOf(t)) args.push('--ram=' + ramOf(t));
			if (png) args.push('--png=' + path.join(outdir, t));
			cp.execFile('python3', args, { maxBuffer: 1 << 24 }, function (err, so, se) {
				running--;
				results[t] = err ? ('run failed: ' + (se || err.message).split('\n').slice(-3).join(' ')) : null;
				next();
			});
		})(pending.shift());
	}
	if (!running && !pending.length) report();
}
function report() {
	var bad = 0;
	tests.forEach(function (t) {
		if (results[t]) { console.log('FAIL ' + t + ': ' + results[t]); bad++; return; }
		if (expect || expect5) { console.log('expected ' + t); return; }
		var e = path.join(slotsOf(t) ? path.join(T, 'expected5') : expdir, t + '.txt'), o = path.join(outdir, t + '.txt');
		if (alt && fs.existsSync(path.join(alt, t + '.txt'))) e = path.join(alt, t + '.txt');
		if (!fs.existsSync(e)) { console.log('???? ' + t + ': no expected result'); bad++; return; }
		var E = fs.readFileSync(e, 'latin1').split('\n'), O = fs.readFileSync(o, 'latin1').split('\n');
		// --noram: main RAM's layout differs (BASIC5 phase 2 keeps the program in the second
		// 64K), so leave out the digests of main RAM below the screen
		if (noram) {
			var keep = function (l) { return !/^ram [0-9A-F]{4}-[0-9A-F]{4} /.test(l) || /^ram C000/.test(l); };
			E = E.filter(keep); O = O.filter(keep);
		}
		var diffs = [];
		for (var i = 0; i < Math.max(E.length, O.length); i++)
			if (E[i] !== O[i]) diffs.push('  line ' + (i + 1) + ':\n    want: ' + E[i] + '\n    got:  ' + O[i]);
		if (diffs.length) { bad++; console.log('FAIL ' + t + ' (' + diffs.length + ' lines differ)\n' + diffs.slice(0, 8).join('\n')); }
		else console.log('ok   ' + t);
	});
	console.log(expect || expect5 ? 'expected results made' : (bad ? bad + ' of ' + tests.length + ' failed' : 'all ' + tests.length + ' passed'));
	process.exit(bad ? 1 : 0);
}
next();
