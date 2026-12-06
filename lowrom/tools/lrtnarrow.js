// tools/lrtnarrow.js - a timings file (docs/timings/*.txt, from lrtime.py --compare) set out
// for a narrow screen: a routine's name on one line, its two times and the ratio on the next,
// so nothing wraps on a phone or in a font that isn't fixed width.
// © 2026 Cyborg Unicorn Pty Ltd
//   node tools/lrtnarrow.js docs/timings/FILE.txt > FILE_narrow.txt
'use strict';
var fs = require('fs');
var lines = fs.readFileSync(process.argv[2], 'utf8').split(/\r?\n/), out = [], word = '';
lines.forEach(function (l) {
	var m = /^(.*?\S)\s{2,}(\d+)\s+(\d+)\s+(\d+\.\d+)\s*$/.exec(l);          // a table row
	var b = /^(.*?\S)\s{2,}(\d+)\s+([\d-]+)\s*$/.exec(l);                      // a row with no ratio
	if (/^TABLE 1/.test(l)) word = 'slower';
	else if (/^TABLE 2/.test(l)) word = 'faster';
	else if (/^(THE INTERRUPT|BASIC 1\.1 PROGRAM)/.test(l)) word = '';
	if (/^-+$/.test(l) || /^(routine|test)\s/.test(l) || /^\s+Amstrad\s+new/.test(l)) return;
	if (m) out.push(m[1], '   ' + m[2] + ' > ' + m[3] + '  (' + (m[4] === '1.00' ? 'same' : m[4] + 'x ' + word) + ')');
	else if (b) out.push(b[1], '   ' + b[2] + ' > ' + b[3]);
	else out.push(l);
});
console.log('(each routine: its name, then Amstrad ROM > new ROM)\n\n' + out.join('\n'));
