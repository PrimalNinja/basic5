// tools/mksprites.js - the sprite example's images (.SPR, 4 bits a pixel: pens 1-15, 0 clear),
// drawn here so they can be made again: BALL (16 x 16, 4 frames: a ball whose highlight turns),
// MAN (16 x 16, 2 frames: walking), ROCK (24 x 24, 2 frames: too big for a hardware sprite),
// STAR (8 x 8, 1 frame: for stamps), TILE (16 x 16, 2 frames: a level's bricks and blocks, for
// stamps) and LAMP (8 x 16, 3 frames: a lantern whose flame flickers, stamped again to animate it:
// every pixel set, pen 5 (black) round it, so a frame covers the last).
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/mksprites.js OUTDIR
'use strict';
var fs = require('fs'), path = require('path');
var out = process.argv[2] || '.';
fs.mkdirSync(out, { recursive: true });

// a .SPR: "SPR" 1, w h frames bpp, hit box x y w h, delay, steps (words), then the frames
function spr(name, w, h, frames, opt) {
	opt = opt || {};
	var seq = opt.seq || [], hb = opt.hb || [0, 0, 0, 0];
	var head = Buffer.from([0x53, 0x50, 0x52, 1, w, h, frames.length, 4, hb[0], hb[1], hb[2], hb[3], opt.delay || 1, seq.length]);
	var steps = Buffer.alloc(seq.length * 2);
	seq.forEach(function (v, i) { steps.writeInt16LE(v, i * 2); });
	var pix = Buffer.alloc(frames.length * w * h / 2);
	frames.forEach(function (f, k) {
		for (var i = 0; i < w * h; i += 2) pix[(k * w * h + i) >> 1] = ((f[i] & 15) << 4) | (f[i + 1] & 15);
	});
	fs.writeFileSync(path.join(out, name), Buffer.concat([head, steps, pix]));
}
function frame(w, h, fn) {
	var f = [];
	for (var y = 0; y < h; y++) for (var x = 0; x < w; x++) f.push(fn(x, y) || 0);
	return f;
}
// BALL: pen 1 body, pen 2 its highlight going round, pen 3 its rim
var balls = [];
for (var k = 0; k < 4; k++) {
	var a = k * Math.PI / 2, hx = 7.5 + Math.cos(a) * 3.5, hy = 7.5 + Math.sin(a) * 3.5;
	balls.push(frame(16, 16, function (x, y) {
		var d = Math.hypot(x - 7.5, y - 7.5);
		if (d > 7.6) return 0;
		if (Math.hypot(x - hx, y - hy) < 2.2) return 2;
		return d > 6.4 ? 3 : 1;
	}));
}
spr('BALL.SPR', 16, 16, balls, { hb: [2, 2, 12, 12], delay: 4 });
// MAN: pen 3 head, pen 1 body, pen 2 legs (two steps)
function man(step) {
	return frame(16, 16, function (x, y) {
		if (y < 5) return (Math.hypot(x - 7.5, y - 2.5) < 2.6) ? 3 : 0;
		if (y < 11) return (x >= 5 && x <= 10) ? 1 : ((y === 6 || y === 7) && x >= 2 && x <= 13 ? 1 : 0);
		var l = step ? [4, 11] : [6, 9];
		return (x === l[0] || x === l[0] + 1 || x === l[1] || x === l[1] - 1) ? 2 : 0;
	});
}
spr('MAN.SPR', 16, 16, [man(0), man(1)], { delay: 8 });
// ROCK: 24 x 24, pens 1 and 3, a lumpy outline that turns a little between its frames
function rock(t) {
	return frame(24, 24, function (x, y) {
		var a = Math.atan2(y - 11.5, x - 11.5), r = 9 + 2 * Math.sin(a * 5 + t);
		var d = Math.hypot(x - 11.5, y - 11.5);
		if (d > r) return 0;
		return d > r - 2 ? 3 : 1;
	});
}
spr('ROCK.SPR', 24, 24, [rock(0), rock(0.6)], { delay: 10 });
// STAR: 8 x 8, pen 2 (stamps)
spr('STAR.SPR', 8, 8, [frame(8, 8, function (x, y) {
	var dx = Math.abs(x - 3.5), dy = Math.abs(y - 3.5);
	return (dx < 1 || dy < 1 || Math.abs(dx - dy) < 0.8) && Math.max(dx, dy) < 4 ? 2 : 0;
})]);
// TILE: 16 x 16, every pixel set (a stamp covers what was there); frame 1 bricks (pen 3, the
// mortar pen 5, black), frame 2 a block (pen 2, its edge pen 1)
spr('TILE.SPR', 16, 16, [frame(16, 16, function (x, y) {
	if (y % 8 === 7) return 5;
	var off = (y >> 3) & 1 ? 4 : 0;
	return ((x + off) % 8 === 7) ? 5 : 3;
}), frame(16, 16, function (x, y) {
	if (x === 0 || y === 0 || x === 15 || y === 15) return 1;
	return ((x + y) & 3) ? 2 : 1;
})]);
// LAMP: 8 x 16, pen 4 its frame, the flame pens 1 and 3 (three shapes), pen 5 the rest
function lamp(k) {
	var arrF = [[2, 5, 6, 12], [3, 5, 5, 12], [2, 4, 7, 12]][k];
	return frame(8, 16, function (x, y) {
		if (y < 2) return (x === 3 || x === 4) ? 4 : 5;
		if (y === 2 || y === 13) return (x >= 1 && x <= 6) ? 4 : 5;
		if (y > 13) return (x >= 2 && x <= 5) ? 4 : 5;
		if (x === 1 || x === 6) return 4;
		if (x < 1 || x > 6) return 5;
		if (x >= arrF[0] && x <= arrF[1] && y >= arrF[2] && y <= arrF[3]) return (y > 9) ? 3 : 1;
		return 5;
	});
}
spr('LAMP.SPR', 8, 16, [lamp(0), lamp(1), lamp(2)], { delay: 6 });
console.log('BALL.SPR MAN.SPR ROCK.SPR STAR.SPR TILE.SPR LAMP.SPR -> ' + out);
