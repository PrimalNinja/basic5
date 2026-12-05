// tools/sprcomp.js - the sprite compiler (the reference for SPRCOMP, the NTC BASIC utility in
// sprcomp/): a .SPR image made into a compiled sprite file (.SC0, .SC1, .SC2: one for each screen
// mode) that BASIC5's own VDP (ROM C) uses straight from S:. The layout is docs/SPRITES.md's.
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/sprcomp.js MODE in.spr out.scN      (MODE 0, 1 or 2)
//   node tools/sprcomp.js --raw MODE in.spr out    (the old in-ROM layout: no version fields)
'use strict';
var fs = require('fs');

// ROM C's VWRAP (the runner's row step past a character row): the compiled code calls it
var VWRAP = 0x0508;          // (ROMC.VWRAP in build/v5.sym: the runner at &04E0, its row step &28 in)

var MASKS = { 0: [0xaa, 0x55], 1: [0x88, 0x44, 0x22, 0x11] };
var PENBITS = { 0: [7, 3, 5, 1], 1: [7, 3], 2: [7] };
var PENMASK = { 0: 15, 1: 3, 2: 1 };

// the header (offsets from the image's start)
var H = { W: 0, H: 1, N: 2, WB: 3, SH: 4, MODE: 5, DELAY: 6, SEQN: 7, SEQ: 8, HB: 24, RAW: 28,
	MAGIC: 30, VER: 32, METHOD: 33, VWRAP: 34, SAVE: 36, OFS: 38 };
var VERSION = 1;

function pixMask(mode, bits) {
	if (mode === 2) return bits;
	var m = 0;
	MASKS[mode].forEach(function (k) { if (bits & k) m |= k; });
	return m;
}
function penBits(mode, pen, place) {
	var r = 0;
	PENBITS[mode].forEach(function (b, i) { if (pen & (1 << i)) r |= 1 << (b - place); });
	return r;
}

// .SPR: "SPR" 1, w h frames bpp, hit box x y w h, delay, steps (a word each), the pixels
function readSpr(buf) {
	if (buf[0] !== 0x53 || buf[1] !== 0x50 || buf[2] !== 0x52 || buf[3] !== 1) throw new Error('not a .SPR file');
	var s = { w: buf[4], h: buf[5], n: buf[6], bpp: buf[7], hb: [buf[8], buf[9], buf[10], buf[11]], delay: buf[12] };
	if (s.w < 1 || s.w > 64 || s.h < 1 || s.h > 64 || s.n < 1) throw new Error('bad size');
	if ([1, 4, 8].indexOf(s.bpp) < 0) throw new Error('bad bits a pixel');
	var steps = buf[13], p = 14, seq = [];
	for (var i = 0; i < steps; i++, p += 2) if (seq.length < 16) seq.push(buf[p]);
	if (!seq.length) {
		var n = Math.min(s.n, 15);
		for (i = 1; i <= n; i++) seq.push(i);
		seq.push(0xff);
	}
	s.seq = seq;
	var px = [], count = s.w * s.h * s.n;
	while (px.length < count) {
		var c = buf[p++];
		if (c === undefined) throw new Error('the pixels are short');
		if (s.bpp === 8) px.push(c & 15);
		else if (s.bpp === 4) { px.push(c >> 4); px.push(c & 15); }
		else for (i = 7; i >= 0; i--) px.push((c >> i) & 1);
	}
	s.px = px.slice(0, count);
	return s;
}

