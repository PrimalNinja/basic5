// tools/buildall.js - the builder: makes EVERY built file of the project again from its source,
// in order, and writes build/BUILD.txt (this build's stamp and each built file's size and MD5).
// Nothing is taken from an older build: a file this can't make is named and the build stops.
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/buildall.js [--ntc=DIR]
//
//   --ntc=DIR   NTC's folder, for SPRCOMP (env NTC the same; default ../ntc beside this project)
//   env SJASMPLUS: sjasmplus (v1.24.1 was used); the scripts' default is the path on the build machine
//
// The steps, and what each makes:
//   1  tools/mktokens.js      src/v5/inc/keywords.asm (from tools/keywords.txt)
//   2  tools/v5build.js       build/basic5a.rom b.rom c.rom d.rom, basic5x_zoscii.rom, v5.sym, v5.lst
//                             (and the far-call stubs: tools/v5far.js; jr made jp: tools/v5jrfix.py)
//   3  tools/xbuild.js        build/basic5x_data.rom _data_fr.rom _data_es.rom _floppy.rom _music.rom,
//                             each with its .sym and .lst (and the help's packed text: tools/mkhelp.js)
//   4  lowrom/tools/lrbuild.js  lowrom/build/lowrom_cyborg.rom .sym .lst (the Cyborg font), then
//                             lowrom.rom .sym .lst (the Amstrad font)
//   5  tools/mkcpr.js         build/basic5.cpr (the new lower ROM and BASIC5)
//   6  sjasmplus              tools/fwprobe/probe.bin, probe.sym, probe.lst
//   7  tools/mkbig.js         test/bas5/BIG.bas
//   8  tools/sprcompbuild.js  sprcomp/SPRCOMP.ASM (NTC's assembly), SPRCOMP.BIN, SPRCOMP.sym, SPRCOMP.lst
//   9  tools/mkexamples.js    the examples' generated files and every disc (.dsk)
//  10  flexdos/tools/build.js  flexdos/build/flexdosa.rom to flexdosd.rom, each with its .sym and .lst
//  11  speech/tools/build.js   speech/build/speech3x.rom, saydatax.rom (BASIC5X.SPEECH, BASIC5X.SAYDATA), each with its .sym and .lst, and build/gen/tab3.inc
// The builder only writes the files it makes. It deletes nothing else: a file under build/ that it
// didn't make is left where it is, and tools/dropcheck.js names it.
// Then tools/dropcheck.js checks the result. The tests' files (build/test, test/out) are made by
// tools/testall.js, which is run after this.
'use strict';
var fs = require('fs'), path = require('path'), cp = require('child_process'), crypto = require('crypto');
var ROOT = path.join(__dirname, '..'), B = path.join(ROOT, 'build');
var SJ = process.env.SJASMPLUS || '/home/claude/tools/sjasmplus/sjasmplus';
var ntc = process.env.NTC || path.join(ROOT, '..', 'ntc');
process.argv.slice(2).forEach(function (a) { if (/^--ntc=/.test(a)) ntc = path.resolve(a.slice(6)); });

