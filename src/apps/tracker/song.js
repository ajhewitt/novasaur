#!/usr/bin/env node
// The song that comes with the tracker: "In the Hall of the Mountain King" by Edvard Grieg (1843-1907), from his
// music for Peer Gynt of 1875, arranged for three voices and drums. It gets faster with every bar.
//
//   src/apps/tracker/song.js mountain.mid      writes it as a MIDI file
'use strict';
const PPQ = 96, E = PPQ / 2, BAR = 4 * PPQ, MELODY = 0, BASS = 1, CHORDS = 2, DRUMS = 9;
const names = ['In the Hall of the Mountain King', 'Melody', 'Bass', 'Chords', 'Drums'], tracks = names.map(() => []);
const TRACK = { [MELODY]: 1, [BASS]: 2, [CHORDS]: 3, [DRUMS]: 4 };
const KICK = 36, SNARE = 38, HAT = 42, CRASH = 49, TOMS = [48, 47, 45, 43];

const put = (ch, at, ...bytes) => tracks[TRACK[ch]].push([Math.round(at), ...bytes]);
const note = (ch, at, len, n, velocity) => { put(ch, at, 0x90 | ch, n, velocity); put(ch, at + len, 0x90 | ch, n, 0); };
const sound = (ch, at, program) => put(ch, at, 0xC0 | ch, program);
const tempo = (at, bpm) => { const us = Math.round(6e7 / bpm); tracks[0].push([at, 0xFF, 0x51, 3, us >> 16, us >> 8 & 255, us & 255]); };

// The two phrases, four bars each: [steps above the root, eighths]. The root is B, then F sharp
const A = [[0, 1], [2, 1], [3, 1], [5, 1], [7, 1], [3, 1], [7, 2], [6, 1], [2, 1], [6, 2], [5, 1], [1, 1], [5, 2],
  [0, 1], [2, 1], [3, 1], [5, 1], [7, 1], [3, 1], [7, 1], [12, 1], [10, 1], [7, 1], [3, 1], [7, 1], [10, 4]];
const B = [[7, 1], [9, 1], [11, 1], [12, 1], [14, 1], [11, 1], [14, 2], [15, 1], [11, 1], [15, 2], [14, 1], [11, 1], [14, 2],
  [7, 1], [9, 1], [11, 1], [12, 1], [14, 1], [11, 1], [14, 2], [15, 1], [11, 1], [15, 2], [14, 4]];
// What goes with them, two beats each: bass note and the two notes of the chord, above B
const HARMONY = new Map([
  [A, [[0, 3, 7], [0, 3, 7], [2, 6, 9], [1, 5, 8], [0, 3, 7], [0, 3, 7], [3, 7, 10], [3, 7, 10]]],
  [B, [[7, 11, 14], [7, 11, 14], [3, 7, 11], [7, 11, 14], [7, 11, 14], [7, 11, 14], [3, 7, 11], [7, 11, 14]]]]);

let bar = 0;
function phrase(p, { root, bass, chords, loud, drums }) {
  let t = bar * BAR;
  for (const [step, eighths] of p) { note(MELODY, t, eighths * E - 6, root + step, loud + (eighths > 1 ? 10 : 0)); t += eighths * E; }
  HARMONY.get(p).forEach(([low, third, fifth], i) => {
    const at = (bar * 4 + i * 2) * PPQ, down = low > 5 ? low - 12 : low;
    if (bass === 'beats') { note(BASS, at, E, 35 + down, loud - 4); note(BASS, at + PPQ, E, 35 + down + (down < 0 ? 7 : -5), loud - 12); }
    else for (let k = 0; k < 4; k++) note(BASS, at + k * E, E - 8, 35 + down + (k & 1) * 12, loud - 5);
    if (chords) for (const k of [1, 3]) note(CHORDS, at + k * E, E - 12, chords + (k === 1 ? third : fifth), loud - 15);
  });
  for (let b = 0; b < 4; b++) {
    const at = (bar + b) * BAR;
    if (drums >= 1) for (let k = 0; k < 8; k++) note(DRUMS, at + k * E, 10, HAT, k & 1 ? loud - 40 : loud - 20);
    if (drums >= 2) for (const k of [0, 2]) { note(DRUMS, at + k * PPQ, 10, KICK, loud); note(DRUMS, at + (k + 1) * PPQ, 10, SNARE, loud - 10); }
    if (drums >= 3 && !b) note(DRUMS, at, 10, CRASH, 110);
    if (drums >= 3 && b === 3) TOMS.forEach((n, k) => note(DRUMS, at + (4 + k) * E, 10, n, 110));
  }
  bar += 4;
}

