#!/usr/bin/env node
// Builds the tracker. Needs Node 18 or later, nothing else.
//
//   src/apps/tracker/build.js                 writes lib/tracker.com
//   src/apps/tracker/build.js tracker.asm     writes the whole program as one source file
'use strict';
const fs = require('fs'), path = require('path');
const { assemble } = require('../../../build/asm8080.js');
const { voices, data } = require('./tables.js'), song = require('./song.js');

const read = name => fs.readFileSync(path.join(__dirname, name), 'latin1');
const bytes = [...song];
let source = read('tracker.asm').replace(/^;VOICES\n/m, () => voices) + data + read('vars.asm');
for (let i = 0; i < bytes.length; i += 24) source += `        DB      ${bytes.slice(i, i + 24).join(',')}\n`;
source += 'SONGEN:\n        END\n';

module.exports = { program: assemble(source), source };

if (require.main === module) {
  const file = process.argv[2] || path.join(__dirname, '../../../lib/tracker.com');
  fs.writeFileSync(file, /\.asm$/i.test(file) ? Buffer.from(source, 'latin1') : module.exports.program.bytes);
  console.log(`${path.relative('.', file)}: ${fs.statSync(file).size} bytes`);
}
