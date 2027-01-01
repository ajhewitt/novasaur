// Tables, floors, pictures + asm/*.asm -> core program (out), server's memory (server), sums for the self-test
'use strict';
const fs = require('fs'),
  W = require('./walls.js'),
  T = W.T,
  G = require('./pictures.js'),
  E = require('./view/eye.js'),
  { assemble } = require('../../../build/asm8080.js'),
  { FLOORS, KIND } = require('./floors.js'),
  SND = require('./sound/build.js');
const hex = a => {
    const o = [];
    for (let i = 0; i < a.length; i += 16)
      o.push(
        '        DB      ' +
          [...a.slice(i, i + 16)].map(v => (v > 159 ? '0' : '') + (v & 255).toString(16).toUpperCase().padStart(2, '0') + 'H').join(',')
      );
    return o.join('\n') + '\n';
  },
  hx = v => (v > 9 ? '0' : '') + v.toString(16).toUpperCase() + (v > 9 ? 'H' : '');
const asm = text => {
  const { bytes, symbols } = assemble(text);
  return { bin: bytes, sym: symbols };
};
const align = n => `        DS      (${n}-($&${n - 1}))&${n - 1}\n`;
// ---- our own memory: tables of VIEW, VEYE and VMAP
const mem = W.base.mem.slice();
for (let p = 0x80; p < 0xc0; p++) mem.fill(0, p << 8, (p << 8) + 192);
W.columns(mem);
E.tables(mem);
let d = '',
  moves = [];
function rows(name, p0, col, cnt, len, al = len) {
  let q = '';
  for (let r = 0; r < cnt; r++) q += hex(Uint8Array.from({ length: al }, (_, i) => (i < len ? mem[((p0 + r) << 8) | (col + i)] : 0)));
  moves.push([cnt, len, name, (p0 << 8) | col, al]);
  return align(al) + name + ':\n' + q;
}
// ---- the server's memory: picture banks at 0 (floater), 20 (things), 40 (spitter), 60 (biter), 80 (the queen, for 40), floors, textures
const art = JSON.parse(fs.readFileSync(__dirname + '/art/pictures.json')),
  smem = new Uint8Array(65536),
  BANK = 0x60;
const banks = [
  [0x60, art.biter],
  [0x40, art.spitter],
  [0x20, art.small, { cols: 16 }],
  [0x00, art.floater]
];
for (const [b, p, q] of banks) G.bank(smem, b, p, q);
{
  const q = new Uint8Array(65536);
  G.bank(q, 0x40, art.queen);
  smem.set(q.subarray(0x4000, 0x6000), 0x8000);
}
const TEXN = Object.keys(W.TEX).filter(k => k !== 'door' && k !== 'lift'),
  RAMPN = Object.keys(W.RAMP),
  FLA = 0xa000,
  TXA = 0xc600;
