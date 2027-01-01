// the five floors. A, B, C walls, D doors, L elevator, . free. The elevator is at the same place on every floor: 1,11 and 2,11, its door at 3,11
'use strict';
const W = require('./walls.js'),
  C = W.T.C;
const MAPS = [
  [
    // 1 cellar
    'AAAAAAAAAAAAAAAAAAAAAAA',
    'A.....ABBBBBBBB.......A',
    'A.....AB......B.C.C.C.A',
    'A.....AB......B.......A',
    'A.....AB..CC..B.C.C.C.A',
    'A.....AB..CC..B.......A',
    'AAADAAAB......B.C.C.C.A',
    'A......BBBDBBBB.......A',
    'A.AAAA.........AAADAAAA',
    'A.AA.A.A.A.A.A.A......A',
    'LLLL.A.........A.CC.C.A',
    'L..D...........D......A',
    'LLLL.A.........A.C.CC.A',
    'A.AA.A.A.A.A.A.A......A',
    'A.AAAA.........AAADAAAA',
    'A......BBBDBBBB.......A',
    'AAADAAAB......B..C.C..A',
    'A.....AB......B.......A',
    'A.....AB..CC..B..C.C..A',
    'A..C..AB..CC..B.......A',
    'A.....AB......B..C.C..A',
    'A.....ABBBBBBBB.......A',
    'AAAAAAAAAAAAAAAAAAAAAAA'
  ],
  [
    // 2 store
    'BBBBBBBBBBBBBBBBBBBBBBB',
    'B.......B.....BC......B',
    'B.CC.CC.B.....D.......B',
    'B.CC.CC.D.....BC.CC...B',
    'B.......B.....B..CC...B',
    'B.CC.CC.BBB.BBB.......B',
    'B.CC.CC.B.....B.......B',
    'B.......B.....BBBBDBBBB',
    'BBB.BBBBB.....B.......B',
    'B......B......B.C.C.C.B',
    'LLLL...D......B.......B',
    'L..D...B......B.C.C.C.B',
    'LLLL...B......B.......B',
    'B......BBBDBBBB.C.C.C.B',
    'BBBDBBBB......B.......B',
    'A......A......AAADAAAAA',
    'A.CC...A..CC..A.......A',
    'A.CC...D..CC..A.CC.CC.A',
    'A......A......A.C...C.A',
    'A...CC.A......A.......A',
    'A...CC.A......A.C...C.A',
    'A......A......A.CC.CC.A',
    'AAAAAAAAAAAAAAAAAAAAAAA'
  ],
  [
    // 3 laboratory
    'AAAAAAAAAAAAAAAAAAAAAAA',
    'A...A.....A.....A.....A',
    'A...A.BBB.A.B.B.A.....A',
    'A...D.B.B.A.....D.....A',
    'A...A.B.B.A.B.B.A.....A',
    'A...A.....A.....A.....A',
    'AADAAA.AAAAA.AAAAAADAAA',
    'A.....................A',
    'A.CCCCCCDCCCCCDCCCCCC.A',
    'A.C.......C.........C.A',
    'LLLL......C..C...C..C.A',
    'L..D......D.........D.A',
    'LLLL......C..C...C..C.A',
    'A.C.......C.........C.A',
    'A.CCCCCCCCCCCCCCCCCCCDA',
    'A.....................A',
    'AADAAA.AAAAA.AAAAAADAAA',
    'A...A.....A.....A.....A',
    'A...A.B.B.A.BBB.A.B.B.A',
    'A...D.....A.B.B.D.....A',
    'A...A.B.B.A.B.B.A.B.B.A',
    'A...A.....A.....A.....A',
    'AAAAAAAAAAAAAAAAAAAAAAA'
  ],
  [
    // 4 nest
    'AAAAAAAAAAAAAAAAAAAAAAA',
    'AA...AAAA....AAAA....AA',
    'A.....AA......AA......A',
    'A......D..BB..D...B...A',
    'A.....AA..BB..AA......A',
    'AA...AAA......AAA....AA',
    'AAA.AAAAAADAAAAAAAA.AAA',
    'AAA.AAAAAA.AAAAAAAA.AAA',
    'AA...AA........AAA...AA',
    'A.....A..B..B..AA.....A',
    'LLLL.....B..B..AA..B..A',
    'L..D...B.....B..D.BBB.A',
    'LLLL.....B..B..AA..B..A',
    'A.....A..B..B..AA.....A',
    'AA...AA........AAA...AA',
    'AAA.AAAAAA.AAAAAAAA.AAA',
    'AAA.AAAAAADAAAAAAAA.AAA',
    'AA...AAA......AAA....AA',
    'A.....AA..BB..AA......A',
    'A......D..BB..D...B...A',
    'A.....AA......AA......A',
    'AA...AAAA....AAAA....AA',
    'AAAAAAAAAAAAAAAAAAAAAAA'
  ],
  [
    // 5 the hive
    'AAAAAAAAAAAAAAAAAAAAAAA',
    'AAAAAAABBBBBBBBBBBBBAAA',
    'AAAAAABB...........BBAA',
    'A....ABB...........BBAA',
    'A....AB.............BAA',
    'A....AB..C...C...C..BAA',
    'A....AB.............BAA',
    'A....AB.............BAA',
    'AADAAAB.............BAA',
    'A....AB..C...C...C..BAA',
    'LLLL.AB.............BAA',
    'L..D..D.............BAA',
    'LLLL.AB.............BAA',
    'A....AB..C...C...C..BAA',
    'AADAAAB.............BAA',
    'A....AB.............BAA',
    'A....AB.............BAA',
    'A....AB..C...C...C..BAA',
    'A....AB.............BAA',
    'A....ABB...........BBAA',
    'AAAAAABB...........BBAA',
    'AAAAAAABBBBBBBBBBBBBAAA',
    'AAAAAAAAAAAAAAAAAAAAAAA'
  ]
];
// walls, ceiling and floor from the horizon to the edge of the view, colors of both edges
const LOOK = [
  {
    name: 'CELLAR',
    A: ['stone', 'stone'],
    B: ['brick', 'brick'],
    C: ['wood', 'wood'],
    ceil: [C(0, 0, 0), C(0, 0, 1), C(1, 1, 1), C(1, 1, 1), C(2, 2, 1)],
    floor: [C(1, 0, 0), C(1, 1, 0), C(2, 1, 0), C(3, 2, 1), C(3, 2, 1)]
  },
  {
    name: 'STORE',
    A: ['brick', 'sand'],
    B: ['tiles', 'blue'],
    C: ['crate', 'wood'],
    ceil: [C(0, 0, 0), C(0, 1, 0), C(1, 1, 0), C(2, 2, 1), C(2, 2, 1)],
    floor: [C(0, 0, 0), C(1, 1, 1), C(1, 2, 1), C(2, 2, 1), C(2, 3, 1)]
  },
  {
    name: 'LAB',
    A: ['plate', 'steel'],
    B: ['tiles', 'cyan'],
    C: ['tech', 'green'],
    ceil: [C(0, 0, 0), C(0, 1, 1), C(1, 1, 1), C(1, 2, 1), C(2, 3, 2)],
    floor: [C(0, 0, 0), C(0, 0, 1), C(1, 1, 1), C(1, 1, 1), C(2, 2, 2)]
  },
  {
    name: 'NEST',
    A: ['flesh', 'violet'],
    B: ['comb', 'amber'],
    C: ['comb', 'green'],
    ceil: [C(0, 0, 0), C(1, 0, 0), C(1, 0, 1), C(2, 0, 1), C(2, 1, 1)],
    floor: [C(0, 0, 0), C(0, 1, 0), C(1, 1, 0), C(1, 2, 0), C(2, 3, 0)]
  },
  {
    name: 'THE HIVE',
    A: ['flesh', 'blood'],
    B: ['slab', 'violet'],
    C: ['comb', 'amber'],
    ceil: [C(0, 0, 0), C(1, 0, 0), C(1, 0, 0), C(2, 0, 0), C(3, 0, 0)],
    floor: [C(0, 0, 0), C(1, 0, 0), C(2, 1, 0), C(3, 1, 0), C(3, 2, 0)]
  }
];
// who is there: x, y, kind (1 biter, 2 spitter, 3 floater, 4 the queen). They sleep until a door of their region has been opened
const MONS = [
  '10,8,1 14,13,1  8,2,1 13,2,1 13,6,1  8,20,1 13,20,1 13,16,1  21,9,1 21,13,1  15,1,1 19,2,1 19,5,1  15,21,1 21,21,1 18,19,1  5,20,1 1,21,1',
  '7,1,1 1,7,1  10,2,1 12,11,1 12,7,2  20,1,2 16,6,2  15,14,1 21,8,1 21,14,2  9,20,2 13,15,1  1,21,1 6,15,1  15,16,1 21,16,1 15,21,1 21,21,1 18,20,1 18,16,2 16,19,2 20,19,2  19,1,1 21,5,1 19,8,1 17,12,1',
  '8,12,1  12,7,3 21,12,3 12,15,1 1,14,1  7,3,2 9,4,1  13,1,1  18,2,3 20,4,1 20,1,2  2,2,2  7,20,1 9,18,2  13,20,1 15,19,2  19,19,1 21,17,2 17,21,1  2,20,3  12,9,1 16,13,3 19,9,2 15,10,1  8,15,1 10,15,1 14,15,1 9,21,3 11,19,2 1,18,2 16,7,1',
  '8,8,1 13,13,3 13,9,2  2,2,1 3,20,1  9,2,3 12,2,1 13,5,2 8,4,1  9,20,1 12,20,3 13,17,2 8,18,1  16,2,1 21,3,3 18,1,2 19,8,1 21,9,3 17,13,1 20,14,2 16,20,1 21,19,3 18,21,1  10,9,1 10,13,1 9,4,1  17,3,1 20,4,2 18,13,3 17,19,1 20,18,3',
  '16,11,4  9,3,3 18,18,3  18,4,1 9,19,1 12,11,1 18,11,1  14,3,2 14,19,2 9,16,2  9,7,1 19,9,1 19,14,3 9,10,2'
];
// what lies about: N nails, H first aid, P plasma cells, M machine gun, G plasma gun, B his first gun, the bug blaster, K the key to the next floor
const ITEMS = [
  '21,1,K 21,11,B 5,1,N 1,1,H 12,3,N 11,17,N 16,13,N 21,7,H 21,15,N 1,17,H 1,9,N',
  '18,18,K 15,2,M 1,1,N 6,9,H 13,1,N 16,1,H 13,21,N 8,15,H 1,18,N 21,11,N 6,21,N',
  '2,21,K 21,13,G 5,9,N 1,8,H 11,5,H 21,1,N 3,1,P 5,21,H 15,21,N 21,21,P 18,12,H',
  '21,11,K 2,4,N 1,3,H 5,19,P 1,20,N 10,1,P 9,21,H 20,1,N 18,8,P 18,14,H 20,20,N',
  '1,3,H 4,3,P 1,7,N 1,15,P 4,19,H 1,19,N 18,3,P 18,19,H 13,11,N 8,2,P 8,20,N'
];
const KIND = { N: 14, H: 15, P: 16, M: 17, G: 18, K: 19, B: 20 };
// per floor: speeds of both beats in 1/256 cell per tick (the first four monsters follow one, the others the other), how many may be about at once
const RULES = [
  { b: 4, s: 3, cap: 4 },
  { b: 5, s: 3, cap: 6 },
  { b: 5, s: 4, cap: 6 },
  { b: 6, s: 5, cap: 8 },
  { b: 6, s: 6, cap: 5 }
];
const crypto = require('crypto'),
  fs = require('fs');
