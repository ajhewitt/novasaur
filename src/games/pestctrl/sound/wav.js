const fs = require('fs');
// samples -128..127 at 4800/s, held like the board does (each value for 8 lines at 37.5 kHz)
module.exports.wav = (f, v, hold = 8, rate = 38400) => {
  const n = v.length * hold,
    b = Buffer.alloc(44 + n * 2);
  b.write('RIFF', 0);
  b.writeUInt32LE(36 + n * 2, 4);
  b.write('WAVEfmt ', 8);
  b.writeUInt32LE(16, 16);
  b.writeUInt16LE(1, 20);
  b.writeUInt16LE(1, 22);
  b.writeUInt32LE(rate, 24);
  b.writeUInt32LE(rate * 2, 28);
  b.writeUInt16LE(2, 32);
  b.writeUInt16LE(16, 34);
  b.write('data', 36);
  b.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) b.writeInt16LE(Math.max(-32768, Math.min(32767, v[(i / hold) | 0] * 250)), 44 + i * 2);
  fs.writeFileSync(f, b);
};