const record = f => {
  const r = new Uint8Array(0x780),
    s = f.sight;
  f.map.forEach((l, y) =>
    [...l].forEach((c, x) => {
      r[y * 23 + x] = c === '.' ? 1 : W.VAL[c];
    })
  );
  r.set(s.bit, 0x211);
  r.set(s.mask, 0x422);
  if (f.mons.length > 32 || f.items.length > 11 || f.doors.length > 16 || f.regions > 16) throw Error('floor too full');
  f.mons.forEach((m, i) => r.set([m.x, m.y, m.k, m.r], 0x640 + 4 * i));
  f.items.forEach((m, i) => r.set([m.x, m.y, m.k], 0x6c0 + 3 * i));
  f.doors.forEach((q, i) => {
    const m = q.r.reduce((a, k) => a | (1 << k), 0);
    r.set([q.x, q.y, m & 255, m >> 8], 0x700 + 4 * i);
  });
  const L = f.look,
    w = [L.A, L.B, L.C];
  r.set(
    [...w.map(q => TEXN.indexOf(q[0])), ...w.map(q => RAMPN.indexOf(q[1])), ...L.ceil, ...L.floor, f.rules.b, f.rules.s, f.rules.cap, f.mons.length],
    0x740
  );
  const n = `${FLOORS.indexOf(f) + 1} ${L.name}`;
  const t = n.padStart(n.length + ((13 - n.length) >> 1)).padEnd(13);
  r.set([...Buffer.from(t)], 0x760);
  return r;
};
FLOORS.forEach((f, i) => smem.set(record(f), FLA + i * 0x780));
if (FLA + FLOORS.length * 0x780 > TXA) throw Error('floors reach the textures');
TEXN.forEach((k, i) => {
  const t = W.TEX[k].flat();
  for (let j = 0; j < 128; j++) smem[TXA + i * 128 + j] = (t[2 * j] << 4) | t[2 * j + 1];
});
const SEND = TXA + TEXN.length * 128;
// the long effects: one page for each row, some behind the textures, the others where BDOS was
{
  const low = ['death', 'roar', 'fall', 'swing'],
    D = Object.fromEntries(SND.demand.map(d => [d.name, d]));
  let lo = SEND >> 8,
    hi = 0xf1;
  if (SEND & 255) throw Error('textures end at ' + SEND.toString(16));
  SND.page = {};
  for (const n of low.concat(Object.keys(D).filter(k => !low.includes(k)))) {
    const d = D[n],
      p = low.includes(n) ? lo : hi;
    SND.page[n] = p;
    d.rows.forEach((r, i) => smem.set(r, (p + i) << 8));
    if (low.includes(n)) lo += d.n;
    else hi += d.n;
  }
  if (lo > 0xdc || hi > 0x100) throw Error('effects need too much room: ' + lo.toString(16) + ' ' + hi.toString(16));
  SND.lo = lo;
  SND.hi = hi;
}
const server = Buffer.from(smem.subarray(0, (SND.lo << 8) - 16)),
  high = Buffer.from(smem.subarray(0xf100, SND.hi << 8));
// ---- constants for the program
let e = `EDGE0   EQU     0\n`;
e +=
  `RING    EQU     ${hx(SND.RING)}            ;FIRST ROW OF THE RING\nRLEN    EQU     ${SND.RLEN}              ;ITS ROWS\nRCOPY   EQU     ${SND.RCOPY}               ;SO MANY STAND BEHIND IT ONCE MORE\nSIDE    EQU     ${SND.SIDE}             ;FIRST COLUMN OF THE TABLES BESIDE THE PICTURES\nPATROW  EQU     ${SND.PATROW}              ;FIRST ROW OF THE PATTERNS\nREST    EQU     ${SND.REST}               ;THE SEGMENT WITH SILENCE\nSONGS   EQU     ${SND.SONGROWS.length}\nSAMPLE  EQU     ${hx(SND.SMP)}            ;FIRST ROW OF THE INSTRUMENTS\nHOMES:  DB      ${SND.PAGES.map(hx).join(', ')}, 0\nSONGT:  DB      ${SND.SONGROWS.join(', ')}\n` +
  Object.entries(SND.fx)
    .map(([k, v]) => `FX${(k.toUpperCase() + ':').padEnd(6)}  DB      ${[v[0], SND.page[k] || 0, ...v.slice(1)].map(hx).join(', ')}\n`)
    .join('');
e += 'WIDTHS:\n' + hex(smem.slice(((BANK + 26) << 8) | 192, ((BANK + 26) << 8) | 244)); // of the pictures at each size
e += 'VIEWS:\n' + hex([32, 63, 95, 127, 0, 31, 64, 96, 0, 0, 0, 0, 0, 0, 0, 0, 128, 159]); // walks away, to the right, towards us, to the left, two steps each, then: stands
// kinds 9 to 20, four pictures in turn: venom, fire, plasma, splash (then mirrored), blast (a left half), nails, first aid, cells, two guns, the key, the first gun
e +=
  'THPIC:\n' +
  hex([
    0, 15, 0, 15, 144, 159, 144, 159, 160, 175, 160, 175, 32, 47, 32, 47, 176, 176, 176, 176, 64, 64, 64, 64, 80, 80, 80, 80, 96, 96, 96, 96, 112,
    112, 112, 112, 128, 128, 128, 128, 16, 31, 16, 31, 48, 48, 48, 48
  ]);
