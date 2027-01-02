// Plays songs in the emulator and compares what sounds, and what is on the screen, with the MIDI file.
'use strict';
const fs = require('fs'), path = require('path'), assert = require('assert');
const { program } = require('./build.js'), song = require('./song.js');

const S = program.symbols, BANK = 0x10000;                             // it runs in the kernel bank
const FRAME = 13343, RATE = 412500 / 43, ESC = 0x76, SPACE = 0x29;     // us, samples per second, scan codes
const LEAD_IN = 8;                                                     // frames before the first note, after the way down the screen

// What a MIDI file asks for, in frames: notes { channel, note, from, to } and drums { at, note }. The clock counts like
// that of the tracker, in ticks / 256
function score(file) {
  const events = [], ppq = file[12] << 8 | file[13];
  for (let p = 14; p < file.length;) {
    const end = p + 8 + (file[p + 6] << 8 | file[p + 7]); p += 8;
    const number = () => { let v = 0, b; do { b = file[p++]; v = v << 7 | b & 127; } while (b & 128); return v; };
    for (let at = 0, status = 0; p < end;) {
      at += number(); if (file[p] & 128) status = file[p++];
      if (status === 0xFF) {
        const kind = file[p++], size = number();
        if (kind === 0x51) events.push([at, 'tempo', file[p] << 8 | file[p + 1]]);
        p += size;
      } else {
        if (status >> 4 === 9 || status >> 4 === 8) events.push([at, status & 15, file[p], status >> 4 === 9 && file[p + 1]]);
        p += status >> 5 === 6 ? 1 : 2;
      }
    }
    p = end;
  }
  let now = 0, frame = S.ROWS + LEAD_IN, step = Math.floor(ppq * FRAME / (500000 >> 8));
  const notes = [], drums = [], on = new Map();
  for (const [at, channel, value, loud] of events.sort((a, b) => a[0] - b[0])) {
    while (now >> 8 < at) { now += step; frame++; }
    const key = channel + '/' + value;
    if (channel === 'tempo') step = Math.floor(ppq * FRAME / value);
    else if (channel === 9) { if (loud) drums.push({ at: frame, note: value }); }
    else if (loud) { const n = { channel, note: value, from: frame, to: Infinity }; on.set(key, n); notes.push(n); }
    else if (on.has(key)) { on.get(key).to = frame; on.delete(key); }
  }
  return { notes, drums };
}

// A MIDI file, 96 ticks per quarter. Every part: { channel, program, notes: [[tick, length, note, velocity]] }
function midi(parts) {
  const number = n => n > 127 ? [...number(n >> 7).map(b => b | 128), n & 127] : [n];
  const chunk = ({ channel, program, notes }) => {
    const events = notes.flatMap(([at, length, note, loud = 100]) => [[at, 1, 0x90 | channel, note, loud], [at + length, 0, 0x90 | channel, note, 0]]);
    const data = [0, 0xC0 | channel, program]; let t = 0;
    for (const [at, , ...bytes] of events.sort((a, b) => a[0] - b[0] || a[1] - b[1])) { data.push(...number(at - t), ...bytes); t = at; }
    data.push(0, 0xFF, 0x2F, 0);
    return [...Buffer.from('MTrk'), 0, 0, data.length >> 8, data.length & 255, ...data];
  };
  return Uint8Array.from([...Buffer.from('MThd'), 0, 0, 0, 6, 0, 1, 0, parts.length, 0, 96, ...parts.flatMap(chunk)]);
}

// The machine with the tracker and some files on drive A:
function machine(start, files) {
  const m = start();
  for (const [name, data] of Object.entries({ 'TRACKER.COM': program.bytes, ...files })) m.nova.writeFile(name, data);
  m.type('\x03'); m.run(0.3);                                          // ^C: CP/M reads the directory again
  return m;
}

// Starts it, with a file if there is one, and runs to the beginning of the song
function play(start, file, before = 0) {
  const m = machine(start, file && { 'SONG.MID': file }), { nova } = m;
  for (let i = 0; i < before; i++) { m.type('\r'); m.waitFor(() => nova.atPrompt()); }
  m.command(file ? 'TRACKER SONG' : 'TRACKER');
  m.waitFor(() => nova.mode.n === S.MODE, 60);
  const at = (name, offset = 0) => nova.ram[BANK + S[name] + offset];
  m.waitFor(() => at('PAUSED') === 2); m.waitFor(() => at('PAUSED') === 0);
  return { m, nova, at, time: () => at('T') | at('T', 1) << 8, press: code => { nova.key([code]); m.run(0.1); nova.key([0xF0, code]); } };
}

