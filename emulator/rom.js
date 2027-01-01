// Reads a ROM image: Intel HEX from make_rom, or 256 KB of plain bytes.
'use strict';
const fs = require('fs');
const SIZE = 0x40000;

function readRom(file) {
  const data = fs.readFileSync(file);
  if (data.length === SIZE) return new Uint8Array(data);
  const rom = new Uint8Array(SIZE).fill(0xFF);
  let bank = 0, bytes = 0, end = false;
  data.toString('latin1').split(/\r?\n/).forEach((line, n) => {
    if (line[0] !== ':') return;
    const rec = Buffer.from(line.slice(1), 'hex'), [count, high, low, type] = rec;
    if (rec.length !== count + 5 || rec.reduce((a, b) => a + b, 0) & 255) throw new Error(`${file}, line ${n + 1}: bad record`);
    if (type === 1) end = true;
    if (type === 4) bank = rec.readUInt16BE(4);
    if (type === 0) { rom.set(rec.subarray(4, 4 + count), bank * 0x10000 + (high << 8 | low)); bytes += count; }
  });
  if (!end || !bytes) throw new Error(file + ' is not complete');
  return rom;
}

module.exports = { readRom };
