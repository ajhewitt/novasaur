#!/usr/bin/env node
// Runs a program without a browser and saves what is on the screen as a PNG file.
//
//   emulator/shot.js program.com picture.png [seconds]
//
// The seconds count from the start of the program, 5 if there are none. Without a program ("-") it
// shows CP/M.
'use strict';
const fs = require('fs'), path = require('path'), zlib = require('zlib');
const { start } = require('./test/machine.js');

function png(width, height, pixel) {                 // pixel(x, y) gives 0xBBGGRR
  const raw = Buffer.alloc((width * 3 + 1) * height);
  for (let y = 0, o = 0; y < height; y++) {
    o++;                                             // no filter
    for (let x = 0; x < width; x++) { const p = pixel(x, y); raw[o++] = p & 255; raw[o++] = p >> 8 & 255; raw[o++] = p >> 16 & 255; }
  }
  const crc = b => { let c = ~0; for (const x of b) { c ^= x; for (let k = 0; k < 8; k++) c = c >>> 1 ^ (c & 1 ? 0xEDB88320 : 0); } return ~c >>> 0; };
  const chunk = (type, data) => {
    const b = Buffer.alloc(data.length + 12); b.writeUInt32BE(data.length); b.write(type, 4, 'latin1'); data.copy(b, 8);
    b.writeUInt32BE(crc(b.subarray(4, data.length + 8)), data.length + 8); return b;
  };
  const head = Buffer.alloc(13); head.writeUInt32BE(width); head.writeUInt32BE(height, 4); head[8] = 8; head[9] = 2;
  return Buffer.concat([Buffer.from('\x89PNG\r\n\x1a\n', 'latin1'), chunk('IHDR', head), chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]);
}

module.exports = png;

if (require.main === module) {
  const [program, picture, seconds = 5] = process.argv.slice(2);
  if (!picture) { console.error('usage: shot.js program.com|- picture.png [seconds]'); process.exit(2); }
  const m = start();
  if (program !== '-') m.program(path.basename(program).toUpperCase(), fs.readFileSync(program));
  m.run(+seconds);
  const { fb, FW } = m.nova, { x, w, h } = m.nova.view();
  fs.writeFileSync(picture, png(w, h, (px, py) => fb[py * FW + x + px]));
  console.log(`${picture}: ${w} x ${h}, mode ${m.nova.mode.n}`);
}
