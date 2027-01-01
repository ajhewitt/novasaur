// VEYE (DDC1) and VMAP (DDC3): tables in program memory and exact integer models of the microcode
'use strict';
const T = require('./tables.js'),
  V = T.Z;
const PG = {
  LOG: 0xd1,
  ATAN: 0xd2,
  SCALE: 0xd3,
  COLUMN: 0xd4,
  SEC: 0xd5,
  SIZE: 0xd6,
  N: 0xd7,
  SIGN: 0xd8,
  NAL: 0xd9,
  NAH: 0xda,
  DNAL: 0xdb,
  DNAH: 0xdc,
  BL: 0xdd,
  BH: 0xde,
  DBL: 0xdf,
  DBH: 0xe0,
  DB2: 0xe1,
  DA2: 0xe2
};
const S = 32,
  A32 = Math.PI / 128; // steps per octave, angle unit
const sizeOf = h => {
  let b = 1;
  for (let i = 1; i < T.SIZES.length; i++) if (i !== 27 && Math.abs(Math.log(T.SIZES[i] / h)) < Math.abs(Math.log(T.SIZES[b] / h))) b = i;
  return 192 + b;
};
function tables(mem) {
  const put = (p, x, v) => (mem[(PG[p] << 8) | x] = v & 255);
  // rays: column = 2 * (direction & 127) + part
  for (let a = 0; a < 128; a++) {
    const ps = T.parts(a);
    if (ps.length > 2) throw Error('three parts');
    for (let k = 0; k < 2; k++) {
      const p = ps[k],
        x = 2 * a + k;
      if (!p) {
        for (const n of ['N', 'SIGN', 'NAL', 'NAH', 'DNAL', 'DNAH', 'BL', 'BH', 'DBL', 'DBH', 'DB2', 'DA2']) put(n, x, 0);
        continue;
      }
      put('N', x, p.n);
      put('SIGN', x, (p.sx < 0 ? 128 : 0) | (p.sy < 0 ? 64 : 0));
      const na = 0xfeff - p.a;
      put('NAL', x, na);
      put('NAH', x, na >> 8);
      put('DNAL', x, -p.da);
      put('DNAH', x, -p.da >> 8);
      put('BL', x, p.b);
      put('BH', x, p.b >> 8);
      put('DBL', x, p.db);
      put('DBH', x, p.db >> 8);
      put('DB2', x, Math.round(Math.abs(p.db) / 2));
      put('DA2', x, Math.round(Math.abs(p.da) / 2));
    }
  }
  // points: logarithms and angles
  for (let t = 0; t < 256; t++) put('LOG', t, Math.min(255, Math.round(S * Math.log2(Math.max(1, t + 0.5)))));
  for (let L = 0; L < 256; L++) put('ATAN', L, Math.min(255, Math.floor((Math.atan(2 ** (-L / S)) * 1024) / Math.PI)));
  for (let i = 0; i < 256; i++) put('SCALE', i, 0);
  for (let n = 0; n < 15; n++) {
    const r = n < 1 ? 0 : n < 2 ? 1 : n < 4 ? 2 : n < 8 ? 3 : 4;
    put('SCALE', n, [0x81, 0x82, 0x44, 0x28, 0x1f][r]);
    put('SCALE', 15 + n, 160 - 32 * r);
  }
  for (let L = 0; L < 128; L++) put('SCALE', 128 + L, -16 - Math.round(S * Math.log2(Math.sqrt(1 + 4 ** (-(2 * L + 0.5) / S)))));
  for (let i = 0; i < 256; i++) {
    const ph = ((i + 0.5) / 4 - 32) * A32,
      c = Math.round(85 + (80 / T.K) * Math.tan(ph));
    put('COLUMN', i, c);
    put('SEC', i, (c < 0 ? 128 : 0) | Math.min(15, Math.round(-S * Math.log2(Math.cos(ph)))));
  }
  for (let i = 0; i < 256; i++) put('SIZE', i, sizeOf(T.FH * 256 * 2 ** (-(399 - i) / S)));
}
const M = (m, p, x) => m[(PG[p] << 8) | x];
// VEYE. st: what stays in the zero page for VMAP (rows 78-7E) and part 1
function eye(mem, r, part, st) {
  const q = { z: new Array(24).fill(null) },
    z = q.z;
  if (!part) {
    st.nx = ~((r[1] << 8) | r[0]) & 65535;
    st.ny = ~((r[3] << 8) | r[2]) & 65535;
    st.ang = r[4];
    st.turn = r[4] > 127 ? 0xc0 : 0;
    st.nang = (32 - r[4]) & 255;
    st.pic = r[5] ? [0x80, 0x9c, 0x9d] : [0x10, 0x9a, 0x9b];
    st.ceil = r[6];
    st.floor = r[7];
  }
  const x = (2 * st.ang + part) & 255,
    t = n => M(mem, n, x);
  q.n = t('N');
  ['NAL', 'NAH', 'DNAL', 'DNAH', 'BL', 'BH', 'DBL', 'DBH'].forEach((n, i) => (z[i] = t(n)));
  if (!q.n) return q;
  const sg = t('SIGN') ^ st.turn,
    sx = sg >> 7,
    sy = (sg >> 6) & 1,
    nxf = st.nx & 255,
    nxc = st.nx >> 8,
    nyf = st.ny & 255,
    nyc = st.ny >> 8;
  const ux = sx ? ~nxf & 255 : (nxf + 1) & 255,
    uy = sy ? ~nyf & 255 : (nyf + 1) & 255;
  z[V.PX] = z[V.MX] = nxc ^ (sx ? 0x40 : 0x7f);
  z[V.PY] = z[V.MY] = ((nyc ^ (sy ? 0x40 : 0x7f)) - 1) & 255;
  q.pgx = 0xa0 + ((-ux & 255) >> 3);
  q.pgy = 0xa0 + ((-uy & 255) >> 3);
  const mul = (u, p, l) => {
    const uh = u >> 4,
      ul = u & 15,
      ph = p >> 4,
      pl = p & 15,
      a = ph * ul + ((pl * ul) >> 4) + (((l >> 4) * uh) >> 4);
    if (a > 255) throw Error('a ' + a);
    const s = a + pl * uh,
      h = (s > 255 ? 16 : 0) + ((s & 255) >> 4) + ph * uh;
    if (h > 255) throw Error('h ' + h);
    return [h, s & 255];
  };
  const swap = v => ((v << 4) | (v >> 4)) & 255,
    [h1, m1] = mul(ux, z[V.BH], z[V.BL]),
    [h2, m2] = mul(uy, (z[V.NAH] + 1) & 255, z[V.NAL]);
  const f = swap(m1) + swap(m2);
  let h = h1 + (f > 255 ? 2 : 1);
  if (h > 255) throw Error('h1');
  const k1 = h + h2 > 255 ? 1 : 0;
  h = (h + h2) & 255;
  const k3 = h + (255 - uy) > 255 ? 1 : 0;
  h = (h + 255 - uy) & 255;
  z[V.D0L] = f & 255;
  z[V.D0H] = h;
  z[V.D0S] = (k1 + k3 - 1) & 255;
  const hd = (u, m) => {
      const v = (m >> 4) * (u >> 4) + (((m & 15) * (u >> 4)) >> 4) + (((m >> 4) * (u & 15)) >> 4);
      if (v > 254) throw Error('hd ' + v);
      return v;
    },
    sgn = (v, s) => (s >> 7 ? ~v : v + 1);
  const dd = (2 * (sgn(hd(ux, t('DB2')), z[V.DBH]) + sgn(hd(uy, t('DA2')), z[V.DNAH]))) & 65535;
  z[V.DDL] = dd & 255;
  z[V.DDH] = dd >> 8;
  z[V.COL] = part ? 165 - q.n : 5;
  [z[V.BUFPC], z[V.ETP], z[V.EBP]] = st.pic;
  z[V.CEILC] = st.ceil;
  z[V.FLOORC] = st.floor;
  z[V.HHC] = 255;
  q.D = h;
  q.cn = 0xe0 | (z[V.PX] & z[V.PY]);
  q.sx = sx;
  q.sy = sy;
  return q;
}
// the same as a block for the VIEW model, which starts one step before the first column
function before(q) {
  const z = q.z.slice(),
    w = i => z[i] | (z[i + 1] << 8),
    sw = (i, v) => {
      z[i] = v & 255;
      z[i + 1] = (v >> 8) & 255;
    };
  sw(0, w(0) - w(2));
  sw(4, w(4) - w(6));
  const D = (z[8] | (z[9] << 8)) - (z[11] | (z[12] << 8));
  z[8] = D & 255;
  z[9] = (D >> 8) & 255;
  z[V.COL] = (z[V.COL] - 1) & 255;
  // the third byte only keeps the sign of the 16 bits in front of it
  let d = (z[10] ? -65536 : 0) + (q.z[8] | (q.z[9] << 8));
  const s = (z[12] > 127 ? -65536 : 0) + (z[11] | (z[12] << 8));
  d -= s;
  z[10] = d < 0 ? 255 : 0;
  return z;
}
function params(mem, r, st = {}) {
  const o = [];
  for (const k of [0, 1]) {
    const q = eye(mem, r, k, st);
    if (q.n)
      o.push({
        z: before(q),
        n: q.n,
        lnx: q.pgx - 0xa0,
        lny: q.pgy - 0xa0,
        PX: q.z[V.PX],
        PY: q.z[V.PY],
        p: { sx: q.sx ? -1 : 1, sy: q.sy ? -1 : 1 }
      });
  }
  return o;
}
// VMAP: a point of the map on the screen. A = size (0: not in the picture), HL = column of its middle
function vmap(mem, st, X, Y) {
  const rx = (X + st.nx) & 65535,
    ry = (Y + st.ny) & 65535,
    sx = rx >> 15,
    sy = ry >> 15,
    mx = sx ? ~rx & 65535 : rx,
    my = sy ? ~ry & 65535 : ry,
    n = (mx >> 8) | (my >> 8),
    no = w => ({ A: 0, why: w });
  if (n >= 15) return no('far');
  const gd = M(mem, 'SCALE', n),
    t = m => ((((m >> 8) * 16 * (gd >> 4)) & 255) + Math.floor((m & 255) / (gd & 15))) & 255,
    LX = M(mem, 'LOG', t(mx)),
    LY = M(mem, 'LOG', t(my)),
    sw = LX > LY;
  let I = M(mem, 'SCALE', 15 + n) + 255 - (sw ? LX : LY);
  if (I > 255) return no('near');
  const L = Math.abs(LX - LY);
  let al = M(mem, 'ATAN', L);
  I = (I + M(mem, 'SCALE', (L >> 1) | 128)) & 255;
  const O = (sw ? 0 : 0x20) ^ (sx ? 0x60 : 0) ^ (sy ? 0xe0 : 0);
  if (O & 0x20) al = 255 - al;
  const A1 = (O + st.nang) & 255,
    hi = (A1 + (al >> 3)) & 255;
  if (hi & 0xc0) return no('side');
  const ix = (A1 * 4 + (al >> 1)) & 255,
    c = M(mem, 'COLUMN', ix),
    e = M(mem, 'SEC', ix);
  return { A: M(mem, 'SIZE', (I + (e & 15)) & 255), HL: (e >> 7 ? 0xff00 : 0) | c, I, ix };
}
module.exports = { T, V, PG, tables, eye, before, params, vmap, sizeOf };