// regions: what can be reached without opening a door. 0 is the one in front of the elevator
function regions(m) {
  const id = [...Array(23)].map(() => Array(23).fill(-1)),
    doors = [];
  let n = 0;
  const fill = (x, y, k) => {
    const q = [[x, y]];
    id[y][x] = k;
    while (q.length) {
      const [a, b] = q.pop();
      for (const [p, r] of [
        [1, 0],
        [-1, 0],
        [0, 1],
        [0, -1]
      ])
        if (m[b + r][a + p] === '.' && id[b + r][a + p] < 0) {
          id[b + r][a + p] = k;
          q.push([a + p, b + r]);
        }
    }
  };
  fill(4, 11, n++);
  fill(1, 11, n++);
  for (let y = 0; y < 23; y++) for (let x = 0; x < 23; x++) if (m[y][x] === '.' && id[y][x] < 0) fill(x, y, n++);
  for (let y = 0; y < 23; y++)
    for (let x = 0; x < 23; x++)
      if (m[y][x] === 'D') {
        const s = new Set(
          [
            [1, 0],
            [-1, 0],
            [0, 1],
            [0, -1]
          ]
            .map(([p, r]) => id[y + r][x + p])
            .filter(k => k >= 0)
        );
        const d = { x, y, r: [...s] };
        if (x === 3 && y === 11) doors.unshift(d);
        else doors.push(d);
      }
  return { id, doors, n };
}
// which cells can be seen from which (all doors open), and 8 groups of cells so that few things have to be looked at that are not in sight
function sights(m) {
  const key = __dirname + '/cache/' + crypto.createHash('md5').update(m.join()).digest('hex') + '.json';
  if (fs.existsSync(key)) return JSON.parse(fs.readFileSync(key));
  const n = 23,
    W = new Uint8Array(n * n);
  m.forEach((r, y) => [...r].forEach((c, x) => (W[y * n + x] = c === '.' || c === 'D' ? 0 : 1)));
  const open = [];
  for (let i = 0; i < n * n; i++) if (!W[i]) open.push(i);
  const N = open.length;
  const clear = (x0, y0, x1, y1) => {
    let x = Math.floor(x0),
      y = Math.floor(y0);
    const X = Math.floor(x1),
      Y = Math.floor(y1),
      dx = x1 - x0,
      dy = y1 - y0,
      sx = dx > 0 ? 1 : -1,
      sy = dy > 0 ? 1 : -1,
      ax = Math.abs(1 / dx),
      ay = Math.abs(1 / dy);
    let tx = dx ? (dx > 0 ? x + 1 - x0 : x0 - x) * ax : 1e9,
      ty = dy ? (dy > 0 ? y + 1 - y0 : y0 - y) * ay : 1e9;
    for (let g = 0; g < 80; g++) {
      if (W[y * n + x]) return false;
      if (x === X && y === Y) return true;
      if (tx < ty) {
        tx += ax;
        x += sx;
      } else {
        ty += ay;
        y += sy;
      }
    }
    return false;
  };
  const P = [0.01, 0.12, 0.25, 0.38, 0.5, 0.62, 0.75, 0.88, 0.99],
    Q = [-0.34, -0.2, -0.05, 0.1, 0.25, 0.4, 0.5, 0.6, 0.75, 0.9, 1.05, 1.2, 1.34],
    V = [...Array(N)].map(() => new Uint8Array(N));
  for (let a = 0; a < N; a++)
    for (let b = 0; b < N; b++) {
      const ax = open[a] % n,
        ay = (open[a] / n) | 0,
        bx = open[b] % n,
        by = (open[b] / n) | 0;
      let ok = 0;
      q: for (const p of P)
        for (const q of P)
          for (const u of Q)
            for (const v of Q) {
              const qx = bx + u,
                qy = by + v;
              if (W[Math.floor(qy) * n + Math.floor(qx)]) continue;
              if (clear(ax + p + 1e-4, ay + q + 1.3e-4, qx, qy)) {
                ok = 1;
                break q;
              }
            }
      V[a][b] = ok;
    }
  let s = 7;
  const rnd = () => (s = (s * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff;
  let best = null;
  for (let tr = 0; tr < 12; tr++) {
    const cen = [];
    while (cen.length < 8) {
      const c = (rnd() * N) | 0;
      if (!cen.includes(c)) cen.push(c);
    }
    const dist = (a, b) => {
      let d = 0;
      for (let i = 0; i < N; i++) d += V[i][a] ^ V[i][b];
      return d;
    };
    const g = [...Array(N)].map((_, i) => {
      let k = 0,
        b = 1e9;
      cen.forEach((c, j) => {
        const d = dist(i, c);
        if (d < b) {
          b = d;
          k = j;
        }
      });
      return k;
    });
    const cnt = [...Array(N)].map(() => new Int16Array(8)),
      size = new Int16Array(8);
    for (let i = 0; i < N; i++) {
      size[g[i]]++;
      for (let a = 0; a < N; a++) cnt[a][g[i]] += V[a][i];
    }
    const cost = () => {
      let c = 0;
      for (let a = 0; a < N; a++) for (let k = 0; k < 8; k++) if (cnt[a][k]) c += size[k];
      return c;
    };
    let c = cost();
    for (let round = 0; round < 5; round++) {
      let ch = 0;
      for (let i = 0; i < N; i++) {
        const old = g[i];
        let bk = old,
          bc = c;
        for (let k = 0; k < 8; k++) {
          if (k === old) continue;
          const f = g[i];
          size[f]--;
          size[k]++;
          for (let a = 0; a < N; a++)
            if (V[a][i]) {
              cnt[a][f]--;
              cnt[a][k]++;
            }
          g[i] = k;
          const q = cost();
          if (q < bc) {
            bc = q;
            bk = k;
          }
        }
        if (g[i] !== bk) {
          const f = g[i];
          size[f]--;
          size[bk]++;
          for (let a = 0; a < N; a++)
            if (V[a][i]) {
              cnt[a][f]--;
              cnt[a][bk]++;
            }
          g[i] = bk;
        }
        if (bk !== old) {
          ch++;
          c = bc;
        }
      }
      if (!ch) break;
    }
    if (!best || c < best.c) best = { c, g: g.slice() };
  }
  const bit = new Array(n * n).fill(0),
    mask = new Array(n * n).fill(0);
  for (let i = 0; i < N; i++) bit[open[i]] = 1 << best.g[i];
  for (let a = 0; a < N; a++) for (let i = 0; i < N; i++) if (V[a][i]) mask[open[a]] |= 1 << best.g[i];
  let vis = 0;
  for (const r of V) for (const x of r) vis += x;
  const o = { bit, mask, seen: vis / N, looked: best.c / N, cells: N };
  fs.mkdirSync(__dirname + '/cache', { recursive: true });
  fs.writeFileSync(key, JSON.stringify(o));
  return o;
}
const list = s =>
  s
    .trim()
    .split(/\s+/)
    .map(q => {
      const p = q.split(',');
      return { x: +p[0], y: +p[1], k: KIND[p[2]] || +p[2] };
    });
const FLOORS = MAPS.map((m, f) => {
  const R = regions(m),
    mons = list(MONS[f]).map(q => ({ ...q, r: R.id[q.y][q.x] })),
    items = list(ITEMS[f]);
  return {
    map: m,
    look: LOOK[f],
    doors: R.doors,
    regions: R.n,
    id: R.id,
    mons,
    items,
    rules: RULES[f],
    get sight() {
      return sights(m);
    }
  };
});
// a new gun lies on every way to the key, in a passage of one cell, so that nobody can miss it
FLOORS.forEach((q, f) => {
  const gun = q.items.find(e => e.k === KIND.M || e.k === KIND.G),
    key = q.items.find(e => e.k === KIND.K);
  if (!gun || !key) return;
  const w = (x, y) => !'.D'.includes(q.map[y][x]);
  if (!((w(gun.x - 1, gun.y) && w(gun.x + 1, gun.y)) || (w(gun.x, gun.y - 1) && w(gun.x, gun.y + 1))))
    throw Error('floor ' + (f + 1) + ': the gun is not in a passage');
  const seen = new Set(['1,11']),
    l = [[1, 11]];
  while (l.length) {
    const [x, y] = l.pop();
    for (const [a, b] of [
      [1, 0],
      [-1, 0],
      [0, 1],
      [0, -1]
    ]) {
      const X = x + a,
        Y = y + b,
        k = X + ',' + Y;
      if (seen.has(k) || w(X, Y) || (X === gun.x && Y === gun.y)) continue;
      seen.add(k);
      l.push([X, Y]);
    }
  }
  if (seen.has(key.x + ',' + key.y)) throw Error('floor ' + (f + 1) + ': there is a way to the key that does not lead past the gun');
});
module.exports = { MAPS, LOOK, FLOORS, KIND };
if (require.main === module) {
  MAPS.forEach((m, f) => {
    if (m.length !== 23) console.log('floor', f + 1, 'has', m.length, 'rows');
    m.forEach((r, y) => {
      if (r.length !== 23) console.log('floor', f + 1, 'row', y, 'has', r.length);
    });
    for (let i = 0; i < 23; i++)
      for (const [x, y] of [
        [i, 0],
        [i, 22],
        [0, i],
        [22, i]
      ])
        if ('.D'.includes(m[y][x])) console.log('floor', f + 1, 'open at the edge', x, y);
    // doors: walls on two sides, free on the other two
    m.forEach((r, y) =>
      [...r].forEach((c, x) => {
        if (c !== 'D') return;
        const w = q => q !== '.' && q !== 'D',
          h = w(m[y][x - 1]) && w(m[y][x + 1]) && !w(m[y - 1][x]) && !w(m[y + 1][x]),
          v = w(m[y - 1][x]) && w(m[y + 1][x]) && !w(m[y][x - 1]) && !w(m[y][x + 1]);
        if (!h && !v) console.log('floor', f + 1, 'strange door', x, y);
      })
    );
    // reachable with all doors open
    const seen = new Set(['1,11']),
      q = [[1, 11]];
    while (q.length) {
      const [x, y] = q.pop();
      for (const [a, b] of [
        [1, 0],
        [-1, 0],
        [0, 1],
        [0, -1]
      ]) {
        const k = x + a + ',' + (y + b);
        if (!seen.has(k) && '.D'.includes(m[y + b][x + a])) {
          seen.add(k);
          q.push([x + a, y + b]);
        }
      }
    }
    let free = 0,
      lost = [];
    m.forEach((r, y) =>
      [...r].forEach((c, x) => {
        if ('.D'.includes(c)) {
          free++;
          if (!seen.has(x + ',' + y)) lost.push(x + ',' + y);
        }
      })
    );
    console.log(
      'floor',
      f + 1,
      'free cells',
      free,
      'doors',
      m.join('').split('D').length - 1,
      lost.length ? 'NOT reachable ' + lost.join(' ') : 'all reachable'
    );
  });
  FLOORS.forEach((q, f) => {
    const used = new Set();
    for (const e of [...q.mons, ...q.items]) {
      if (q.map[e.y][e.x] !== '.') console.log('floor', f + 1, 'in a wall', e.x, e.y);
      if (used.has(e.x + ',' + e.y)) console.log('floor', f + 1, 'twice', e.x, e.y);
      used.add(e.x + ',' + e.y);
    }
    const s = q.sight;
    console.log(
      'floor',
      f + 1,
      'regions',
      q.regions,
      'doors',
      q.doors.length,
      'monsters',
      q.mons.length,
      'per region',
      JSON.stringify(
        q.mons.reduce((a, e) => {
          a[e.r] = (a[e.r] || 0) + 1;
          return a;
        }, {})
      ),
      'items',
      q.items.length,
      '| cells seen on average',
      s.seen.toFixed(0),
      'looked at',
      s.looked.toFixed(0),
      'of',
      s.cells
    );
  });
}
