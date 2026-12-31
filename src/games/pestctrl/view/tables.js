// Tables, textures and map in the layout the VIEW instruction reads, plus an integer model of it.
// Program memory: 80-BF   columns 0-127 color pages | 128-191 map, 4 mirrored copies | 192-255 size tables, distance table
//                 C0-CF   texture column tables (a wall cell holds the page number)   | D0 size of a wall
'use strict';
const BLK = 0x80,
  IP = 0x80,
  LNP = 0xa0,
  HHT = 0xd0,
  COL0 = 5,
  W = 160,
  VH = 56,
  BUFROWS = 80,
  R = 200,
  K = 0.65,
  FH = 33;
const C = (r, g, b) => (b << 6) | (g << 3) | r;
// units on each side of the horizon, from the middle outwards: [first row offset, height]
const UNITS = [
  [0, 1],
  [1, 1],
  [2, 1],
  [3, 1],
  [4, 1],
  [5, 2],
  [7, 2],
  [9, 3],
  [12, 4],
  [16, 4],
  [20, 4],
  [24, 4]
];
const Z = {
  NAL: 0,
  NAH: 1,
  DNAL: 2,
  DNAH: 3,
  BL: 4,
  BH: 5,
  DBL: 6,
  DBH: 7,
  D0L: 8,
  D0H: 9,
  D0S: 10,
  DDL: 11,
  DDH: 12,
  PX: 13,
  PY: 14,
  COL: 15,
  BUFPC: 16,
  ETP: 17,
  EBP: 18,
  CEILC: 19,
  FLOORC: 20,
  HHC: 21,
  MX: 22,
  MY: 23,
  NPAR: 24,
  TXC: 0x18,
  CNT: 0x19,
  D: 0x1a,
  CELL: 0x1b,
  LA: 0x1c,
  NLN: 0x1d,
  TXN: 0x1e,
  ECT: 0x1f,
  ECB: 0x20,
  ET: 0x21,
  EB: 0x22,
  IDX: 0x28,
  C: 0x40
};
const LNX = 0xb0,
  LNY = 0xb1; // rows of video memory, never on screen
// ---- art
const ramps = {
  stone: [C(0, 0, 0), C(1, 1, 0), C(1, 1, 1), C(2, 2, 1), C(3, 3, 1), C(4, 4, 2), C(5, 5, 2), C(6, 6, 3)],
  brick: [C(0, 0, 0), C(1, 0, 0), C(2, 0, 0), C(3, 1, 0), C(4, 1, 0), C(5, 2, 1), C(6, 3, 1), C(7, 5, 2)],
  blue: [C(0, 0, 0), C(0, 0, 1), C(0, 1, 1), C(1, 2, 1), C(1, 2, 2), C(2, 3, 2), C(3, 4, 3), C(5, 6, 3)],
  wood: [C(0, 0, 0), C(1, 0, 0), C(2, 1, 0), C(3, 2, 0), C(4, 3, 0), C(5, 3, 1), C(6, 4, 1), C(7, 6, 2)]
};
const N = (s => {
  const f = () => (s = (s * 16807) % 2147483647) / 2147483647;
  return [...Array(256)].map(f);
})(77);
const n = (x, y) => N[((y & 15) << 4) | (x & 15)];
const tex = f => [...Array(16)].map((_, y) => [...Array(16)].map((_, x) => f(x, y)));
const TEX = [
  {
    r: 'stone',
    t: tex((x, y) => {
      const row = y >> 2,
        off = (row & 1) * 5 + (row & 2),
        xx = (x + off) & 15;
      if ((y & 3) === 3 || xx === 7 || xx === 15) return 2;
      const top = (y & 3) === 0,
        left = xx === 0 || xx === 8;
      return (top ? 6 : 5) - (n(x, y) > 0.72 ? 1 : 0) + (left && top ? 1 : 0) - ((y & 3) === 2 && n(x + 3, y) > 0.5 ? 1 : 0);
    })
  },
  {
    r: 'brick',
    t: tex((x, y) => {
      const row = (y / 3) | 0,
        off = (row & 1) * 4,
        xx = (x + off) & 7;
      if (y === 15 || y % 3 === 2 || xx === 7) return 1;
      return (y % 3 === 0 ? 6 : 5) - (n(x >> 1, row) > 0.6 ? 1 : 0);
    })
  },
  {
    r: 'blue',
    t: tex((x, y) => {
      const e = Math.min(x, 15 - x, y, 15 - y);
      if (e === 0) return 2;
      if (e === 1) return y === 1 || x === 1 ? 6 : 3;
      const d = (x + y) & 7;
      return d === 0 ? 4 : n(x, y) > 0.8 ? 4 : 5;
    })
  },
  {
    r: 'wood',
    t: tex((x, y) => {
      const p = x & 3;
      if (y === 1 || y === 14) return p === 0 ? 2 : 3;
      if (y === 0 || y === 15) return 5;
      return p === 0 ? 2 : p === 1 ? 6 : n(x, y >> 1) > 0.7 ? 4 : 5;
    })
  }
];
const CEIL = [C(0, 0, 0), C(0, 0, 1), C(1, 1, 1), C(1, 1, 1), C(2, 2, 1)],
  FLOOR = [C(1, 0, 0), C(1, 1, 0), C(2, 1, 0), C(3, 2, 1), C(3, 2, 1)];
