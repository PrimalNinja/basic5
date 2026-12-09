// tools/mkexamples.js - makes every generated file in examples/, sprcomp/ and test/sprites/ again
// from its source, and the discs (.dsk) they go on. Nothing is copied from an older build.
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/mkexamples.js           everything
//   node tools/mkexamples.js --list    what it makes, and from what
//
// What is made (the source in brackets):
//   examples/sprites/*.SPR            (drawn by tools/mksprites.js)
//   examples/sprites/*.SC0, *.SC1     (the .SPR compiled by tools/sprcomp.js for modes 0 and 1)
//   examples/music/TUNE.MID, DRUM.WAV (written by tools/mkmusicdemo.js)
//   examples/music/TUNE.B5M, DRUM.B5S (those through tools/mkmusic.js)
//   examples/gui/DEMO.VDU, DEMOL.VDU  (written by tools/guidemo.js)
//   examples/balls/*.CSP, BALLS.CPC   (BALLC.TXT, CROSSC.TXT through tools/cspc.js)
//   examples/balls/BALLS.V38 .V99 .ZXN .PI   (BALL.TXT, CROSS.TXT, PALETTE.TXT through tools/patc.js)
//   the discs: examples/*/NAME.dsk, examples/balls/BALLS.DSK, sprcomp/sprcomp.dsk, test/sprites/*.dsk
//              (tools/mkdsk.js; the list of each disc's files is DISCS below)
// Not made here: sprcomp/SPRCOMP.BIN (tools/sprcompbuild.js, which needs NTC), and
// test/sprites/BALL.SPR, MAN.SPR (the Pi's sprite files, from Cyborg Pi's tools: kept as source).
'use strict';
var fs = require('fs'), path = require('path'), cp = require('child_process');
var ROOT = path.join(__dirname, '..'), EX = path.join(ROOT, 'examples');
function node(tool, args, cwd) { cp.execFileSync('node', [path.join(__dirname, tool)].concat(args), { cwd: cwd || ROOT, stdio: ['ignore', 'ignore', 'inherit'] }); }

var SPR = ['BALL', 'MAN', 'ROCK', 'TILE', 'LAMP', 'STAR'];
// a disc: [the .dsk, the folder its files are in, the files]. A file: NAME (text, no header) or
// NAME@4000,0 (binary, given an AMSDOS header: load address, run address) or NAME=other/path@...
// Text goes on as AMSDOS writes it: lines ended CR LF, &1A after the last; a disc marked 'asis'
// has its text as the file is here (these discs were first made that way, and stay the same).
var DISCS = [
	['examples/clock/clock.dsk', 'examples/clock', ['CLOCK.BAS']],
	['examples/floppy/floppy.dsk', 'examples/floppy', ['TRACK0.BAS']],
	['examples/gui/gui.dsk', 'examples/gui', ['GUI.BAS', 'WINDOWS.BAS', 'MOUSE.BAS', 'MENUS.BAS', 'DEMO.VDU', 'DEMOL.VDU']],
	['examples/music/music.dsk', 'examples/music', ['MUSIC.BAS', 'TUNES.BAS', 'TUNE.B5M@0', 'DRUM.B5S@0']],
	['examples/slots/slots.dsk', 'examples/slots', ['TABS.BAS', 'TAB2.BAS', 'READTEST.BAS', 'READ2.BAS'], 'asis'],
	['examples/sound/sound.dsk', 'examples/sound', ['CHIPS.BAS', 'TWELVE.BAS', 'EFFECT.BAS']],
	['examples/sprites/sprites.dsk', 'examples/sprites', ['SPRITES.BAS', 'SPRITES4.BAS', 'SPRITESP.BAS'].concat(
		SPR.map(function (n) { return n + '.SPR@4000,0'; }), SPR.map(function (n) { return n + '.SC0@4000,0'; })), 'asis'],
	['examples/tables/tables.dsk', 'examples/tables', ['ROMS.BAS', 'CAT.BAS', 'MF2.BAS']],
	['examples/balls/BALLS.DSK', 'examples/balls', ['BALLS.BAS', 'BALLS.CPC@4000,0', 'BALLS.V38@4000,0', 'BALLS.V99@4000,0', 'BALLS.ZXN@4000,0', 'BALLS.PI@4000,0'], 'asis'],
	['sprcomp/sprcomp.dsk', 'sprcomp', ['SPRCOMP.BIN'].concat(SPR.map(function (n) { return n + '.SPR=../examples/sprites/' + n + '.SPR@4000,0'; }))],
	['test/sprites/s5.dsk', 'test/sprites', ['S5.BAS', 'BALL.SPR@4000,0', 'BALLS.CFG', 'MAN.SPR@4000,0'], 'asis'],
	['test/sprites/c5.dsk', 'test/sprites', ['C5.BAS', 'BALL.SC1=../../examples/sprites/BALL.SC1@4000,0', 'MAN.SC1=../../examples/sprites/MAN.SC1@4000,0'], 'asis'],
	['test/sprites/speed.dsk', 'test/sprites', ['SPEED.BAS', 'MAN.SC0=../../examples/sprites/MAN.SC0@4000,0', 'ROCK.SC0=../../examples/sprites/ROCK.SC0@4000,0'], 'asis']
];
if (process.argv[2] == '--list') {
	DISCS.forEach(function (d) { console.log(d[0] + ': ' + d[2].join(' ')); });
	process.exit(0);
}

