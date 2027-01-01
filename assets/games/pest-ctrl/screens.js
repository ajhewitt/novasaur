#!/usr/bin/env node
// Takes the pictures of the game for the back of the box.
//
//   node assets/games/pest-ctrl/screens.js             all of them, into build/output/pest-ctrl
//   node assets/games/pest-ctrl/screens.js store 12    12 pictures of this floor in a row, to choose from
//
// The real file runs in the emulator. This puts him and a few beetles where they look good, and then they fight.
// It needs build/output/rom.hex from make_rom, and Node 18 or later.
'use strict';
const fs = require('fs'), path = require('path');
const ROOT = path.join(__dirname, '../../..'), OUT = path.join(ROOT, 'build/output/pest-ctrl');
const { start } = require(path.join(ROOT, 'emulator/test/machine.js'));
const { PS2, ps2Make, ps2Break } = require(path.join(ROOT, 'emulator/ps2.js'));
const png = require(path.join(ROOT, 'emulator/shot.js'));
const { file, program } = require(path.join(ROOT, 'src/games/pestctrl/build.js'));

const S = program.symbols, BANK = 0x10000; // the game runs in the kernel bank
const BITER = 1, SPITTER = 2, FLOATER = 3, QUEEN = 4;

// Every floor shows the best gun that he can have when he gets there.
//   way    corners of his way from the elevator to this place, so that the map shows it
//   at     where he stands, and where he looks: 0 is to the right on the map, 256 is a full turn
//   guns   the ones he has: 1, 2 and 4, added up. gun: the one he has chosen
//   who    beetles: kind, cell, and 1 if it spits or throws something
//   best   which one of the pictures in a row goes onto the box
const SCENES = {
  cellar: {
    floor: 1, way: [[1, 11], [8, 11]], at: [8.15, 11.4, 5], guns: 0, gun: 1, health: 93,
    who: [[BITER, 9, 11], [BITER, 11, 12], [BITER, 11, 10]], best: 2
  },
  store: {
    floor: 2, way: [[1, 11], [6, 11], [6, 10], [11, 10], [11, 2], [18, 2], [18, 14], [17, 14], [17, 16], [15, 16], [15, 19]],
    at: [15.4, 19.45, 0], guns: 1, gun: 1, shots: 41, health: 84,
    who: [[SPITTER, 17, 19], [SPITTER, 19, 18, 1], [BITER, 19, 20]], best: 1
  },
  lab: {
    floor: 3, way: [[1, 11], [12, 11]], at: [12.6, 11.5, 2], guns: 3, gun: 2, shots: 57, health: 67,
    who: [[FLOATER, 14, 11], [FLOATER, 16, 10, 1], [FLOATER, 16, 12]], best: 6
  },
  nest: {
    floor: 4, way: [[1, 11], [6, 11], [6, 9], [7, 9], [7, 8]], at: [7.3, 8.75, 250], guns: 7, gun: 3, shots: 77, cells: 33, health: 72,
    who: [[FLOATER, 9, 8, 1], [FLOATER, 11, 8], [BITER, 12, 8]], best: 10
  },
  queen: {
    floor: 5, way: [[1, 11], [9, 11], [9, 7]], at: [9.75, 7.75, 6], guns: 7, gun: 3, shots: 77, cells: 19, health: 38,
    who: [[QUEEN, 11, 7, 1]], life: 96, best: 4
  }
};

// The game at its title
function load() {
  const m = start(), { nova } = m;
  m.program('PESTCTRL.COM', file); m.waitFor(() => nova.mode.n === 8, 40);
  nova.cpu = 1; nova.breakpoint = S.READY; m.run(40); nova.breakpoint = -1;
  if (!nova.stopped) throw new Error('the game does not start');
  m.run(0.5);
  return m;
}

