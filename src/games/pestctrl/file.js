// Makes the .com file. It has to survive being loaded in pieces, so it checks and repairs itself:
//
//   zeros    a run of NOPs, so that lost bytes at the start do no harm
//   loader   start/loader.asm: checks the file, sends the packed program to the kernel bank record by record, starts it
//            there, and stays in its own context as the server for pictures, floors and sounds
//   body     packed: the sound, the program, and what the server keeps
//
// name     shown while it starts
// needs    firmware ID, see HWSTAT in docs/extended-opcodes.md
// mode     video mode
// core     program for 100H of the kernel bank
// server   what the loader keeps in its own bank from address 0 on, and high from F100H on
// sound    the result of sound/build.js
// front    lines that are shown while it unpacks: row, column, text, 0, ... 255
'use strict';
const fs = require('fs'),
  { pack, unpack } = require('./pack.js'),
  { assemble } = require('../../../build/asm8080.js');
const asm = text => {
  const { bytes, symbols } = assemble(text);
  return { bin: Buffer.from(bytes), sym: symbols };
};
const TAIL = 128,
  RUN = 0xdc00,
  LIMIT = 0xe00,
  w = v => [v & 255, v >> 8],
  SLED = 1296;
const put = (a, v) => [0x21, ...w(v), 0x22, ...w(a)]; // LXI H,v / SHLD a
const mover = [0x7e, 0x12, 0x23, 0x13, 0x0b, 0x78, 0xb1, 0xc2, 0x80, 0x00, 0xc3, ...w(RUN), 0]; // 80H: copy BC bytes HL -> DE, JMP RUN
const TOP = 0xde00,
  SPARE = 0x200,
  UP = 6,
  SIGN = 'PEST'; // unpack.asm: place, second copy, pages
const db = a => {
  const o = [];
  for (let i = 0; i < a.length; i += 16) o.push('        DB      ' + [...a.slice(i, i + 16)].join(',') + '\n');
  return o.join('');
};
const src = f => fs.readFileSync(__dirname + '/start/' + f, 'latin1'),
  pages = b => {
    const n = Math.ceil(b.length / 256);
    return Buffer.concat([b, Buffer.alloc(n * 256 - b.length)]);
  };
