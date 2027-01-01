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

function play(start) {
  const m = start(), { nova } = m, ram = at => nova.ram[BANK + at], hero = field => ram((S.EP << 8) + S[field]);
  // Runs until the game gets to this place
  const until = (name, seconds) => {
    nova.cpu = 1; nova.breakpoint = S[name]; m.run(seconds); nova.breakpoint = -1;
    assert.ok(nova.stopped, `it never gets to ${name}`);
  };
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

  m.program('GRAZER.COM', program.bytes);
  until('TITL1', 20); m.run(0.5);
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

function upToDate() {
  const file = fs.readFileSync(path.join(__dirname, '../../../lib/grazer.com'));
  assert.ok(file.equals(Buffer.from(program.bytes)), 'run src/games/grazer/build.js');
}

module.exports = { 'Grazer: lib has what the sources give': upToDate, 'Grazer: a robot plays': play };
