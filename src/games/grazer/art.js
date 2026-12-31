// Artwork, maze and sprite compiler for GRAZER. Its result is the second half of the program, as source text.
'use strict';
const COL = { '.': 0, K: 0, R: 1, G: 2, Y: 3, B: 4, M: 5, C: 6, W: 7 },
  SH = 8; // S = shell color, held in registers
const rows = s =>
  s
    .trim()
    .split(/\n/)
    .map(r => r.trim());
const mir = a => a.map(r => [...r].reverse().join(''));
const box = a => a.map(r => (r.length === 14 ? '.' + r + '.' : r));

// ---- player: a small green dinosaur, 14x14 ----
const body = legs =>
  `
.R..RGGGGG....
.GG..GGGYYGG..
.GGG.GGGYYG...
..GGGGGGYYG...
...GGGGGYYG...
....GGGGGG....
` + legs;
const L0 = `....GGG.GG....
....GG..GGG...`,
  LA = `...GGG.GGG....
...GG....GG...`,
  LB = `....GGGGG.....
.....GG.GG....`;
const headShut = `
.......GGGGG..
......GGWKGGG.
.....RGGGGGGGG
......GGGGGGGG
....RGGGGKKKKK
......GGGGGGG.`,
  headHalf = `
......GGGGGG..
.....GGGWKGGG.
....RGGGGGGGGG
......GGGGGGW.
....RGGGGRKKKK
......GGGGGGG.`,
  headOpen = `
.....GGGGGGGG.
....GGGWKGGGGG
....RGGGGGGGGW
.....GGGGRKK..
....RGGGRRKKK.
......GGGGGGGG`;
const PR = [rows(headShut + body(L0)), rows(headHalf + body(LA)), rows(headOpen + body(L0)), rows(headHalf + body(LB))];
const up = (a, l) =>
  rows(`
.....GGGG.....
....GGGGGG....
...GGGRRGGG...
...GGGGGGGG...
....GGRRGG....
${a}
...GGGRRGGG...
...GGGGGGGG...
...GGGRRGGG...
....GGGGGG....
${l}`);
const PU = [
  up(
    `...GGGGGGGG...
.GGGGGRRGGGGG.
.GGGGGGGGGGGG.`,
    `...GG.GG.GG...
...GG.GG.GG...`
  ),
  up(
    `.G.GGGGGGGG...
.GGGGGRRGGGG..
...GGGGGGGGGG.`,
    `...GGGGG.GG...
...GGGG.......`
  ),
  up(
    `...GGGGGGGG...
.GGGGGRRGGGGG.
.GGGGGGGGGGGG.`,
    `...GG.GG.GG...
...GG.GG.GG...`
  ),
  up(
    `...GGGGGGGG.G.
..GGGGRRGGGGG.
.GGGGGGGGGG...`,
    `...GG.GGGGG...
.......GGGG...`
  )
];
const dn = (m, l) =>
  rows(`
.....GGGG.....
....GGGGGG....
...GWKGGKWG...
...GWWGGWWG...
...GGGGGGGG...
${m}
.GGGYYYYYYGGG.
.G.GYYYYYYG.G.
...GYYYYYYG...
...GYYYYYYG...
....GYYYYG....
${l}`);
const PD = [
  dn(
    `...GKKKKKKG...
....GGGGGG....`,
    `....GGGGGG....
...GGG..GGG...`
  ),
  dn(
    `...GRRRRRRG...
....GGGGGG....`,
    `...GGGGGGG....
...GG...GGG...`
  ),
  dn(
    `...GWRRRRWG...
...GRRRRRRG...`,
    `....GGGGGG....
...GGG..GGG...`
  ),
  dn(
    `...GRRRRRRG...
....GGGGGG....`,
    `....GGGGGGG...
...GGG...GG...`
  )
];
const player = [PR, PD, PR.map(mir), PU].map(d => d.map(box));

