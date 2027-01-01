// A robot that plays Pest Ctrl: it goes to the nearest beetle, through doors if it has to, aims and shoots, and
// steps aside when something flies at it.
'use strict';
const { PS2, ps2Make, ps2Break } = require('../../../emulator/ps2.js');

const KEYS = {
  ahead: 'ArrowUp', back: 'ArrowDown', left: 'ArrowLeft', right: 'ArrowRight', stepLeft: 'KeyQ', stepRight: 'KeyE', fire: 'ControlLeft', open: 'Space'
};
const SIZE = 23; // cells of a floor, in both directions

// Plays on one floor, started from the title. picture(m) is called for each picture before it is shown
module.exports = function play(m, symbols, floor, seconds, picture) {
  const { nova } = m, S = symbols, BANK = 0x10000; // the game runs in the kernel bank
  const byte = at => nova.ram[BANK + at], of = (page, i) => byte((page << 8) | i); // everything that moves has a page per property
  const cell = (x, y) => (x < 0 || y < 0 || x >= SIZE || y >= SIZE ? 255 : byte(0x8080 + (y << 8) + x));
  const door = v => v === S.DOORV || v === S.MOVV;
  let seed = floor * 7919;
  const random = () => (seed = (Math.imul(seed, 1103515245) + 12345) & 0x7fffffff) / 0x80000000;

  const held = new Set();
  const key = (name, down) => {
    if (held.has(name) === !!down) return;
    if (down) held.add(name); else held.delete(name);
    nova.key((down ? ps2Make : ps2Break)(PS2[KEYS[name] || name]));
  };

  // The shortest way from a cell to one of the goals, as a list of cells
  const way = (from, goals) => {
    const queue = [from], before = new Map([[from + '', null]]);
    for (const at of queue) {
      if (goals.some(g => g[0] === at[0] && g[1] === at[1])) {
        const path = []; for (let c = at; c; c = before.get(c + '')) path.unshift(c);
        return path;
      }
      for (const [dx, dy] of [[1, 0], [0, 1], [-1, 0], [0, -1]]) {
        const next = [at[0] + dx, at[1] + dy], v = cell(...next);
        if (before.has(next + '') || (v > 127 && !door(v))) continue;
        before.set(next + '', at); queue.push(next);
      }
    }
    return null;
  };

  key('Digit' + floor, true); m.run(0.1); key('Digit' + floor, false);
  const end = m.seconds() + seconds; let shots = 0, still = 0, lastX = 0, lastY = 0, pictures = 0;
  nova.cpu = 1; nova.breakpoint = S.FLIP;
  while (m.seconds() < end) {
    const from = m.seconds();
    do {
      m.run(0.05);
      if (m.seconds() - from > 6) throw new Error('the game hangs');
    } while (!nova.stopped);
    if (byte(S.RIDE)) { m.run(0.0001); continue; } // the floor is not there yet
    pictures++; picture();

    const x = byte(S.XC) + byte(S.XF) / 256, y = byte(S.YC) + byte(S.YF) / 256, me = [byte(S.XC), byte(S.YC)];
    if (byte(S.FIRE)) shots++;
    // Beetles that are about, and those that still sleep somewhere
    const about = [], asleep = [];
    for (let i = 0; i < 8; i++) if (of(S.KIND, i) > 0 && of(S.KIND, i) < 5) about.push([of(S.XCELL, i), of(S.YCELL, i)]);
    for (let i = 0; i < 32 && byte(S.MLIST + 4 * i + 2); i++) if (byte(S.MLIST + 4 * i + 2) < 128) asleep.push([byte(S.MLIST + 4 * i), byte(S.MLIST + 4 * i + 1)]);

    // The nearest one that is not behind a wall
    let target = null;
    for (const [bx, by] of about) {
      const dx = bx + 0.5 - x, dy = by + 0.5 - y, d = Math.hypot(dx, dy);
      let clear = d < 8; for (let k = 1; k < 24 && clear; k++) clear = cell(Math.floor(x + (dx * k) / 24), Math.floor(y + (dy * k) / 24)) < 128;
      if (clear && (!target || d < target.d)) target = { dx, dy, d };
    }
    const path = target ? null : way(me, about) || way(me, asleep.filter(s => s[0] !== me[0] || s[1] !== me[1]));
    const next = path && path[1], shut = next && door(cell(...next));
    const go = target ? [target.dx, target.dy] : next ? [next[0] + 0.5 - x, next[1] + 0.5 - y] : [1, 0];
    const turn = ((((Math.atan2(go[1], go[0]) * 128) / Math.PI - byte(S.ANG)) % 256) + 384) % 256 - 128; // 256 is a full turn

    key('right', turn > (target ? 3 : 8)); key('left', turn < -(target ? 3 : 8));
    key('ahead', Math.abs(turn) < 24 && !shut && (!target || target.d > 5)); key('back', target && target.d < 1.6);
    key('fire', target && Math.abs(turn) < 8 && target.d < 7);
    key('open', shut && Math.abs(turn) < 20 && pictures % 6 === 0);
    const flying = [8, 9, 10, 11].some(i => of(S.KIND, i) && Math.hypot(of(S.XCELL, i) + 0.5 - x, of(S.YCELL, i) + 0.5 - y) < 3.5);
    still = Math.hypot(x - lastX, y - lastY) < 0.05 && !target && !shut ? still + 1 : 0; lastX = x; lastY = y;
    if (!flying && still < 25) { key('stepLeft', false); key('stepRight', false); }
    else if (!held.has('stepLeft') && !held.has('stepRight')) key(random() < 0.5 ? 'stepLeft' : 'stepRight', true);
    m.run(0.0001);
  }
  nova.breakpoint = -1;
  return { pictures, shots, kills: byte(S.KILLS) | (byte(S.KILLS + 1) << 8) };
};
