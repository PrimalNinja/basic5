// mkmusicdemo.js - makes the example's sources: a short MIDI file and a short WAV (examples/music)
// © 2026 Cyborg Unicorn Pty Ltd
//   node tools/mkmusicdemo.js [folder]     writes TUNE.MID and DRUM.WAV there (examples/music if left out)
'use strict';
var fs = require('fs'), path = require('path');
var strDir = process.argv[2] || path.join(__dirname, '..', 'examples', 'music');
function vlq(n) { var a = [n & 127]; while (n >>= 7) { a.unshift((n & 127) | 128); } return a; }
function track(arr) { var b = []; arr.forEach(function (e) { Array.prototype.push.apply(b, vlq(e[0]).concat(e[1])); }); b.push(0, 0xff, 0x2f, 0); var h = Buffer.alloc(8); h.write('MTrk'); h.writeUInt32BE(b.length, 4); return Buffer.concat([h, Buffer.from(b)]); }
// 96 ticks a beat, 120 a minute; a piano tune on channel 1 with a bass on channel 2, the last bar slower
var arrTune = [[0, [0xff, 0x51, 3, 0x07, 0xa1, 0x20]], [0, [0xc0, 0]]];
[60, 64, 67, 72, 67, 64, 60, 62, 65, 69, 74, 69, 65, 62, 64, 67].forEach(function (n) { arrTune.push([0, [0x90, n, 100]], [48, [0x80, n, 0]]); });
arrTune.push([0, [0xff, 0x51, 3, 0x0f, 0x42, 0x40]], [0, [0x90, 60, 110]], [0, [0x90, 64, 110]], [0, [0x90, 67, 110]], [192, [0x80, 60, 0]], [0, [0x80, 64, 0]], [0, [0x80, 67, 0]]);
var arrBass = [[0, [0xc1, 32]]];
[36, 36, 38, 38].forEach(function (n) { arrBass.push([0, [0x91, n, 90]], [192, [0x81, n, 0]]); });
var bufHead = Buffer.alloc(14); bufHead.write('MThd'); bufHead.writeUInt32BE(6, 4); bufHead.writeUInt16BE(1, 8); bufHead.writeUInt16BE(2, 10); bufHead.writeUInt16BE(96, 12);
fs.writeFileSync(path.join(strDir, 'TUNE.MID'), Buffer.concat([bufHead, track(arrTune), track(arrBass)]));
// a drum: a tone falling from 180Hz with a burst of noise, 0.3 seconds, 16 bits at 22050
var intRate = 22050, intN = Math.round(intRate * 0.3), bufWav = Buffer.alloc(44 + intN * 2), dblPhase = 0, intSeed = 12345, i;
bufWav.write('RIFF'); bufWav.writeUInt32LE(36 + intN * 2, 4); bufWav.write('WAVEfmt ', 8); bufWav.writeUInt32LE(16, 16); bufWav.writeUInt16LE(1, 20); bufWav.writeUInt16LE(1, 22);
bufWav.writeUInt32LE(intRate, 24); bufWav.writeUInt32LE(intRate * 2, 28); bufWav.writeUInt16LE(2, 32); bufWav.writeUInt16LE(16, 34); bufWav.write('data', 36); bufWav.writeUInt32LE(intN * 2, 40);
for (i = 0; i < intN; i++)
{
	var t = i / intRate; dblPhase += 2 * Math.PI * (60 + 120 * Math.exp(-t * 18)) / intRate;
	intSeed = (intSeed * 1103515245 + 12345) & 0x7fffffff;
	var v = Math.sin(dblPhase) * Math.exp(-t * 9) * 0.8 + ((intSeed / 0x40000000) - 1) * Math.exp(-t * 60) * 0.3;
	bufWav.writeInt16LE(Math.round(Math.max(-1, Math.min(1, v)) * 32767), 44 + i * 2);
}
fs.writeFileSync(path.join(strDir, 'DRUM.WAV'), bufWav);
console.log('wrote TUNE.MID and DRUM.WAV in ' + strDir);
