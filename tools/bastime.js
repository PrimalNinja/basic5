// tools/bastime.js - how long BASIC statements and functions take: BASIC5 against BASIC 1.1.
// One BASIC program (made here) times each statement in a FOR loop (TIME before and after), less
// an empty loop's time, and is run on BASIC 1.1 and on BASIC5, both on the Amstrad firmware.
// Writes two tables: where BASIC5 is slower, where it's the same or faster. Times in microseconds
// a statement. With --lower a third run is made, BASIC5 on the new lower ROM
// (lowrom/build/lowrom.rom), and its times go in a column of their own.
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/bastime.js [out.txt] [--lower]          (default build/bastime.txt)
'use strict';
var fs = require('fs'), path = require('path'), cp = require('child_process');
var ROOT = path.join(__dirname, '..'), B = path.join(ROOT, 'build');
var out = process.argv.slice(2).filter(function (x) { return x !== '--lower'; })[0] || path.join(B, 'bastime.txt');

// [name, statement, loops] - each statement runs inside FOR i=1 TO loops (500 if not given).
// Set up first: b=7.5, c=3.25, b%=7, c%=3, b$="ABCDEF", c$="xyz", x(10), y(5,5), FNf.
var T = [
	['empty FOR loop', '', 2000],
	['a=1', 'a=1'], ['a%=1', 'a%=1'], ['a=b', 'a=b'],
	['a=b+c', 'a=b+c'], ['a=b-c', 'a=b-c'], ['a=b*c', 'a=b*c'], ['a=b/c', 'a=b/c'], ['a=b^3', 'a=b^3'],
	['a%=b%+c%', 'a%=b%+c%'], ['a%=b%*c%', 'a%=b%*c%'], ['a=b\\c', 'a=b\\c'], ['a=b MOD c', 'a=b MOD c'],
	['a=b=c (compare)', 'a=b=c'],
	['SQR', 'a=SQR(b)'], ['SIN', 'a=SIN(b)'], ['COS', 'a=COS(b)'], ['TAN', 'a=TAN(b)'], ['ATN', 'a=ATN(b)'],
	['EXP', 'a=EXP(b)'], ['LOG', 'a=LOG(b)'], ['LOG10', 'a=LOG10(b)'], ['INT', 'a=INT(b)'], ['FIX', 'a=FIX(b)'],
	['ABS', 'a=ABS(b)'], ['SGN', 'a=SGN(b)'], ['RND', 'a=RND'], ['ROUND', 'a=ROUND(b,2)'],
	['MAX', 'a=MAX(b,c)'], ['MIN', 'a=MIN(b,c)'], ['PI', 'a=PI'],
	['a$="ABC"', 'a$="ABC"'], ['a$=b$+c$', 'a$=b$+c$'], ['LEFT$', 'a$=LEFT$(b$,2)'], ['RIGHT$', 'a$=RIGHT$(b$,2)'],
	['MID$', 'a$=MID$(b$,2,3)'], ['LEN', 'a=LEN(b$)'], ['VAL', 'a=VAL("123.5")'], ['STR$', 'a$=STR$(b)'],
	['CHR$', 'a$=CHR$(65)'], ['ASC', 'a=ASC(b$)'], ['INSTR', 'a=INSTR(b$,"E")'], ['UPPER$', 'a$=UPPER$(c$)'],
	['LOWER$', 'a$=LOWER$(b$)'], ['STRING$', 'a$=STRING$(10,"*")'], ['SPACE$', 'a$=SPACE$(10)'],
	['HEX$', 'a$=HEX$(255)'], ['BIN$', 'a$=BIN$(5)'], ['DEC$', 'a$=DEC$(b,"##.##")'],
	['a$=b$ (compare)', 'a=(b$=c$)'],
	['IF THEN (true)', 'IF b>1 THEN a=1'], ['IF THEN ELSE (false)', 'IF b<1 THEN a=1 ELSE a=2'],
	['GOSUB/RETURN', 'GOSUB 9000'], ['ON GOSUB', 'ON 1 GOSUB 9000'], ['WHILE/WEND', 'w=0:WHILE w<1:w=1:WEND'],
	['FOR/NEXT 10', 'FOR j=1 TO 10:NEXT'],
	['x(5)=i', 'x(5)=i'], ['a=x(5)', 'a=x(5)'], ['y(2,3)=i', 'y(2,3)=i'],
	['RESTORE+READ', 'RESTORE 9100:READ a'], ['DEF FN call', 'a=FNf(b)'],
	['PEEK', 'a=PEEK(&C000)'], ['POKE', 'POKE &C000,0'], ['TIME', 'a=TIME'],
	['INKEY$', 'a$=INKEY$'], ['INKEY', 'a=INKEY(1)'], ['JOY', 'a=JOY(0)'],
	['LOCATE', 'LOCATE 1,1'], ['PRINT "HELLO";', 'LOCATE 1,1:PRINT "HELLO";'], ['PRINT b;', 'LOCATE 1,1:PRINT b;'],
	['PEN', 'PEN 1'], ['PAPER', 'PAPER 0'], ['POS', 'a=POS(#0)'], ['VPOS', 'a=VPOS(#0)'],
	['PLOT', 'PLOT 100,100'], ['MOVE', 'MOVE 100,100'], ['DRAW short', 'MOVE 0,0:DRAW 20,20'],
	['DRAWR', 'MOVE 0,0:DRAWR 10,10'], ['TEST', 'a=TEST(100,100)'], ['XPOS', 'a=XPOS'],
	['GRAPHICS PEN', 'GRAPHICS PEN 1'], ['ORIGIN', 'ORIGIN 0,0'],
	['DRAW corner to corner', 'MOVE 0,0:DRAW 639,399', 50], ['TAG PRINT', 'TAG:MOVE 0,100:PRINT "A";:TAGOFF', 100],
	['CLG', 'CLG', 20], ['CLS', 'CLS', 20], ['FILL screen', 'MOVE 320,200:FILL 1+(i AND 1)', 4],
	['INK', 'INK 1,24'], ['BORDER', 'BORDER 1'], ['MODE', 'MODE 2', 10],
];

