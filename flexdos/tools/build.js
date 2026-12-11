// tools/build.js - builds FLEXDOS's four ROMs (one a drive) from src/flexdos.asm with sjasmplus:
// build/flexdosa.rom, flexdosb.rom, flexdosc.rom, flexdosd.rom, each with its .sym and .lst.
// © 2026 Cyborg Unicorn Pty Ltd
//   node tools/build.js          (SJASMPLUS= names the assembler if it isn't on the path)
'use strict';
var cp = require('child_process'), path = require('path'), fs = require('fs');
var ROOT = path.join(__dirname, '..'), SJ = process.env.SJASMPLUS || 'sjasmplus';
fs.mkdirSync(path.join(ROOT, 'build'), { recursive: true });
'abcd'.split('').forEach(function (l, i) {
	var base = path.join(ROOT, 'build', 'flexdos' + l);
	cp.execFileSync(SJ, ['--nologo', '-DDRIVE=' + i, '--raw=' + base + '.rom', '--sym=' + base + '.sym', '--lst=' + base + '.lst', path.join(ROOT, 'src', 'flexdos.asm')], { stdio: 'inherit' });
	var n = fs.statSync(base + '.rom').size;
	if (n !== 16384) { console.log(base + '.rom is ' + n + ' bytes, not 16384'); process.exit(1); }
	console.log('flexdos' + l + '.rom');
});
