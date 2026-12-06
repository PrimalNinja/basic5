// guidemo.js - makes examples/gui's demonstration screens: DEMO.VDU (the VDU protocol's word form)
// and DEMOL.VDU (its letter form), the same picture - a menu bar, two windows, a pull-down menu,
// a status line - for MODE 9's GRAPHICS READ.     node tools/guidemo.js
// © 2026 Cyborg Unicorn Pty Ltd
'use strict';
var fs = require('fs'), path = require('path');
var W = [], L = [];                                   // the word form's lines, the letter form's
function q(t) { return '"' + t.replace(/\\/g, '\\\\').replace(/"/g, '\\"') + '"'; }
function cmd(word, letter, nums, text) {
	W.push(word + (nums.length ? ' ' + nums.join(' ') : '') + (text !== undefined ? ' ' + text : ''));
	L.push(letter + nums.join(',') + (text !== undefined ? q(text) : ''));
}
function at(x, y, t, inv) {
	if (inv) { cmd('PEN', 'f', [0]); cmd('PAPER', 'a', [1]); }
	cmd('LOCATE', 'l', [x, y]);
	W.push('PRINT ' + t + ';'); L.push('t' + q(t));
	if (inv) { cmd('PEN', 'f', [1]); cmd('PAPER', 'a', [0]); }
}
function rep(c, n) { return new Array(n + 1).join(c); }
var H = '\x9a', V = '\x95', TL = '\x96', TR = '\x9c', BL = '\x93', BR = '\x99';
function win(l, t, r, b, title, active) {
	var y, w = r - l + 1;
	cmd('GPEN', 'g', [1]);                               // its shadow: a filled box a cell right and down
	cmd('FILL', 'u', [l * 8, 400 - (b + 1) * 16, w * 8, (b - t + 1) * 16]);
	cmd('WINDOW', 'w', [l, r, t, b]); cmd('CLS', 'c', []); cmd('WINDOW', 'w', [1, 80, 1, 25]);   // its inside: cleared
	if (active) { at(l, t, ' \xcb ' + title + rep(' ', w - 3 - title.length), true); }
	else { at(l, t, TL + H + ' ' + title + ' ' + rep(H, w - 5 - title.length) + TR); }
	for (y = t + 1; y < b; y++) { at(l, y, V); at(r, y, V); }
	at(l, b, BL + rep(H, w - 2) + BR);
}
cmd('MODE', 'm', [2]);
W.push('TITLE BASIC5 MODE 9'); L.unshift('-"vdu1","BASIC5 MODE 9"');
cmd('INK', 'i', [0, 26]); cmd('INK', 'i', [1, 0]); cmd('BORDER', 'b', [26]);
at(1, 1, ' File  Edit  Keys  Network  Window  Help' + rep(' ', 27) + 'BASIC5 23:35 ', true);
at(1, 25, ' PI: 4 keys   M4: 192.168.1.20   Slot 1 of 3' + rep(' ', 35), true);
win(4, 3, 45, 18, 'PI:KEYS/', false);
at(6, 5, 'Name            Size   Used');
at(6, 6, rep(H, 38));
[['FRED.DH', '256'], ['BARNEY.DH', '256'], ['BIG.KEY', '70000'], ['HOLIDAY.JPG', '184220'], ['NOTES.TXT', '1204'], ['SWAP.KEY', '256']].forEach(function(f, i) {
	var s = f[0] + rep(' ', 14 - f[0].length) + rep(' ', 8 - f[1].length) + f[1] + '   ' + (f[1] === '256' ? 'swap' : '    ');
	at(6, 7 + i, s + rep(' ', 37 - s.length), i === 0);
});
win(31, 9, 75, 21, 'Send a key', true);
at(33, 11, 'To address:'); at(46, 11, ' 192.168.1.42:6128       ', true);
at(33, 13, 'Key:'); at(46, 13, ' BIG.KEY                 ', true);
at(33, 15, 'Scheme:'); at(46, 15, '(*) HtT   ( ) T   ( ) t');
at(33, 16, '[X] Encode under the swap key');
at(32, 18, rep(H, 43));
at(46, 19, '[  Send  ]', true); at(59, 19, '[ Cancel ]');
cmd('GPEN', 'g', [1]);                                 // drawn with the graphics commands: a box, a circle
cmd('BOX', 'r', [16, 40, 160, 48]); cmd('CIRCLE', 'o', [96, 64, 20]);
cmd('MOVE', 'v', [200, 40]); cmd('DRAW', 'd', [232, 88]); cmd('PLOT', 'x', [240, 64]);
W.push('ZONE send 360 96 80 16'); L.push('z"send",360,96,80,16');
W.push('CHECKPOINT'); L.push('k');
cmd('LOCATE', 'l', [1, 24]);
var dir = path.join(__dirname, '..', 'examples', 'gui');
fs.writeFileSync(path.join(dir, 'DEMO.VDU'), Buffer.from(W.join('\r\n') + '\r\n', 'latin1'));
var out = [], cur = '';                                 // the letter form: several commands a line
L.forEach(function(c) { if (cur.length + c.length + 1 > 120) { out.push(cur); cur = ''; } cur += (cur ? ':' : '') + c; });
out.push(cur);
fs.writeFileSync(path.join(dir, 'DEMOL.VDU'), Buffer.from(out.join('\r\n') + '\r\n', 'latin1'));
console.log('DEMO.VDU ' + W.length + ' lines, ' + fs.statSync(path.join(dir, 'DEMO.VDU')).size + ' bytes; DEMOL.VDU ' + out.length + ' lines, ' + fs.statSync(path.join(dir, 'DEMOL.VDU')).size + ' bytes');
