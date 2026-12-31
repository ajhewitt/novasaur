// everything the board needs: pieces of 240 bytes, which piece goes into which row of video memory, and the tables that stand
// beside the pictures (columns 200-239 of rows 0 and up, the board sends only columns 0-198 to the monitor): segments, patterns, songs
'use strict';
const T = require('./tracker.js'),
  { B, seg, sid, riffs, songs, D } = T,
  { FX, LEN } = require('./fx.js');
const RING = 0xb4,
  RLEN = 11,
  RCOPY = 3,
  SMP = 0xc6,
  SMPEND = 0xf6,
  SIDE = 200,
  SW = 40,
  DEMAND = 0xa0,
  DROWS = 6,
  RES = DEMAND + DROWS; // rows A0-A5: effects that the server sends when they are needed
const FREE2 = RING + RLEN + RCOPY;
const bytes = q => {
  const b = new Uint8Array(240);
  for (let i = 0; i < 240; i++) b[i] = q[2 * i] | (q[2 * i + 1] << 4);
  return b;
};
// ---- effects. Those that are heard all the time have their own rows, the long ones share six
const rows = new Map(),
  uniq = [],
  idx = new Map(),
  add = b => {
    const k = Buffer.from(b).toString('latin1');
    if (!idx.has(k)) {
      idx.set(k, uniq.length);
      uniq.push(b);
    }
    return idx.get(k);
  };
const place = { kill: 0xa6, bite: 0xaa, blast: 0xac, empty: 0xaf, mgun: 0xc2, plas: 0xc3, shot: 0xf6, hit: 0xf8, spit: 0xfa, hurt: 0xfc, pick: 0xfe },
  prio = {
    fall: 10,
    death: 9,
    roar: 9,
    hurt: 8,
    bite: 8,
    wave: 7,
    lift: 7,
    ding: 7,
    blast: 7,
    kill: 6,
    hit: 6,
    shot: 6,
    mgun: 6,
    plas: 6,
    swing: 6,
    fire: 5,
    pick: 5,
    door: 4,
    empty: 4,
    spit: 3
  },
  fx = {},
  demand = [];
for (const k in FX) {
  const n = LEN[k],
    a = place[k] || DEMAND;
  if (!prio[k]) throw Error('priority of ' + k);
  if (place[k])
    for (let p = 0; p < n; p++) {
      if (rows.has(a + p)) throw Error('row used twice ' + k);
      rows.set(a + p, add(bytes(FX[k].slice(p * 480, p * 480 + 480))));
    }
  else {
    if (n > DROWS) throw Error('too long: ' + k);
    demand.push({
      name: k,
      n,
      first: demand.reduce((s, d) => s + d.n, 0),
      rows: [...Array(n)].map((_, p) => bytes(FX[k].slice(p * 480, p * 480 + 480)))
    });
  }
  fx[k] = [prio[k], a, a + n - 1, Math.floor(n * 7.5) - 1];
}
// ---- the instruments: as many as fit into each row. Loops that are also needed at half the level (or a quarter) share rows,
// and the unpacker makes the row (or two) behind such a row from it
const bins = [],
  at = {},
  used = new Set([...seg.map(s => s.smp), ...Object.keys(B.out).filter(k => k[0] === '!')]),
  len = k => B.out[k].length;
const lower = k =>
  /^p.*:63$/.test(k)
    ? [k.replace('63', '31'), k.replace('63', '15')]
    : /:1$/.test(k)
      ? [k.replace(':1', ':2')]
      : /\w!$/.test(k) && used.has(k.slice(0, -1))
        ? [k.slice(0, -1)]
        : [];
const src = Object.keys(B.out).filter(
  k => /^p.*:63$/.test(k) || /:1$/.test(k) || /\w!$/.test(k) || (used.has(k) && !/^p.*:(31|15)$|:2$|\/.$/.test(k))
);
// The samples that are heard most stand in program memory, too, in five pages that nothing else uses: these rows
const HOME = [
    [['!S', '!H', '!q'], 0],
    [['!K', '0'], 0],
    [['E:1', 'A:1'], 1],
    [['e'], 0]
  ],
  PAGES = [0xe3, 0xe7, 0xeb, 0xee, 0xef];
const left = new Set(src);
for (const [ks, depth] of HOME) {
  const b = { depth, free: 240, items: [], home: true };
  for (const k of ks) {
    if (!left.delete(k) || lower(k).length !== depth) throw Error('home ' + k);
    b.free -= len(k);
    b.items.push(k);
  }
  if (b.free < 0) throw Error('home row');
  bins.push(b);
}
for (const depth of [2, 1, 0])
  for (const k of [...left].filter(k => lower(k).length === depth).sort((a, b) => len(b) - len(a) || (a < b ? -1 : 1))) {
    let best = -1;
    bins.forEach((b, i) => {
      if (b.depth >= depth && b.free >= len(k) && (best < 0 || b.free < bins[best].free)) best = i;
    });
    if (best < 0) {
      best = bins.length;
      bins.push({ depth, free: 240, items: [] });
    }
    bins[best].free -= len(k);
    bins[best].items.push(k);
  }
