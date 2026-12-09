// mkmusic.js - makes a tune or a sample that BASIC5's MUSIC PLAY "R:name" plays
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/mkmusic.js in.mid out.b5m             a MIDI file (format 0 or 1) -> a tune
//   node tools/mkmusic.js in.wav out.b5s [--rate=N]  a WAV file (PCM, any channels) -> a sample
//                                                    (N samples a second; 8000 if left out)
//
// On the CPC: DATA LOAD "R:TUNE","OUT.B5M" then MUSIC USING d : MUSIC PLAY "R:TUNE".
//
// A tune:   "B5M", 1, 0, 0, then records: wait (2 bytes, low first, 300ths of a second since the
//           record before), n (1 byte), n MIDI bytes. Tempo is worked out here; every message
//           has its status byte. A wait longer than 32767 is split with empty records.
// A sample: "B5S", 1, period (2 bytes, low first: microseconds a sample), then the samples, 8 bits
//           unsigned, one channel.
'use strict';
var fs = require('fs');

function tune(buf)
{
	if (buf.toString('latin1', 0, 4) != 'MThd') { throw new Error('not a MIDI file'); }
	var intTracks = buf.readUInt16BE(10), intDiv = buf.readUInt16BE(12);
	if (intDiv & 0x8000) { throw new Error('SMPTE time division is not handled'); }
	var arrEv = [], intPos = 8 + buf.readUInt32BE(4), intOrder = 0, t;
	for (t = 0; t < intTracks && intPos + 8 <= buf.length; t++)
	{
		var intLen = buf.readUInt32BE(intPos + 4), strId = buf.toString('latin1', intPos, intPos + 4);
		var p = intPos + 8, intEnd = p + intLen, intTick = 0, intRun = 0;
		intPos = intEnd;
		if (strId != 'MTrk') { continue; }
		var vlq = function () { var v = 0, b; do { b = buf[p++]; v = (v << 7) | (b & 127); } while (b & 128); return v; };
		while (p < intEnd)
		{
			intTick += vlq();
			var b = buf[p];
			if (b == 0xff)
			{
				var intType = buf[p + 1]; p += 2; var n = vlq();
				if (intType == 0x51) { arrEv.push({ tick: intTick, order: intOrder++, tempo: (buf[p] << 16) | (buf[p + 1] << 8) | buf[p + 2] }); }
				p += n;
			}
			else if (b == 0xf0 || b == 0xf7)
			{
				p++; var m = vlq();
				if (b == 0xf0) { arrEv.push({ tick: intTick, order: intOrder++, bytes: [0xf0].concat(Array.prototype.slice.call(buf, p, p + m)) }); }
				p += m;
			}
			else
			{
				if (b & 128) { intRun = b; p++; }
				var intN = ((intRun & 0xf0) == 0xc0 || (intRun & 0xf0) == 0xd0) ? 1 : 2;
				arrEv.push({ tick: intTick, order: intOrder++, bytes: [intRun].concat(Array.prototype.slice.call(buf, p, p + intN)) });
				p += intN;
			}
		}
	}
	arrEv.sort(function (a, b) { return a.tick - b.tick || a.order - b.order; });
	var out = [0x42, 0x35, 0x4d, 1, 0, 0], dblUs = 0, intTempo = 500000, intLast = 0, intAt = 0, arrRec = null, intNotes = 0;
	function flush() { if (arrRec && arrRec.bytes.length) { rec(arrRec.wait, arrRec.bytes); } arrRec = null; }
	function rec(intWait_a, arrBytes_a)
	{
		while (intWait_a > 32767) { out.push(0xff, 0x7f, 0); intWait_a -= 32767; }
		out.push(intWait_a & 255, intWait_a >> 8, arrBytes_a.length);
		Array.prototype.push.apply(out, arrBytes_a);
	}
	arrEv.forEach(function (e)
	{
		dblUs += (e.tick - intLast) * intTempo / intDiv; intLast = e.tick;
		if (e.tempo) { intTempo = e.tempo; return; }
		var intNow = Math.round(dblUs * 300 / 1e6);
		if ((e.bytes[0] & 0xf0) == 0x90 && e.bytes[2]) { intNotes++; }
		if (arrRec && (intNow != arrRec.at || arrRec.bytes.length + e.bytes.length > 255)) { flush(); }
		if (!arrRec) { arrRec = { at: intNow, wait: intNow - intAt, bytes: [] }; intAt = intNow; }
		for (var i = 0; i < e.bytes.length; i += 255)
		{
			if (arrRec.bytes.length + Math.min(255, e.bytes.length - i) > 255) { flush(); arrRec = { at: intNow, wait: 0, bytes: [] }; }
			Array.prototype.push.apply(arrRec.bytes, e.bytes.slice(i, i + 255));
		}
	});
	flush();
	return { data: Buffer.from(out), note: intNotes + ' notes, ' + (intAt / 300).toFixed(1) + ' seconds' };
}

