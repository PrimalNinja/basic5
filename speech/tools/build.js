// tools/build.js - builds BASIC5's speech ROMs with sjasmplus:
//   build/speech3x.rom   BASIC5X.SPEECH (src/speech3x.asm): SPEECH PREPARE, SPEECH PITCH, SPEECH USING, SAY
//   build/saydatax.rom   BASIC5X.SAYDATA (src/saydatax.asm): the voice's tables
// each with its .sym and .lst, and build/gen/tab3.inc: SAY's three volume tables (a sample's
// volume on channels C, A and B), worked out from the tables' ladder in src/gen/v3data.bin.
// © 2026 Cyborg Unicorn Pty Ltd
//   node tools/build.js          (SJASMPLUS= names the assembler if it isn't on the path)
'use strict';
var cp = require('child_process'), path = require('path'), fs = require('fs');
var ROOT = path.join(__dirname, '..'), SJ = process.env.SJASMPLUS || 'sjasmplus';
var B = path.join(ROOT, 'build'), GEN = path.join(B, 'gen'), SRC = path.join(ROOT, 'src');
fs.mkdirSync(GEN, { recursive: true });

// where things are in the tables (src/gen/v3tab.inc, pages of 256 bytes)
var tab = {};
fs.readFileSync(path.join(SRC, 'gen', 'v3tab.inc'), 'latin1').split(/\r?\n/).forEach(function (l) {
	var m = /^(\w+)\s+EQU\s+(\d+)/.exec(l);
	if (m) tab[m[1]] = +m[2];
});
var data = fs.readFileSync(path.join(SRC, 'gen', 'v3data.bin'));
if (data.length !== 16384) { console.log('src/gen/v3data.bin is ' + data.length + ' bytes, not 16384'); process.exit(1); }
if (data.toString('latin1', tab.V3_SIG, tab.V3_SIG + 4) !== 'S3DT') { console.log('src/gen/v3data.bin has no "S3DT" at ' + tab.V3_SIG); process.exit(1); }
for (var i = 0x3F00; i < 0x4000; i++) if (data[i] !== 0) { console.log('src/gen/v3data.bin: its last 256 bytes are in use (saydatax.asm puts its name there)'); process.exit(1); }

// the ladder: a sample byte (signed) -> a step; the steps: channel A's volume, B's 64 on, C's 128 on.
// SAY's samples are unsigned, so entry u of each table is the signed sample u xor &80.
var lad = tab.V3_LADDER * 256, st = tab.V3_STEPS * 256, out = ['; build/gen/tab3.inc - made by tools/build.js: an unsigned sample to its volume on channel C, then A, then B (256 each)'];
[128, 0, 64].forEach(function (off) {
	for (var u = 0; u < 256; u += 16) {
		var row = [];
		for (var k = 0; k < 16; k++) row.push(data[st + ((data[lad + ((u + k) ^ 0x80)] + off) & 255)]);
		out.push('\t\tdb ' + row.join(','));
	}
});
fs.writeFileSync(path.join(GEN, 'tab3.inc'), out.join('\n') + '\n');

['speech3x', 'saydatax'].forEach(function (n) {
	var base = path.join(B, n);
	cp.execFileSync(SJ, ['--nologo', '--msg=war', '-i' + SRC, '--raw=' + base + '.rom', '--sym=' + base + '.sym', '--lst=' + base + '.lst', path.join(SRC, n + '.asm')], { stdio: 'inherit', cwd: SRC });
	var s = fs.statSync(base + '.rom').size;
	if (s !== 16384) { console.log(base + '.rom is ' + s + ' bytes, not 16384'); process.exit(1); }
	console.log(n + '.rom');
});
var sym = fs.readFileSync(path.join(B, 'speech3x.sym'), 'latin1');
function val(n) { var m = new RegExp('^' + n + ':\\s+EQU\\s+0x([0-9A-Fa-f]+)', 'm').exec(sym); return m ? parseInt(m[1], 16) : NaN; }
console.log('speech3x.rom: ' + (val('RamEnd') - 0xC000) + ' bytes used, ' + (0x10000 - val('RamEnd')) + ' free; the part in RAM ' + (val('rp_end') - val('rp_base')) + ' bytes at &' + val('rp_base').toString(16).toUpperCase());