// the sprite example's images and their compiled forms
node('mksprites.js', [path.join(EX, 'sprites')]);
SPR.forEach(function (n) {
	[0, 1].forEach(function (m) { node('sprcomp.js', [String(m), n + '.SPR', n + '.SC' + m], path.join(EX, 'sprites')); });
});
// the music example's tune and sample
node('mkmusicdemo.js', [path.join(EX, 'music')]);
node('mkmusic.js', ['TUNE.MID', 'TUNE.B5M'], path.join(EX, 'music'));
node('mkmusic.js', ['DRUM.WAV', 'DRUM.B5S'], path.join(EX, 'music'));
// the GUI example's screens
node('guidemo.js', []);
// BALLS: the compiled sprites and each display's pattern file
var BL = path.join(EX, 'balls');
node('cspc.js', ['BALLC.TXT', 'BALL.CSP'], BL);
node('cspc.js', ['CROSSC.TXT', 'CROSS.CSP'], BL);
node('cspc.js', ['--set', 'BALLS.CPC', 'BALL.CSP', 'CROSS.CSP'], BL);
['V38', 'V99', 'ZXN', 'PI'].forEach(function (f) { node('patc.js', [f, 'BALLS.' + f, 'PALETTE.TXT', 'BALL.TXT', 'CROSS.TXT'], BL); });

// the discs
var os = require('os'), TMP = fs.mkdtempSync(path.join(os.tmpdir(), 'mkex-'));
DISCS.forEach(function (d, di) {
	var dir = path.join(ROOT, d[1]);
	var args = d[2].map(function (f, fi) {
		var m = /^([^=@]+)(=[^@]+)?(@.*)?$/.exec(f), src = path.join(dir, m[2] ? m[2].slice(1) : m[1]);
		if (!fs.existsSync(src)) throw new Error(d[0] + ': ' + f + ' is not there');
		if (m[3] || m[1] == 'SPRCOMP.BIN') return m[1] + '=' + src + (m[3] || '');
		if (d[3] == 'asis') return m[1] + '=' + src + '@ascii';
		var text = fs.readFileSync(src, 'latin1').replace(/\r/g, '').replace(/\n+$/, '').split('\n').join('\r\n') + '\r\n\x1a';
		var tmp = path.join(TMP, di + '_' + fi);
		fs.writeFileSync(tmp, Buffer.from(text, 'latin1'));
		return m[1] + '=' + tmp + '@ascii';
	});
	cp.execFileSync('node', [path.join(__dirname, 'mkdsk.js'), path.join(ROOT, d[0])].concat(args), { stdio: ['ignore', 'ignore', 'inherit'] });
	console.log(d[0] + ': ' + d[2].length + ' files');
});
fs.rmSync(TMP, { recursive: true });
