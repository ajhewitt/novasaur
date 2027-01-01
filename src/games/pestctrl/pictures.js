// picture banks for VSPR and an exact model of what the instruction must do
'use strict';
const T = require('./view/tables.js'),
  SIZES = T.SIZES;
const DEPTH = 0xb2,
  DUMMY = 0xb3;
// steps: read pieces (R), then draw rows (D). A column of the picture may start anywhere in the chain. The table has the
// place in its upper half
const RORDER = [1, 2, 5, 3, 4],
  DORDER = [1, 6, 2, 5, 3, 4],
  RCODE = { 1: 0x30, 2: 0x50, 5: 0x70, 3: 0x90, 4: 0xb0 },
  NOTHING = 0xd0,
  RFOR = { 1: 1, 6: 1, 2: 2, 5: 5, 3: 3, 4: 4 };
const CODES = [0x30, 0x50, 0x70, 0x90, 0xb0, NOTHING],
  LINES = [11, 8, 6, 4, 2, 0]; // how many steps are left from there
const DROWS = { 1: [-28, -19], 2: [-18, -11], 3: [-10, -1], 4: [0, 9], 5: [10, 19], 6: [20, 27] },
  RFIRST = { 1: 0, 2: 8, 3: 16, 4: 24, 5: 32 };