// ---- chasers: a beetle seen from above, 16 wide so shell pixels pair up in bytes ----
const bu = a =>
  rows(`
${a[0]}
${a[1]}
....CCCCCCCC....
${a[2]}
...CSSSKKSSSC...
...SSSSKKSSSS...
${a[3]}
..SSSSSKKSSSSS..
..SSWWSKKSWWSS..
${a[4]}
...SSSSKKSSSS...
${a[5]}
${a[6]}
.....SSSSSS.....`);
const UA = bu([
  '...C........C...',
  '....C......C....',
  '..C.CWWCCWWC.C..',
  '.C.SSSSKKSSSS.C.',
  'CCSSSSSKKSSSSSCC',
  '.C.SSSSKKSSSS...',
  'CC..SSSKKSSS....'
]);
const UB = bu([
  '....C......C....',
  '....C......C....',
  '....CWWCCWWC....',
  'CC.SSSSKKSSSS.CC',
  '..SSSSSKKSSSSS..',
  '...SSSSKKSSSS.C.',
  '....SSSKKSSS..CC'
]);
const br = a =>
  rows(`
${a[0]}
${a[1]}
...SSSSSSS..C...
..SSSSSSSSCC....
.SSSWWSSSSCWC...
.SSSSSSSSSCWCC..
.KKKKKKKKKCCCC..
.KKKKKKKKKCCCC..
.SSSSSSSSSCWCC..
.SSSWWSSSSCWC...
..SSSSSSSSCC....
...SSSSSSS..C...
${a[2]}
${a[3]}`);
const RA = br(['..C....C........', '..CC...CC....C..', '....CC...CC..C..', '.....C....C.....']);
const RB = br(['.....C....C.....', '....CC...CC..C..', '..CC...CC....C..', '..C....C........']);
const flip = a => [...a].reverse(),
  A4 = (a, b) => [a, a, b, b];
const beetle = [A4(RA, RB), A4(flip(UA), flip(UB)), A4(mir(RA), mir(RB)), A4(UA, UB)];
for (const s of [player, beetle])
  for (const d of s)
    for (const f of d) {
      if (f.length !== 14 || f.some(r => r.length !== 16)) throw Error('size\n' + f.map(r => r + ' ' + r.length).join('\n'));
    }

// ---- compile a sprite change into 8080 code ----
const px = (c, y) => (c === 'S' ? SH : COL[c]);
const cell = (f, x, y) => {
  // byte value, or a register name for shell pairs
  if (!f || y < 0 || y > 13 || x < 0 || x > 7) return { v: 0, t: true };
  const a = f[y][x * 2],
    b = f[y][x * 2 + 1],
    t = a === '.' && b === '.';
  if (a === 'S' || b === 'S') {
    const k = (a === 'S' ? 'S' : COL[a] ? '?' : '0') + (b === 'S' ? 'S' : COL[b] ? '?' : '0');
    if (k.includes('?')) throw Error('shell pair ' + a + b + ' row ' + y + ' ' + f[y]);
    return { v: k, t };
  }
  return { v: (COL[a] << 4) | COL[b], t };
};
function compile(px, regs) {
  // px: [x, y, v]; regs: value -> register op
  const n = px.length;
  if (!n) return [0xc9];
  const D = (a, b) => Math.abs(a[0] - b[0]) + Math.abs(a[1] - b[1]) + (a[2] !== b[2] && !(b[2] in regs) ? 0.9 : 0),
    O = [0, 0, null];
  let best = null,
    bc = 1e9;
  for (let s = 0; s < n; s++) {
    const left = px.slice(),
      p = [left.splice(s, 1)[0]];
    while (left.length) {
      let k = 0,
        m = 1e9;
      left.forEach((q, i) => {
        const d = D(p[p.length - 1], q) + q[1] * 0.001;
        if (d < m) {
          m = d;
          k = i;
        }
      });
      p.push(left.splice(k, 1)[0]);
    }
    const cost = p => p.reduce((c, q, i) => c + D(i ? p[i - 1] : O, q), 0);
    let c = cost(p),
      go = true;
    while (go) {
      go = false;
      for (let i = 0; i < n - 1; i++)
        for (let j = i + 1; j < n; j++) {
          const a = i ? p[i - 1] : O,
            b = p[j + 1];
          const dd = D(a, p[j]) + (b ? D(p[i], b) : 0) - D(a, p[i]) - (b ? D(p[j], b) : 0);
          if (dd < -1e-6) {
            const r = p.slice(i, j + 1).reverse(),
              q = [...p.slice(0, i), ...r, ...p.slice(j + 1)],
              cc = cost(q);
            if (cc < c - 1e-6) {
              p.splice(0, n, ...q);
              c = cc;
              go = true;
            }
          }
        }
    }
    if (c < bc) {
      bc = c;
      best = p.slice();
    }
  }
  const out = [];
  let x = 0,
    y = 0,
    a = null;
  for (const [X, Y, v] of best) {
    while (x < X) {
      out.push(0x2c);
      x++;
    }
    while (x > X) {
      out.push(0x2d);
      x--;
    }
    while (y < Y) {
      out.push(0x24);
      y++;
    }
    while (y > Y) {
      out.push(0x25);
      y--;
    }
    if (v in regs) out.push(0xdd, 0x70 | regs[v]);
    else {
      if (a !== v) {
        out.push(0x3e, v);
        a = v;
      }
      out.push(0xdd, 0x77);
    }
  }
  out.push(0xc9);
  return out;
}
const PREG = { 0: 0, 0x22: 1, 0x02: 2, 0x20: 3 },
  BREG = { 0: 0, SS: 1, '0S': 2, S0: 3 };
