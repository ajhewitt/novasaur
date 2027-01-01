// Starts the real file, waits for its own test, and lets a robot play. Every picture is compared with one that is
// calculated from the state of the game with the models of VIEW (view/tables.js) and VSPR (pictures.js).
'use strict';
const fs = require('fs'), path = require('path'), assert = require('assert');
const { file, program } = require('./build.js');
const play = require('./robot.js');

const { symbols: S, tables, view, sprites, eye, art, guns } = program;
const BANK = 0x10000, SERVER = 0x30000; // the game, and the context that draws the beetles for it

function load(start) {
  const m = start();
  m.program('PESTCTRL.COM', file); const from = m.seconds();
  m.waitFor(() => m.nova.mode.n === 8, 40);
  m.nova.cpu = 1; m.nova.breakpoint = S.READY; m.run(40); m.nova.breakpoint = -1;
  assert.ok(m.nova.stopped, 'it never gets ready');
  m.loaded = m.seconds() - from; m.run(0.001);
  return m;
}

// What the picture that is just finished has to look like
function calculate(m) {
  const { ram } = m.nova, game = ram.subarray(BANK, BANK + 65536), server = ram.subarray(SERVER, SERVER + 65536);
  const byte = at => game[at], of = (page, i) => game[(page << 8) | i], video = new Uint8Array(65536), buffer = byte(S.BUF), top = 80 * buffer;
  view.model(game, eye.params(tables, [S.XF, S.XC, S.YF, S.YC, S.ANG].map(byte).concat(buffer, byte(S.EDGES), byte(S.EDGES + 1))), video, buffer);
  for (let c = 5; c < 165; c++) video[(sprites.DEPTH << 8) | c] = ram[(sprites.DEPTH << 8) | c];

  // Beetles and things in the order in which they were drawn: far ones first. They come from picture banks of the server
  const WALK = [32, 63, 95, 127, 0, 31, 64, 96, 0, 0, 0, 0, 0, 0, 0, 0, 128, 159]; // away, to the right, towards us, to the left, standing
  for (let e = 2; e <= byte(S.LAST1); e += 2) {
    const size = of(S.LIST, e), i = of(S.LIST, e + 1), kind = of(S.KIND, i), ways = of(S.WAYS, i), strikes = of(S.VY, i), queen = byte(S.QHERE);
    const X = of(S.COLL, i) | (of(S.COLH, i) << 8), beat = byte(i < 4 ? S.BEATB : S.BEATS);
    let bank, column, both = false; // both: the left half of a large picture, the right one is its mirror image
    if (!kind) continue; // it has just died, and is drawn dead from the next picture on
    if (kind < 3) {
      const leg = ((beat + 32 * i) >> 6) & 1;
      bank = kind === 1 ? 0x60 : 0x40; column = WALK[(ways > 3 ? 16 : ((((ways * 64 - byte(S.ANG) + 32) & 255) >> 6) * 2)) + leg];
      if (kind === 2 && queen) { bank = ways > 3 ? 0 : 0x40; column = leg ? 159 : 128; }
    } else if (kind < 5) {
      bank = kind === 3 ? 0 : 0x40; both = kind === 4; column = both && strikes ? 64 : ((byte(S.BEATS) + 32 * i) & 0x20) + (strikes ? 64 : 0);
    } else if (kind < 9) {
      bank = [0x60, 0x40, 0, 0x40][kind - 5]; column = kind === 6 && queen ? 96 : 160; both = kind === 8;
    } else {
      const phase = kind === 12 || kind === 13 ? (of(S.LIFE, i) < 8 ? 1 : 0) : (byte(S.BEATB) >> 5) & 3;
      bank = 0x20; column = byte(S.THPIC + (kind - 9) * 4 + phase); both = kind === 13;
    }
    const half = both ? server[((bank + 26) << 8) | size] >> 1 : 0;
    sprites.model(server, video, { S: size, X: (X - half) & 65535, base: bank, E: column, buf: buffer });
    if (both) sprites.model(server, video, { S: size, X: (X + half) & 65535, base: bank, E: column | 31, buf: buffer });
  }

  // His hand or gun, and the cross in the middle
  if (!byte(S.DEAD)) {
    const hand = byte(S.HAND), fire = byte(S.FIRE), step = [0x20, 0x20, 0x31, 0x32, 0x20, 0x20, 0x11, 0x12][(byte(S.STRIDE) >> 3) & 7];
    const down = (step & 3) + fire, left = 67 + (step >> 4), dot = (r, c, v) => { if (v && r < 56) video[((top + r) << 8) | c] = v; };
    if (hand) {
      const [still, flash] = guns[hand - 1];
      for (let y = 5; y < 22; y++) for (let x = 0; x < 32; x++) dot(34 + down + y, left + x, still[y][x]);
      if (fire) for (let y = 0; y < 10; y++) for (let x = 8; x < 24; x++) dot(34 + down + y, left + x, flash[y][x]);
    } else {
      const punch = 2 * byte(S.PUNCH), column = byte(S.FISTT + punch), row = byte(S.FISTT + punch + 1);
      art.fist.forEach((line, y) => line.forEach((v, x) => dot(row + down + y, left + column + x, v)));
    }
    for (const [r, c] of [[28, 82], [28, 88], [26, 85], [30, 85]]) dot(r, c, 255);
  }
  return video;
}