const piece = r => (r < -25 ? 0 : r < 0 ? r + 26 : 26 + (r >> 1));
const enc = c => (c < 0 ? 0x80 : ((c >> 1) - 2) & 255); // stored color: half of it minus 2, the lowest red bit is lost
// picture row of a piece above the horizon, 1-30, or 0 = nothing
const vrow = (p, h) => {
  const c = p ? p - 25.5 : -26.5;
  return c < -h ? 0 : Math.min(30, 1 + Math.floor(((c / h + 1) / 2) * 30));
};
// how a picture of 32 columns goes onto W columns of the screen (W even): step 8.8 and where the column before the first one is (+ 1/2)
function place(h, width = 16.7, cols = 32) {
  const ideal = (256 * width) / h,
    W0 = Math.max(2, Math.min(126, 2 * Math.round((cols * h) / width / 2)));
  let best = null;
  for (let W = W0; W >= Math.max(2, W0 - 6); W -= 2)
    for (let start = -16; start < 17; start++) {
      const du = (cols * 128 - 128 - 256 * start) / ((W + 1) / 2),
        d = Math.max(1, Math.min(0xeff, Math.floor(du))),
        lo = d & 255 || 1,
        q = (d & 0xf00) | lo,
        first = start * 256 + 128 + q,
        last = start * 256 + 128 + W * q;
      if (first < 0 || last >= cols * 256) continue;
      const err =
        Math.abs(q / ideal - 1) * 4 + Math.abs((first + last) / 2 - cols * 128) / 1000 + (W0 < 126 ? (Math.max(0, first - q / 2) / 256) * 0.06 : 0);
      if (!best || err < best.err) best = { W, start, du: q, err, first, last };
    }
  return best;
}
// pics: up to six 32x32 arrays [row][column] of colors, -1 = transparent. Rows 0 and 31 must stay empty
function bank(mem, base, pics, o = {}) {
  if (base & 31 || base < 0 || base > 96) throw Error('a bank starts at page 0, 20, 40 or 60');
  const width = o.width || 16.7,
    cols = o.cols || 32;
  let top = 31,
    bot = 0;
  for (let f = 0; f < 192 / cols; f++)
    for (let y = 0; y < 32; y++)
      for (let x = 0; x < cols; x++) {
        const c = pics[f] ? pics[f][y][x] : -1;
        if (c >= 0) {
          if (y === 0 || y === 31) throw Error('picture ' + f + ' uses its first or last row');
          top = Math.min(top, y);
          bot = Math.max(bot, y);
        }
        mem[((base + y) << 8) | (f * cols + x)] = enc(c);
      }
  const N = SIZES.length,
    need = []; // [size][column]: index into CODES
  for (let i = 0; i < N; i++) {
    const h = SIZES[i],
      S = 192 + i,
      set = (p, v) => {
        mem[((base + p) << 8) | S] = v;
      };
    const v = [...Array(26)].map((_, p) => vrow(p, h));
    v.forEach((x, p) => set(p, base + x));
    const at = r => {
      const p = piece(r);
      return p < 26 ? v[p] : 31 - v[Math.max(0, 25 - 2 * (p - 26))];
    };
    const rows = {};
    for (const d in DROWS) {
      rows[d] = new Set();
      for (let r = DROWS[d][0]; r <= DROWS[d][1]; r++) {
        const y = at(r);
        if (y > 0 && y < 31) rows[d].add(y);
      }
    }
    need[i] = [...Array(192)].map((_, x) => {
      for (const d of DORDER) for (const y of rows[d]) if (mem[((base + y) << 8) | x] < 128) return RORDER.indexOf(RFOR[d]);
      return 5;
    });
    const p = place(h, width, cols);
    set(26, p.W);
    set(27, p.start & 255);
    set(29, 0);
    set(30, p.du & 255);
    set(31, p.du >> 8);
  } // 26: columns in all, 27: column of the picture before the first one
  // sizes in 12 groups, so that as few steps as possible are wasted
  const cost = (a, b) => {
    let c = 0;
    for (let x = 0; x < 192; x++) {
      let m = 5;
      for (let i = a; i < b; i++) m = Math.min(m, need[i][x]);
      for (let i = a; i < b; i++) c += (LINES[m] - LINES[need[i][x]]) * Math.min(3, SIZES[i] / 11) * (i > 38 ? 0.1 : 1);
    }
    return c;
  };
  const best = [...Array(13)].map(() => Array(N + 1).fill(Infinity)),
    from = [...Array(13)].map(() => Array(N + 1).fill(0));
  best[0][0] = 0;
  const C = [...Array(N + 1)].map((_, a) => [...Array(N + 1)].map((_, b) => (b > a ? cost(a, b) : 0)));
  for (let g = 1; g <= 12; g++)
    for (let b = 1; b <= N; b++)
      for (let a = 0; a < b; a++) {
        const c = best[g - 1][a] + C[a][b];
        if (c < best[g][b]) {
          best[g][b] = c;
          from[g][b] = a;
        }
      }
  const ends = [N];
  for (let g = 12; g > 1; g--) ends.unshift(from[g][ends[0]]);
  const group = [...Array(N)].map((_, i) => ends.findIndex(e => i < e));
  for (let i = 0; i < N; i++) mem[((base + 28) << 8) | (192 + i)] = 0xf4 + group[i];
  // columns that need the same steps in every group form a class, at most 32 of them
  const vec = [...Array(192)].map((_, x) =>
    [...Array(12)].map((_, g) => {
      let m = 5;
      for (let i = 0; i < N; i++) if (group[i] === g) m = Math.min(m, need[i][x]);
      return m;
    })
  );
  let cl = new Map();
  vec.forEach((v, x) => {
    const k = v + '';
    if (!cl.has(k)) cl.set(k, { v, xs: [] });
    cl.get(k).xs.push(x);
  });
  cl = [...cl.values()];
  const classes = cl.length;
  while (cl.length > 32) {
    let b = null;
    for (let i = 0; i < cl.length; i++)
      for (let j = 0; j < i; j++) {
        const m = cl[i].v.map((q, g) => Math.min(q, cl[j].v[g]));
        let c = 0;
        m.forEach((q, g) => {
          c += (LINES[q] - LINES[cl[i].v[g]]) * cl[i].xs.length + (LINES[q] - LINES[cl[j].v[g]]) * cl[j].xs.length;
        });
        if (!b || c < b.c) b = { c, i, j, m };
      }
    cl[b.j] = { v: b.m, xs: [...cl[b.i].xs, ...cl[b.j].xs] };
    cl.splice(b.i, 1);
  }
  for (let k = 0; k < 32; k++) for (let g = 0; g < 12; g++) mem[((base + k) << 8) | (0xf4 + g)] = cl[k] ? CODES[cl[k].v[g]] : 0;
  cl.forEach((c, k) =>
    c.xs.forEach(x => {
      mem[(base << 8) | x] = 255 - (base + k);
    })
  );
  return { top, bot, classes, ends };
}
const step = (mem, base, S) => mem[((base + 30) << 8) | S] | (mem[((base + 31) << 8) | S] << 8);
// the model. vid = bank 0, c40 = the 40 colors left in the zero page by the last call
// q: S size, X screen column of the middle (16 bits, signed), base bank page, E column of the picture that goes to the left (odd: mirrored), buf
function model(mem, vid, q, c40 = new Uint8Array(40)) {
  const M = (p, x) => mem[(p << 8) | x],
    { S, X, base, buf, E = 0 } = q;
  const W = M(base + 26, S),
    off = M(base + 27, S),
    left = (((X & 65535) << 16) >> 16) - (W >> 1);
  if (left > 164 || left + W <= 5) return { cols: 0, read: 0, hidden: 0, r: 0, d: 0, out: 1 };
  const P = [];
  for (let p = 0; p < 26; p++) P[p] = M(base + p, S);
  for (let j = 0; j < 14; j++) P[26 + j] = P[Math.max(0, 25 - 2 * j)] ^ 0x1f;
  const grp = M(base + 28, S),
    du = E & 1 ? -step(mem, base, S) : step(mem, base, S);
  let U = E & 1 ? (((E - off) & 255) << 8) | 0x7f : (((E + off) & 255) << 8) | 0x80,
    tx = 255,
    rs = 0,
    st = { cols: 0, read: 0, hidden: 0, r: 0, d: 0 };
  for (let n = 0; n < W && left + n < 165; n++) {
    const col = left + n;
    U = (U + du) & 65535;
    if (col < 5) {
      st.hidden++;
      continue;
    }
    const uh = U >> 8;
    if (((vid[(DEPTH << 8) | col] + (~S & 255)) & 255) < 128) {
      st.hidden++;
      continue;
    }
    st.cols++;
    if (uh !== tx) {
      tx = uh;
      st.read++;
      rs = M(255 - M(base, uh), grp);
      let on = false;
      for (const r of RORDER) {
        on = on || RCODE[r] === rs;
        if (on) {
          st.r++;
          for (let k = 0; k < 8; k++) c40[RFIRST[r] + k] = M(P[RFIRST[r] + k], tx);
        }
      }
    }
    let on = false;
    for (const d of DORDER) {
      on = on || rs === RCODE[RFOR[d]];
      if (on) {
        st.d++;
        for (let r = DROWS[d][0]; r <= DROWS[d][1]; r++) {
          const t = (c40[piece(r)] + 2) & 255;
          if (t < 128) vid[((28 + r + 80 * buf) << 8) | col] = (t * 2) & 255;
        }
      }
    }
  }
  return st;
}
module.exports = { T, SIZES, DEPTH, DUMMY, bank, model, step, enc, piece, vrow, place };
