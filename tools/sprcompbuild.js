// tools/sprcompbuild.js - builds SPRCOMP (sprcomp/SPRCOMP.BAS, NTC BASIC, platform cpcfw) into
// sprcomp/SPRCOMP.BIN, and sprcomp/sprcomp.dsk: SPRCOMP.BIN with the example images (.SPR).
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/sprcompbuild.js NTCDIR [SJASMPLUS]
//     NTCDIR     NTC's folder (its test/cli.js compiles the program)
//     SJASMPLUS  sjasmplus (default: sjasmplus on the PATH)
'use strict';
var fs = require('fs'), path = require('path'), cp = require('child_process'), os = require('os');
var a = process.argv.slice(2);
if (a.length < 1) { console.log('node tools/sprcompbuild.js NTCDIR [SJASMPLUS]'); process.exit(1); }
var ROOT = path.join(__dirname, '..'), DIR = path.join(ROOT, 'sprcomp');
var ntc = path.resolve(a[0]), sj = a[1] || 'sjasmplus';
var tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'sprcomp-'));
var asm = cp.execFileSync('node', [path.join(ntc, 'test', 'cli.js'), path.join(DIR, 'SPRCOMP.BAS'),
	'--platform=cpcfw', '--amsdos=SPRCOMP'], { maxBuffer: 1 << 26 });
fs.writeFileSync(path.join(tmp, 'sprcomp.asm'), asm);
var r = cp.spawnSync(sj, ['sprcomp.asm'], { cwd: tmp }), out = r.stdout.toString() + r.stderr.toString();
if (!/Errors: 0,/.test(out) || !fs.existsSync(path.join(tmp, 'SPRCOMP.BIN'))) { console.log(out); process.exit(1); }
console.log(out.split('\n').filter(function (l) { return /NTC memory/.test(l); }).join('\n'));
fs.copyFileSync(path.join(tmp, 'SPRCOMP.BIN'), path.join(DIR, 'SPRCOMP.BIN'));
var ex = path.join(ROOT, 'examples', 'sprites');
var files = ['SPRCOMP.BIN=' + path.join(DIR, 'SPRCOMP.BIN')];
['BALL', 'MAN', 'ROCK', 'TILE', 'LAMP', 'STAR'].forEach(function (n) { files.push(n + '.SPR=' + path.join(ex, n + '.SPR')); });
console.log(cp.execFileSync('node', [path.join(__dirname, 'mkdsk.js'), path.join(DIR, 'sprcomp.dsk')].concat(files)).toString().trim().split('\n').pop());
