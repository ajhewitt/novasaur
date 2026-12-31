// songs.js + bank.js -> the data for the board, and a model of the player: exactly what the 8080 code does
'use strict';
const B = require('./bank.js'),
  { D, SONGS } = require('./songs.js'),
  { NAMES, CODE } = B;
const LEADS = { 1: 64, 2: 66, 3: 67, 4: 69, b: 70, 5: 71, 6: 72, 7: 74, '#': 75, 8: 76 },
  SOFT = { pE: 52, pG: 55, pB: 59, pC: 60, pD: 62, pe: 64, pf: 66, pg: 67, pb: 71 };
const DR = '.KSHOXTUVskq';
// ---- parse
const riffs = [],
  ridx = new Map(),
  drumsUsed = [],
  songs = [];
const chords = new Set(),
  mutes = new Set(),
  duos = new Set(),
  softs = new Set(),
  halves = new Set();
const chordOf = t => NAMES.indexOf(t);
function tokenCode(t) {
  if (t === '.') return ['go'];
  if (t === ',') return ['rest'];
  if (t in SOFT) return ['soft', t];
  if (t[0] === "'") {
    const s = chordOf(t.slice(1));
    if (s < 0) throw Error(t);
    return ['half', s];
  }
  let m = /^([A-G]b?)\/(.)(!?)$/.exec(t);
  if (m) {
    const s = chordOf(m[1]);
    if (s < 0 || !(m[2] in LEADS)) throw Error(t);
    return ['duo', t];
  }
  let s = chordOf(t);
  if (s >= 0) return ['chord', s];
  s = NAMES.map(n => n.toLowerCase()).indexOf(t);
  if (s >= 0) return ['mute', s];
  throw Error('what is ' + t);
}
for (const [name, { cell, bars }] of Object.entries(SONGS)) {
  const own = {},
    seq = [];
  let len = 0;
  for (const bar of bars) {
    let [notes, dr] = bar.split('|').map(s => s.trim());
    let trans = 0,
      m = /\+(\d+)$/.exec(notes);
    if (m) {
      trans = +m[1];
      notes = notes.slice(0, m.index).trim();
    }
    let key = null;
    m = /=(\w+)$/.exec(notes);
    if (m) {
      key = m[1];
      notes = notes.slice(0, m.index).trim();
    }
    let cells;
    if (own[notes]) cells = own[notes];
    else {
      cells = notes.split(/\s+/).map(tokenCode);
      if (cells.length !== 16 && cells.length !== 12) throw Error(name + ': ' + cells.length + ' cells: ' + bar);
      if (key) own[key] = cells;
    }
    if (len && len !== cells.length) throw Error('bar length ' + bar);
    len = cells.length;
    if (!(dr in D)) throw Error('drums ' + dr);
    if (D[dr].split(' ').length !== len) throw Error('drums do not fit ' + bar);
    const id = JSON.stringify(cells);
    if (!ridx.has(id)) {
      ridx.set(id, riffs.length);
      riffs.push(cells);
    }
    if (!drumsUsed.includes(dr)) drumsUsed.push(dr);
    for (const [k, v] of cells) {
      if (k === 'chord') chords.add((v + trans) % 12);
      if (k === 'mute') mutes.add((v + trans) % 12);
      if (k === 'duo') duos.add(v);
      if (k === 'soft') softs.add(v);
      if (k === 'half') {
        halves.add((v + trans) % 12);
        chords.add((v + trans) % 12);
      }
    }
    seq.push({ riff: ridx.get(id), drum: dr, trans });
  }
  songs.push({ name, cell, len, seq });
}
// ---- make the samples that are needed
for (const s of [...chords].sort((a, b) => a - b)) B.chord(s);
for (const s of [...mutes].sort((a, b) => a - b)) B.mute(s);
const drumSet = [...new Set(drumsUsed.flatMap(d => D[d].split(' ')))].filter(d => d !== '.');
for (const d of drumSet) B.drum(d);
for (const d of new Set([...duos].map(d => d.replace('!', '')))) {
  const [r, l] = d.split('/');
  B.duo(d, chordOf(r), LEADS[l]);
}
for (const p of softs) B.soft(p, SOFT[p]);
// ---- segments: sample, how often, next
const seg = [],
  sid = {};