const sums = b => {
  const o = [];
  for (let p = 0; p < b.length; p += 256) {
    let s = 0;
    for (let i = 0; i < 256; i++) s = (s + b[p + i]) & 255;
    o.push(s);
  }
  return o;
};
const squeeze = b => {
  const p = pack(b).data;
  if (!unpack(p).equals(Buffer.from(b))) throw Error('packing');
  return pages(p);
};
// how far the unpacked bytes get ahead of the packed ones that are still to be read
const lead = p => {
  let r = 0,
    o = 0,
    m = 0;
  for (;;) {
    const t = p[r++];
    if (!t) return m;
    if (t < 64) {
      r += t;
      o += t;
    } else if (t < 128) {
      r += 2;
      o += (t & 63) + 2;
    } else {
      r++;
      o += (t & 127) + 2;
    }
    m = Math.max(m, o - r);
  }
};
// (what fills up the last page of the pictures stands between the two parts: the second one ends as high as possible, so it has the most room to unpack itself)
module.exports = ({ name, needs, mode, core, server, high, sound, front }) => {
  const full = pages(Buffer.from(core)),
    upages = full.length / 256,
    q = squeeze(sound.blob),
    p = squeeze(full),
    two = [high, server].map(b => {
      const p = pack(b).data;
      if (!unpack(p).equals(b)) throw Error('packing');
      return p;
    }),
    gap = -(two[0].length + two[1].length) & 255,
    v = Buffer.concat([two[0], Buffer.alloc(gap), two[1]]),
    body = Buffer.concat([q, p, v]),
    packed = (q.length + p.length) / 256,
    picsp = v.length / 256;
  const stage = TOP - packed * 256;
  if (Math.max(full.length, sound.blob.length) + 0x100 > stage || stage < SPARE + UP * 256)
    throw Error('no room to unpack: packed program at ' + stage.toString(16) + ', program to ' + (full.length + 256).toString(16));
  const picsto = RUN - picsp * 256;
  if (lead(two[1]) > picsto + two[0].length + gap)
    throw Error('pictures would overrun themselves: ' + lead(two[1]).toString(16) + ' ' + (picsto + two[0].length + gap).toString(16));
  if (server.length > RUN || high.length > 0xf00) throw Error('server data ' + server.length);
  const set = `TOP     EQU     ${TOP}\nSPARE   EQU     ${SPARE}\nUPAGES  EQU     ${UP}\n`,
    u = asm(
      set +
        `PAGES   EQU     ${upages}\nPACKED  EQU     ${packed}\nSNDP    EQU     ${q.length / 256}\nSAMPLE  EQU     ${sound.FREE2}\nRES     EQU     ${sound.RES}\nSIDE    EQU     ${sound.SIDE}\nSROWS   EQU     ${sound.SROWS}\nSIDEP   EQU     ${1 + sound.uniq.length}\n` +
        src('unpack.asm') +
        `SIGN:   DB      '${SIGN}'\nFRONT:\n` +
        db(front) +
        'SUMS:\n' +
        db(sums(full)) +
        'PSUMS:\n' +
        db(sums(body.subarray(0, packed * 256))) +
        'ROWS:\n' +
        db(sound.rows.map(r => (r[1].half ? 255 : r[1])))
    );
  if (u.bin.length > UP * 256) throw Error('unpacker is ' + u.bin.length);
  const ub = [...u.bin, ...Array(UP * 256 - u.bin.length).fill(0)];
  let us = 0;
  for (const x of ub) {
    us = (us + x) & 255;
    us = ((us << 1) | (us >> 7)) & 255;
  }
  const f = asm(set + `USUM    EQU     ${us}\n` + src('first.asm')).bin;
  if (f.length > 124) throw Error('first record is ' + f.length);
  const stub = 'STUB:\n' + db(ub) + 'FIRST:\n' + db([...f, ...Array(124 - f.length).fill(0), ...Buffer.from(SIGN)]) + set;
  const ldr = [...put(0x90, 0xe9e1)];
  for (let i = 0; i < mover.length; i += 2) ldr.push(...put(0x80 + i, mover[i] | (mover[i + 1] << 8))); // 90H: POP H / PCHL
  ldr.push(0xcd, 0x90, 0x00);
  const here = 0x100 + SLED + ldr.length; // CALL 90H gives HL = here
  let s = 0;
  for (let k = 0; k < body.length; k += 256) {
    let a = 0;
    for (let i = 0; i < 256; i++) a = (a + body[k + i]) & 255;
    s = (s + a) & 65535;
    s = ((s << 1) | (s >> 15)) & 65535;
  }
  const build = (to, ps = 0) =>
    asm(
      `RUN     EQU     ${RUN}\nHERE    EQU     ${here}\nTOBODY  EQU     ${to}\nPROGP   EQU     ${packed}\nPICSP   EQU     ${picsp}\nPICSTO  EQU     ${picsto}\nHIGHP   EQU     ${two[0].length + gap}\nMODE    EQU     ${mode}\nNEEDS   EQU     ${needs}\nWANTED  EQU     ${s}\n` +
        src('loader.asm') +
        `MNAME:  DB      '${name}: $'\n${stub}PARTEND:\nPARTSUM: DW     ${ps}\nVARS    EQU     ${RUN + LIMIT}\nBODY    EQU     VARS\nSUM     EQU     VARS+2\nHAS     EQU     VARS+4\nUPTO    EQU     VARS+6\nPROG    EQU     VARS+8\n`
    );
  const len = build(0).bin.length,
    rest = [0x22, ...w(0x92)],
    tail2 = [0x01, ...w(len), 0x11, ...w(RUN), 0xc3, 0x80, 0x00],
    off = rest.length + 4 + tail2.length;
  if (len > LIMIT) throw Error('start code is ' + len);
  ldr.push(...rest, 0x01, ...w(off), 0x09, ...tail2); // SHLD 92H / LXI B,off / DAD B / LXI B,len / LXI D,RUN / JMP 80H
  const r1 = build(off + len),
    y = r1.sym,
    o = (y.PART & 65535) - RUN,
    e = (y.PARTEND & 65535) - RUN;
  let d = 0;
  for (let i = o; i < e; i++) {
    d = (d + r1.bin[i]) & 65535;
    d = ((d << 1) | (d >> 15)) & 65535;
  }
  const second = build(off + len, d);
  const head = SLED + ldr.length + second.bin.length + body.length,
    com = Buffer.concat([Buffer.alloc(SLED), Buffer.from(ldr), second.bin, body, Buffer.alloc(TAIL + (-head & 127))]);
  const at = 0x100 + SLED + ldr.length + second.bin.length;
  if (at + packed * 256 + 256 > picsto) throw Error('packed pictures cannot move up');
  if (0x100 + com.length > RUN) throw Error('file reaches ' + (256 + com.length).toString(16));
  const sym = {};
  for (const k in second.sym) sym[k] = second.sym[k] & 65535;
  const usym = {};
  for (const k in u.sym) usym[k] = u.sym[k] & 65535;
  return {
    com,
    sym,
    usym,
    parts: { sound: q.length, core: p.length, server: v.length, loader: second.bin.length + ldr.length, unpacker: u.bin.length, first: f.length },
    stage,
    picsto,
    loader: second.bin
  };
};
