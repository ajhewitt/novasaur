#!/usr/bin/env node
// Starts the ROM from make_rom in the emulator and tests it. Takes about a minute.
//
//   emulator/test/run.js            all tests
//   emulator/test/run.js blocks     only those with this word in their name
//   ROM=other.hex emulator/test/run.js
'use strict';
const fs = require('fs'), path = require('path'), assert = require('assert');
const createNovasaur = require('../novasaur.js');
const { readRom } = require('../rom.js');
const { start, inKernel, ROOT, ROM } = require('./machine.js');
const blocks = require('./blocks.js');
const sprites = require('./sprites.js');
const programs = require('../programs.js');
const { assemble } = require('../../build/asm8080.js');
const lib = name => fs.readFileSync(path.join(ROOT, 'lib', name));

const tests = {
  'boots to CP/M'() {
    const m = start();
    assert.match(m.text(), /64k CP\/M vers 2\.2/);
    return `prompt after ${m.seconds().toFixed(1)} s`;
  },

  'drive B: is complete'() {
    const m = start();
    m.command('dir b:'); m.waitFor(/XSUB +COM[^]*>/);
    const names = [...m.text().matchAll(/(\w+) +COM/g)].map(x => x[1]);
    assert.deepStrictEqual(names, ['ASM', 'BASIC', 'DDT', 'DUMP', 'ED', 'FORMAT', 'LOAD', 'PIP', 'STAT', 'SUBMIT', 'UPTIME', 'XFER', 'XSUB']);
    return names.length + ' programs';
  },

  'PIP copies a file'() {
    const m = start();
    m.command('b:pip a:=b:ddt.com'); m.waitFor(() => m.nova.atPrompt() && m.nova.listA().length, 30);
    const want = lib('ddt.com'), got = Buffer.from(m.nova.readFile('DDT.COM'));
    assert.ok(got.subarray(0, want.length).equals(want), 'the copy is different');
    return `DDT.COM, ${want.length} bytes`;
  },

  'BASIC calculates'() {
    const m = start();
    m.command('b:basic'); m.waitFor(/READY/i);
    m.type('PRINT 6*7\r'); m.waitFor(/^ *42$/m);
  },

  'CP/M on the serial port'() {
    const m = start();
    m.waitFor(() => /[a-d]>$/i.test(m.sent()));
    for (const c of 'dir b:\r') m.nova.serial(c.charCodeAt(0));
    m.waitFor(() => /XSUB[^]*>$/.test(m.sent()));
  },

  'the library draws letters'() {                    // needs GLYPH at DD50
    const m = start();
    m.assemble(inKernel(8) + `        LXI     H,TEXT
        LXI     D,2010H         ;ROW, COLUMN
        LXI     B,0407H         ;BACKGROUND, FOREGROUND
        MVI     A,8
        CALL    0FC06H
HERE:   JMP     HERE
TEXT:   DB      'N',0
LAST:   NOP
`);
    m.waitFor(() => m.nova.mode.n === 8); m.run(1);
    const rows = Array.from({ length: 8 }, (_, r) => Array.from({ length: 8 }, (_, c) => m.nova.ram[0x20 + r << 8 | 0x10 + c] === 7 ? '#' : '.').join(''));
    assert.deepStrictEqual(rows, ['##...##.', '###..##.', '####.##.', '##.####.', '##..###.', '##...##.', '##...##.', '........']);
  },

  'the bell sounds every time'() {                   // rung at 12 different moments of a tick
    const m = start(), n = m.nova; let heard = 0;
    for (let i = 0; i < 12; i++) {
      m.run(1.5 + i * 0.0137); m.type('\x07'); let high = -128, low = 127;
      for (let from = n.aw, part = 0; part < 6; part++) {
        m.run(0.05); for (; from < n.aw; from++) { const v = n.abuf[from & n.AN - 1]; if (v !== -128) { high = Math.max(high, v); low = Math.min(low, v); } }
      }
      if (high > low) heard++;
    }
    assert.strictEqual(heard, 12, `heard ${heard} times out of 12`);
  },

  'level of voice 3'() {                             // DD48 leaves the wave alone
    const m = start(), v = m.assemble(inKernel(8) + `        XRA     A
        OUT     0AH             ;NO AUDIO, NO ENVELOPE
        LXI     H,2000H
LOOP:   MOV     A,L             ;L = LEVEL AND WAVE BEFORE
        OUT     23H
        MOV     A,H             ;H = NEW LEVEL
        DW      48DDH
        IN      23H
        MOV     M,A
        INR     L
        JNZ     LOOP
        INR     H
        MOV     A,H
        CPI     30H
        JNZ     LOOP
        STA     DONE
HERE:   JMP     HERE
DONE:   DB      0
LAST:   NOP
`);
    m.waitFor(() => v('DONE'));
    for (let level = 0; level < 16; level++) for (let before = 0; before < 256; before++) assert.strictEqual(m.nova.ram[0x12000 + level * 256 + before], level << 4 | before & 15);
  },

  'the noise does not repeat'() {                    // voice 0, with and without a quiet noise on voice 1
    const alike = quiet => {
      const m = start(), n = m.nova, heard = [];
      m.assemble(inKernel(8) + `
        MVI     A,1             ;1+1 VOICES
        OUT     0AH
        MVI     A,14            ;VOICE 1: NOISE WITH THIS SUSTAIN LEVEL, NOTE 28
        LXI     B,0F00H
        LXI     D,${quiet * 256 + 15}
        DW      41DDH
        MVI     A,28
        DW      49DDH
        DW      45DDH           ;OFF, ON: STRAIGHT TO THE SUSTAIN LEVEL
        DW      4DDDH
        MVI     A,14            ;VOICE 0: NOISE, FULL LEVEL
        MVI     D,15
        DW      40DDH
        DW      4CDDH
HERE:   JMP     HERE
LAST:   NOP
`);
      m.waitFor(() => n.ram[0x8EFF] === 0xFE); m.run(0.5);
      assert.strictEqual(n.ram[0x95FF], quiet * 16 + 14, 'voice 1');
      for (let from = n.aw, part = 0; part < 50; part++) { m.run(0.02); for (; from < n.aw; from++) heard.push(n.abuf[from & n.AN - 1]); }
      const middle = heard.reduce((a, b) => a + b) / heard.length, v = heard.map(x => x - middle), frame = n.timing.lines;
      let same = 0, all = 0;
      for (let i = 0; i < v.length - frame; i++) { same += v[i] * v[i + frame]; all += v[i] ** 2; }
      return same / all;
    };
    const alone = alike(0), mixed = alike(4);
    assert.ok(alone > 0.99, `alone it should repeat, but only ${alone.toFixed(2)} of it does`);
    assert.ok(Math.abs(mixed) < 0.15, `${mixed.toFixed(2)} of it repeats`);
    return `${Math.round(alone * 100)}% repeats alone, ${Math.round(mixed * 100)}% with a quiet noise on voice 1`;
  },

  'any file name works on the command line'() {     // _ ends a name there, just like a blank
    const m = start(), name = m.nova.writeFile('a_file with.too many-words.txt', Buffer.from('here it is\r\n\x1a'));
    m.type('\x03'); m.run(0.3); m.command('TYPE ' + name); m.waitFor(/here it is/);
    return name;
  },

  'XFER sends a file'() {                            // to an XMODEM receiver that asks for CRC
    const m = start(), want = lib('dump.com'), got = [], byte = i => m.sent().charCodeAt(i);
    const crc = (c, b) => { c ^= b << 8; for (let i = 0; i < 8; i++) c = (c << 1 ^ (c & 0x8000 ? 0x1021 : 0)) & 0xFFFF; return c; };
    m.nova.writeFile('DUMP.COM', want); m.type('\x03'); m.run(0.3);
    m.command('b:xfer dump.com /s'); m.waitFor(/start transfer/); m.run(1.5);
    let at = m.sent().length; m.nova.serial(0x43);
    for (let block = 1; m.waitFor(() => m.sent().length > at), byte(at) !== 4; block++) {
      m.waitFor(() => m.sent().length >= at + 133);
      const data = Array.from({ length: 128 }, (_, i) => byte(at + 3 + i));
      assert.deepStrictEqual([0, 1, 2, 131, 132].map(i => byte(at + i)), [1, block, 255 - block, data.reduce(crc, 0) >> 8, data.reduce(crc, 0) & 255], 'block ' + block);
      got.push(...data); at += 133; m.nova.serial(6);
    }
    m.nova.serial(6); m.waitFor(/Transfer Complete/);
    assert.ok(Buffer.from(got).equals(want), 'the file is different');
    return `DUMP.COM, ${got.length} bytes`;
  },

  'XTEST'() {
    const m = start();
    m.program('XTEST.COM', lib('xtest.com')); m.waitFor(/All passed\.|Something failed|not there/, 40);
    const text = m.text(); assert.match(text, /All passed\./, text); assert.match(text, /F0-FF +protected/, text); assert.match(text, /HWSTAT C1, CP\/M, firmware ID 1/, text);
  },

  'hardware status'() {                              // keyboard found, keyboard tested, platform 0, firmware 1
    const status = opts => { const n = createNovasaur(readRom(ROM), opts); n.run(8 * n.HZ); return n.ram[0xE6FF]; };
    assert.deepStrictEqual([status({}), status({ keyboard: false })], [0xC1, 0x41]);
  },

  'HWSTAT and SIN at every place of a page'() {      // they fetch the next instruction themselves, and that can be on the next page
    const m = start(), { ram } = m.nova, BANK = 3, v = m.assemble(`        ORG     100H
        LXI     SP,8000H
LOOP:   LDA     GO
        ORA     A
        JZ      LOOP
        LXI     B,1234H
        LXI     D,5678H
        LXI     H,BACK
        PUSH    H
        LHLD    PLACE
        PUSH    H
        LXI     H,9ABCH
        LDA     GO
        RET                     ;TO THE PLACE
BACK:   STA     RA
        SHLD    RHL
        XCHG
        SHLD    RDE
        PUSH    B
        POP     H
        SHLD    RBC
        XRA     A
        STA     GO
        JMP     LOOP
GO:     DB      0
PLACE:  DW      0
RA:     DB      0
RBC:    DW      0
RDE:    DW      0
RHL:    DW      0
`, BANK), word = name => v(name, 1) << 8 | v(name);
    m.run(1);
    for (const [code, result] of [[0x51, () => 0xC1], [0x54, a => Math.floor(127.5 * Math.sin(a * Math.PI / 128)) & 255]]) for (let place = 0x2000; place < 0x2100; place++) {
      [0x04, 0xDD, code, 0x0C, 0x0C, 0xC9].forEach((b, i) => { ram[BANK << 16 | place + i] = b; });          // INR B, the instruction, INR C, INR C, RET
      const a = 1 + place % 255; ram[v.at('PLACE')] = place & 255; ram[v.at('PLACE') + 1] = place >> 8; ram[v.at('GO')] = a;
      m.waitFor(() => !v('GO'), 1); assert.deepStrictEqual([v('RA'), word('RBC'), word('RDE'), word('RHL')], [result(a), 0x1336, 0x5678, 0x9ABC], `DD ${code.toString(16)} at ${place.toString(16)}`);
    }
  },

  'steps are not for programs'() {                   // parts of long instructions: a program cannot start them, they do nothing
    const steps = [0x0B, 0x0D, 0x52, 0x53, 0x55, 0x56, 0x57, 0x58], add = (from, to) => { for (let c = from; c <= to; c++) steps.push(c); };
    add(0x20, 0x3F); add(0xC4, 0xDE);
    const m = start(), v = m.assemble(`        ORG     100H
        LXI     SP,8000H
        LXI     B,1234H
        LXI     D,5678H
        LXI     H,0C8F0H        ;WHERE A BLOCK MUST NOT GO
        MVI     A,0A5H
${steps.map(c => `        DW      0${c.toString(16).padStart(2, '0')}DDH\n`).join('')}        STA     RA
        SHLD    RHL
        XCHG
        SHLD    RDE
        PUSH    B
        POP     H
        SHLD    RBC
        MVI     A,1
        STA     DONE
HERE:   JMP     HERE
RA:     DB      0
RBC:    DW      0
RDE:    DW      0
RHL:    DW      0
DONE:   DB      0
`, 3);
    m.waitFor(() => v('DONE'), 5);
    assert.deepStrictEqual([v('RA'), v('RBC', 1), v('RBC'), v('RDE', 1), v('RDE'), v('RHL', 1), v('RHL')], [0xA5, 0x12, 0x34, 0x56, 0x78, 0xC8, 0xF0]);
    return steps.length + ' codes';
  },

  'records of other contexts are not for programs'() { // from the shared memory of the kernel, column F1, to the one of the program, column F3
    for (const code of ['0BEDH', '0BDDH']) {
      const m = start(), { ram } = m.nova, rows = Array.from({ length: 16 }, (_, i) => 0x50 + i << 8), v = m.assemble(`        ORG     100H
        LXI     SP,8000H
WAIT:   LDA     GO
        ORA     A
        JZ      WAIT
        LXI     H,0103H         ;FROM CONTEXT 1 TO CONTEXT 3
        MVI     A,0FFH
        DW      ${code}
        MVI     A,1
        STA     DONE
HERE:   JMP     HERE
GO:     DB      0
DONE:   DB      0
`, 3);
      m.run(1); for (const row of rows) { ram[row | 0xF1] = 0xA5; ram[row | 0xF3] = 0; }
      ram[v.at('GO')] = 1; m.waitFor(() => v('DONE'), 5);
      assert.ok(rows.every(row => ram[row | 0xF3] === 0), code + ' moves the messages of the kernel');
    }
  },

  'PUNCH sends what is there'() {                    // and nothing if its buffer is empty: A = 0 stands for "send all", the Z flag for "all sent"
    const m = start(), { ram } = m.nova, v = m.assemble(`PUNCH   EQU     0FA12H          ;IN THE BIOS
        ORG     100H
        LXI     SP,8000H
WAIT1:  LDA     GO
        ORA     A
        JZ      WAIT1
        CALL    FLUSH
WAIT2:  LDA     GO
        CPI     2
        JNZ     WAIT2
        LXI     H,TEXT
LOOP:   MOV     A,M
        ORA     A
        JZ      SENT
        MOV     C,A
        PUSH    H
        MVI     A,67            ;SEND WHEN THERE ARE MORE
        CALL    PUNCH
        POP     H
        INX     H
        JMP     LOOP
SENT:   CALL    FLUSH
        CALL    FLUSH
HERE:   JMP     HERE
FLUSH:  XRA     A
        CALL    PUNCH
        JNZ     FLUSH
        LXI     H,DONE
        INR     M
        RET
TEXT:   DB      'NOVASAUR',0
GO:     DB      0
DONE:   DB      0
`, 3);
    for (const [go, done, want] of [[1, 1, ''], [2, 3, 'NOVASAUR']]) {
      m.run(1); const before = m.sent().length; ram[v.at('GO')] = go;
      m.waitFor(() => v('DONE') === done, 10); m.run(1); assert.strictEqual(m.sent().slice(before), want);
    }
  },

  'blocks in a user program'() { return report(blocks(1000, false)); },
  'blocks in the kernel'() { return report(blocks(1000, true)); },
  'scaled sprites with any table'() { return report(sprites(300)); },

  'lib has what the sources give'() {
    const same = [];
    for (const [source, file] of [['os/boot', 'boot.hex'], ['os/disk', 'disk.hex'], ['os/kernel', 'kernel.hex'], ['os/monitor', 'monitor.hex'], ['os/system', 'system.hex'],
      ['os/basic', 'basic.hex'], ['os/cpm22', 'cpm22.hex'], ['os/format', 'format.hex'], ['os/uptime', 'uptime.hex'], ['os/util', 'util.hex'], ['os/xfer', 'xfer.hex'], ['os/test80', 'test80.hex'],
      ['os/xtest', 'xtest.com'], ['demo/linez', 'linez.com']]) {
      const { memory } = assemble(fs.readFileSync(path.join(ROOT, 'src', source + '.asm'), 'latin1')), want = new Map();
      if (/com$/.test(file)) lib(file).forEach((b, i) => want.set(0x100 + i, b));
      else for (const line of lib(file).toString('latin1').split(/\r?\n/)) {
        const r = Buffer.from(line.slice(1), 'hex'); if (r[3] === 0) for (let i = 0; i < r[0]; i++) want.set((r[1] << 8 | r[2]) + i, r[4 + i]);
      }
      assert.deepStrictEqual([...memory].sort((a, b) => a[0] - b[0]), [...want].sort((a, b) => a[0] - b[0]), `lib/${file} is not what src/${source}.asm gives`);
      same.push(file);
    }
    return same.length + ' files';
  }
};
for (const p of programs.filter(p => p.file !== 'XTEST.COM' && fs.existsSync(path.join(ROOT, 'lib', p.file.toLowerCase())))) {
  tests[p.name + ' starts'] = () => {
    const m = start(), text = m.nova.mode.n;
    m.program(p.file, lib(p.file.toLowerCase())); m.waitFor(() => m.nova.mode.n !== text, 40);
    const from = m.seconds(), colors = () => new Set(m.nova.fb).size;
    m.waitFor(() => colors() > 3, 40);
    return `mode ${m.nova.mode.n}, picture after ${(m.seconds() - from).toFixed(1)} s in that mode`;
  };
}

// Games and apps bring their own tests: functions that get start()
for (const dir of ['src/games', 'src/apps']) for (const name of fs.readdirSync(path.join(ROOT, dir))) {
  const file = path.join(ROOT, dir, name, 'test.js'); if (!fs.existsSync(file)) continue;
  for (const [name, test] of Object.entries(require(file))) tests[name] = () => test(start);
}

function report({ done, refused, wrong }) {
  assert.ok(!wrong.length, `${wrong.length} wrong, for example ${wrong.slice(0, 3).join('; ')}`);
  return `${done} right` + (refused === undefined ? '' : `, ${refused} refused`);
}

const only = process.argv[2] || ''; let failed = 0;
for (const [name, test] of Object.entries(tests)) {
  if (!name.includes(only)) continue;
  try { const more = test(); console.log(`ok      ${name}${more ? ': ' + more : ''}`); } catch (e) { failed++; console.log(`FAILED  ${name}: ${e.message}`); }
}
process.exit(failed ? 1 : 0);