let sr = SMP;
for (const b of bins) {
  let r = new Uint8Array(240),
    o = 0;
  for (const k of b.items) {
    r.set(B.out[k], o);
    at[k] = [sr, o];
    lower(k).forEach((h, i) => {
      at[h] = [sr + 1 + i, o];
    });
    o += len(k);
  }
  b.row = sr;
  rows.set(sr++, add(r));
  for (let i = 0; i < b.depth; i++) {
    r = B.half(r);
    rows.set(sr++, { half: r });
  }
}
const home = [];
for (const b of bins) if (b.home) for (let i = 0; i <= b.depth; i++) home.push(b.row + i);
if (home.length !== PAGES.length || home.some((r, i) => r !== SMP + i)) throw Error('home rows ' + home);
if (sr > SMPEND) throw Error('samples need ' + (sr - SMP) + ' rows');
for (const k in at) {
  const [r, c] = at[k],
    e = rows.get(r),
    d = e.half || uniq[e];
  for (let i = 0; i < len(k); i++) if (d[c + i] !== B.out[k][i]) throw Error('sample ' + k);
}
// ---- tables. Five for the segments, 120 bytes each: bytes, column, row, how often, which one next. The number of a segment is
// 64 and more, it is the column of its entry in program memory
const S0 = 64,
  side = [];
const putb = (row, col, a) => {
  while (side.length <= row) side.push(new Uint8Array(SW));
  a.forEach((v, i) => {
    if (v < 0 || v > 255 || v !== (v | 0)) throw Error('byte ' + v);
    if (col + i >= SW) throw Error('row');
    side[row][col + i] = v;
  });
};
const all = seg.map(s => ({ ...s }));
const dseg = {};
for (const k in B.out)
  if (k[0] === '!') {
    dseg[k[1]] = all.length;
    all.push({ name: k, smp: k, n: 1, nexti: sid.rest });
  }
if (all.length > 120) throw Error('segments');
[
  s => B.out[s.smp].length,
  s => at[s.smp][1],
  s => {
    const r = at[s.smp][0],
      h = home.indexOf(r);
    return h < 0 ? r - 128 : PAGES[h];
  },
  s => s.n,
  s => S0 + s.nexti
].forEach((f, k) => all.forEach((s, i) => putb(3 * k + ((i / 40) | 0), i % 40, [f(s)])));
let row = 15;
const PATROW = row,
  pats = [],
  pidx = new Map(),
  pat = a => {
    const k = a.join();
    if (!pidx.has(k)) {
      pidx.set(k, pats.length);
      pats.push(a);
    }
    return pidx.get(k);
  };
const N = B.NAMES,
  note = ([k, v], t) =>
    k === 'go'
      ? 0
      : S0 +
        (k === 'rest'
          ? sid.rest
          : k === 'chord'
            ? sid[N[(v + t) % 12]]
            : k === 'mute'
              ? sid[N[(v + t) % 12].toLowerCase()]
              : k === 'half'
                ? sid["'" + N[(v + t) % 12]]
                : sid[v]);
const pad = a => [...a, ...Array(16 - a.length).fill(0)];
const bars = songs.map(s => s.seq.map(q => [pat(pad(riffs[q.riff].map(c => note(c, q.trans)))), ['D', q.drum], s.len, s.cell]));
for (const b of bars) for (const e of b) e[1] = pat(pad(D[e[1][1]].split(' ').map(d => (d === '.' ? 0 : S0 + dseg[d]))));
if (pats.length > 254) throw Error('patterns');
pats.forEach((p, i) => putb(PATROW + (i >> 1), (i & 1) * 16, p));
row = PATROW + ((pats.length + 1) >> 1);
const SONGROWS = bars.map(b => {
  const r0 = row,
    l = [[b[0][2], b[0][3]], ...b.map(e => [e[0], e[1]]), [255, 0]];
  l.forEach((e, i) => putb(r0 + ((i / 20) | 0), (i % 20) * 2, e));
  row = r0 + Math.ceil(l.length / 20);
  return r0;
});
const SROWS = side.length;
if (SROWS > 160) throw Error('tables need ' + SROWS + ' rows');
const sidepages = [...Array(Math.ceil(SROWS / 6))].map((_, p) => {
  const b = new Uint8Array(256);
  for (let k = 0; k < 6; k++) if (side[p * 6 + k]) b.set(side[p * 6 + k], k * SW);
  return b;
});
// ---- what the unpacker gets
const list = [...rows].sort((a, b) => a[0] - b[0]),
  want = [];
for (let r = RES; r < 256; r++) if (r < 0xb0 || (r >= FREE2 && r < sr) || r >= SMPEND) want.push(r);
if (String(list.map(l => l[0])) !== String(want)) throw Error('rows ' + list.map(l => l[0].toString(16)));
const blob = Buffer.concat([...uniq.map(u => Buffer.concat([Buffer.from(u), Buffer.alloc(16)])), ...sidepages.map(p => Buffer.from(p))]);
module.exports = {
  demand,
  RLEN,
  RCOPY,
  RES,
  FREE2,
  DEMAND,
  PAGES,
  home,
  SW,
  T,
  uniq,
  rows: list,
  fx,
  side,
  sidepages,
  SROWS,
  SIDE,
  RING,
  SMP,
  SMPN: sr - SMP,
  SMPEND,
  PATROW,
  SONGROWS,
  REST: S0 + sid.rest,
  S0,
  blob,
  CODE: B.CODE,
  segs: all,
  pats,
  bars
};
if (require.main === module) {
  console.log(
    'on demand',
    demand.map(d => d.name + ' ' + d.n).join(', '),
    '=',
    demand.reduce((s, d) => s + d.n, 0),
    'rows'
  );
  const { pack } = require('../pack.js');
  console.log(
    'rows of samples',
    sr - SMP,
    'of',
    SMPEND - SMP,
    '(' + bins.length + ' stored)',
    '| pieces',
    uniq.length,
    '| segments',
    all.length,
    'patterns',
    pats.length,
    'tables',
    side.length,
    'rows of 40 | songs at rows',
    SONGROWS.join(' '),
    '| pages',
    blob.length / 256,
    'packed',
    pack(blob).data.length
  );
}
