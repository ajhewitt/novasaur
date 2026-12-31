#!/usr/bin/env node
// Builds Grazer. Needs Node 18 or later, nothing else.
//
//   src/games/grazer/build.js                 writes lib/grazer.com
//   src/games/grazer/build.js grazer.asm      writes the whole program as one source file
'use strict';
const fs = require('fs'), path = require('path');
const { assemble } = require('../../../build/asm8080.js');

const source = fs.readFileSync(path.join(__dirname, 'grazer.asm'), 'latin1') + require('./art.js').source;

module.exports = { program: assemble(source) };

if (require.main === module) {
  const file = process.argv[2] || path.join(__dirname, '../../../lib/grazer.com');
  fs.writeFileSync(file, /\.asm$/i.test(file) ? Buffer.from(source, 'latin1') : module.exports.program.bytes);
  console.log(`${path.relative('.', file)}: ${fs.statSync(file).size} bytes`);
}
