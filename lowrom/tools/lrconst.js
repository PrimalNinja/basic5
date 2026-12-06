// tools/lrconst.js - makes src/mconst.asm: the lower ROM maths pack's constants (5-byte reals).
// The functions give the 6128 firmware's results bit for bit, so the constants are its own
// values (a series' coefficients are fitted ones, not the plain series'): they are held here
// as their bytes, each with what it is.
// © 2026 Cyborg Unicorn Pty Ltd
//   node tools/lrconst.js
'use strict';
var fs = require('fs'), path = require('path');
function val(h) {                            // a real's bytes -> its value (for the note)
	var b = h.split(' ').map(function (x) { return parseInt(x, 16); });
	if (!b[4]) return 0;
	var m = ((b[3] | 0x80) * 16777216 + b[2] * 65536 + b[1] * 256 + b[0]) / 4294967296;
	return (b[3] & 0x80 ? -1 : 1) * m * Math.pow(2, b[4] - 128);
}
function defb(h, note) {
	return '        defb    ' + h.split(' ').map(function (x) { return '$' + x; }).join(',') + '   ;' + (note || val(h)) + '\n';
}
function one(name, h, note) { return name + ':\n' + defb(h, note); }
function series(name, list, note) {          // the count, then the coefficients, the top term's first
	return ';' + note + '\n' + name + ':\n        defb    ' + list.length + '\n' + list.map(function (h) { return defb(h); }).join('');
}
var out = ';; mconst.asm - the maths pack\'s constants (made by tools/lrconst.js: don\'t edit).\n\n';
out += one('x_one', '00 00 00 00 81', '1');
out += one('x_half', '00 00 00 00 80', '1/2');
out += one('x_pi', 'a2 da 0f 49 82', 'pi');
out += 'x_pow10:\n';
['00 00 00 20 84', '00 00 00 48 87', '00 00 00 7a 8a', '00 00 40 1c 8e', '00 00 50 43 91', '00 00 24 74 94',
 '00 80 96 18 98', '00 20 bc 3e 9b', '00 28 6b 6e 9e', '00 f9 02 15 a2', '40 b7 43 3a a5', '10 a5 d4 68 a8',
 '2a e7 84 11 ac'].forEach(function (h, i) { out += defb(h, '10^' + (i + 1)); });
out += one('x_d8', 'f0 1f bc 3e 96', 'number-to-text: scaled up while below this');
out += one('x_d9', 'fe 27 6b 6e 9e', '10^9 - 1/2: and down while not below this');
out += one('x_sqrth', '34 f3 04 35 80', 'sqrt(1/2)');
out += one('x_ln2', 'f8 17 72 31 80', 'ln 2');
out += one('x_log2', '85 9a 20 1a 7f', 'log10 2');
out += series('x_logser', ['4c 4b 57 5e 7f', '0d 08 9b 13 80', '23 93 38 76 80', '20 3b aa 38 82'],
	'log2 f = t P(t^2), t = (f - 1) / (f + 1)');
out += one('x_exp_hi', 'c7 33 0f 30 87', 'e^x: too big from here');
out += one('x_exp_lo', 'f8 17 72 b1 87', 'and 0 below this');
out += one('x_rln2', '29 3b aa 38 81', '1/ln 2');
out += series('x_expp', ['f4 32 eb 0f 73', '08 b8 d5 52 7b', '00 00 00 00 80'], '2^f = 1/2 + f Q(f^2) / (P(f^2) - f Q(f^2)), doubled: P');
out += series('x_expq', ['09 60 de 01 78', 'f8 17 72 31 7e'], 'and Q');
out += one('x_rpi', '6e 83 f9 22 7f', '1/pi');
out += one('x_r180', 'b6 60 0b 36 79', '1/180');
out += one('x_d2r', '13 35 fa 0e 7b', 'pi/180');
out += one('x_r2d', 'd3 e0 2e 65 86', '180/pi');
out += series('x_sinser', ['1b 2d 1a e6 6e', 'f8 fb 07 28 74', '01 89 68 99 79', 'e1 df 35 23 7d', '28 e7 5d a5 80', 'a2 da 0f 49 81'],
	'sin(q pi/2) = q P(q^2), q from -1 to 1');
out += one('x_pio2', 'a2 da 0f 49 81', 'pi/2');
out += series('x_atnser', ['ff c1 03 0f 77', '83 fc e8 eb 79', '6f ca 78 36 7b', 'd5 3e b0 b5 7c', 'b0 c1 8b 09 7d', 'af e8 32 b4 7d',
	'74 6c 65 62 7d', 'd1 f5 37 92 7e', '7a c3 cb 4c 7e', '83 a7 aa aa 7f', 'fe ff ff 7f 80'], 'atn t = t P(t^2), t from 0 to 1');
fs.writeFileSync(path.join(__dirname, '..', 'src', 'mconst.asm'), out);
console.log('mconst.asm made');
