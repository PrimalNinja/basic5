// tools/mkhelp.js - packs BASIC5's error messages and online help (CAT HELP) for the
// BASIC5X.DATA ROMs: src/x/help/help.txt, words.txt and errors.txt into src/x/help/gen_en.asm,
// gen_fr.asm and gen_es.asm (included by src/x/data.asm, data_fr.asm, data_es.asm).
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/mkhelp.js          (tools/xbuild.js runs it first)
//
// It checks that every keyword (tools/keywords.txt) and every command the reference lists
// (docs/BASIC5-REFERENCE.txt) has a line in help.txt, and stops if one hasn't.
// The text is packed with a dictionary of 128 pieces (the ones that save most): a byte from
// &80 up in a line is piece number byte - &80. Layout of a gen file:
//   Dict     the pieces, end to end, each one's last character with bit 7 set
//   Errors   message 0 (an unknown number's), 1, 2 ... each packed, a 0 after it
//   Index    for each word: its name (last character with bit 7 set), then the address of its
//            lines; a 0 ends it
//   Hnnn     a word's lines, packed, a 13 between lines and a 0 after the last
'use strict';
var fs = require('fs'), path = require('path');
var ROOT = path.join(__dirname, '..'), H = path.join(ROOT, 'src', 'x', 'help');
function rd(f) { return fs.readFileSync(f, 'latin1').replace(/\r/g, '').split('\n'); }
function data(f) { return rd(path.join(H, f)).filter(function (l) { return l && l[0] != '#'; }); }

var help = data('help.txt').map(function (l) { var p = l.split('\t'); if (p.length != 2) throw new Error('help.txt: ' + l); return p; });
var words = {}; data('words.txt').forEach(function (l) { var p = l.split('\t'); if (p.length != 3) throw new Error('words.txt: ' + l); words[p[0]] = [p[0], p[1], p[2]]; });
var errs = [], inword = null; data('errors.txt').forEach(function (l) { var p = l.split('\t'); if (p.length != 4) throw new Error('errors.txt: ' + l); if (p[0] == 'in') inword = p.slice(1); else errs[+p[0]] = p.slice(1); });
if (!inword) throw new Error('errors.txt: no "in"');
for (var i = 0; i < errs.length; i++) if (!errs[i]) throw new Error('errors.txt: no message ' + i);

// every keyword and every reference command has its help
var have = {}; help.forEach(function (p) { have[p[0]] = 1; });
var missing = [];
rd(path.join(ROOT, 'tools', 'keywords.txt')).forEach(function (l) {
	var m = /^\S+\s+(\S+)/.exec(l); if (m && l[0] != '#' && !have[m[1]]) missing.push(m[1]);
});
var ref = rd(path.join(ROOT, 'docs', 'BASIC5-REFERENCE.txt')), at = ref.indexOf('Command reference');
for (var n = at + 1; n < ref.length && !/^Start-up\t/.test(ref[n]); n++) {       // (a syntax line starts with a word in capitals)
	var w = /^[A-Z][A-Z0-9$]+(?=[ (=]|$)/.exec(ref[n]); if (w && !have[w[0]] && missing.indexOf(w[0] + ' (the reference)') < 0) missing.push(w[0] + ' (the reference)');
}
if (missing.length) { console.log('mkhelp: no help for ' + missing.join(', ')); process.exit(1); }

var LANGS = ['en', 'fr', 'es'];
LANGS.forEach(function (lang, li) {
	// the lines in this language: a name in small letters is put into it
	var keys = [], lines = {};
	help.forEach(function (p) {
		var s = p[1].replace(/[a-z]+/g, function (w) { return words[w] ? words[w][li] : w; });
		if (s.length > 110) throw new Error('too long (' + lang + '): ' + s);
		if (/[^\x20-\x7e]/.test(s)) throw new Error('not plain ASCII: ' + s);
		if (!lines[p[0]]) { lines[p[0]] = []; keys.push(p[0]); }
		lines[p[0]].push(s);
	});
	keys.sort();
	var em = errs.map(function (e) { if (/[^\x20-\x7e]/.test(e[li])) throw new Error('not plain ASCII: ' + e[li]); return e[li]; });
	var nerr = em.length - 1; em.push(inword[li]);          // (the " in " word: the message after the last, asked for as 254)
	// every piece of text, to pack
	var texts = em.slice(); keys.forEach(function (k) { lines[k].forEach(function (l) { texts.push(l); }); });
	var T = texts.map(function (t) { return t.split('').map(function (c) { return c.charCodeAt(0); }); });
	var dict = [];
	for (var d = 0; d < 128; d++) {
		var count = {};
		T.forEach(function (t) {
			for (var len = 2; len <= 14; len++) for (var i = 0; i + len <= t.length; i++) {
				var ok = true; for (var j = i; j < i + len; j++) if (t[j] >= 128) { ok = false; break; }
				if (!ok) continue;
				var s = String.fromCharCode.apply(null, t.slice(i, i + len));
				count[s] = (count[s] || 0) + 1;
			}
		});
		var best = null, save = 0;
		Object.keys(count).forEach(function (s) {
			// (overlaps of a piece with itself are counted high; it is close enough to choose by)
			var v = count[s] * (s.length - 1) - s.length;
			if (v > save) { save = v; best = s; }
		});
		if (!best) break;
		dict.push(best);
		var b = best.split('').map(function (c) { return c.charCodeAt(0); });
		T = T.map(function (t) {
			var o = [];
			for (var i = 0; i < t.length;) {
				var hit = i + b.length <= t.length; for (var j = 0; hit && j < b.length; j++) if (t[i + j] != b[j]) hit = false;
				if (hit) { o.push(128 + d); i += b.length; } else o.push(t[i++]);
			}
			return o;
		});
	}
	function db(a) { var o = []; for (var i = 0; i < a.length; i += 16) o.push('\t\tdb ' + a.slice(i, i + 16).map(function (x) { return '#' + ('0' + x.toString(16)).slice(-2); }).join(',')); return o.join('\n'); }
	function hi(s) { var a = s.split('').map(function (c) { return c.charCodeAt(0); }); a[a.length - 1] |= 128; return a; }
	var out = ['; made by tools/mkhelp.js from src/x/help/*.txt (do not edit): the ' + ['English', 'French', 'Spanish'][li] + ' text'];
	out.push('ERR_MAX\t\tequ ' + nerr);
	var bytes = 0, a;
	out.push('Dict:'); a = []; dict.forEach(function (s) { a = a.concat(hi(s)); }); out.push(db(a)); bytes += a.length;
	out.push('Errors:'); a = []; var ti = 0; em.forEach(function () { a = a.concat(T[ti++], [0]); }); out.push(db(a)); bytes += a.length;
	out.push('Index:');
	keys.forEach(function (k, n) { out.push(db(hi(k))); out.push('\t\tdw H' + n); bytes += k.length + 2; });
	out.push('\t\tdb 0'); bytes++;
	keys.forEach(function (k, n) {
		a = []; lines[k].forEach(function (l, j) { if (j) a.push(13); a = a.concat(T[ti++]); }); a.push(0);
		out.push('H' + n + ':'); out.push(db(a)); bytes += a.length;
	});
	fs.writeFileSync(path.join(H, 'gen_' + lang + '.asm'), out.join('\n') + '\n');
	var plain = texts.reduce(function (s, t) { return s + t.length + 1; }, 0);
	console.log('mkhelp: ' + lang + ': ' + keys.length + ' words, ' + (texts.length - em.length) + ' lines, ' + em.length + ' messages: ' + plain + ' bytes of text packed into ' + bytes);
});
