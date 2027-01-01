#!/usr/bin/env node
// Takes the pictures of the game for the back of the box.
//
//   node assets/games/grazer/screens.js            all of them, into build/output/grazer
//   node assets/games/grazer/screens.js 4 egg      a whole game with a picture every second, to choose from
//
// The real file runs in the emulator, and a robot plays it. The beetles throw their dice with the moment in which
// Space is pressed, so every game is another one, but the same game is always the same.
// It needs build/output/rom.hex from make_rom, and Node 18 or later.
'use strict';
const fs = require('fs'), path = require('path');
const ROOT = path.join(__dirname, '../../..'), OUT = path.join(ROOT, 'build/output/grazer');
const { start } = require(path.join(ROOT, 'emulator/test/machine.js'));
const { PS2, ps2Make, ps2Break } = require(path.join(ROOT, 'emulator/ps2.js'));
const png = require(path.join(ROOT, 'emulator/shot.js'));
const { program } = require(path.join(ROOT, 'src/games/grazer/build.js'));
const { plan } = require(path.join(ROOT, 'src/games/grazer/art.js'));

const S = program.symbols, BANK = 0x10000, SIZE = plan.length; // the game runs in the kernel bank
const KEYS = ['ArrowRight', 'ArrowDown', 'ArrowLeft', 'ArrowUp'], DX = [1, 0, -1, 0], DY = [0, 1, 0, -1];
const SEED = 1, CHILI = 2, EGG = 3;

// Which game, what he likes best in it, and the second in which the picture is taken
const SCENES = {
  seeds: { game: 1, likes: 'seeds', at: 21.8 },
  chili: { game: 4, likes: 'chili', at: 28.05 },
  egg: { game: 2, likes: 'egg', at: 14.8 }
};

function play(game, likes, seconds, look) {
  const m = start(), { nova } = m, ram = at => nova.ram[BANK + at], of = (n, field) => ram((S.EP + n << 8) + S[field]);
  const until = (name, limit) => {
    nova.cpu = 1; nova.breakpoint = S[name]; m.run(limit); nova.breakpoint = -1;
    if (!nova.stopped) throw new Error(`the game never gets to ${name}`);
  };
  // How far it is to the next good place, from everywhere
  const way = good => {
    const queue = [], far = new Map();
    for (let y = 0; y < SIZE; y++) for (let x = 0; x < SIZE; x++) if (good(x, y)) { queue.push([x, y]); far.set(x + ',' + y, 0); }
    for (const [x, y] of queue) for (let d = 0; d < 4; d++) {
      const a = (x + DX[d] + SIZE) % SIZE, b = y + DY[d], at = a + ',' + b;
      if (!'.o'.includes(plan[b]?.[a]) || far.has(at)) continue;
      far.set(at, far.get(x + ',' + y) + 1); queue.push([a, b]);
    }
    return (x, y) => far.get(x + ',' + y) ?? 99;
  };

  m.program('GRAZER.COM', program.bytes);
  until('TITL1', 20); m.run(0.5 + game * 0.137);
  nova.key(ps2Make(PS2.Space)); m.run(0.1); nova.key(ps2Break(PS2.Space));
  until('PLAY', 20);
  const from = m.seconds(); let last = -1;
  while (m.seconds() - from < seconds) {
    until('KEYS', 1);
    if (ram(S.FLAG)) break; // they got him
    const now = m.seconds() - from, x = of(0, 'FTX'), y = of(0, 'FTY'), item = (a, b) => ram(S.MAP + b * 32 + a), egg = item(13, 16) === EGG;
    const beetles = [1, 2, 3, 4].map(n => ({ x: of(n, 'FTX'), y: of(n, 'FTY'), runs: of(n, 'FSCR') > 0, out: of(n, 'FST') === 0 }));
    const there = (list, a, b) => list.some(q => q.x === a && q.y === b), runners = beetles.filter(q => q.runs && q.out), hunters = beetles.filter(q => !q.runs && q.out);
    const food = way((a, b) => {
      if (likes === 'egg' && egg) return item(a, b) === EGG;
      if (likes === 'chili' && runners.length) return there(runners, a, b);
      if (likes === 'chili' && now > 16) return item(a, b) === CHILI;
      return item(a, b) === SEED;
    });
    const danger = way((a, b) => there(hunters, a, b));
    let best = -1, least = Infinity;
    for (let d = 0; d < 4; d++) {
      const a = (x + DX[d] + SIZE) % SIZE, b = y + DY[d];
      if (!'.o'.includes(plan[b]?.[a])) continue;
      const cost = food(a, b) + Math.max(0, 4 - danger(a, b)) * 22 + (d === (last ^ 2) ? 0.5 : 0);
      if (cost < least) { least = cost; best = d; }
    }
    if (best >= 0 && best !== last) { nova.key(ps2Make(PS2[KEYS[best]])); last = best; }
    look?.(m, now);
  }
  return m;
}

// What is on the screen, every pixel of the game 3 x 3 pixels large
function save(m, name) {
  const { fb, FW } = m.nova, { x, w, h } = m.nova.view(), dot = w / 324; // the picture is 320 wide, there are two columns on each side
  fs.writeFileSync(path.join(OUT, name + '.png'), png(960, 720, (px, py) => fb[Math.floor((Math.floor(py / 3) + 0.5) * h / 240) * FW + x + Math.floor((Math.floor(px / 3) + 2.5) * dot)]));
  console.log(name + '.png');
}

const [game, likes = 'seeds'] = process.argv.slice(2);
fs.mkdirSync(OUT, { recursive: true });
if (game) {
  let next = 0;
  play(+game, likes, 60, (m, now) => { if (now >= next) save(m, `game-${game}-${likes}-${String(next++).padStart(2, '0')}`); });
} else for (const [name, { game, likes, at }] of Object.entries(SCENES)) save(play(game, likes, at), 'screen-' + name);
