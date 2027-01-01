// VSPR with random tables in a user program. What it draws makes no sense then, but it has to come to an
// end, to keep all registers and to stay inside of its rows and columns.
'use strict';
const { start } = require('./machine.js');

const BANK = 3, PAGE = 0x40;                         // the program's bank of memory, and where its bank of pictures is
const PROGRAM = `        ORG     100H
        LXI     SP,8000H
LOOP:   LDA     GO              ;WAITS FOR GO = 1
        ORA     A
        JZ      LOOP
        LHLD    PDE
        XCHG
        LHLD    PBC
        PUSH    H
        POP     B
        LHLD    PHL
        LDA     PA
        DW      59DDH
        STA     PA
        SHLD    PHL
        XCHG
        SHLD    PDE
        PUSH    B
        POP     H
        SHLD    PBC
        XRA     A
        STA     GO
        JMP     LOOP
GO:     DB      0
PA:     DB      0
PBC:    DW      0
PDE:    DW      0
PHL:    DW      0
`;

function sprites(count) {
  const m = start(), { ram } = m.nova;
  m.run(18);                                         // the kernel clears one line of the screen per tick after a start
  const v = m.assemble(PROGRAM, BANK); m.run(1);
  let seed = 11;
  const random = n => { seed = Math.imul(seed, 1103515245) + 12345 & 0x7FFFFFFF; return Math.floor(seed / 0x80000000 * n); };
  const set = (name, value) => { ram[v.at(name)] = value & 255; ram[v.at(name) + 1] = value >> 8; };
  const state = () => [v('PA'), v('PBC', 1), v('PBC'), v('PDE', 1), v('PDE'), v('PHL', 1), v('PHL')];
  const memory = BANK << 16 | PAGE << 8, wrong = [];

  for (let n = 0; n < count; n++) {
    const sensible = random(2);                      // tables as they should be, except for the ones that decide where to draw
    for (let page = 0; page < 32; page++) for (let c = 0; c < 256; c++) {
      ram[memory + (page << 8 | c)] = sensible && c < 0xF4 && page < 0x1A && (c >= 0xC0 || !page) ? (page ? PAGE + random(32) : 255 - PAGE - random(32)) : random(256);
    }
    for (let c = 0; c < 0xF0; c++) ram[0xB200 | c] = random(4) ? 0xC0 : random(256);
    const B = random(3) ? random(2) : random(256), HL = random(3) ? random(300) - 60 & 0xFFFF : random(65536);
    ram[v.at('PA')] = random(4) ? 0xC0 + random(52) : random(256); set('PBC', B << 8 | random(256)); set('PDE', PAGE << 8 | random(256)); set('PHL', HL);
    const before = state(), video = ram.slice(0, 0x10000), call = before.map(x => x.toString(16)).join(' ');

    ram[v.at('GO')] = 1;
    try { m.waitFor(() => !v('GO'), 1); } catch (e) { wrong.push(call + ' does not end'); break; }
    if (state().some((x, i) => x !== before[i])) wrong.push(call + ' changes registers');
    const top = B ? 80 : 0; let outside = 0;
    for (let row = 0; row < 256; row++) for (let c = 0; c < 0xFE; c++) {
      const drawn = c >= 5 && c < 165 && (row >= top && row < top + 56 || row === 0xB3);
      if (!drawn && !(c >= 0xF0 && c < 0xF8) && ram[row << 8 | c] !== video[row << 8 | c]) outside++;    // F0-F7: messages of the contexts, they come and go
    }
    if (outside) wrong.push(`${call} writes ${outside} bytes outside of the view`);
  }
  return { done: count, wrong };
}

module.exports = sprites;