// What the voices do while it plays: sounds { voice, note, from, to } and drums { at, kind }. look(voice, note, time) is
// called when a note has begun. An event is played at PLAY2: D is its code, B the note
function listen({ nova, m, time }, until, look = () => {}) {
  const sounds = [], drums = [], voices = {};
  const run = name => { nova.breakpoint = S[name]; m.run(5); nova.breakpoint = -1; assert.ok(nova.stopped, 'the song stands still'); };
  nova.cpu = 1;
  for (;;) {
    run('PLAY2');
    const { bc, de } = nova.regs(), code = de >> 8, note = bc >> 8, now = time(), voice = code & 7;
    if (now >= until || code === 0x41) { for (const v of Object.values(voices)) if (v) v.to = now; return { sounds, drums }; }
    if (code === 0x80) { drums.push({ at: now, kind: note }); continue; }
    if (voice < 1 || voice > 3 || code & 0x40) continue;
    if (voices[voice]) voices[voice].to = now;
    voices[voice] = null;
    if (code < 0x80) continue;
    sounds.push(voices[voice] = { voice, note, from: now, to: now }); run('KEYQ'); look(voice, note, now);
  }
}
const near = (a, b) => Math.abs(a - b) <= 1;                           // a big chord may need two frames
// Nothing may sound that is not on in the file at that time
function allowed(sounds, notes) {
  for (const s of sounds) assert.ok(s.to - s.from < 2 || notes.some(n => n.note === s.note && n.from <= s.from && n.to >= s.to - 1),
    `voice ${s.voice} plays ${s.note} from ${s.from} to ${s.to}`);
}

function plays(start) {
  const it = play(start), zero = y => it.nova.ram[y << 8 | 0xFF], until = S.ROWS + 2300, { notes, drums } = score(song);
  const heard = listen(it, until, (v, note, at) => {
    const hertz = (zero(0x8C + 7 * v) | zero(0x8D + 7 * v) << 8) * RATE / 65536;
    assert.ok(Math.abs(hertz / (440 * 2 ** ((note - 69) / 12)) - 1) < 0.006, `${hertz.toFixed(0)} Hz instead of note ${note}`);
    assert.ok(zero(0x8E + 7 * v) >> 4, `note ${note} at ${at} is silent`);
  });
  const want = notes.filter(n => n.from < until - 2);
  for (const n of want) assert.ok(heard.sounds.some(s => s.note === n.note && s.from === n.from), `note ${n.note} at ${n.from} is missing`);
  allowed(heard.sounds, notes);
  const beats = new Set(drums.filter(d => d.at < until - 2).map(d => d.at));
  for (const at of beats) assert.strictEqual(heard.drums.filter(d => d.at === at).length, 1, `drums at ${at}`);
  return `${want.length} notes and ${beats.size} drums, each of them on its frame`;
}

// A band with more notes than voices, and it only begins after 3 seconds. Bass and melody matter most, the organ plays
// chords of five notes that last for two bars, and up to four drums hit at the same time, the hi-hat last
function band(start) {
  const BAR = 384, from = 6 * 96, bars = 8, times = (n, f) => Array.from({ length: n }, (_, i) => f(i));
  const bass = times(bars * 4, i => [from + i * 96, 90, [33, 33, 40, 28][i & 3]]);
  const organ = times(bars / 2, i => [57, 60, 64, 67, 72].map(n => [from + i * 2 * BAR, 2 * BAR - 6, n + (i & 1) * 2])).flat();
  const melody = times(bars / 2, i => times(8, k => [from + (i * 2) * BAR + k * 48, 44, [76, 74, 72, 69, 72, 74, 76, 79][k]])).flat();
  const riff = times(bars * 2, i => [from + i * 192 + 72, 20, 84 + (i & 1) * 3]);
  const HAT = 42, SHAKER = 70, KICK = 36, SNARE = 38;
  const drums = times(bars * 8, i => [...i % 4 === 2 ? [SNARE] : [], ...i & 1 ? [] : [KICK], HAT, SHAKER].map(n => [from + i * 48, 10, n])).flat();
  const file = midi([{ channel: 2, program: 19, notes: organ }, { channel: 9, program: 0, notes: drums }, { channel: 0, program: 33, notes: bass },
    { channel: 1, program: 80, notes: melody }, { channel: 3, program: 50, notes: riff }]);
  const { notes } = score(file), heard = listen(play(start, file), Infinity);
  allowed(heard.sounds, notes);
  const part = channel => notes.filter(n => n.channel === channel), all = (channel, name) => {
    for (const n of part(channel)) assert.ok(heard.sounds.some(s => s.note === n.note && near(s.from, n.from) && near(s.to, n.to)), `the ${name} loses note ${n.note} at ${n.from}`);
  };
  all(0, 'bass'); all(1, 'melody'); all(3, 'riff');
  // in every second bar nobody needs the third voice but the riff now and then: the organ comes back
  const chords = part(2), long = chords.filter(n => heard.sounds.some(s => s.note === n.note && s.from > n.from + 100 && s.from < n.to && s.to - s.from > 40));
  assert.ok(new Set(long.map(n => n.from)).size === bars / 2, 'the organ does not come back');
  const beats = [...new Set(score(file).drums.map(d => d.at))], HEARD = { hat: 1, kick: 5, snare: 8 };
  assert.strictEqual(heard.drums.length, beats.length);
  heard.drums.forEach(({ at, kind }, i) => assert.deepStrictEqual([near(at, beats[i]), kind], [true, i & 1 ? HEARD.hat : i % 4 === 2 ? HEARD.snare : HEARD.kick], `drum ${i}`));
  return `${notes.length} notes, up to four drums at a time`;
}

