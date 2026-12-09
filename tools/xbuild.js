// tools/xbuild.js - builds BASIC5's extension ROMs (BASIC5X.name: src/x/*.asm) into build/
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/xbuild.js
//
// Each src/x/NAME.asm makes build/basic5x_NAME.rom (16K), for any ROM slot from 1 to 251, and
// beside it build/basic5x_NAME.sym (its labels) and build/basic5x_NAME.lst (its listing).
'use strict';
var fs = require('fs'), path = require('path'), cp = require('child_process');
var ROOT = path.join(__dirname, '..'), X = path.join(ROOT, 'src', 'x'), B = path.join(ROOT, 'build');
var SJ = process.env.SJASMPLUS || '/home/claude/tools/sjasmplus/sjasmplus';
cp.execFileSync('node', [path.join(__dirname, 'mkhelp.js')], { stdio: 'inherit' });      // (the BASIC5X.DATA ROMs' text)
fs.readdirSync(X).filter(function (f) { return /\.asm$/.test(f); }).forEach(function (f) {
	var base = 'basic5x_' + f.replace(/\.asm$/, '');
	cp.execFileSync(SJ, ['--nologo', '--msg=war', '--outprefix=' + B + path.sep, '--sym=' + path.join(B, base + '.sym'), '--lst=' + path.join(B, base + '.lst'), f], { cwd: X, stdio: 'inherit' });
	var name = base + '.rom', rom = fs.readFileSync(path.join(B, name));
	if (rom.length != 16384) throw new Error(name + ' is ' + rom.length + ' bytes');
	var used = rom.length; while (used > 0 && rom[used - 1] == 0xFF) used--;
	console.log(name + ': ' + used + ' bytes used');
});
