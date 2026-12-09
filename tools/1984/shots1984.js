// tools/1984/shots1984.js - the build in build/ started in the 1984 emulator on each machine it
// can be, with s + Enter, CAT HELP MEMORY and MEMORY typed; the screens saved as PNGs in
// build/test/1984 (to look at: nothing is compared).
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/1984/shots1984.js --roms=DIR      (DIR: 1984's roms folder; env ROMS1984 the same)
//
// The machines: a CPC 6128 with 128K, 576K and 1024K (BASIC5 in ROM slots 0-3, the DATA ROM in 9),
// and a 6128 Plus with 1024K and build/basic5.cpr. (A Plus with the Amstrad system cartridge and
// BASIC5 in the ROM slots stops at Amstrad's f1 / f2 menu, and f1 can't be typed through
// run1984.js, so that one is not here.)
'use strict';
var path = require('path'), cp = require('child_process'), fs = require('fs');
var ROOT = path.join(__dirname, '..', '..'), OUT = path.join(ROOT, 'build', 'test', '1984'), roms = process.env.ROMS1984;
process.argv.slice(2).forEach(function (a) { if (/^--roms=/.test(a)) roms = a.slice(7); });
if (!roms) { console.log('node tools/1984/shots1984.js --roms=DIR'); process.exit(1); }
fs.mkdirSync(OUT, { recursive: true });
var TYPED = 's\\ncat help memory\\nmemory\\n', bad = 0;
function shot(name, args) {
	var r = cp.spawnSync('node', [path.join(__dirname, 'run1984.js'), '--roms=' + roms, '--out=' + path.join(OUT, name + '.png'), '--paste=' + TYPED, '--frames=900'].concat(args), { encoding: 'latin1' });
	console.log((r.stdout + r.stderr).trim());
	if (r.status) bad++;
}
[128, 576, 1024].forEach(function (k) { shot('6128_' + k + 'K_romslots', ['--model=6128', '--ram=' + k]); });
shot('6128plus_1024K_cartridge', ['--model=6128plus', '--ram=1024', '--cart=' + path.join(ROOT, 'build', 'basic5.cpr')]);
process.exit(bad ? 1 : 0);