function compile(s, mode, raw) {
	var sh = [2, 4, 8][mode];
	var wb = Math.floor((s.w + 2 * sh - 2) / sh);
	var nofs = s.n * (sh + 1);
	var OFS = raw ? 30 : H.OFS;
	var ofsPix = OFS + nofs * 2;
	var out = [];
	var i;
	for (i = 0; i < ofsPix; i++) out.push(0);
	out[H.W] = s.w; out[H.H] = s.h; out[H.N] = s.n; out[H.WB] = wb; out[H.SH] = sh; out[H.MODE] = mode;
	out[H.DELAY] = s.delay || 1; out[H.SEQN] = s.seq.length;
	s.seq.forEach(function (v, k) { out[H.SEQ + k] = v; });
	s.hb.forEach(function (v, k) { out[H.HB + k] = v; });
	out[H.RAW] = ofsPix & 255; out[H.RAW + 1] = ofsPix >> 8;
	if (!raw) {
		out[H.MAGIC] = 0x53; out[H.MAGIC + 1] = 0x43;          // "SC"
		out[H.VER] = VERSION; out[H.METHOD] = 0;                // 0: XOR (off = on, nothing saved)
		out[H.VWRAP] = VWRAP & 255; out[H.VWRAP + 1] = VWRAP >> 8;
		out[H.SAVE] = 0; out[H.SAVE + 1] = 0;
	}
	s.px.forEach(function (p) { out.push(p); });
	var fpix = s.w * s.h;
	for (var f = 0; f < s.n; f++) {
		for (var cs = 0; cs <= sh; cs++) {
			var stamp = cs === sh;
			var at = OFS + (f * (sh + 1) + cs) * 2, rel = out.length;
			out[at] = rel & 255; out[at + 1] = rel >> 8;
			var cend = out.length, ccol = 0;
			for (var y = 0; y < s.h; y++) {
				var row = [];
				for (i = 0; i < 40; i++) row.push(0);
				var cx = stamp ? 0 : cs;
				for (var x = 0; x < s.w; x++, cx++) {
					var pen = s.px[f * fpix + y * s.w + x] & PENMASK[mode];
					if (pen) row[Math.floor(cx / sh)] |= penBits(mode, pen, cx % sh);
				}
				var first = -1, last = -1;
				for (i = 0; i < wb; i++) if (row[i]) { if (first < 0) first = i; last = i; }
				if (first >= 0) {
					var start, dir;
					if (Math.abs(ccol - last) >= Math.abs(ccol - first)) { start = first; dir = 1; }
					else { start = last; dir = -1; }
					var end = first + last - start;
					for (var c = start; ; c += dir) {
						var b = row[c];
						if (b) {
							while (ccol !== c) {
								if (ccol < c) { out.push(0x23); ccol++; } else { out.push(0x2b); ccol--; }
							}
							if (stamp) {
								var m = pixMask(mode, b);
								if (m === 0xff) out.push(0x36, b);
								else out.push(0x7e, 0xe6, (~m) & 255, 0xf6, b, 0x77);
							} else out.push(0x7e, 0xee, b, 0x77);
						}
						if (c === end) break;
					}
					cend = out.length;
				}
				out.push(0x7c, 0xc6, 0x08, 0x67, 0xe6, 0x38, 0xcc, VWRAP & 255, VWRAP >> 8);
			}
			out.length = cend;
			out.push(0xc9);
		}
	}
	return Buffer.from(out);
}

if (require.main === module) {
	var a = process.argv.slice(2), raw = false;
	if (a[0] === '--raw') { raw = true; a.shift(); }
	if (a.length !== 3) { console.log('node tools/sprcomp.js [--raw] MODE in.spr out'); process.exit(1); }
	var mode = parseInt(a[0], 10);
	if ([0, 1, 2].indexOf(mode) < 0) { console.log('MODE: 0, 1 or 2'); process.exit(1); }
	var o = compile(readSpr(fs.readFileSync(a[1])), mode, raw);
	if (o.length > 16384) { console.log(a[1] + ': ' + o.length + ' bytes: more than 16K (an S: entry is one page)'); process.exit(1); }
	fs.writeFileSync(a[2], o);
	console.log(a[2] + ': ' + o.length + ' bytes');
}
module.exports = { readSpr: readSpr, compile: compile, H: H, VERSION: VERSION, VWRAP: VWRAP };
