#!/usr/bin/env node
// Puts the emulator, the ROM and the programs into one HTML file.
//
//   emulator/build.js [rom.hex] [page.html]
//
// Without arguments it takes build/output/rom.hex, the result of make_rom, and writes
// build/output/emulator.html. Needs Node 18 or later and nothing else.
'use strict';
const fs = require('fs'), path = require('path');
const { execFileSync } = require('child_process');
const { readRom } = require('./rom.js');
const programs = require('./programs.js');

const here = __dirname, root = path.join(here, '..');
const REPO = 'https://github.com/ajhewitt/novasaur';
const romFile = process.argv[2] || path.join(root, 'build/output/rom.hex');
const pageFile = process.argv[3] || path.join(root, 'build/output/emulator.html');

const base64 = bytes => Buffer.from(bytes).toString('base64');

// A source file without its last line for Node (module.exports)
function source(name) {
  return fs.readFileSync(path.join(here, name), 'utf8').replace(/^if \(typeof module.*\n?/m, '');
}

function version() {
  try {
    const git = (...args) => execFileSync('git', ['-C', root, ...args], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }).trim();
    return git('log', '-1', '--format=%h, %cs') + (git('status', '--porcelain', '-uno') ? ', with changes' : '');
  } catch (e) {
    return 'unknown version';
  }
}

if (!fs.existsSync(romFile)) {
  console.error(`${path.relative('.', romFile)} is missing. Run make_rom first (it writes the file before it looks for the programmer).`);
  process.exit(1);
}

const found = programs
  .map(p => ({ ...p, path: path.join(root, 'lib', p.file.toLowerCase()) }))
  .filter(p => fs.existsSync(p.path))
  .map(({ path: file, ...p }) => ({ ...p, data: base64(fs.readFileSync(file)) }));

const parts = {
  '/*CORE*/': source('novasaur.js'),
  '/*PS2*/': source('ps2.js'),
  '/*DISASM*/': source('disasm.js'),
  '/*ROM*/': base64(readRom(romFile)),
  '/*PROGRAMS*/': JSON.stringify(found),
  '/*VERSION*/': version(),
  '/*REPO*/': REPO
};
let page = source('page.html');
for (const [mark, text] of Object.entries(parts)) {
  if (!page.includes(mark)) throw new Error('page.html has no ' + mark);
  page = page.split(mark).join(text);
}
fs.mkdirSync(path.dirname(pageFile), { recursive: true });
fs.writeFileSync(pageFile, page);
console.log(`${path.relative('.', pageFile)}: ${Math.round(page.length / 1024)} KB, with ${found.map(p => p.name).join(', ') || 'no programs'}`);