// What is on the screen, every pixel of the game 6 x 6 pixels large
function save(m, name) {
  const { fb, FW } = m.nova, { x, w, h } = m.nova.view(), dot = w / 162; // one column on each side does not belong to it
  const at = (c, r) => {
    const color = fb[Math.floor((r + 0.5) * h / 80) * FW + x + Math.floor((c + 1.5) * dot)], blue = color >> 16 & 255;
    return Math.round(blue * 255 / 245) << 16 | color & 0xFFFF; // the strongest blue is 245. On paper, white shall be white
  };
  fs.writeFileSync(path.join(OUT, name + '.png'), png(960, 480, (px, py) => at(Math.floor(px / 6), Math.floor(py / 6))));
  console.log(name + '.png');
}

function floor(name, pictures) {
  const scene = SCENES[name], m = load(), { nova } = m;
  const get = at => nova.ram[BANK + at], set = (at, value) => { nova.ram[BANK + at] = value; };
  const key = (code, down) => nova.key((down ? ps2Make : ps2Break)(PS2[code]));
  const next = () => { // runs until the game has finished one more picture
    m.run(0.0001); nova.cpu = 1; nova.breakpoint = S.FLIP; m.run(6); nova.breakpoint = -1;
    if (!nova.stopped) throw new Error('the game hangs');
  };
  const he = (x, y, angle) => {
    set(S.XC, x); set(S.XF, x % 1 * 256); set(S.YC, y); set(S.YF, y % 1 * 256); set(S.ANG, angle);
    set(S.HEALTH, scene.health); set(S.HASW, scene.guns); set(S.NAILS, scene.shots || 0); set(S.PLASMA, scene.cells || 0);
    set(S.ALIVE, 8); set(S.WORDT, 0); set(S.HINT, 0); set(S.FLASH, 0); // no more beetles, no words, no flashes when he gets hurt
  };

  key('Digit' + scene.floor, true); m.run(0.1); key('Digit' + scene.floor, false);
  const from = m.seconds(); do next(); while (get(S.RIDE) || m.seconds() - from < 3);
  for (let i = 0; i < 8; i++) set(S.KIND << 8 | i, 0); // the beetles that are there go away

  let [x, y] = scene.way[0];
  for (const [toX, toY] of scene.way) {
    while (x !== toX || y !== toY) { x += Math.sign(toX - x); y += Math.sign(toY - y); he(x + 0.5, y + 0.5, scene.at[2]); next(); }
  }

  set(S.WEAPON, scene.gun); set(S.HUDW, 2); // the panel shows it
  const places = { biters: 0, others: 4 }; // 0 to 3 are for biters, 4 to 7 for all others
  const beetles = scene.who.map(([kind, cx, cy, spits = 0]) => ({ kind, cx, cy, spits, i: places[kind === BITER ? 'biters' : 'others']++ }));
  for (const { kind, i } of beetles) { set(S.KIND << 8 | i, kind); set(S.LIFE << 8 | i, scene.life || 200); set(S.ROOM << 8 | i, 255); }
  const hold = () => { // nobody leaves his place
    he(...scene.at);
    for (const { cx, cy, spits, i } of beetles) {
      set(S.XCELL << 8 | i, cx); set(S.YCELL << 8 | i, cy); set(S.WAYS << 8 | i, 6); set(S.VY << 8 | i, spits);
      if (scene.life) set(S.LIFE << 8 | i, scene.life);
    }
  };
  for (let n = 0; n < 15; n++) { hold(); next(); } // he takes the gun

  for (let n = 0; n < (pictures || scene.best + 1); n++) {
    if (n === 0 || !scene.guns && n % 6 === 0) key('ControlLeft', true); // a gun fires as long as the key is down,
    if (!scene.guns && n % 6 === 1) key('ControlLeft', false);           // the fist strikes once each time
    hold(); next(); m.run(0.03); // and the picture comes onto the screen
    if (pictures) save(m, `screen-${name}-${String(n).padStart(2, '0')}`); else if (n === scene.best) save(m, 'screen-' + name);
  }
}

const [name, pictures] = process.argv.slice(2);
if (name && !SCENES[name]) { console.error('usage: screens.js [' + Object.keys(SCENES).join('|') + ' [pictures]]'); process.exit(2); }
fs.mkdirSync(OUT, { recursive: true });
if (!name) save(load(), 'screen-title');
for (const one of name ? [name] : Object.keys(SCENES)) floor(one, +pictures);
