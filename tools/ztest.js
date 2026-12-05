// tools/ztest.js - the ZOSCII commands' tests (ROM D: docs/ZOSCII.md): the programs in test/zoscii run
// on emulated CPC 6128s (tools/b5run.py) with BASIC5's four ROMs, UniDOS, cyborgpi, a Pi each (Cyborg
// Pi's cosd, a store of its own) and an M4 each (b5run's --m4), and what the screens show and what the
// Pis' stores hold is checked. Two machines are 127.0.0.1 and 127.0.0.2; the queue test's server is
// tools/mqstub.js at 127.0.0.3:8080.
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/ztest.js [TEST ...]          (KEYS REFUSE FLOW FIRST QUEUE; all of them if none is named)
//   env CYBORGPI: the Cyborg Pi folder (default ../cyborg-pi beside this project)
//       UNIDOS: unidos.rom (it isn't in either project: default unidos.rom beside this project)
'use strict';
var fs = require('fs'), path = require('path'), cp = require('child_process'), os = require('os');
var ROOT = path.join(__dirname, '..'), T = path.join(ROOT, 'test', 'zoscii'), B = path.join(ROOT, 'build');
var PI = process.env.CYBORGPI || path.join(ROOT, '..', 'cyborg-pi');
var UNIDOS = process.env.UNIDOS || path.join(ROOT, '..', 'unidos.rom');
var OUT = path.join(ROOT, 'build', 'test', 'zoscii');
var intFail = 0, intRun = 0;
function check(strWhat, bln) { intRun++; if (!bln) { intFail++; } console.log((bln ? 'ok   ' : 'FAIL ') + strWhat); }
[PI + '/cosd.js', UNIDOS, PI + '/clients/unidos/build/cyborgpi.rom', B + '/basic5d.rom'].forEach(function(f) { if (!fs.existsSync(f)) { console.log(f + ' is missing'); process.exit(1); } });
fs.mkdirSync(OUT, { recursive: true });
var ROMS = ['a', 'b', 'c', 'd'].map(function(r, i) { return i + ':' + path.join(B, 'basic5' + r + '.rom'); }).join(',') +
	',5:' + path.join(PI, 'clients', 'unidos', 'build', 'cyborgpi.rom') + ',6:' + UNIDOS;

// a machine: NAME.BAS on a disc as T.BAS, NAME.tst run; -> a promise of { text: the screens, store: its Pi's store folder }
function machine(strName, strAddr)
{
	var dir = path.join(OUT, strName), tmp = path.join(dir, 'tmp');
	fs.rmSync(dir, { recursive: true, force: true }); fs.mkdirSync(tmp, { recursive: true });
	fs.writeFileSync(path.join(dir, 'T.BAS'), fs.readFileSync(path.join(T, strName + '.BAS'), 'latin1').replace(/\r?\n/g, '\r\n'), 'latin1');
	cp.execFileSync('node', [path.join(__dirname, 'mkdsk.js'), path.join(dir, 't.dsk'), 'T.BAS@ascii'], { cwd: dir });
	return new Promise(function(resolve)
	{
		var env = Object.assign({}, process.env, { TMPDIR: tmp, B5SYM: path.join(B, 'v5.sym') });
		cp.execFile('python3', [path.join(__dirname, 'b5run.py'), path.join(T, strName + '.tst'), path.join(dir, 'out.txt'), '--rom=' + ROMS,
			'--disc=' + path.join(dir, 't.dsk'), '--cosd=' + PI, '--m4=' + strAddr], { env: env }, function()
		{
			var s = fs.readdirSync(tmp).filter(function(x) { return /^b5cosd/.test(x); })[0];
			resolve({ text: fs.existsSync(path.join(dir, 'out.txt')) ? fs.readFileSync(path.join(dir, 'out.txt'), 'latin1') : '', store: s ? path.join(tmp, s, 'STREAMER') : '' });
		});
	});
}
function file(m, strTag) { var f = path.join(m.store, strTag); return fs.existsSync(f) ? fs.readFileSync(f) : Buffer.alloc(0); }
function pattern(n, fn) { var b = Buffer.alloc(n), i; for (i = 1; i <= n; i++) { b[i - 1] = fn(i) & 255; } return b; }