// ---- logs
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const LS = 40; // steps per octave
const LOGP = v => Math.round(LS * Math.log2(Math.max(3, v + 1))) & 255; // ROM function: log2(v+1)
const LOGN = v => Math.round(LS * Math.log2(Math.max(3, 255 - v))) & 255; // ROM function: log2(255-v)
const H0 = -5,
  NMIN = 112; // size index = LS*log2(half height)+H0
const SIZES = [];
for (let i = 0; i <= 26; i++) SIZES.push(Math.max(1, i));
SIZES.push(28);
{
  let h = 28;
  while (h < 165) {
    SIZES.push(h);
    h *= 1.08;
  }
}
function build(map, opt = {}) {
  const mem = new Uint8Array(65536),
    at = (p, x) => (p << 8) | x;
  let next = 0;
  const color = {};
  // a color page: 8 textures x 16 columns; textures 4-7 are the darker sides
  function page(key, f) {
    if (!(key in color)) {
      if (next >= 64 && !opt.count) throw Error('too many color pages');
      const p = BLK + next++;
      for (let x = 0; x < 128; x++) mem[at(p, x)] = f(x >> 4, x & 15);
      color[key] = p;
    }
    return color[key];
  }
  const texel = (s, g, t) =>
    page(`s${s}g${g}t${t}`, (k, u) => {
      const T = TEX[k & 3];
      let a = 0;
      for (let j = 0; j < g; j++) a += T.t[t * g + j][u];
      return ramps[T.r][Math.max(1, Math.round(a / g) - s - (k >> 2))];
    });
  const plain = (key, c) => page(key, () => c);
  const shadeAt = c => Math.min(4, ((c * 5) / 28) | 0);
  const setI = (e, i, v) => (mem[at(IP + e, 192 + i)] = v);
  SIZES.forEach((h, i) => {
    const s = h >= 13 ? 0 : h >= 6 ? 1 : 2;
    let edge = null;
    for (const side of [0, 1])
      UNITS.forEach(([o, sz], k) => {
        let a = o,
          b = o + sz,
          wall = h >= b;
        const c = o + sz / 2;
        if (h > o && h < b) {
          if (b - h <= 2) {
            wall = true;
            b = h;
            edge = { k, o: h, wall: false };
          } else edge = { k, o: o - 1, wall: true };
        }
        let p;
        if (!wall) p = side ? plain('f' + shadeAt(c), FLOOR[shadeAt(c)]) : plain('c' + shadeAt(c), CEIL[shadeAt(c)]);
        else {
          const m = (a + b) / 2,
            v = side ? (h + m) / (2 * h) : (h - m) / (2 * h),
            step = sz / (h / 8),
            g = s === 2 ? (step > 1.9 ? 4 : 2) : step > 1.7 ? 2 : 1;
          p = texel(s, g, clamp(Math.floor((v * 16) / g), 0, 16 / g - 1));
        }
        setI(side * 12 + k, i, p);
      });
    // the two rows that make the edge exact, and whose color they take
    let o = 5,
      ct = Z.C + 5,
      cb = Z.C + 17;
    if (edge) {
      o = edge.o;
      const k = edge.wall ? edge.k - 1 : edge.k + 1;
      ct = k > 11 ? Z.CEILC : Z.C + k;
      cb = k > 11 ? Z.FLOORC : Z.C + 12 + k;
    }
    setI(24, i, ct - 1);
    setI(25, i, cb - 1);
    for (const b of [0, 1]) {
      setI(26 + b * 2, i, 26 - o + 80 * b);
      setI(27 + b * 2, i, 28 + o + 80 * b);
    }
  });
  // distance: 32*log2 of the height constant over the distance to grid line i, position in 1/32 cells
  for (let f = 0; f < 32; f++)
    for (let i = 0; i < 32; i++) {
      const d = Math.max(NMIN, 256 * i - (8 * f + 4));
      mem[at(LNP + f, 192 + i)] = Math.round(LS * (Math.log2(FH / R) - Math.log2(d / 256)) + H0) & 255;
    }
  for (let v = 0; v < 256; v++) {
    const h = 2 ** ((v - H0) / LS);
    let b = 1;
    for (let i = 1; i < SIZES.length; i++) if (i !== 27 && Math.abs(Math.log(SIZES[i] / h)) < Math.abs(Math.log(SIZES[b] / h))) b = i;
    mem[at(HHT, v)] = 192 + b;
  }
  for (let t = 0; t < 4; t++)
    for (let v = 0; v < 256; v++) {
      const u = v >= 253 ? 15 : Math.min(15, Math.floor(16 * 2 ** (-(v + 1) / LS)));
      mem[at(0xc0 + t * 4, v)] = t * 16 + 15 - u;
      mem[at(0xc1 + t * 4, v)] = 64 + t * 16 + u;
      mem[at(0xc2 + t * 4, v)] = t * 16 + u;
      mem[at(0xc3 + t * 4, v)] = 64 + t * 16 + 15 - u;
    }
  const setMap = (x, y, v) => {
    const w = v >= 0x80;
    for (const my of [0, 1]) for (const mx of [0, 1]) mem[at(BLK + (my ? 63 - y : y), 128 + (mx ? 63 - x : x))] = w && mx !== my ? v + 2 : v;
  };
  for (let y = 0; y < 32; y++) for (let x = 0; x < 32; x++) setMap(x, y, map[y] && map[y][x] !== undefined ? map[y][x] : 0xc0);
  return { mem, setMap, colors: next, keys: color };
}
// ---- the view split where a ray component changes sign: per part first column, count, directions, 8.8 magnitudes at the first column, steps
function parts(th) {
  const t = (th * Math.PI) / 128,
    c = Math.cos(t),
    s = Math.sin(t),
    q = v => Math.round(v * 256);
  const X = i => R * (c - (K * s * (2 * i + 1 - W)) / W),
    Y = i => R * (s + (K * c * (2 * i + 1 - W)) / W),
    out = [];
  let i = 0;
  while (i < W) {
    const sx = X(i) < 0 ? -1 : 1,
      sy = Y(i) < 0 ? -1 : 1;
    let e = i;
    while (e < W && (X(e) < 0 ? -1 : 1) === sx && (Y(e) < 0 ? -1 : 1) === sy) e++;
    const n = e - i;
    let a = q(X(i) * sx),
      b = q(Y(i) * sy);
    const da = q(((-R * K * s * 2) / W) * sx),
      db = q(((R * K * c * 2) / W) * sy);
    a += Math.max(0, -(a + da * (n - 1)));
    b += Math.max(0, -(b + db * (n - 1)));
    out.push({ c0: i, n, sx, sy, a, b, da, db });
    i = e;
  }
  return out;
}
// ---- parameter blocks for one frame: position in 1/256 cells
function params(px, py, th, buf) {
  return parts(th).map(p => {
    const fx = clamp(px & 255, 1, 255),
      fy = clamp(py & 255, 1, 255),
      cx = px >> 8,
      cy = py >> 8;
    const ux = p.sx > 0 ? 256 - fx : fx,
      uy = p.sy > 0 ? 256 - fy : fy,
      PX = 128 + (p.sx > 0 ? cx : 63 - cx),
      PY = BLK + (p.sy > 0 ? cy : 63 - cy) - 1;
    const d0 = Math.floor((ux * p.b) / 256) - Math.floor((uy * p.a) / 256),
      dd = Math.floor((ux * p.db) / 256) + Math.floor((-uy * p.da) / 256); // rounding of the 8080 code
    const w = v => [v & 255, (v >> 8) & 255],
      t = v => [v & 255, (v >> 8) & 255, (v >> 16) & 255],
      na = 0xfeff - p.a + p.da,
      b = p.b - p.db; // one step before the first column
    const z = [
      ...w(na),
      ...w(-p.da),
      ...w(b),
      ...w(p.db),
      ...t(d0 - dd),
      ...w(dd),
      PX,
      PY,
      COL0 + p.c0 - 1,
      buf ? 0x80 : 0x10,
      IP + 26 + buf * 2,
      IP + 27 + buf * 2,
      CEIL[4],
      FLOOR[4],
      255,
      PX,
      PY
    ];
    return { z, n: p.n, lnx: (256 - ux) >> 3, lny: (256 - uy) >> 3, PX, PY, p };
  });
}
// ---- the model: what the instruction must leave in video memory
function model(mem, ps, vid, buf, stat) {
  const zp = new Uint8Array(256),
    M = (p, x) => mem[(p << 8) | x];
  for (const q of ps) {
    q.z.forEach((v, i) => (zp[i] = v));
    const ln = (P, f, x) => {
      const i = x - P;
      return i >= 0 && i < 32 ? M(LNP + f, 192 + i) : 0;
    };
    const w = i => zp[i] | (zp[i + 1] << 8),
      sw = (i, v) => {
        zp[i] = v & 255;
        zp[i + 1] = (v >> 8) & 255;
      };
    for (let c = 0; c < q.n; c++) {
      sw(0, w(0) + w(2));
      sw(4, w(4) + w(6));
      sw(8, w(8) + w(11));
      zp[10] = zp[9] < 16 ? 0 : zp[9] > 239 ? 255 : zp[10];
      let mx = zp[Z.PX],
        my = zp[Z.PY],
        neg = zp[10] >> 7,
        D = zp[9],
        cell,
        cells = 0;
      const na = (zp[1] + 1) & 255,
        b = (zp[5] + 1) & 255;
      let side;
      for (;;) {
        cells++;
        if (neg) {
          mx = (mx + 1) & 255;
          cell = M((my + 1) & 255, mx);
          if (cell > 127) {
            side = 0;
            break;
          }
          D += b;
          neg = D < 256;
          D &= 255;
        } else {
          my = (my + 1) & 255;
          cell = M((my + 1) & 255, mx);
          if (cell > 127) {
            side = 1;
            break;
          }
          D += na;
          neg = D < 256;
          D &= 255;
        }
        if (cells > 99) throw Error('ray lost');
      }
      const la = side ? LOGP(zp[5]) : LOGN(zp[1]),
        ld = side ? LOGP(D) : LOGN(D),
        tx = M(side ? cell + 1 : cell, (la - ld - 1) & 255);
      const nl = side ? ln(q.PY, q.lny, my) : ln(q.PX, q.lnx, mx),
        hh = M(HHT, (la + nl) & 255);
      if (stat) {
        if (stat.each) stat.each.push({ n: cells, I: hh !== zp[Z.HHC], C: hh !== zp[Z.HHC] || tx !== zp[Z.TXC], h: hh });
        if (stat.seq) stat.seq.push([mx + ',' + my + ',' + side + ',' + q.p.sx + q.p.sy, tx, hh]);
        stat.cells = (stat.cells || 0) + cells;
        stat.cols = (stat.cols || 0) + 1;
        if (hh !== zp[Z.HHC]) stat.I = (stat.I || 0) + 1;
        if (hh !== zp[Z.HHC] || tx !== zp[Z.TXC]) stat.C = (stat.C || 0) + 1;
      }
      zp[Z.HHC] = hh;
      zp[Z.TXC] = tx;
      const col = (zp[Z.COL] + 1) & 255,
        top = 27 + 80 * buf,
        bot = 28 + 80 * buf;
      for (let k = 0; k < 24; k++) zp[Z.C + k] = M(M(IP + k, hh), tx);
      UNITS.forEach(([o, s], k) => {
        for (let i = 0; i < s; i++) {
          vid[((top - o - i) << 8) | col] = zp[Z.C + k];
          vid[((bot + o + i) << 8) | col] = zp[Z.C + 12 + k];
        }
      });
      const et = M(zp[Z.ETP], hh),
        eb = M(zp[Z.EBP], hh);
      for (let i = 0; i < 2; i++) {
        vid[((et + i) << 8) | col] = zp[M(IP + 24, hh) + 1];
        vid[((eb + i) << 8) | col] = zp[M(IP + 25, hh) + 1];
      }
      vid[(0xb2 << 8) | col] = hh;
      zp[Z.COL] = col; // the wall size of the column stays for VSPR
      if (stat && stat.zp) {
        zp[Z.MX] = mx;
        zp[Z.MY] = my;
        zp[Z.D] = D;
        stat.last = zp.slice();
      }
    }
  }
}
module.exports = {
  BLK,
  IP,
  LNP,
  HHT,
  COL0,
  W,
  VH,
  BUFROWS,
  R,
  K,
  FH,
  UNITS,
  Z,
  LNX,
  LNY,
  LOGP,
  LOGN,
  SIZES,
  H0,
  build,
  parts,
  params,
  model,
  C,
  CEIL,
  FLOOR,
  TEX,
  ramps
};