const DV = [
  [1, 0],
  [0, 2],
  [-1, 0],
  [0, -2]
];
function change(f, g, dx, dy) {
  // bytes that differ, relative to the old position
  const o = [];
  for (let y = -2; y < 16; y++)
    for (let x = -1; x < 9; x++) {
      const a = cell(f, x, y).v,
        b = cell(g, x - dx, y - dy).v;
      if (a !== b) o.push([x, y, b]);
    }
  return o;
}
const full = f => {
  const o = [];
  for (let y = 0; y < 14; y++)
    for (let x = 0; x < 8; x++) {
      const c = cell(f, x, y);
      if (!c.t) o.push([x, y, c.v]);
    }
  return o;
};
const db = b => {
  const L = [];
  for (let i = 0; i < b.length; i += 20)
    L.push(
      '        DB      ' +
        [...b.slice(i, i + 20)]
          .map(v => {
            const h = v.toString(16).toUpperCase();
            return v < 10 ? v : (h > '9~' ? '0' : '') + h + 'H';
          })
          .join(',')
    );
  return L.join('\n');
};
const blob = [];
function sprite(S, regs) {
  // table page: 0 step, 32 turn, 64 turn half way, 96 whole
  const T = [],
    add = code => {
      T.push(blob.length);
      blob.push(...code);
    };
  for (let d = 0; d < 4; d++) for (let p = 0; p < 4; p++) add(compile(change(S[d][p], S[d][(p + 1) & 3], ...DV[d]), regs));
  for (let d = 0; d < 4; d++) for (let e = 0; e < 4; e++) add(compile(change(S[d][0], S[e][0], 0, 0), regs));
  for (let d = 0; d < 4; d++) add(compile(change(S[d][2], S[d ^ 2][2], 0, 0), regs));
  while (T.length < 48) T.push(0);
  for (let d = 0; d < 4; d++) for (let p = 0; p < 4; p++) add(compile(full(S[d][p]), regs));
  return T;
}
const tp = sprite(player, PREG),
  tb = sprite(beetle, BREG);

// ---- maze: 9x9 junctions three tiles apart, mirrored left to right ----
const H = ['1101', '1111', '0110', '1111', '11xx', '1011', '1101', '0111', '1111'],
  V = ['10110', '11001', '10111', '011xx', '011xx', '10101', '11010', '10101'];
const ex = Array.from({ length: 9 }, () => Array(9).fill(0)); // exit bits: 1 R, 2 D, 4 L, 8 U
const eh = (i, j) => H[j][i < 4 ? i : 7 - i] === '1',
  ev = (i, j) => V[j][i < 5 ? i : 8 - i] === '1';
