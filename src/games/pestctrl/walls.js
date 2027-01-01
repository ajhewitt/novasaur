// textures and colors of the walls, per floor. 8 slots of 16 columns in the color pages: 0/4 wall A light and dark, 1/5 wall B,
// 2 wall C (one shade), 3 door, 6 the door that moves, 7 elevator. A texture is 16 x 16 steps 0-7 of a ramp of 8 colors
'use strict';
const T = require('./view/tables.js'),
  C = T.C;
const N = (s => {
    const f = () => (s = (s * 16807) % 2147483647) / 2147483647;
    return [...Array(256)].map(f);
  })(77),
  n = (x, y) => N[((y & 15) << 4) | (x & 15)];
const tex = f => [...Array(16)].map((_, y) => [...Array(16)].map((_, x) => Math.max(0, Math.min(7, f(x, y)))));
const TEX = {
  stone: tex((x, y) => {
    const row = y >> 2,
      off = (row & 1) * 5 + (row & 2),
      xx = (x + off) & 15;
    if ((y & 3) === 3 || xx === 7 || xx === 15) return 2;
    const top = (y & 3) === 0,
      left = xx === 0 || xx === 8;
    return (top ? 6 : 5) - (n(x, y) > 0.72 ? 1 : 0) + (left && top ? 1 : 0) - ((y & 3) === 2 && n(x + 3, y) > 0.5 ? 1 : 0);
  }),
  brick: tex((x, y) => {
    const row = (y / 3) | 0,
      off = (row & 1) * 4,
      xx = (x + off) & 7;
    if (y === 15 || y % 3 === 2 || xx === 7) return 1;
    return (y % 3 === 0 ? 6 : 5) - (n(x >> 1, row) > 0.6 ? 1 : 0);
  }),
  tiles: tex((x, y) => {
    const e = Math.min(x, 15 - x, y, 15 - y);
    if (e === 0) return 2;
    if (e === 1) return y === 1 || x === 1 ? 6 : 3;
    const d = (x + y) & 7;
    return d === 0 ? 4 : n(x, y) > 0.8 ? 4 : 5;
  }),
  wood: tex((x, y) => {
    const p = x & 3;
    if (y === 1 || y === 14) return p === 0 ? 2 : 3;
    if (y === 0 || y === 15) return 5;
    return p === 0 ? 2 : p === 1 ? 6 : n(x, y >> 1) > 0.7 ? 4 : 5;
  }),
  // a crate: frame, two boards across, planks behind
  crate: tex((x, y) => {
    const e = Math.min(x, 15 - x, y, 15 - y);
    if (e === 0) return 2;
    if (e <= 2) return e === 1 ? 6 : 4;
    const a = Math.abs(x - y);
    if (a <= 1) return a === 0 ? 6 : 5;
    if (a === 2) return 2;
    return (x & 3) === 3 ? 2 : n(x >> 2, y) > 0.6 ? 3 : 4;
  }),
  // steel plates with rivets, two plates high
  plate: tex((x, y) => {
    const yy = y & 7;
    if (yy === 7 || x === 15) return 1;
    if (yy === 0 || x === 0) return 6;
    if ((yy === 1 || yy === 5) && (x === 2 || x === 7 || x === 12)) return 7;
    if ((yy === 2 || yy === 6) && (x === 3 || x === 8 || x === 13)) return 2;
    return n(x >> 1, y) > 0.7 ? 4 : 5;
  }),
  // machine: vents, a row of lamps, a cable duct
  tech: tex((x, y) => {
    if (y === 0 || y === 15) return 5;
    if (y === 1 || y === 14) return 2;
    if (y >= 3 && y <= 5) {
      if (x < 2 || x > 13) return 3;
      return (x & 3) === 2 || (x & 3) === 3 ? (y === 4 ? 7 : 6) : 1;
    }
    if (y >= 7 && y <= 11) return y & 1 ? 1 : x < 2 || x > 13 ? 3 : 4;
    return x % 5 === 4 ? 2 : 3;
  }),
  // honeycomb
  comb: tex((x, y) => {
    const D = [];
    for (const [cx, cy] of [
      [4, 4],
      [12, 0],
      [12, 8],
      [4, 12]
    ]) {
      let dx = Math.abs(x + 0.5 - cx),
        dy = Math.abs(y + 0.5 - cy);
      dx = Math.min(dx, 16 - dx);
      dy = Math.min(dy, 16 - dy);
      D.push([Math.max(dy, dx * 0.87 + dy * 0.5), cx, cy]);
    }
    D.sort((p, q) => p[0] - q[0]);
    const e = D[1][0] - D[0][0],
      [d, cx, cy] = D[0];
    if (e < 1.15) return 6 - (n(x, y) > 0.65 ? 1 : 0);
    let dy = y + 0.5 - cy;
    if (dy > 8) dy -= 16;
    if (dy < -8) dy += 16;
    return d < 1.2 ? 4 : dy < -1 ? 1 : dy > 1 ? 3 : 2;
  }),
  // something that grows: veins on lumps
  flesh: tex((x, y) => {
    const v = Math.sin((x * Math.PI) / 4 + Math.sin((y * Math.PI) / 8) * 2) + Math.cos((y * Math.PI) / 4 + Math.sin((x * Math.PI) / 8) * 1.7);
    return v > 1.1 ? 7 : v > 0.55 ? 5 : v > -0.1 ? 4 : v > -0.8 ? 3 : v > -1.3 ? 2 : 1;
  }),
  // slabs with carved lines
  slab: tex((x, y) => {
    if (y === 15 || x === 15) return 1;
    if (y === 0 || x === 0) return 6;
    const c = Math.max(Math.abs(x - 7.5), Math.abs(y - 7.5));
    return Math.round(c) === 5 ? 2 : Math.round(c) === 3 && n(x, y) > 0.15 ? 3 : n(x, y) > 0.75 ? 4 : 5;
  }),
  // the door: two leaves, a frame, a warning strip, a bar to hold on to. The same from both sides
  door: tex((x0, y) => {
    const x = x0 < 8 ? x0 : 15 - x0;
    if (x === 0) return 5;
    if (x === 1) return 2;
    if (y === 0) return 6;
    if (y === 15) return 1;
    if (x === 7) return 1;
    if (y === 7 || y === 8) return ((x + y) & 3) < 2 ? 7 : 1;
    if (y === 6 || y === 9) return 2;
    if (y === 3 || y === 12) return x > 2 && x < 6 ? 3 : 6;
    if (x === 2) return 6;
    if (x === 6) return 4;
    return 5;
  }),
  // inside of the elevator: ribs, a lamp strip that runs up and down while it moves
  lift: tex((x0, y) => {
    const x = x0 < 8 ? x0 : 15 - x0;
    if (y === 7 || y === 8) return x < 2 ? 3 : 7;
    if (y === 6 || y === 9) return x < 2 ? 2 : 3;
    return x === 0 ? 2 : x & 1 ? 5 : 4;
  })
};
const RAMP = {
  stone: [C(0, 0, 0), C(1, 1, 0), C(1, 1, 1), C(2, 2, 1), C(3, 3, 1), C(4, 4, 2), C(5, 5, 2), C(6, 6, 3)],
  brick: [C(0, 0, 0), C(1, 0, 0), C(2, 0, 0), C(3, 1, 0), C(4, 1, 0), C(5, 2, 1), C(6, 3, 1), C(7, 5, 2)],
  blue: [C(0, 0, 0), C(0, 0, 1), C(0, 1, 1), C(1, 2, 1), C(1, 2, 2), C(2, 3, 2), C(3, 4, 3), C(5, 6, 3)],
  wood: [C(0, 0, 0), C(1, 0, 0), C(2, 1, 0), C(3, 2, 0), C(4, 3, 0), C(5, 3, 1), C(6, 4, 1), C(7, 6, 2)],
  sand: [C(0, 0, 0), C(1, 1, 0), C(2, 1, 0), C(3, 2, 0), C(4, 3, 1), C(5, 4, 1), C(6, 5, 1), C(7, 7, 2)],
  steel: [C(0, 0, 0), C(0, 1, 1), C(1, 1, 1), C(2, 2, 1), C(2, 3, 2), C(3, 4, 2), C(4, 5, 3), C(6, 7, 3)],
  cyan: [C(0, 0, 0), C(0, 1, 1), C(0, 1, 1), C(0, 2, 1), C(0, 3, 2), C(1, 4, 2), C(1, 5, 3), C(3, 7, 3)],
  amber: [C(0, 0, 0), C(1, 0, 0), C(2, 1, 0), C(3, 1, 0), C(4, 2, 0), C(5, 3, 0), C(6, 4, 0), C(7, 6, 1)],
  violet: [C(0, 0, 0), C(1, 0, 1), C(1, 0, 1), C(2, 1, 1), C(3, 1, 2), C(4, 1, 2), C(5, 2, 3), C(6, 4, 3)],
  green: [C(0, 0, 0), C(0, 1, 0), C(0, 1, 0), C(1, 2, 0), C(1, 3, 0), C(2, 4, 1), C(3, 5, 1), C(5, 7, 2)],
  blood: [C(0, 0, 0), C(1, 0, 0), C(2, 0, 0), C(2, 0, 0), C(3, 0, 0), C(4, 0, 0), C(5, 1, 0), C(7, 3, 1)]
};
const LIFTRAMP = RAMP.steel,
  DOORRAMP = [C(0, 0, 0), C(1, 0, 0), C(2, 1, 0), C(2, 2, 1), C(3, 3, 1), C(4, 4, 1), C(5, 5, 2), C(7, 6, 0)];