// Quiet and low, then an octave higher with drums, then as fast as it goes
sound(MELODY, 0, 70); sound(BASS, 0, 45); sound(CHORDS, 0, 45);
for (const p of [A, B, A]) phrase(p, { root: 47, bass: 'beats', chords: 0, loud: 64, drums: 0 });
sound(MELODY, bar * BAR, 71); sound(BASS, bar * BAR, 33);
for (const p of [A, B, A]) phrase(p, { root: 59, bass: 'beats', chords: 47, loud: 90, drums: p === A && bar > 12 ? 2 : 1 });
sound(MELODY, bar * BAR, 81); sound(CHORDS, bar * BAR, 62);
for (const p of [A, A, B, B, A, A]) phrase(p, { root: 71, bass: 'eighths', chords: 47, loud: 112, drums: 3 });
// The end: run, blow, run, blow, and the mountain comes down
for (const up of [0, 7, 0, 7]) {
  const at = bar * BAR;
  [0, 2, 3, 5, 7, 3, 7, 12].forEach((s, k) => note(MELODY, at + k * E / 2, E / 2 - 3, 71 + up + s, 112));
  for (const k of [4, 6]) {
    note(MELODY, at + k * E, E, 83 + up - (up ? 12 : 0), 120); note(CHORDS, at + k * E, E, 62 + (up ? 4 : 0), 120); note(BASS, at + k * E, E, 35 + up - (up ? 12 : 0) + 12, 120);
    note(DRUMS, at + k * E, 10, k === 4 ? CRASH : SNARE, 120); note(DRUMS, at + k * E + E / 2, 10, KICK, 110);
  }
  bar++;
}
for (let k = 0; k < 16; k++) { note(DRUMS, bar * BAR + k * E / 2, 10, SNARE, 50 + 4 * k); note(BASS, bar * BAR + k * E / 2, E / 2 - 4, 35 + (k & 1) * 12, 60 + 4 * k); }
bar++;
note(MELODY, bar * BAR, BAR * 2, 83, 120); note(CHORDS, bar * BAR, BAR * 2, 66, 120); note(BASS, bar * BAR, BAR * 2, 35, 120); note(DRUMS, bar * BAR, 10, CRASH, 127);
for (let b = 0; b < bar; b++) tempo(b * BAR, b < 12 ? 112 + b * 2 : b < 24 ? 138 + (b - 12) * 2.5 : b < 48 ? 170 + (b - 24) * 3.5 : 250);
tempo(bar * BAR, 120);

const varlen = n => { const b = [n & 127]; while (n >>= 7) b.unshift(n & 127 | 128); return b; };
function chunk(events, i) {
  const text = [...names[i]].map(c => c.charCodeAt(0)), out = [0, 0xFF, 3, text.length, ...text];
  let t = 0, status = 0;
  // what ends comes before what begins at the same time
  const order = ([, s, , v]) => s >= 0xC0 ? 0 : v ? 2 : 1;
  for (const [at, s, ...data] of events.sort((a, b) => a[0] - b[0] || order(a) - order(b))) {
    out.push(...varlen(at - t), ...s === status && s < 0xF0 ? [] : [s], ...data); t = at; status = s;
  }
  out.push(0, 0xFF, 0x2F, 0);
  return [...Buffer.from('MTrk'), 0, 0, out.length >> 8, out.length & 255, ...out];
}
module.exports = Uint8Array.from([...Buffer.from('MThd'), 0, 0, 0, 6, 0, 1, 0, tracks.length, PPQ >> 8, PPQ & 255, ...tracks.flatMap(chunk)]);

if (require.main === module) { require('fs').writeFileSync(process.argv[2] || 'mountain.mid', module.exports); console.log(`${module.exports.length} bytes, ${bar + 2} bars`); }