var TESTS = {
	KEYS: function()
	{
		return machine('KEYS', '127.0.0.1').then(function(m)
		{
			check('KEY LIST shows the keys', /BIG\.KEY 3072\s+SMALL\.KEY 256/.test(m.text));
			check('KEY CHAIN "HtT" then KEY RESTORE: the message is back', /restored: Meet at noon by the old bridge\./.test(m.text) && file(m, 'BACK.TXT').equals(file(m, 'MSG.TXT')) && file(m, 'MSG.TXT').length === 33);
			check('the encoded file is not the message', file(m, 'MSG.ZSC').length > 300 && file(m, 'MSG.ZSC').indexOf('Meet') < 0);
			check('KEY RESTORE with the wrong key: error 38', /error 38 at 90/.test(m.text));
			check('KEY LOAD, KEY DELETE, KEY SAVE: the key is back on the Pi, the same', file(m, 'KEYS/BIG.KEY').equals(pattern(3072, function(i) { return i * 7 + 3; })));
			check('KEY DELETE took it off the list in between', /error 38 at 90\s+SMALL\.KEY 256\s+BIG\.KEY 3072\s+SMALL\.KEY 256/.test(m.text));
			check('KEY DELETE of a key that is not there: error 38', /error 38 at 150/.test(m.text));
			check('a missing key named in KEY CHAIN: the Pi says which', /No key c/.test(m.text));
		});
	},
	REFUSE: function()
	{
		return machine('REFUSE', '127.0.0.1').then(function(m)
		{
			check('bad addresses, a queue for KEY, no swap key: error 38 each', /error 38 in 20\s+error 38 in 30\s+error 38 in 40\s+error 38 in 50\s+error 38 in 60\s+error 38 in 70/.test(m.text));
			check('a file that is not there is said before any call is made', /error 32 in 80/.test(m.text));
			check('KEY n,"text", KEY DEF and DATA / READ are as they were', /FIN\s+12 read me/.test(m.text));
			check('Escape stops DATA READ and KEY SWAP while they wait', (m.text.match(/Break/g) || []).length >= 2);
			check('with OPENOUT\'s file open the commands refuse', /File already open/.test(m.text));
		});
	},
	FLOW: function()
	{
		return Promise.all([machine('FLOWA', '127.0.0.1'), machine('FLOWB', '127.0.0.2')]).then(function(r)
		{
			var a = r[0], b = r[1], hex = /([0-9A-F]{32} [0-9A-F]{32})/.exec(a.text);
			check('KEY SWAP: the same 256-byte key at both ends', file(a, 'KEYS/BARNEY.DH').length === 256 && file(a, 'KEYS/BARNEY.DH').equals(file(b, 'KEYS/FRED.DH')));
			check('KEY SWAP: both show the same 32 + 32 hex digits', !!hex && b.text.indexOf(hex[1]) >= 0);
			check('KEY WRITE / KEY READ: the key arrives, the same', file(b, 'KEYS/GOT.KEY').length === 3000 && file(b, 'KEYS/GOT.KEY').equals(file(a, 'KEYS/BIG.KEY')));
			check('what KEY WRITE sent is not the key', file(a, 'TMP/KEY.OUT').length > 3000 && file(a, 'TMP/KEY.OUT').indexOf(file(a, 'KEYS/BIG.KEY').slice(0, 16)) < 0);
			check('KEY CHAIN, DATA WRITE, DATA READ, KEY RESTORE: the message at the other end', /message: Meet at noon by the old bridge\./.test(b.text) && file(b, 'IN.ZSC').equals(file(a, 'MSG.ZSC')));
		});
	},
	FIRST: function()
	{
		return Promise.all([machine('FIRSTA', '127.0.0.1'), machine('FIRSTB', '127.0.0.2')]).then(function(r)
		{
			var a = r[0], b = r[1];
			check('DATA WRITE given first waits for DATA READ: 8000 bytes, the same', /ONE SENT/.test(a.text) && file(b, 'G.BIN').equals(pattern(8000, function(i) { return (i % 256) * 11 + 5; })));
			check('DATA READ naming another address hangs up on the caller', /error 38 in 40/.test(a.text) && file(b, 'H.BIN').length === 0);
			check('KEY READ with no swap key for the address says so', /No swap key for 127\.0\.0\.1/.test(b.text));
		});
	},
	QUEUE: function()
	{
		var dir = path.join(OUT, 'mq');
		fs.rmSync(dir, { recursive: true, force: true });
		var srv = cp.spawn('node', [path.join(__dirname, 'mqstub.js'), dir, '8080', '127.0.0.3'], { stdio: 'ignore' });
		return new Promise(function(res) { setTimeout(res, 800); }).then(function() { return machine('QUEUE', '127.0.0.1'); }).then(function(m)
		{
			srv.kill();
			var q = path.join(dir, 'QUEUE-ONE-1234'), names = fs.existsSync(q) ? fs.readdirSync(q).sort() : [];
			check('DATA WRITE with a queue: two messages published, as they are', names.length === 2 && fs.readFileSync(path.join(q, names[0])).equals(pattern(3000, function(i) { return i * 7 + 3; })) && fs.readFileSync(path.join(q, names[1])).toString() === 'second message');
			check('DATA READ with a queue: the first, then the second', file(m, 'G1.BIN').equals(pattern(3000, function(i) { return i * 7 + 3; })) && file(m, 'G2.BIN').toString() === 'second message');
			check('a third DATA READ: nothing new (error 38), no file made', /error 38 in 90/.test(m.text) && /Nothing new in the queue/.test(m.text) && file(m, 'G3.BIN').length === 0);
			check('a queue name the server refuses, a server that is not there: error 38', /error 38 in 100\s+error 38 in 110/.test(m.text));
		});
	}
};
var arrWant = process.argv.slice(2).map(function(x) { return x.toUpperCase(); });
if (!arrWant.length) { arrWant = Object.keys(TESTS); }
arrWant.reduce(function(p, n) { return p.then(function() { if (!TESTS[n]) { console.log('no test ' + n); intFail++; return null; } console.log('-- ' + n); return TESTS[n](); }); }, Promise.resolve()).then(function()
{
	console.log(intRun + ' checks, ' + intFail + ' failed');
	process.exit(intFail ? 1 : 0);
});