for (let j = 0; j < 9; j++)
  for (let i = 0; i < 9; i++) {
    if (i < 8 && eh(i, j)) {
      ex[j][i] |= 1;
      ex[j][i + 1] |= 4;
    }
    if (j < 8 && ev(i, j)) {
      ex[j][i] |= 2;
      ex[j + 1][i] |= 8;
    }
  }
ex[4][0] |= 4;
ex[4][8] |= 1; // side tunnel
const N = 27,
  open = Array.from({ length: N }, () => Array(N).fill(0));
for (let j = 0; j < 9; j++)
  for (let i = 0; i < 9; i++) {
    const x = 1 + 3 * i,
      y = 1 + 3 * j;
    if (ex[j][i]) open[y][x] = 1;
    if (ex[j][i] & 1) for (let k = 1; k < 3 && x + k < N; k++) open[y][x + k] = 1;
    if (ex[j][i] & 2) open[y + 1][x] = open[y + 2][x] = 1;
  }
open[13][0] = open[13][26] = 1;
for (let j = 0; j < 9; j++)
  for (let i = 0; i < 9; i++) {
    const n = [1, 2, 4, 8].filter(b => ex[j][i] & b).length;
    if (n === 1) throw Error('dead end ' + i + ',' + j);
  }
const items = open.map(r => r.slice());
items[13][0] = items[13][26] = 0;
items[22][13] = 0;
for (const [i, j] of [
  [1, 2],
  [7, 2],
  [1, 6],
  [7, 6]
])
  items[1 + 3 * j][1 + 3 * i] = 2;
{
  const seen = new Set(['1,1']),
    q = [[1, 1]];
  while (q.length) {
    const [x, y] = q.pop();
    for (const [a, b] of [
      [1, 0],
      [0, 1],
      [-1, 0],
      [0, -1]
    ]) {
      const k = x + a + ',' + (y + b);
      if (open[y + b] && open[y + b][x + a] && !seen.has(k)) {
        seen.add(k);
        q.push([x + a, y + b]);
      }
    }
  }
  const t = open.flat().filter(x => x).length;
  if (seen.size !== t) throw Error('maze not connected ' + seen.size + '/' + t);
}
const nest = open.map(r => r.map(() => 0));
for (let x = 9; x < 18; x++) for (let y = 12; y < 15; y++) nest[y][x] = 1;
for (let x = 10; x < 17; x++) open[13][x] = 2;
open[12][13] = open[11][13] = 3; // 2 nest floor, 3 way out
// Wall pixels keep 4 pixels clear of every lane; lit from above.
const lane = (x, y) => {
  const tx = Math.floor(x / 8),
    ty = Math.floor(y / 8);
  return tx >= 0 && ty >= 0 && tx < N && ty < N && open[ty][tx];
};
const wall = (x, y) => {
  if (x < 0 || y < 0 || x >= 216 || y >= 216) return 0;
  for (let a = -4; a <= 4; a++) for (let b = -4; b <= 4; b++) if (Math.abs(a) + Math.abs(b) < 8 && lane(x + a, y + b)) return 0;
  return 1;
};
const tileset = [],
  tmap = [];
for (let ty = 0; ty < N; ty++)
  for (let tx = 0; tx < N; tx++) {
    const t = [];
    for (let y = 0; y < 8; y++)
      for (let bx = 0; bx < 4; bx++) {
        let v = 0;
        for (let k = 0; k < 2; k++) {
          const X = tx * 8 + bx * 2 + k,
            Y = ty * 8 + y;
          let c = 0;
          if (wall(X, Y))
            c =
              !wall(X, Y - 1) || !wall(X, Y - 2)
                ? 3
                : !wall(X, Y + 1) || !wall(X, Y + 2) || !wall(X - 1, Y) || !wall(X + 1, Y)
                  ? 1
                  : (X + Y) & 1
                    ? 1
                    : 3;
          v = (v << 4) | c;
        }
        t.push(v);
      }
    const k = t.join();
    let i = tileset.findIndex(q => q.join() === k);
    if (i < 0) {
      i = tileset.length;
      tileset.push(t);
    }
    tmap.push(i);
  }