e +=
  'UMAP:\n' +
  hex(
    [
      [0xc0, 0, 1],
      [0xc1, 4, 0],
      [0xc2, 0, 0],
      [0xc3, 4, 1],
      [0xc4, 1, 1],
      [0xc5, 5, 0],
      [0xc6, 1, 0],
      [0xc7, 5, 1],
      [0xc8, 2, 1],
      [0xc9, 2, 0],
      [0xca, 2, 0],
      [0xcb, 2, 1],
      [0xcc, 3, 0],
      [0xcd, 3, 0],
      [0xce, 6, 0],
      [0xcf, 6, 0],
      [0xe4, 7, 0],
      [0xe5, 7, 0]
    ]
      .flatMap(([p, s, m]) => [p, s * 16 + (m ? 15 : 0)])
      .concat(0)
  );
{
  const g = [];
  for (const q of W.pages) {
    const l = g[g.length - 1];
    if (l && l.s === q.s && l.g === q.g) l.a.push(q);
    else g.push({ s: q.s, g: q.g, a: [q] });
  }
  e +=
    'PGROUP:\n' +
    g
      .map(
        q =>
          `        DB      ${q.s}, ${q.g}, ${q.g === 1 ? 'TEXP' : 'TEXS'}, ${q.a.length}\n` +
          hex(q.a.flatMap(z => [z.p, q.g === 1 ? z.r * 16 : q.g === 2 ? z.r * 8 : 128 + z.r * 4]))
      )
      .join('') +
    '        DB      0FFH\n';
}
e += 'PPAGES:\n' + hex(W.plain.map(q => q.p)) + 'RAMPS:\n' + RAMPN.map(k => hex(W.RAMP[k])).join('') + 'PGL:\n' + hex(W.pages.map(q => q.p));
e +=
  'TSH:                            ;WHICH PIECE SHOWS WHAT WHEN THE PICTURE HAS MOVED UP BY 0, 2 .. 14 ROWS, + 80H: FROM BELOW\n' +
  [0, 1, 2, 3, 4, 5, 6, 7]
    .map(k =>
      hex(
        W.pages.map(q => {
          const s = W.shifted(q, 2 * k);
          return s.i | (s.wrap ? 128 : 0);
        })
      )
    )
    .join('');
e +=
  'DOORM:\n' +
  hex(W.slot(W.TEX.door, W.DOORRAMP, 0).flat()) +
  'DARK:\n' +
  hex(Array(16).fill(0)) +
  'LIFTM:\n' +
  hex(W.slot(W.TEX.lift, W.LIFTRAMP, 0).flat());
// the guns: 2 pages each: lower part (10 rows of 25), barrel (7 of 9), what a shot looks like (10 of 16)
const guns = art.guns;
const cut = (p, y, x, h, w) => {
    const o = [];
    for (let r = 0; r < h; r++) for (let c = 0; c < w; c++) o.push(p[y + r][x + c]);
    return o;
  },
  pad = (a, n) => [...a, ...Array(n - a.length).fill(0)];
guns.forEach((g, i) => {
  g[0].forEach((r, y) =>
    r.forEach((v, x) => {
      if (v && !((y >= 5 && y < 12 && x >= 11 && x < 20) || (y >= 12 && x >= 5 && x < 30))) throw Error('gun ' + i + ' outside its pieces ' + [y, x]);
    })
  );
  g[1].forEach((r, y) =>
    r.forEach((v, x) => {
      if (y < 10 && v && v !== g[0][y][x] && !(x >= 8 && x < 24)) throw Error('flash outside its piece ' + [y, x]);
    })
  );
});
// before them his fist: 20 rows of 25, one half in each page
if (art.fist.length !== 30 || art.fist[0].length !== 25) throw Error('fist');
e +=
  align(256) +
  'FISTS:\n' +
  [0, 10, 20].map(y => hex(pad(cut(art.fist, y, 0, 10, 25), 256))).join('') +
  'GUNS:\n' +
  guns.map(g => hex([...pad(cut(g[0], 12, 5, 10, 25), 256), ...pad(cut(g[0], 5, 11, 7, 9), 64), ...pad(cut(g[1], 0, 8, 10, 16), 192)])).join('');
// what the test picture has to look like, from the models: first floor, two beetles and two things
const SCENE = [0x80, 8, 0x40, 3, 28],
  SAMPLES = [
    { S: 0xd6, X: 60, E: 0, base: 0x60 },
    { S: 0xcb, X: 96, E: 95, base: 0x60 },
    { S: 0xd4, X: 122, E: 128, base: 0x40 },
    { S: 0xdc, X: 30, E: 64, base: 0x20 }
  ];
