// tools/sprcompbuild.js - builds SPRCOMP (sprcomp/SPRCOMP.BAS, NTC BASIC, platform cpcfw) into
// sprcomp/SPRCOMP.BIN, and sprcomp/sprcomp.dsk: SPRCOMP.BIN with the example images (.SPR).
// Kept beside it, as build outputs: sprcomp/SPRCOMP.ASM (the assembly NTC wrote), SPRCOMP.sym
// (its labels) and SPRCOMP.lst (its listing).
// BUILD ALERT: the program (its code and its arrays, from &0040 up) must end at or below &A000, so it
// runs on a machine whose ROMs' RAM reaches down that far. NTC says where it ends ("NTC memory"); if
// that is above &A000 the build stops here with a BUILD ALERT line, and nothing is put on the disc.
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/sprcompbuild.js NTCDIR [SJASMPLUS]
//     NTCDIR     NTC's folder (its test/cli.js compiles the program)
//     SJASMPLUS  sjasmplus (default: sjasmplus on the PATH)
'use strict';
var fs = require('fs'), path = require('path'), cp = require('child_process');
var a = process.argv.slice(2);
if (a.length < 1) { console.log('node tools/sprcompbuild.js NTCDIR [SJASMPLUS]'); process.exit(1); }
var ROOT = path.join(__dirname, '..'), DIR = path.join(ROOT, 'sprcomp');
var ntc = path.resolve(a[0]), sj = a[1] || 'sjasmplus';
var asm = cp.execFileSync('node', [path.join(ntc, 'test', 'cli.js'), path.join(DIR, 'SPRCOMP.BAS'),
	'--platform=cpcfw', '--amsdos=SPRCOMP'], { maxBuffer: 1 << 26 });
fs.writeFileSync(path.join(DIR, 'SPRCOMP.ASM'), asm);
var r = cp.spawnSync(sj, ['--sym=SPRCOMP.sym', '--lst=SPRCOMP.lst', 'SPRCOMP.ASM'], { cwd: DIR }), out = r.stdout.toString() + r.stderr.toString();
if (!/Errors: 0,/.test(out) || !fs.existsSync(path.join(DIR, 'SPRCOMP.BIN'))) { console.log(out); process.exit(1); }
var mem = out.split('\n').filter(function (l) { return /NTC memory/.test(l); }).join('\n');
console.log(mem);
var LIMIT = 0xA000, tops = (mem.match(/0x[0-9A-Fa-f]+-0x([0-9A-Fa-f]+)/g) || []).map(function (x) { return parseInt(x.split('-0x')[1], 16); });
var top = tops.length ? Math.max.apply(null, tops) : -1;
if (top < 0) { console.log('BUILD ALERT: SPRCOMP: NTC did not say where the program ends (no "NTC memory" line): the &A000 check cannot be made'); process.exit(1); }
if (top >= LIMIT) { console.log('BUILD ALERT: SPRCOMP ends at &' + top.toString(16).toUpperCase() + ', above &9FFF: it will not start on a machine whose ROMs\' RAM reaches down to &A000 (' + (top - LIMIT + 1) + ' bytes too many)'); process.exit(1); }
console.log('SPRCOMP ends at &' + top.toString(16).toUpperCase() + ': ' + (LIMIT - 1 - top) + ' bytes below &A000');
var ex = path.join(ROOT, 'examples', 'sprites');
var files = ['SPRCOMP.BIN=' + path.join(DIR, 'SPRCOMP.BIN')];
['BALL', 'MAN', 'ROCK', 'TILE', 'LAMP', 'STAR'].forEach(function (n) { files.push(n + '.SPR=' + path.join(ex, n + '.SPR')); });
console.log(cp.execFileSync('node', [path.join(__dirname, 'mkdsk.js'), path.join(DIR, 'sprcomp.dsk')].concat(files)).toString().trim().split('\n').pop());