// ---- the pages: which steps of the texture (first row t*g, g rows averaged) and how dark (s) each one shows; plain ones for ceiling and floor
const base = T.build([...Array(32)].map((_, y) => [...Array(32)].map((_, x) => (x && y && x < 31 && y < 31 ? 0 : 0xc0)))),
  pages = [],
  plain = [];
for (const k in base.keys) {
  const p = base.keys[k],
    m = /^s(\d)g(\d)t(\d+)$/.exec(k);
  if (m) pages.push({ p, s: +m[1], g: +m[2], r: +m[2] * +m[3] });
  else plain.push({ p, k: k[0], i: +k[1] });
}
const ORD = (a, b) => a.s - b.s || a.g - b.g || a.r - b.r;
pages.sort(ORD);
plain.sort((a, b) => (a.k < b.k ? -1 : a.k > b.k ? 1 : a.i - b.i));
const step = (tx, g, r, u, dark) => {
  let a = 0;
  for (let j = 0; j < g; j++) a += tx[r + j][u];
  return Math.max(1, Math.round(a / g) - dark);
};
const slot = (tx, ramp, dark) => pages.map(q => [...Array(16)].map((_, u) => ramp[step(tx, q.g, q.r, u, q.s + dark)])); // [page][column]
// which page shows what this one shows when the picture has moved up by k rows. wrap: it comes in again from below
const shifted = (q, k) => {
  const r = q.r + k,
    w = r >= 16;
  let b = null;
  pages.forEach((z, i) => {
    if (z.s !== q.s) return;
    const d = Math.abs(z.r + (z.g - 1) / 2 - ((r & 15) + (q.g - 1) / 2)) * 4 + Math.abs(z.g - q.g);
    if (!b || d < b.d) b = { d, i };
  });
  return { i: b.i, wrap: w };
};
const put = (mem, sl, rows) =>
  rows.forEach((r, i) =>
    r.forEach((c, u) => {
      mem[(pages[i].p << 8) | (sl * 16 + u)] = c;
    })
  );
