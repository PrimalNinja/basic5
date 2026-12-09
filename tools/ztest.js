// tools/ztest.js - the ZOSCII commands' tests (ROM D: docs/ZOSCII.md): the programs in test/zoscii run
// on emulated CPC 6128s (tools/b5run.py) with BASIC5's four ROMs, UniDOS, cyborgpi, a Pi each (Cyborg
// Pi's cosd, a store of its own) and an M4 each (b5run's --m4), and what the screens show and what the
// Pis' stores hold is checked. Two machines are 127.0.0.1 and 127.0.0.2; the queue test's server is
// tools/mqstub.js at 127.0.0.3:8080.
// The PI... tests run the same programs with DATA READ USING 1 in front and no M4: the Pi carries
// what is sent (its net service: cosd --net=the machine's address). The MIX... tests have one
// machine on its Pi and the other on its M4. NETOFF: a Pi with no --net. PIDISC: files on the disc.
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/ztest.js [TEST ...]          (KEYS REFUSE FLOW FIRST QUEUE NETOFF PIREFUSE PIFLOW PIFIRST PIQUEUE
//                                            PIDISC MIXFLOW MIXFIRST; all of them if none is named)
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
	',5:' + path.join(PI, 'clients', 'unidos', 'build', 'cyborgpi.rom') + ',6:' + UNIDOS +
	',20:' + path.join(B, 'basic5x_zoscii.rom') + ',21:' + path.join(B, 'basic5x_data.rom');      // (KEY's and DATA's words; the errors' words)

// a machine: NAME.BAS on a disc as T.BAS, NAME.tst run; -> a promise of { text: the screens, store: its Pi's store folder }
// objO: { as: the folder's name in build/test/zoscii (NAME if not given), pi: true - DATA READ USING 1 in front of the
// program, no M4, the Pi's net service on at strAddr -, nonet: true - no M4 and the Pi's net service off }
function machine(strName, strAddr, objO)
{
	objO = objO || {};
	var dir = path.join(OUT, objO.as || strName), pi = path.join(dir, 'pi');          // (pi: this machine's Pi's store, always under the same name)
	fs.rmSync(dir, { recursive: true, force: true }); fs.mkdirSync(dir, { recursive: true });
	fs.writeFileSync(path.join(dir, 'T.BAS'), ((objO.pi ? '1 DATA READ USING 1\n' : '') + fs.readFileSync(path.join(T, strName + '.BAS'), 'latin1')).replace(/\r?\n/g, '\r\n'), 'latin1');
	cp.execFileSync('node', [path.join(__dirname, 'mkdsk.js'), path.join(dir, 't.dsk'), 'T.BAS@ascii'], { cwd: dir });
	return new Promise(function(resolve)
	{
		var env = Object.assign({}, process.env, { B5COSDSTORE: pi, B5SYM: path.join(B, 'v5.sym'), B5COSDARGS: objO.pi ? '--net=' + strAddr : '' });
		cp.execFile('python3', [path.join(__dirname, 'b5run.py'), path.join(T, strName + '.tst'), path.join(dir, 'out.txt'), '--rom=' + ROMS,
			'--disc=' + path.join(dir, 't.dsk'), '--cosd=' + PI].concat(objO.pi || objO.nonet ? [] : ['--m4=' + strAddr]), { env: env }, function()
		{
			resolve({ text: fs.existsSync(path.join(dir, 'out.txt')) ? fs.readFileSync(path.join(dir, 'out.txt'), 'latin1') : '', store: fs.existsSync(pi) ? path.join(pi, 'STREAMER') : '' });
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
	REFUSE: function(objA)
	{
		return machine('REFUSE', '127.0.0.1', objA).then(function(m)
		{
			check('bad addresses, a queue for KEY, no swap key: error 38 each', /error 38 in 20\s+error 38 in 30\s+error 38 in 40\s+error 38 in 50\s+error 38 in 60\s+error 38 in 70/.test(m.text));
			check('a file that is not there is said before any call is made', /error 32 in 80/.test(m.text));
			check('KEY n,"text", KEY DEF and DATA / READ are as they were', /FIN\s+12 read me/.test(m.text));
			check('Escape stops DATA READ and KEY SWAP while they wait', (m.text.match(/Break/g) || []).length >= 2);
			check('with OPENOUT\'s file open the commands refuse', /File already open/.test(m.text));
		});
	},
	FLOW: function(objA, objB)
	{
		return Promise.all([machine('FLOWA', '127.0.0.1', objA), machine('FLOWB', '127.0.0.2', objB)]).then(function(r)
		{
			var a = r[0], b = r[1], hex = /([0-9A-F]{32} [0-9A-F]{32})/.exec(a.text);
			check('KEY SWAP: the same 256-byte key at both ends', file(a, 'KEYS/BARNEY.DH').length === 256 && file(a, 'KEYS/BARNEY.DH').equals(file(b, 'KEYS/FRED.DH')));
			check('KEY SWAP: both show the same 32 + 32 hex digits', !!hex && b.text.indexOf(hex[1]) >= 0);
			check('KEY WRITE / KEY READ: the key arrives, the same', file(b, 'KEYS/GOT.KEY').length === 3000 && file(b, 'KEYS/GOT.KEY').equals(file(a, 'KEYS/BIG.KEY')));
			check('what KEY WRITE sent is not the key', file(a, 'TMP/KEY.OUT').length > 3000 && file(a, 'TMP/KEY.OUT').indexOf(file(a, 'KEYS/BIG.KEY').slice(0, 16)) < 0);
			check('KEY CHAIN, DATA WRITE, DATA READ, KEY RESTORE: the message at the other end', /message: Meet at noon by the old bridge\./.test(b.text) && file(b, 'IN.ZSC').equals(file(a, 'MSG.ZSC')));
		});
	},
	FIRST: function(objA, objB)
	{
		return Promise.all([machine('FIRSTA', '127.0.0.1', objA), machine('FIRSTB', '127.0.0.2', objB)]).then(function(r)
		{
			var a = r[0], b = r[1];
			check('DATA WRITE given first waits for DATA READ: 8000 bytes, the same', /ONE SENT/.test(a.text) && file(b, 'G.BIN').equals(pattern(8000, function(i) { return (i % 256) * 11 + 5; })));
			check('DATA READ naming another address hangs up on the caller', /error 38 in 40/.test(a.text) && file(b, 'H.BIN').length === 0);
			check('KEY READ with no swap key for the address says so', /No swap key for 127\.0\.0\.1/.test(b.text));
		});
	},
	QUEUE: function(objA)
	{
		var dir = path.join(OUT, objA ? 'pimq' : 'mq');
		fs.rmSync(dir, { recursive: true, force: true });
		var srv = cp.spawn('node', [path.join(__dirname, 'mqstub.js'), dir, '8080', '127.0.0.3'], { stdio: 'ignore' });
		return new Promise(function(res) { setTimeout(res, 800); }).then(function() { return machine('QUEUE', '127.0.0.1', objA); }).then(function(m)
		{
			srv.kill();
			var q = path.join(dir, 'QUEUE-ONE-1234'), names = fs.existsSync(q) ? fs.readdirSync(q).sort() : [];
			check('DATA WRITE with a queue: two messages published, as they are', names.length === 2 && fs.readFileSync(path.join(q, names[0])).equals(pattern(3000, function(i) { return i * 7 + 3; })) && fs.readFileSync(path.join(q, names[1])).toString() === 'second message');
			check('DATA READ with a queue: the first, then the second', file(m, 'G1.BIN').equals(pattern(3000, function(i) { return i * 7 + 3; })) && file(m, 'G2.BIN').toString() === 'second message');
			check('a third DATA READ: nothing new (error 38), no file made', /error 38 in 90/.test(m.text) && /Nothing new in the queue/.test(m.text) && file(m, 'G3.BIN').length === 0);
			check('a queue name the server refuses, a server that is not there: error 38', /error 38 in 100\s+error 38 in 110/.test(m.text));
		});
	},
	// ---- the Pi carries it (DATA READ USING 1)
	NETOFF: function()
	{
		return machine('NETOFF', '127.0.0.1', { nonet: true }).then(function(m)
		{
			check('DATA READ USING: 0 at the start, 1 after USING 1, 0 after DATA WRITE USING 0', /dev 0\s+dev 1\s[\s\S]*dev 1\s+dev 0\s+FIN/.test(m.text));
			check('DATA READ USING 2: Improper argument (5); USING 1,2: Syntax error (2); the choice kept', /error 5 in 60\s+error 2 in 70\s+dev 1/.test(m.text));
			check('with the Pi\'s net service off (no --net): error 38, "The Pi\'s network is off"', /error 38 in 50/.test(m.text) && /The Pi's network is off/.test(m.text));
		});
	},
	PIREFUSE: function() { return TESTS.REFUSE({ as: 'PIREFUSE', pi: true }); },
	PIFLOW: function() { return TESTS.FLOW({ as: 'PIFLOWA', pi: true }, { as: 'PIFLOWB', pi: true }); },
	PIFIRST: function() { return TESTS.FIRST({ as: 'PIFIRSTA', pi: true }, { as: 'PIFIRSTB', pi: true }); },
	PIQUEUE: function() { return TESTS.QUEUE({ as: 'PIQUEUE', pi: true }); },
	PIDISC: function()
	{
		return Promise.all([machine('DISCA', '127.0.0.1', { as: 'PIDISCA', pi: true }), machine('DISCB', '127.0.0.2', { as: 'PIDISCB', pi: true })]).then(function(r)
		{
			var a = r[0], b = r[1];
			check('a file on the disc sent by the Pi, received into a file on the other disc', /DISC SENT/.test(a.text) && /DISC IN\s+got: A file from the disc, by the Pi\./.test(b.text));
			check('it went through PI:TMP/NET.OUT and came through PI:TMP/NET.IN, the same bytes', file(a, 'TMP/NET.OUT').length > 30 && file(a, 'TMP/NET.OUT').equals(file(b, 'TMP/NET.IN')));
		});
	},
	// ---- one end on its Pi, the other on its M4: the same bytes on the wire
	MIXFLOW: function() { return TESTS.FLOW({ as: 'MIXFLOWA', pi: true }, { as: 'MIXFLOWB' }); },
	MIXFIRST: function() { return TESTS.FIRST({ as: 'MIXFIRSTA' }, { as: 'MIXFIRSTB', pi: true }); }
};
var arrWant = process.argv.slice(2).map(function(x) { return x.toUpperCase(); });
if (!arrWant.length) { arrWant = Object.keys(TESTS); }
arrWant.reduce(function(p, n) { return p.then(function() { if (!TESTS[n]) { console.log('no test ' + n); intFail++; return null; } console.log('-- ' + n); return TESTS[n](); }); }, Promise.resolve()).then(function()
{
	console.log(intRun + ' checks, ' + intFail + ' failed');
	process.exit(intFail ? 1 : 0);
});
