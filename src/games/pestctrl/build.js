#!/usr/bin/env node
// Builds Pest Ctrl. Needs Node 18 or later, nothing else.
//
//   src/games/pestctrl/build.js                  writes lib/pestctrl.com
//   src/games/pestctrl/build.js pestctrl.asm     writes the program for the kernel bank as one source file
'use strict';
const fs = require('fs'), path = require('path');
const program = require('./program.js');
const makeFile = require('./file.js');

const { image, symbols: S } = program, part = (from, to) => [...image.subarray(from - 0x100, to - 0x100)];
const { com, parts } = makeFile({
  name: 'PEST CTRL', needs: 1, mode: 8, core: image, server: program.server, high: program.high, sound: program.sound,
  front: [...part(S.TKEYS, S.TWAIT - 1), ...part(S.TWAIT, S.TSPACE)] // the page with the keys, and "one moment"
});

module.exports = { file: com, program };

if (require.main === module) {
  const to = process.argv[2] || path.join(__dirname, '../../../lib/pestctrl.com'), source = /\.asm$/i.test(to);
  fs.writeFileSync(to, source ? Buffer.from(program.source, 'latin1') : com);
  console.log(`${path.relative('.', to)}: ${fs.statSync(to).size} bytes`);
  if (!source) console.log('packed: ' + Object.entries(parts).map(([name, size]) => `${name} ${size}`).join(', '));
}