function sydney(d) {
	var p = {}; new Intl.DateTimeFormat('en-AU', { timeZone: 'Australia/Sydney', year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', hour12: false })
		.formatToParts(d).forEach(function (x) { p[x.type] = x.value; });
	return p.year + p.month + p.day + '-' + (p.hour == '24' ? '00' : p.hour) + p.minute;
}
var started = new Date(), STAMP = sydney(started), made = [];
function step(n, what, tool, fn, files) {
	console.log('[' + n + '] ' + what);
	try { fn(); } catch (e) { console.log('STOPPED at step ' + n + ' (' + tool + '): ' + (e.stdout || '') + (e.stderr || '') + e.message); process.exit(1); }
	files.forEach(function (f) {
		var p = path.join(ROOT, f);
		if (!fs.existsSync(p)) { console.log('STOPPED: the builder did not make ' + f + ' (' + tool + ')'); process.exit(1); }
		if (fs.statSync(p).mtimeMs < started.getTime() - 2000) { console.log('STOPPED: ' + f + ' was not written by this build (' + tool + ')'); process.exit(1); }
		made.push([f, tool]);
	});
}
function node(script, args, cwd) { return cp.execFileSync('node', [script].concat(args || []), { cwd: cwd || ROOT, encoding: 'latin1', stdio: ['ignore', 'pipe', 'pipe'] }); }
function show(out) { out.trim().split('\n').forEach(function (l) { if (l.trim()) console.log('    ' + l); }); }
var T = path.join(ROOT, 'tools'), LR = path.join(ROOT, 'lowrom');

fs.mkdirSync(B, { recursive: true });
// (nothing is cleared: each step's files are checked below to have been written by this build)

step(1, 'the keyword tables', 'tools/mktokens.js', function () { show(node(path.join(T, 'mktokens.js'))); }, ['src/v5/inc/keywords.asm']);
step(2, 'BASIC5 ROMs A B C D and BASIC5X.ZOSCII', 'tools/v5build.js', function () { show(node(path.join(T, 'v5build.js'))); },
	['build/basic5a.rom', 'build/basic5b.rom', 'build/basic5c.rom', 'build/basic5d.rom', 'build/basic5x_zoscii.rom', 'build/v5.sym', 'build/v5.lst',
	 'src/v5/a/far_b.asm', 'src/v5/b/far_a.asm', 'src/v5/c/far_ab.asm', 'src/v5/d/far_abc.asm', 'src/v5/z/far_abcd.asm']);
step(3, 'the extension ROMs', 'tools/xbuild.js', function () { show(node(path.join(T, 'xbuild.js'))); },
	['data', 'data_fr', 'data_es', 'floppy', 'music'].reduce(function (a, n) { return a.concat(['build/basic5x_' + n + '.rom', 'build/basic5x_' + n + '.sym', 'build/basic5x_' + n + '.lst']); }, []).concat([
	 'src/x/help/gen_en.asm', 'src/x/help/gen_fr.asm', 'src/x/help/gen_es.asm']));
step(4, 'the lower ROM (the Cyborg font, then the Amstrad font)', 'lowrom/tools/lrbuild.js', function () {
	show(node(path.join(LR, 'tools', 'lrbuild.js'), ['--font=fonts/cyborg.txt', '--name=lowrom_cyborg'], LR));
	show(node(path.join(LR, 'tools', 'lrbuild.js'), [], LR));
}, ['lowrom/build/lowrom_cyborg.rom', 'lowrom/build/lowrom_cyborg.sym', 'lowrom/build/lowrom_cyborg.lst', 'lowrom/build/lowrom.rom', 'lowrom/build/lowrom.sym', 'lowrom/build/lowrom.lst', 'lowrom/src/mconst.asm', 'lowrom/src/font.asm']);
step(5, 'the cartridge', 'tools/mkcpr.js', function () { show(node(path.join(T, 'mkcpr.js'), ['build/basic5.cpr', '--os=lowrom/build/lowrom.rom'])); }, ['build/basic5.cpr']);
step(6, 'the firmware probe', 'sjasmplus', function () { cp.execFileSync(SJ, ['--nologo', '--msg=war', '--raw=probe.bin', '--sym=probe.sym', '--lst=probe.lst', 'probe.asm'], { cwd: path.join(T, 'fwprobe'), stdio: 'pipe' }); }, ['tools/fwprobe/probe.bin', 'tools/fwprobe/probe.sym', 'tools/fwprobe/probe.lst']);
step(7, 'the big test program', 'tools/mkbig.js', function () { show(node(path.join(T, 'mkbig.js'))); }, ['test/bas5/BIG.bas']);
step(8, 'SPRCOMP (NTC at ' + ntc + ')', 'tools/sprcompbuild.js', function () {
	if (!fs.existsSync(path.join(ntc, 'test', 'cli.js'))) throw new Error('NTC is not at ' + ntc + ' (--ntc=DIR): the builder cannot make sprcomp/SPRCOMP.BIN without it');
	show(node(path.join(T, 'sprcompbuild.js'), [ntc, SJ]));
}, ['sprcomp/SPRCOMP.ASM', 'sprcomp/SPRCOMP.BIN', 'sprcomp/SPRCOMP.sym', 'sprcomp/SPRCOMP.lst']);
var EXMADE = [];
['BALL', 'MAN', 'ROCK', 'TILE', 'LAMP', 'STAR'].forEach(function (n) { ['SPR', 'SC0', 'SC1'].forEach(function (e) { EXMADE.push('examples/sprites/' + n + '.' + e); }); });
EXMADE = EXMADE.concat(['examples/music/TUNE.MID', 'examples/music/DRUM.WAV', 'examples/music/TUNE.B5M', 'examples/music/DRUM.B5S',
	'examples/gui/DEMO.VDU', 'examples/gui/DEMOL.VDU', 'examples/balls/BALL.CSP', 'examples/balls/CROSS.CSP', 'examples/balls/BALLS.CPC',
	'examples/balls/BALLS.V38', 'examples/balls/BALLS.V99', 'examples/balls/BALLS.ZXN', 'examples/balls/BALLS.PI']);
var DISCS = node(path.join(T, 'mkexamples.js'), ['--list']).trim().split('\n').map(function (l) { return l.split(': ')[0]; });
step(9, 'the examples\' files and the discs', 'tools/mkexamples.js', function () { show(node(path.join(T, 'mkexamples.js'))); }, EXMADE.concat(DISCS));
step(10, 'FLEXDOS (the UniDOS floppy driver ROMs)', 'flexdos/tools/build.js', function () { cp.execFileSync(process.execPath, [path.join(ROOT, 'flexdos', 'tools', 'build.js')], { env: Object.assign({}, process.env, { SJASMPLUS: SJ }), stdio: 'pipe' }); },
	['a', 'b', 'c', 'd'].reduce(function (r, l) { return r.concat(['flexdos/build/flexdos' + l + '.rom', 'flexdos/build/flexdos' + l + '.sym', 'flexdos/build/flexdos' + l + '.lst']); }, []));

step(11, 'the speech ROMs (BASIC5X.SPEECH, BASIC5X.SAYDATA)', 'speech/tools/build.js', function () { cp.execFileSync(process.execPath, [path.join(ROOT, 'speech', 'tools', 'build.js')], { env: Object.assign({}, process.env, { SJASMPLUS: SJ }), stdio: 'pipe' }); },
	['speech3x', 'saydatax'].reduce(function (r, n) { return r.concat(['speech/build/' + n + '.rom', 'speech/build/' + n + '.sym', 'speech/build/' + n + '.lst']); }, ['speech/build/gen/tab3.inc']));

// build/BUILD.txt: what this build made
var L = ['BASIC5 build ' + STAMP + ' (Australia/Sydney)', 'Made by node tools/buildall.js. Every file below was written by this build from the source beside it.',
	'started: ' + started.toISOString(), 'sjasmplus: ' + (function (r) { return (r.stdout + r.stderr).split('\n')[0].trim(); })(cp.spawnSync(SJ, ['--version'], { encoding: 'latin1' })), 'NTC: ' + ntc + (function () { try { return ' (git ' + cp.execFileSync('git', ['-C', ntc, 'log', '-1', '--format=%H %ci'], { encoding: 'latin1', stdio: ['ignore', 'pipe', 'ignore'] }).trim() + ')'; } catch (e) { return ''; } })(), '',
	'bytes     md5                               file   (made by)'];
made.forEach(function (m) {
	var d = fs.readFileSync(path.join(ROOT, m[0]));
	L.push(String(d.length).padStart(8) + '  ' + crypto.createHash('md5').update(d).digest('hex') + '  ' + m[0] + '   (' + m[1] + ')');
});
fs.writeFileSync(path.join(B, 'BUILD.txt'), L.join('\n') + '\n');
console.log('build ' + STAMP + ': ' + made.length + ' files made; build/BUILD.txt written');