function pictures(floor) {
  return start => {
    const m = load(start), { ram } = m.nova, byte = at => ram[BANK + at]; let count = 0, gun = -1, moving = 1, words = 1; const wrong = [];
    const result = play(m, S, floor, 15, () => {
      // While a gun goes up or down it hides the lower rows, and a word on the screen some of the upper ones
      const gunMoves = moving || gun !== byte(S.HAND) || byte(S.GUNUP), word = words || byte(S.WORDT);
      gun = byte(S.HAND); moving = byte(S.GUNUP); words = byte(S.WORDT);
      const want = calculate(m), top = 80 * byte(S.BUF); let bad = 0; count++;
      for (let r = 3; r < 53; r++) {
        if ((word && r > 9 && r < 18) || (gunMoves && r > 33)) continue;
        for (let c = 9; c < 161; c++) if (ram[((top + r) << 8) | c] !== want[((top + r) << 8) | c]) bad++;
      }
      if (bad) wrong.push(`picture ${count}: ${bad} dots`);
    });
    assert.ok(!wrong.length, `${wrong.length} of ${count} pictures are wrong, for example ${wrong.slice(0, 3).join(', ')}`);
    return `${count} pictures, all right, ${result.shots} shots, ${result.kills} beetles less`;
  };
}

// VEYE and VMAP in an ordinary program, for places and points at random. The models are the same as for the game
function points(start) {
  const BANK = 3, m = start(), { ram } = m.nova, v = m.assemble(`        ORG     100H
        LXI     SP,8000H
LOOP:   LDA     GO              ;WAITS FOR GO = 1
        ORA     A
        JZ      LOOP
        LXI     H,PLACE
        XRA     A
        DW      0C1DDH          ;VEYE
        LHLD    X
        XCHG
        LHLD    Y
        PUSH    H
        POP     B
        LXI     H,1234H
        DW      0C3DDH          ;VMAP
        STA     SIZE
        SHLD    COLUMN
        XRA     A
        STA     GO
        JMP     LOOP
GO:     DB      0
X:      DW      0
Y:      DW      0
SIZE:   DB      0
COLUMN: DW      0
        DS      (100H-($&0FFH))&0FFH
PLACE:  DS      8
        DB      0
`, BANK), mem = new Uint8Array(65536);
  m.run(1); eye.tables(mem); ram.set(mem.subarray(0xd100, 0xe300), (BANK << 16) | 0xd100);
  let seed = 5, seen = 0;
  const random = n => { seed = (Math.imul(seed, 1103515245) + 12345) & 0x7fffffff; return Math.floor((seed / 0x80000000) * n); };
  const word = (name, x) => { ram[v.at(name)] = x & 255; ram[v.at(name) + 1] = x >> 8; };
  for (let n = 0; n < 300; n++) {
    const place = [1 + random(255), 1 + random(30), 1 + random(255), 1 + random(30), random(256), random(2), 0, 0];
    const near = c => Math.max(0, Math.min(31, c + random(17) - 8)), x = (near(place[1]) << 8) | random(256), y = (near(place[3]) << 8) | random(256);
    ram.set(place, v.at('PLACE')); word('X', x); word('Y', y); ram[v.at('GO')] = 1; m.waitFor(() => !v('GO'), 2);
    const st = {}; eye.eye(mem, place, 0, st); const want = eye.vmap(mem, st, x, y);
    assert.deepStrictEqual([v('SIZE'), v('COLUMN') | (v('COLUMN', 1) << 8)], [want.A, want.A ? want.HL : 0x1234], `from ${place} to ${x.toString(16)} ${y.toString(16)}`);
    if (want.A) seen++;
  }
  return `300 points, ${seen} of them in the view`;
}