const addSeg = (name, smp, n, next) => {
  sid[name] = seg.length;
  seg.push({ name, smp, n, next });
  return seg.length - 1;
};
B.out['0'] = new Uint8Array(115);
addSeg('rest', '0', 1, 'rest');
const ms = n => n / 2.4;
for (const s of chords) {
  const k = NAMES[s];
  addSeg(k, k + ':a', 1, k + '1');
  addSeg(k + '1', k + ':1', Math.round(190 / ms(B.out[k + ':1'].length)), "'" + k);
  addSeg("'" + k, k + ':2', 1, "'" + k);
}
for (const s of mutes) {
  const k = NAMES[s].toLowerCase();
  addSeg(k, k, 1, 'rest');
}
for (const d of duos) addSeg(d, d, 1, d);
for (const p of softs) {
  const L = ms(B.out[p + ':63'].length);
  addSeg(p, p + ':63', Math.round(130 / L), p + '1');
  addSeg(p + '1', p + ':31', Math.round(200 / L), p + '2');
  addSeg(p + '2', p + ':15', Math.round(400 / L), 'rest');
}
for (const s of seg) {
  s.nexti = sid[s.next];
  if (s.nexti === seg.indexOf(s)) s.n = 255;
}
// ---- the player. The state is the one of the 8080 code: segment, bytes left of it, how often it comes yet
class Player {
  constructor(song) {
    this.note(sid.rest);
    this.song = song;
    this.bar = -1;
    this.cell = 0;
    this.left = 0;
  }
  note(i) {
    this.seg = i;
    this.times = seg[i].n;
    this.again();
  }
  again() {
    this.rest = B.out[seg[this.seg].smp].length;
    this.pos = 0;
  }
  take(n) {
    const o = [];
    while (n) {
      if (!this.rest) {
        if (--this.times) this.again();
        else this.note(seg[this.seg].nexti);
        continue;
      }
      const b = B.out[seg[this.seg].smp],
        k = Math.min(n, this.rest);
      for (let i = 0; i < k; i++) o.push(b[this.pos + i]);
      this.pos += k;
      this.rest -= k;
      n -= k;
    }
    return o;
  }
  step() {
    const S = this.song;
    if (!this.left) {
      this.bar++;
      if (this.bar === S.seq.length) return null;
      this.left = S.len;
      this.cell = 0;
    }
    const q = S.seq[this.bar],
      [k, v] = riffs[q.riff][this.cell],
      d = D[q.drum].split(' ')[this.cell];
    this.cell++;
    this.left--;
    if (k === 'rest') this.note(sid.rest);
    if (k === 'chord') this.note(sid[NAMES[(v + q.trans) % 12]]);
    if (k === 'mute') this.note(sid[NAMES[(v + q.trans) % 12].toLowerCase()]);
    if (k === 'half') this.note(sid["'" + NAMES[(v + q.trans) % 12]]);
    if (k === 'duo' || k === 'soft') this.note(sid[v]);
    const o = [];
    if (d !== '.') {
      const b = B.out['!' + d],
        n = Math.min(b.length, S.cell);
      for (let i = 0; i < n; i++) o.push(b[i]);
      if (this.times === 1) {
        const c = Math.min(n, this.rest);
        this.rest -= c;
        this.pos += c;
      }
    }
    o.push(...this.take(S.cell - o.length));
    return o;
  }
}
const render = song => {
  const p = new Player(song),
    o = [];
  for (;;) {
    const c = p.step();
    if (!c) break;
    o.push(...c);
  }
  return o;
};
module.exports = { B, D, SONGS, songs, riffs, drumsUsed, seg, sid, render, Player, DR, chords, mutes, duos, softs, CODE };
if (require.main === module) {
  const { wav } = require('./wav.js');
  let tot = 0,
    bars = 0;
  for (const s of songs) {
    const r = render(s),
      v = [];
    for (const b of r) v.push(CODE[b & 15], CODE[b >> 4]);
    const t = v.length / 4800;
    tot += t;
    bars += s.seq.length;
    const rms = Math.sqrt(v.reduce((a, b) => a + b * b, 0) / v.length);
    console.log(s.name.padEnd(9), s.seq.length, 'bars', t.toFixed(1), 's, rms', rms.toFixed(0));
    wav((process.argv[2] || '.') + '/song_' + s.name + '.wav', v);
  }
  const n = Object.values(B.out).reduce((a, b) => a + b.length, 0);
  console.log(
    'all',
    tot.toFixed(0),
    's,',
    bars,
    'bars,',
    riffs.length,
    'different riffs,',
    drumsUsed.length,
    'drum patterns,',
    seg.length,
    'segments, samples',
    Object.keys(B.out).length,
    '=',
    n,
    'bytes =',
    (n / 240).toFixed(1),
    'rows; chords',
    [...chords].map(c => NAMES[c]).join(' '),
    'mutes',
    [...mutes].map(c => NAMES[c].toLowerCase()).join(' '),
    'duos',
    duos.size
  );
}