function program() {
	var L = ['10 MODE 2:DEFINT i,j,k:DIM r(' + T.length + '),x(10),y(5,5):DEF FNf(v)=v*2+1',
		'20 b=7.5:c=3.25:b%=7:c%=3:b$="ABCDEF":c$="xyz":RANDOMIZE 1'];
	T.forEach(function (t, k) {
		var n = t[2] || 500;
		L.push((100 + k * 10) + ' t=TIME:FOR i=1 TO ' + n + (t[1] ? ':' + t[1] : '') + ':NEXT:r(' + k + ')=TIME-t');
	});
	L.push('8000 MODE 2:INK 1,24:BORDER 1:FOR k=0 TO ' + (T.length - 1) + ':PRINT USING "#####";k;r(k);:NEXT:PRINT:PRINT "DONE"');
	L.push('8010 END', '9000 RETURN', '9100 DATA 5');
	return L.join('\r\n') + '\r\n';
}

var tmp = path.join(B, 'test'); fs.mkdirSync(tmp, { recursive: true });
fs.writeFileSync(path.join(tmp, 'BTIME.BAS'), program(), 'latin1');
var dsk = path.join(tmp, 'bastime.dsk');
cp.execFileSync('node', [path.join(__dirname, 'mkdsk.js'), dsk, 'BTIME.BAS=' + path.join(tmp, 'BTIME.BAS') + '@ascii'], { stdio: 'ignore' });
fs.writeFileSync(path.join(tmp, 'bastime.tst'), 'wait 150\ntype run"BTIME|\nuntil Ready 200000\ntext2\n');