function floormem(i) {
  const m = mem.slice(),
    L = FLOORS[i].look;
  W.paint(m, L);
  W.map(m, FLOORS[i].map);
  return m;
}
const vid0 = new Uint8Array(65536);
{
  const me = floormem(0),
    L = FLOORS[0].look,
    sum = () => {
      let a = 0,
        s = 0;
      for (let r = 0; r < 56; r++) {
        for (let c = 5; c < 165; c++) a = (a + vid0[(r << 8) | c]) & 255;
        s = (s + a) & 65535;
        s = ((s << 1) | (s >> 15)) & 65535;
      }
      return s;
    };
  T.model(me, E.params(mem, [...SCENE, 0, L.ceil[4], L.floor[4]]), vid0, 0);
  const w = sum();
  for (const q of SAMPLES) G.model(smem, vid0, { ...q, buf: 0 });
  e +=
    `WALLSUM EQU     ${w}\nBUGSUM  EQU     ${sum()}\nSCENE:\n` +
    hex(SCENE) +
    'SAMPLES:\n' +
    hex([...SAMPLES.flatMap(q => [q.S, q.X, q.E, q.base]), 0]);
}
// ---- tables that are moved to their places
d +=
  align(256) +
  rows('SIZTAB', T.IP, 192, 30, 64) +
  rows('DISTAB', T.LNP, 192, 32, 32) +
  align(256) +
  'SIZES:\n' +
  hex(mem.slice(T.HHT << 8, (T.HHT << 8) + 256));
moves.push([1, 128, 'SIZES', T.HHT << 8], [1, 128, 'SIZES+128', (T.HHT << 8) | 128]);
d += 'UBASED:\n' + hex(W.BASIC);
moves.push([1, 128, 'UBASED', 0xf600], [1, 128, 'UBASED+128', 0xf680]);
d += 'EYET:\n' + hex(mem.slice(0xd100, 0xe300));
for (let i = 0; i < 36; i++) moves.push([1, 128, `EYET+${i * 128}`, 0xd100 + i * 128]);
const mv =
  'MOVES:\n' +
  moves
    .flatMap(([c, l, s, to, al]) => (al && al !== l ? [...Array(c)].map((_, r) => [1, l, `${s}+${r * al}`, to + r * 256]) : [[c, l, s, to]]))
    .map(([c, l, s, to]) => `        DB      ${c}, ${l}\n        DW      ${s}, ${hx(to)}\n`)
    .join('') +
  '        DB      0\n';
const PARTS = ['main', 'move', 'map', 'floors', 'beetles', 'act', 'screen', 'guns', 'front', 'sound', 'panel', 'test', 'tables', 'vars'];
const src =
  PARTS.map(p => fs.readFileSync(`${__dirname}/asm/${p}.asm`, 'latin1'))
    .join('')
    .replace(/\n; TABLES \(GENERATED\)[\s\S]*$/, '\n; TABLES (GENERATED)\n;\n') +
  e +
  mv +
  d +
  'LAST:\n';
const out = asm(src);
for (const k in out.sym) if (out.sym[k] < 0) out.sym[k] += 65536;
const Y = out.sym;
const one = (a, n) => {
  if (Y[a] >> 8 !== (Y[a] + n - 1) >> 8) throw Error(a + ' crosses a page');
};
one('SONGT', SND.SONGROWS.length);
one('FISTT', 8);
one('NEXTS', 1);
if (Y.XF & 255) throw Error('place of the player');
if (Y.LAST > 0x8000) throw Error('end of the program ' + Y.LAST.toString(16));
if (Y.MOVES > 0x4800) throw Error('program reaches ' + Y.MOVES.toString(16));
module.exports = {
  image: out.bin, // for 100H of the kernel bank
  source: src, // the same as one source file
  symbols: Y,
  server, // memory of the context that draws, from address 0 on, and from F100H on
  high,
  sound: SND,
  // for the test: the tables of the 3D view, and models of what the instructions draw
  tables: mem,
  view: T,
  eye: E,
  sprites: G,
  art,
  guns
};
