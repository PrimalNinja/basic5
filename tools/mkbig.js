// tools/mkbig.js - writes test/bas/BIG.bas: a program bigger than one 16K block (BASIC5 keeps
// the program in five 16K blocks; this makes it cross them). Each line adds to a, and the
// last lines print it, GOSUB to the far end and back, and READ DATA from across the blocks.
// © 2026 Cyborg Unicorn Pty Ltd
'use strict';
var fs = require('fs'), path = require('path');
var L = ['10 REM a program over several 16K blocks', '20 a=0:GOSUB 9000:PRINT "back from 9000"'];
var STEP = +(process.argv[2] || 14), OUT = process.argv[3] || path.join(__dirname, '..', 'test', 'bas5', 'BIG.bas');
for (var n = 100; n < 7000; n += STEP) {
	L.push(n + ' a=a+1:REM ' + 'x'.repeat(40 + (n % 23)) + ' end of line ' + n);
}
L.push('7000 PRINT "a=";a');
L.push('7010 RESTORE 8000:s=0:FOR i=1 TO 5:READ v:s=s+v:NEXT:PRINT "data";s');
L.push('7020 PRINT "done":END');
L.push('8000 DATA 1,2,3,4,5');
L.push('9000 PRINT "at 9000":RETURN');
fs.writeFileSync(OUT, L.join('\n') + '\n');
console.log('BIG.bas: ' + L.length + ' lines, ' + L.join('\n').length + ' bytes');