function sample(buf, intRate_a)
{
	if (buf.toString('latin1', 0, 4) != 'RIFF' || buf.toString('latin1', 8, 12) != 'WAVE') { throw new Error('not a WAV file'); }
	var p = 12, objFmt = null, bufData = null;
	while (p + 8 <= buf.length)
	{
		var strId = buf.toString('latin1', p, p + 4), n = buf.readUInt32LE(p + 4);
		if (strId == 'fmt ') { objFmt = { tag: buf.readUInt16LE(p + 8), ch: buf.readUInt16LE(p + 10), rate: buf.readUInt32LE(p + 12), bits: buf.readUInt16LE(p + 22) }; }
		if (strId == 'data') { bufData = buf.slice(p + 8, Math.min(buf.length, p + 8 + n)); }
		p += 8 + n + (n & 1);
	}
	if (!objFmt || !bufData) { throw new Error('no fmt or data chunk'); }
	if (objFmt.tag != 1 && objFmt.tag != 0xfffe) { throw new Error('not PCM'); }
	var intBytes = objFmt.bits >> 3, intFrame = intBytes * objFmt.ch, intFrames = Math.floor(bufData.length / intFrame), arrIn = new Float64Array(intFrames), i, c;
	for (i = 0; i < intFrames; i++)
	{
		var dblSum = 0;
		for (c = 0; c < objFmt.ch; c++)
		{
			var q = i * intFrame + c * intBytes;
			dblSum += (intBytes == 1) ? (bufData[q] - 128) / 128 : bufData.readIntLE(q, intBytes) / Math.pow(2, objFmt.bits - 1);
		}
		arrIn[i] = dblSum / objFmt.ch;
	}
	var intPeriod = Math.round(1e6 / intRate_a), dblStep = objFmt.rate * intPeriod / 1e6, intOut = Math.floor(intFrames / dblStep), out = Buffer.alloc(6 + intOut);
	out.write('B5S', 0, 'latin1'); out[3] = 1; out.writeUInt16LE(intPeriod, 4);
	for (i = 0; i < intOut; i++)
	{
		var dblAt = i * dblStep, k = Math.floor(dblAt), f = dblAt - k, v = arrIn[k] * (1 - f) + (k + 1 < intFrames ? arrIn[k + 1] : arrIn[k]) * f;
		out[6 + i] = Math.max(0, Math.min(255, Math.round(128 + v * 127)));
	}
	return { data: out, note: intOut + ' samples, ' + (intOut * intPeriod / 1e6).toFixed(2) + ' seconds at ' + Math.round(1e6 / intPeriod) + ' a second' };
}

if (require.main === module)
{
	var arrArgs = process.argv.slice(2), intRate = 8000, arrFiles = [];
	arrArgs.forEach(function (a) { var m = a.match(/^--rate=(\d+)$/); if (m) { intRate = +m[1]; } else { arrFiles.push(a); } });
	if (arrFiles.length != 2 || intRate < 1000 || intRate > 40000) { console.error('node tools/mkmusic.js in.mid|in.wav out [--rate=1000 to 40000]'); process.exit(1); }
	try
	{
		var bufIn = fs.readFileSync(arrFiles[0]);
		var objOut = (bufIn.toString('latin1', 0, 4) == 'MThd') ? tune(bufIn) : sample(bufIn, intRate);
		fs.writeFileSync(arrFiles[1], objOut.data);
		console.log(arrFiles[1] + ': ' + objOut.data.length + ' bytes, ' + objOut.note);
	}
	catch (e) { console.error('mkmusic: ' + e.message); process.exit(1); }
}
module.exports = { tune: tune, sample: sample };
