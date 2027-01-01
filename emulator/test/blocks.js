// VFILL, BLIT, SPRITE and GRAB with random places and sizes, compared with a model: do they draw what
// they should, and do they stay out of columns F0-FF, where the system keeps its own things?
'use strict';
const { start, inKernel } = require('./machine.js');

const CODES = { VFILL: 0x55, BLIT: 0x56, SPRITE: 0x57, GRAB: 0x58 };
const ROWS = 5;                                      // so many pages of memory may change

// Waits for GO = 1, loads the registers, does the instruction, stores the registers, sets GO = 0
const LOOP = `
LOOP:   LDA     GO
        ORA     A
        JZ      LOOP
        LHLD    PDE
        XCHG
        LHLD    PBC
        PUSH    H
        POP     B
        LHLD    PHL
        LDA     PA
OP:     DB      0EDH, 55H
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
LAST:   NOP
`;

function blocks(count, kernel) {
  const m = start(), { ram } = m.nova, bank = kernel ? 1 : 3;
  m.run(18);                                         // the kernel clears one line of the screen per tick after a start
  const v = m.assemble(kernel ? inKernel(4) + LOOP : '        ORG     100H\n        LXI     SP,8000H\n' + LOOP, bank);
  m.run(2);
  let seed = 7;
  const random = n => { seed = Math.imul(seed, 1103515245) + 12345 & 0x7FFFFFFF; return Math.floor(seed / 0x80000000 * n); };
  const set = (name, value) => { ram[v.at(name)] = value & 255; ram[v.at(name) + 1] = value >> 8; };
  const get = name => v(name) | v(name, 1) << 8;
  // Columns that nobody else writes to while this runs
  const columns = []; for (let c = 0; c < 256; c++) if (c < 0xF0 || c >= 0xF8 && c < 0xFE) columns.push(c);
  const result = { done: 0, refused: 0, wrong: [] };

  for (let n = 0; n < count; n++) {
    const name = Object.keys(CODES)[random(4)], kind = random(6);
    // first column and number of columns: anything, up to the border, across it, whole rows, ordinary blocks
    const [L, C] = kind === 0 ? [random(256), random(256)] : kind === 1 ? (c => [c, 240 - c + random(5) - 2 & 255])(random(240))
      : kind === 2 ? [236 + random(20), 1 + random(4)] : kind === 3 ? [random(3), 238 + random(20) & 255] : kind === 4 ? [random(200), 0] : [random(200), 1 + random(40)];
    const B = 1 + random(3), H = 0x78 + random(60), A = 1 + random(255), D = 0x40 + random(16), size = C || 256;
    const E = size < 200 && random(4) === 0 ? random(8) : 0, last = L + size - 1;
    if (name !== 'VFILL' && Array.from({ length: B }, (_, r) => (E + r * size & 255) + size > 256).some(Boolean)) continue;   // rows of memory must not cross a page
    const allowed = kernel ? last < 256 : last < 0xF0;
    if (allowed && last >= 0xF0 && !(L >= 0xF8 && last < 0xFE)) continue;    // the kernel may, but that would stop the machine
    const wide = name === 'SPRITE' && size > 129;                            // more than it can count: it draws nothing

    const page = bank << 16 | D << 8;
    for (let i = 0; i < ROWS * 256; i++) ram[page + i] = [0, 254, 255][random(8)] ?? 1 + random(255);       // SPRITE has ways of its own for these three
    const memory = ram.slice(page, page + ROWS * 256), video = new Map();
    for (let r = -1; r <= B; r++) for (const c of columns) video.set(H + r << 8 | c, ram[H + r << 8 | c]);

    ram[v.at('OP') + 1] = CODES[name]; ram[v.at('PA')] = A;
    set('PBC', B << 8 | C); set('PDE', D << 8 | E); set('PHL', H << 8 | L); ram[v.at('GO')] = 1;
    m.waitFor(() => !v('GO'), 5);

    const wantVideo = new Map(video), wantMemory = memory.slice(); let want = [H << 8 | L, D << 8 | E, B << 8 | C];
    if (allowed) {
      for (let r = 0; r < B; r++) for (let i = 0; i < size; i++) {
        const at = H + r << 8 | L + i, from = E + r * size + i;
        if (name === 'VFILL') wantVideo.set(at, A);
        else if (name === 'GRAB') wantMemory[from] = video.get(at);
        else if (name === 'BLIT' || memory[from] && !wide) wantVideo.set(at, memory[from]);
      }
      want = name === 'VFILL' ? [H << 8 | L + size & 255, want[1], B << 8] : [H + B << 8 | L, wide ? get('PDE') : want[1] + B * size, C];
      result.done++;
    } else result.refused++;

    const bad = [...wantVideo].filter(([a, x]) => ram[a] !== x).length + wantMemory.filter((x, i) => ram[page + i] !== x).length;
    const regs = [get('PHL'), get('PDE'), get('PBC')];
    if (bad || regs.some((x, i) => x !== want[i])) result.wrong.push(`${name} HL ${(H << 8 | L).toString(16)} B ${B} C ${C}: ${bad} bytes, registers ${regs.map(x => x.toString(16))} instead of ${want.map(x => x.toString(16))}`);
  }
  return result;
}

module.exports = blocks;
