// A Novasaur for tests: start it, type, read the screen, run programs. It needs no browser.
'use strict';
const path = require('path');
const createNovasaur = require('../novasaur.js');
const { readRom } = require('../rom.js');
const { CHARS } = require('../ps2.js');
const { assemble } = require('../../build/asm8080.js');

const ROOT = path.join(__dirname, '../..');
const ROM = process.env.ROM || path.join(ROOT, 'build/output/rom.hex');

// Starts with an empty drive A:, at the CP/M prompt
function start() {
  let sent = '';
  const nova = createNovasaur(readRom(ROM), { onSerial: b => { sent += String.fromCharCode(b); } });
  nova.formatA();

  const m = {
    nova,
    run(seconds) { nova.run(nova.cyc + Math.round(seconds * nova.HZ)); },
    seconds: () => nova.cyc / nova.HZ,

    // The text screen as lines, without the blanks at the end
    lines() {
      const { left, w, h } = nova.mode, first = nova.ram[0xB0FF] + 1;
      return Array.from({ length: h }, (_, row) => {
        const line = nova.ram.subarray((first + row & 255) << 8, ((first + row & 255) << 8) + 256);
        let s = '';
        for (let c = left + 1; c <= left + w; c++) { const b = line[c * 2 + 1]; s += b >= 32 && b < 127 ? String.fromCharCode(b) : ' '; }
        return s.trimEnd();
      });
    },
    text: () => m.lines().join('\n').trimEnd(),

    // What the machine has sent over the serial port
    sent: () => sent,

    // Runs until the function gives something, or the screen matches the pattern
    waitFor(what, seconds = 20) {
      const test = what instanceof RegExp ? () => m.text().match(what) : what, end = m.seconds() + seconds;
      for (;;) {
        const found = test();
        if (found) return found;
        if (m.seconds() > end) throw new Error(`waited ${seconds} s for ${what}. On the screen:\n${m.text()}`);
        m.run(0.05);
      }
    },

    // Keys, one after the other. Characters below a blank are Ctrl keys, except Enter
    type(text) {
      for (const ch of text) {
        const ctrl = ch < ' ' && ch !== '\r', [code, shift] = CHARS[ctrl ? String.fromCharCode(ch.charCodeAt(0) + 96) : ch];
        const with_ = ctrl ? 0x14 : shift ? 0x12 : 0;
        nova.key(with_ ? [with_, code] : [code]); m.run(0.06);
        nova.key(with_ ? [0xF0, code, 0xF0, with_] : [0xF0, code]); m.run(0.06);
      }
    },
    command(line) { m.waitFor(() => nova.atPrompt()); m.type(line + '\r'); },

    // Puts a program on drive A: and starts it
    program(name, bytes) {
      m.waitFor(() => nova.atPrompt());
      nova.writeFile(name, bytes);
      m.type('\x03'); m.run(0.3);                    // ^C: CP/M reads the directory again
      m.command(name.replace(/\.COM$/i, ''));
    },

    // Assembles a program and starts it. Returns a function that reads its variables: v('NAME'), v('NAME', offset)
    assemble(source, bank = 1) {
      const { bytes, symbols } = assemble(source);
      m.program('T.COM', bytes);
      const read = (name, offset = 0) => nova.ram[read.at(name) + offset];
      read.at = name => bank << 16 | symbols[name];    // where it is in the emulator's memory
      return read;
    }
  };
  m.waitFor(() => nova.atPrompt());
  return m;
}

// Beginning of a program that wants the kernel bank, in the video mode
const inKernel = mode => `        ORG     100H
        LXI     SP,0F000H
        LXI     H,(LAST-1)&0FF00H|${mode}
        CALL    3CH             ;MOVE THERE AND BEGIN AGAIN
`;

module.exports = { start, inKernel, ROOT, ROM };