// VIEW belongs to the kernel. In a program it must not draw, nor write anywhere else, wherever its block is
function denied(start) {
  const m = start(), { ram } = m.nova; m.run(18); // the kernel clears one line of the screen per tick after a start
  const v = m.assemble(`        ORG     100H
        LXI     SP,8000H
        LXI     H,4000H         ;A PAGE FULL OF ONES
ONES:   MVI     M,1
        INR     L
        JNZ     ONES
LOOP:   MOV     A,L
        STA     NEXT
        MVI     B,8
        DW      0C2DDH          ;VIEW
        LDA     NEXT
        INR     A
        MOV     L,A
        JNZ     LOOP
        MVI     A,1
        STA     DONE
HERE:   JMP     HERE
NEXT:   DB      0
DONE:   DB      0
`, 3), video = ram.slice(0, 0x10000);
  m.waitFor(() => v('DONE'), 5); m.run(0.5);
  assert.deepStrictEqual([v('DONE'), v('NEXT')], [1, 255], 'the program was destroyed');
  for (let r = 0; r < 256; r++) for (let c = 0; c < 0xf0; c++) if (ram[(r << 8) | c] !== video[(r << 8) | c] && (r < 0x88 || r > 0xaf)) assert.fail(`row ${r}, column ${c} is different`);
  m.type('\x03'); m.run(0.5); assert.ok(m.nova.mode.text, 'the machine has restarted');
}

module.exports = {
  '3D library: points of the map, in a user program': points,
  '3D library: VIEW only draws for the kernel': denied,
  'Pest Ctrl: lib has what the sources give'() {
    assert.ok(fs.readFileSync(path.join(__dirname, '../../../lib/pestctrl.com')).equals(file), 'run src/games/pestctrl/build.js');
  },
  'Pest Ctrl: says which ROM it needs'(start) {
    const m = start(); m.nova.writeFile('PESTCTRL.COM', file);
    for (const [status, answer] of [[0x00, /it needs v2 of the ROM/], [0xE1, /it needs the ROM of the CP\/M Novasaur/], [0x41, /ROM good/]]) {
      m.nova.ram[0xE6FF] = status; m.command('PESTCTRL'); m.waitFor(answer, 30); // what HWSTAT reads: no such instruction, a User Novasaur, no keyboard
    }
  },
  'Pest Ctrl: loads and passes its own test'(start) {
    const m = load(start), sum = m.nova.ram[BANK + S.SUM] | (m.nova.ram[BANK + S.SUM + 1] << 8);
    assert.strictEqual(sum, S.BUGSUM, 'VIEW or VSPR do not draw what they should');
    return `ready after ${m.loaded.toFixed(1)} s`;
  },
  'Pest Ctrl: a robot on floor 1': pictures(1),
  'Pest Ctrl: a robot on floor 3': pictures(3),
  'Pest Ctrl: a robot on floor 5': pictures(5)
};