const BLACK = pages.map(() => Array(16).fill(0));
// floor: {A:[texture, ramp], B, C, ceil: 5 colors, floor: 5 colors}
function paint(mem, f) {
  const [a, b, c] = [f.A, f.B, f.C].map(([t, r]) => [TEX[t], RAMP[r]]);
  put(mem, 0, slot(...a, 0));
  put(mem, 4, slot(...a, 1));
  put(mem, 1, slot(...b, 0));
  put(mem, 5, slot(...b, 1));
  put(mem, 2, slot(...c, 0));
  put(mem, 3, slot(TEX.door, DOORRAMP, 0));
  put(mem, 6, slot(TEX.door, DOORRAMP, 0));
  put(mem, 7, slot(TEX.lift, LIFTRAMP, 0));
  plain.forEach(q => {
    for (let x = 0; x < 128; x++) mem[(q.p << 8) | x] = (q.k === 'c' ? f.ceil : f.floor)[q.i];
  });
}
// a wall cell holds the page of its table: distance to the grid line -> texture column. Page + 1: the walls on the other axis, + 2: for the mirrored map
const VAL = { A: 0xc0, B: 0xc4, C: 0xc8, D: 0xcc, M: 0xce, L: 0xe4 },
  BASIC = [...Array(256)].map((_, v) => base.mem[0xc200 + v] & 15);
function columns(mem) {
  const put = (p, sl, mir) => {
    for (let v = 0; v < 256; v++) mem[(p << 8) | v] = sl * 16 + (mir ? 15 - BASIC[v] : BASIC[v]);
  };
  put(0xc0, 0, 1);
  put(0xc1, 4, 0);
  put(0xc2, 0, 0);
  put(0xc3, 4, 1);
  put(0xc4, 1, 1);
  put(0xc5, 5, 0);
  put(0xc6, 1, 0);
  put(0xc7, 5, 1);
  put(0xc8, 2, 1);
  put(0xc9, 2, 0);
  put(0xca, 2, 0);
  put(0xcb, 2, 1);
  put(0xcc, 3, 0);
  put(0xcd, 3, 0);
  put(0xce, 6, 0);
  put(0xcf, 6, 0);
  put(0xe4, 7, 0);
  put(0xe5, 7, 0);
}
const mirrored = v => (v < 0x80 || v >= 0xcc ? v : v + 2);
function map(mem, rows) {
  for (let y = 0; y < 64; y++) for (let x = 0; x < 64; x++) mem[((0x80 + y) << 8) | (128 + x)] = 0xc0;
  const set = (x, y, v) => {
    const e = mirrored(v),
      h = 0x80 + y,
      l = 0x80 + x;
    mem[(h << 8) | l] = v;
    mem[(h << 8) | (l ^ 63)] = e;
    mem[((h ^ 63) << 8) | (l ^ 63)] = v;
    mem[((h ^ 63) << 8) | l] = e;
  };
  rows.forEach((r, y) => [...r].forEach((c, x) => set(x, y, c === '.' ? 1 : VAL[c])));
  return set;
}
module.exports = { T, TEX, RAMP, LIFTRAMP, DOORRAMP, pages, plain, slot, shifted, put, paint, columns, map, VAL, BASIC, mirrored, base, step, BLACK };