function run(name, args) {
	var txt = path.join(tmp, 'bastime_' + name + '.txt');
	cp.execFileSync('python3', [path.join(__dirname, 'b5run.py'), path.join(tmp, 'bastime.tst'), txt, '--disc=' + dsk].concat(args), { stdio: 'ignore', timeout: 7200000 });
	// the results: "#####" fields, 16 to a line (a number, then its time)
	var lines = fs.readFileSync(txt, 'latin1').split('\n'), r = {}, f = [];
	for (var i = lines.indexOf('---- screen ----') + 1; i < lines.length && !/DONE/.test(lines[i]); i++)
		for (var j = 0; j + 5 <= lines[i].length; j += 5) f.push(lines[i].substr(j, 5));
	for (i = 0; i + 1 < f.length; i += 2) if (/\d/.test(f[i]) && /\d/.test(f[i + 1])) r[+f[i]] = +f[i + 1];
	return r;
}
var roms = '--rom=0:' + path.join(B, 'basic5a.rom') + ',1:' + path.join(B, 'basic5b.rom') + ',2:' + path.join(B, 'basic5c.rom') + ',3:' + path.join(B, 'basic5d.rom');
var LOWER = process.argv.indexOf('--lower') >= 0;
console.log('BASIC 1.1 ...'); var r11 = run('b11', []);
console.log('BASIC5 ...'); var r5 = run('b5', [roms]);
var r5l = {};
if (LOWER) { console.log('BASIC5 on the new lower ROM ...'); r5l = run('b5l', [roms, '--lower=' + path.join(ROOT, 'lowrom', 'build', 'lowrom.rom')]); }

// microseconds a statement: (its time - the empty loop's for as many) / loops (TIME: 1/300 s)
function us(r, k) {
	if (r[k] === undefined || r[0] === undefined) return null;
	var n = T[k][2] || 500, base = r[0] / T[0][2] * n;
	return Math.max(0, Math.round((r[k] - base) / n * 1e6 / 300));
}
var rows = [];
for (var k = 1; k < T.length; k++) rows.push({ name: T[k][0], a: us(r11, k), b: us(r5, k), c: us(r5l, k) });
function pad(s, n, left) { s = String(s); while (s.length < n) s = left ? s + ' ' : ' ' + s; return s; }
function table(title, list, slower) {
	var s = title + '\n\n' + pad('statement', 26, true) + pad('BASIC 1.1', 11) + pad('BASIC5', 11) + pad(slower ? 'x slower' : 'x faster', 10) + (LOWER ? pad('BASIC5+lower', 14) : '') + '\n' + new Array(LOWER ? 73 : 59).join('-') + '\n';
	list.forEach(function (r) {
		var x = r.a && r.b ? (slower ? r.b / r.a : r.a / r.b).toFixed(2) : '';
		s += pad(r.name, 26, true) + pad(r.a, 11) + pad(r.b, 11) + pad(x, 10) + (LOWER ? pad(r.c === null ? '-' : r.c, 14) : '') + '\n';
	});
	return s;
}
var ok = rows.filter(function (r) { return r.a !== null && r.b !== null; });
var slow = ok.filter(function (r) { return r.b > r.a * 1.02; }).sort(function (p, q) { return q.b / (q.a || 1) - p.b / (p.a || 1); });
var fast = ok.filter(function (r) { return r.b <= r.a * 1.02; }).sort(function (p, q) { return p.b / (p.a || 1) - q.b / (q.a || 1); });
var txt = 'BASIC5 against BASIC 1.1, both on the Amstrad firmware; microseconds a statement (lower is\n' +
	'faster; the empty loop\'s time taken off).' + (LOWER ? ' BASIC5+lower: BASIC5 on the new lower ROM.' : '') + '\n' +
	'(Within 2% counts as the same.)\n\n' +
	table('TABLE 1 - where BASIC5 is slower (' + slow.length + ')', slow, true) + '\n' +
	table('TABLE 2 - where BASIC5 is the same or faster (' + fast.length + ')', fast, false);
var miss = rows.filter(function (r) { return r.a === null || r.b === null; });
if (miss.length) txt += '\nNo result (the run stopped first): ' + miss.map(function (r) { return r.name; }).join(', ') + '\n';
txt += '\nThe empty FOR loop: BASIC 1.1 ' + Math.round(r11[0] / T[0][2] * 1e6 / 300) + ', BASIC5 ' + Math.round(r5[0] / T[0][2] * 1e6 / 300) +
	(LOWER ? ', BASIC5+lower ' + (r5l[0] === undefined ? '-' : Math.round(r5l[0] / T[0][2] * 1e6 / 300)) : '') + ' microseconds a loop.\n';
fs.writeFileSync(out, txt);
console.log(txt);
