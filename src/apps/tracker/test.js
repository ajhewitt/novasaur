// Plays songs in the emulator and compares what sounds, and what is on the screen, with the MIDI file.
'use strict';
const fs = require('fs'), path = require('path'), assert = require('assert');
const { program } = require('./build.js'), song = require('./song.js');

const S = program.symbols, BANK = 0x10000;                             // it runs in the kernel bank
const FRAME = 13343, RATE = 412500 / 43, ESC = 0x76, SPACE = 0x29;     // us, samples per second, scan codes
const LEAD_IN = 8;                                                     // frames before the first note, after the way down the screen

// Every note of a MIDI file: [frame, channel, note]. The clock counts like that of the tracker, in ticks / 256
function notes(file) {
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
        if (status >> 4 === 9 && file[p + 1]) events.push([at, status & 15, file[p]]);
        p += status >> 5 === 6 ? 1 : 2;
      }
    }
    p = end;
  }
  let now = 0, frame = ROWS + LEAD_IN, step = Math.floor(ppq * FRAME / (500000 >> 8));
  const out = [];
  for (const [at, channel, value] of events.sort((a, b) => a[0] - b[0])) {
    while (now >> 8 < at) { now += step; frame++; }
    if (channel === 'tempo') step = Math.floor(ppq * FRAME / value); else out.push([frame, channel, value]);
  }
  return out;
}
const ROWS = S.ROWS;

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

function plays(start) {
  const { nova, m, time } = play(start), zero = y => nova.ram[y << 8 | 0xFF], want = notes(song).filter(n => n[0] < ROWS + 1200);
  const until = name => { nova.breakpoint = S[name]; m.run(5); nova.breakpoint = -1; assert.ok(nova.stopped, 'the song stands still'); };
  nova.cpu = 1;
  const left = new Set(want);
  for (;;) {
    until('PLAY2');                                                    // an event: D is its code, B the note
    const { bc, de } = nova.regs(), code = de >> 8, n = bc >> 8, now = time();
    if (now >= ROWS + 1200) break;
    if (code === 0x80) {
      const drum = [...left].find(([t, channel]) => t === now && channel === 9);
      assert.ok(drum, `a drum too much at ${now}`); left.delete(drum);
    } else if (code > 0x80) {
      const v = code & 3, found = [...left].find(([t, channel, value]) => t === now && channel !== 9 && value === n);
      assert.ok(found, `note ${n} at ${now} is not in the song`); left.delete(found);
      until('KEYQ');                                                   // and now it sounds
      const hertz = (zero(0x8C + 7 * v) | zero(0x8D + 7 * v) << 8) * RATE / 65536;
      assert.ok(Math.abs(hertz / (440 * 2 ** ((n - 69) / 12)) - 1) < 0.006, `${hertz.toFixed(0)} Hz instead of note ${n}`);
      assert.ok(zero(0x8E + 7 * v) >> 4, `note ${n} at ${now} is silent`);
    }
  }
  assert.strictEqual(left.size, 0, `${left.size} notes are missing, the first at ${[...left][0]}`);
  return `${want.length} notes and drums, each of them on its frame`;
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
  assert.deepStrictEqual(Object.keys(seen), [String(2 * ROWS)], `first line of the keys, and how often: ${JSON.stringify(seen)}`);
  assert.strictEqual(at('STALLS'), 0, 'the song had to wait');
  return seen[2 * ROWS];
}

// Five tracks with eight notes per second each, all at the same time: too much for one row per frame
function dense() {
  const track = base => {
    const data = []; for (let i = 0; i < 96; i++) { const n = base + i * 5 % 12; data.push(0, 0x90, n, 90, 48, 0x90, n, 0); }
    return [...Buffer.from('MTrk'), 0, 0, data.length + 4 >> 8, data.length + 4 & 255, ...data, 0, 0xFF, 0x2F, 0];
  };
  return Uint8Array.from([...Buffer.from('MThd'), 0, 0, 0, 6, 0, 1, 0, 5, 0, 192, ...[36, 48, 60, 72, 84].flatMap(track)]);
}

function keys(start) {
  const own = play(start), busy = play(start, dense());
  assert.deepStrictEqual([own.at('SLOW'), busy.at('SLOW')], [0, 1]);
  let frames = standsStill(own, 10) + standsStill(busy, 6);
  for (const it of [own, busy]) for (let i = 0; i < 2; i++) { it.press(SPACE); frames += standsStill(it, 0.5); }
  return `${frames} frames`;
}

// From a console that has scrolled, and with a session on the serial port
function leaves(start) {
  const { m, nova, press } = play(start, song, 60), serial = text => { for (const c of text) nova.serial(c.charCodeAt(0)); };
  m.run(1); press(ESC);
  const from = m.seconds(); m.waitFor(() => nova.atPrompt(), 5); const took = m.seconds() - from;
  assert.match(m.text(), /^\s*a>_?$/i);
  m.command('DIR'); m.waitFor(/TRACKER +COM[^]*>/);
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
  'Tracker: the keys stand still': keys,
  'Tracker: Esc goes back to CP/M': leaves,
  'Tracker: files it cannot play': refuses
};