const blank = tileset.findIndex(t => t.every(v => !v));
if (blank) {
  const t = tileset[0];
  tileset[0] = tileset[blank];
  tileset[blank] = t;
  for (let i = 0; i < tmap.length; i++) tmap[i] = tmap[i] === 0 ? blank : tmap[i] === blank ? 0 : tmap[i];
}
const plan = open.map((r, y) =>
  r.map((c, x) => (items[y][x] === 2 ? 'o' : c === 2 ? '-' : c === 3 ? '^' : c ? '.' : '#')).join('')
);

const pic = s => rows(s).flatMap(r => [0, 1, 2, 3].map(i => (COL[r[i * 2]] << 4) | COL[r[i * 2 + 1]]));
const PEP = pic(`.....GG.
....GG..
..RRRR..
.RRWRR..
.RRRRR..
.RRRR...
RRRR....
RR......`),
  EGG = pic(`..WWWW..
.WWWWWW.
WWMWWWWW
WWWWWMMW
WMWWWMMW
WMMWWWWW
.WWWMWW.
..WWWW..`),
  DOT = pic(`........
........
........
...YY...
...YY...
........
........
........`);
const note = n => Math.round((440 * 2 ** ((n - 69) / 12) * 65536) / (8250000 / 215 / 4));
const names = ['C', 'CS', 'D', 'DS', 'E', 'F', 'FS', 'G', 'GS', 'A', 'AS', 'B'];
let s = `;
; ---------------------------------------------------------------------
; GENERATED DATA: SPRITE CODE, MAZE, NOTES
; ---------------------------------------------------------------------
;
; PITCH VALUES FOR THE VOICE REGISTERS AT 9593 SAMPLES A SECOND
;
`;
for (let n = 36; n < 97; n++) s += `N${names[n % 12]}${Math.floor(n / 12) - 1}`.padEnd(8) + 'EQU     ' + note(n) + '\n';
s += `;
; WHAT EACH JUNCTION CONNECTS TO: 1 RIGHT, 2 DOWN, 4 LEFT, 8 UP
;
EXITS:
${ex.map(r => db(r)).join('\n')}
;
; WHAT LIES ON EACH TILE: 1 SEED, 2 PEPPER
;
ITEMS:
${items.map((r, y) => db(r.map((v, x) => (nest[y][x] ? 0 : v)))).join('\n')}
;
; WALL TILE NUMBERS, AND THE TILES (4 BYTES X 8 ROWS)
;
TMAP:
${Array.from({ length: N }, (_, y) => db(tmap.slice(y * N, y * N + N))).join('\n')}
TILES:
${tileset.map(db).join('\n')}
PDOT:
${db(DOT)}
PPEP:
${db(PEP)}
PEGG:
${db(EGG)}
;
; COMPILED SPRITES. EACH ROUTINE WRITES ONLY THE BYTES THAT CHANGE, WITH
; HL = TOP LEFT, B = 0, C/D/E = BODY COLOR AS BOTH, RIGHT, LEFT PIXEL.
;
SPR:
${db(blob)}
;
; ROUTINE TABLES, ONE PAGE EACH: +0 STEP (DIR*4+PHASE), +32 TURN (FROM*4+TO),
; +64 TURN BACK HALF WAY, +96 WHOLE SPRITE
;
        ORG     ($+255)&0FF00H
TABP:
${[tp, tb]
  .map(
    (T, i) =>
      (i ? '        ORG     TABP+100H\nTABB:\n' : '') +
      T.map((o, k) => (k % 8 ? ',' : '\n        DW      ') + (o || !k ? 'SPR+' + o : '0'))
        .join('')
        .slice(1)
  )
  .join('\n')}
LAST    EQU     $
`;
// plan: the maze as text. # wall, . seed, o pepper, - nest, ^ way out of the nest
module.exports = { source: s, plan };