// The picture moves by one row per frame, and two rows of the keys are drawn again each time. If one of them comes
// too late, or VSTART in the wrong frame, the keys jump
function standsStill({ m, nova, at }, seconds) {
  const WIDE = nova.FW, pixel = (x, y) => nova.fb[y * WIDE + (x + 1) * 4 + 1], seen = {};
  const x = 5 + 2 * 28;                                                // between B and C: no note falls there
  for (let last = nova.frames, end = m.seconds() + seconds; m.seconds() < end;) {
    nova.run(nova.cyc + 2000); if (nova.frames === last) continue; last = nova.frames;
    let y = 479; while (pixel(x, y) === pixel(x, 479)) y--;
    seen[y + 1] = (seen[y + 1] || 0) + 1;
  }
  assert.deepStrictEqual(Object.keys(seen), [String(2 * S.ROWS)], `first line of the keys, and how often: ${JSON.stringify(seen)}`);
  assert.strictEqual(at('STALLS'), 0, 'the song had to wait');
  return seen[2 * S.ROWS];
}

// Five parts with eight notes per second each, all at the same time: too much for one row per frame
const dense = () => midi([36, 48, 60, 72, 84].map((base, channel) => ({ channel, program: 0, notes: Array.from({ length: 96 }, (_, i) => [i * 24, 12, base + i * 5 % 12, 90]) })));

// Chords of six notes, so that the parser has to look for voices all the time, but the picture still moves with every frame
const chords = () => midi([{ channel: 0, program: 50, notes: Array.from({ length: 120 }, (_, i) => [48, 55, 60, 64, 67, 72].map(n => [i * 60, 50, n + i % 5])).flat() }]);

function keys(start) {
  const songs = [play(start), play(start, chords()), play(start, dense())];
  assert.deepStrictEqual(songs.map(it => it.at('SLOW')), [0, 0, 1]);
  let frames = songs.reduce((sum, it) => sum + standsStill(it, 8), 0);
  for (const it of [songs[0], songs[2]]) for (let i = 0; i < 2; i++) { it.press(SPACE); frames += standsStill(it, 0.5); }
  return `${frames} frames`;
}

// From a console that has scrolled, and with a session on the serial port
function leaves(start) {
  const { m, nova, press } = play(start, song, 60), serial = text => { for (const c of text) nova.serial(c.charCodeAt(0)); };
  m.run(1); press(ESC);
  const from = m.seconds(); m.waitFor(() => nova.atPrompt(), 5); const took = m.seconds() - from;
  assert.match(m.text(), /^\s*a>_?$/i);
  const lit = () => nova.fb.reduce((n, pixel) => n + ((pixel & 0xFFFFFF) !== 0), 0);      // text is not enough: black on black looks empty
  m.run(0.1); const prompt = lit(); assert.ok(prompt > 20, 'the prompt is there, but nobody can see it');
  m.command('DIR'); m.waitFor(/TRACKER +COM[^]*>/); m.run(0.1); assert.ok(lit() > 5 * prompt, 'DIR is not visible');
  const before = m.sent().length; serial('dir b:\r'); m.waitFor(() => /XSUB[^]*>$/.test(m.sent().slice(before)), 10);
  m.command('TRACKER'); m.waitFor(() => nova.mode.n === S.MODE, 60);
  return `back at the prompt after ${took.toFixed(1)} s`;
}

function refuses(start) {
  const m = machine(start, { 'TEXT.MID': Buffer.from('not music'.repeat(50)), 'BIG.MID': new Uint8Array(60000) });
  for (const [name, answer] of [['NOBODY', /No file/], ['TEXT', /Not a MIDI file/], ['BIG', /The file is too big/]]) {
    m.command('TRACKER ' + name); m.waitFor(answer, 30); m.waitFor(() => m.nova.atPrompt());
  }
  m.nova.ram[0xE6FF] = 0; m.command('TRACKER'); m.waitFor(/This needs v2 of the ROM/);     // what HWSTAT reads there
}

module.exports = {
  'Tracker: lib has what the sources give'() {
    assert.ok(fs.readFileSync(path.join(__dirname, '../../../lib/tracker.com')).equals(Buffer.from(program.bytes)), 'run src/apps/tracker/build.js');
  },
  'Tracker: every note of its song': plays,
  'Tracker: a band with too many notes': band,
  'Tracker: the keys stand still': keys,
  'Tracker: Esc goes back to CP/M': leaves,
  'Tracker: files it cannot play': refuses
};
