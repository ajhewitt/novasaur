// A robot plays Grazer: it walks to the nearest seed and doesn't care about the beetles, until they catch it.
'use strict';
const fs = require('fs'), path = require('path'), assert = require('assert');
const { program } = require('./build.js');
const { plan } = require('./art.js');
const { PS2, ps2Make, ps2Break } = require('../../../emulator/ps2.js');

const KEYS = ['ArrowRight', 'ArrowDown', 'ArrowLeft', 'ArrowUp'], DX = [1, 0, -1, 0], DY = [0, 1, 0, -1];
const S = program.symbols, BANK = 0x10000, SIZE = plan.length;          // the game runs in the kernel bank

// First step on the shortest way to something that is good
function firstStep(x0, y0, good) {
  const queue = [[x0, y0, -1]], seen = new Set([x0 + ',' + y0]);
  for (const [x, y, first] of queue) {
    if (first >= 0 && good(x, y)) return first;
    for (let d = 0; d < 4; d++) {
      const a = (x + DX[d] + SIZE) % SIZE, b = y + DY[d];
      if (!'.o'.includes(plan[b][a]) || seen.has(a + ',' + b)) continue;
      seen.add(a + ',' + b); queue.push([a, b, first < 0 ? d : first]);
    }
  }
  return -1;
}

// Starts the game and runs it to the title. until() runs on to another place
function title(start) {
  const m = start(), { nova } = m;
  const until = (name, seconds) => {
    nova.cpu = 1; nova.breakpoint = S[name]; m.run(seconds); nova.breakpoint = -1;
    assert.ok(nova.stopped, `it never gets to ${name}`);
  };
  m.program('GRAZER.COM', program.bytes);
  until('TITL1', 20);
  return { m, nova, until, ram: at => nova.ram[BANK + at], set: (at, byte) => { nova.ram[BANK + at] = byte; } };
}

function play(start) {
  const { m, nova, until, ram } = title(start), hero = field => ram((S.EP << 8) + S[field]);
  const score = () => [0, 1, 2].map(i => ram(S.SCORE + i).toString(16).padStart(2, '0')).join('');
  const seeds = () => ram(S.LEFT) | ram(S.LEFT + 1) << 8;
  // Walls and seeds on the screen against the lists in memory, while nobody stands in the way
  const wrongBytes = () => {
    let wrong = 0;
    for (let y = 0; y < SIZE; y++) for (let x = 0; x < SIZE; x++) {
      const item = ram(S.MAP + y * 32 + x), from = item ? [0, S.PDOT, S.PPEP, S.PEGG][item] : S.TCOPY + ram(S.TMAP + y * SIZE + x) * 32;
      for (let i = 0; i < 32; i++) if (nova.ram[12 + y * 8 + (i >> 2) << 8 | 30 + x * 4 + (i & 3)] !== ram(from + i)) wrong++;
    }
    return wrong;
  };

  m.run(0.5);
  nova.key(ps2Make(PS2.Space)); m.run(0.1); nova.key(ps2Break(PS2.Space));
  until('READY', 10); assert.strictEqual(wrongBytes(), 0, 'the maze is wrong at the start');
  until('PLAY', 10);
  const all = seeds(), from = m.seconds(); let last = -1;
  while (!ram(S.FLAG) && m.seconds() - from < 60) {
    until('KEYS', 1);
    const go = firstStep(hero('FTX'), hero('FTY'), (x, y) => ram(S.MAP + y * 32 + x));
    if (go >= 0 && go !== last) { nova.key(ps2Make(PS2[KEYS[go]])); last = go; }
  }
  const eaten = all - seeds(), lives = ram(S.LIVES);
  assert.ok(eaten >= 20, `only ${eaten} seeds`);
  until('READY', 10); assert.strictEqual(wrongBytes(), 0, 'the maze is wrong after a life');
  assert.strictEqual(ram(S.LIVES), lives - 1);
  return `${eaten} seeds in ${(m.seconds() - from).toFixed(0)} s, ${+score()} points, every byte of the maze right`;
}

// Every effect, played on the title page because nothing else sounds there. Each note has to come in its turn with
// the right pitch and level, and no harmonic may be above half the sample rate: it would turn into another tone
function effects(start) {
  const { m, nova, ram, set } = title(start), RATE = 412500 / 43, STEP = 1 / 15;
  const zero = y => nova.ram[y << 8 | 0xFF], level = v => zero(0x8E + 7 * v) >> 4;
  const check = (v, note, loud, what) => {
    const top = (zero(0x8E + 7 * v) & 15) + 1, hertz = (zero(0x8C + 7 * v) | zero(0x8D + 7 * v) << 8) * RATE / 65536;
    assert.strictEqual(level(v), loud, `${what}: wrong level`);
    if (!loud) return;
    assert.ok(Math.abs(hertz / (440 * 2 ** ((note - 69) / 12)) - 1) < 0.006, `${what}: ${hertz.toFixed(0)} Hz instead of note ${note}`);
    assert.ok(top * hertz < RATE / 2, `${what}: harmonic ${top} of ${hertz.toFixed(0)} Hz`);
  };
  // To the middle of the step in which the voice starts again
  const starts = (v, loud) => {
    let ms = 0;
    for (const on of [false, true]) while ((level(v) === loud) !== on) { assert.ok(ms++ < 700, `voice ${v} doesn't start`); m.run(0.001); }
    m.run(STEP / 2);
  };
  set(S.FLAG, 3); nova.ram[0xCEFF] = 2;                                          // no footsteps, three voices
  let count = 0;
  for (const name of ['SPEP', 'SEGG', 'SSTOMP', 'TUNE', 'TUNEUP', 'TUNEDN', 'SMUN2', 'SMUN1']) {
    m.run(0.8);
    let at = S[name], hiss = 0;
    const loud = ram(at + 1), fade = ram(at + 2), hissFade = ram(at + 3);
    if (name.startsWith('SMUN')) set(S.MUNCH, 2);                                // a seed: both notes in turn
    else { set(S.SPTR, at & 255); set(S.SPTR + 1, at >> 8); set(S.STIME, 255); }
    starts(1, loud);
    for (at += 4; ram(at); at += 2) for (let step = 0; step < (ram(at + 1) & 127); step++) {
      if (!step && ram(at + 1) > 127) hiss = 15;
      check(1, ram(at), Math.max(0, loud - fade * step), `${name}, note ${++count}`);
      assert.strictEqual(level(0), hiss, `${name}: wrong level of the noise`);
      hiss = Math.max(0, hiss - hissFade); m.run(STEP);
    }
  }
  m.run(0.8); set(S.LEFT, 240); set(S.LEFT + 1, 0); set(S.FLAG, 0);
  for (const scared of [0, 1]) for (let i = 0; i < 4; i++) {
    set(S.FRIGHT, scared); starts(2, 10);
    check(2, [[S.NE2, S.NA2], [S.ND4, S.NE4]][scared][ram(S.BEATN) & 1], 10, 'footsteps');
  }
  return `${count} steps of 8 effects, and the footsteps`;
}

function upToDate() {
  const file = fs.readFileSync(path.join(__dirname, '../../../lib/grazer.com'));
  assert.ok(file.equals(Buffer.from(program.bytes)), 'run src/games/grazer/build.js');
}

module.exports = { 'Grazer: lib has what the sources give': upToDate, 'Grazer: every note of its effects': effects, 'Grazer: a robot plays': play };
