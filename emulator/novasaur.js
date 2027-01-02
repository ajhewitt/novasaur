// Novasaur core: emulates the TTL machine itself, one native instruction at a
// time with real cycle counts, and runs the unmodified firmware ROM on it. The
// 8080, HAL, kernel and CP/M are all just firmware from this file's viewpoint.
//
// Derived from build/asm_hex.rb (encoding), cad/cupl/novasaur.PLD (sequencing),
// the KiCad netlist (register, GPU and connector wiring) and test/cpu.rb.
function createNovasaur(rom, opts) {
  'use strict';
  opts = opts || {};
  const HZ = 8250000;                    // CPU cycles/s: 33 MHz dot clock / 4
  const ram = new Uint8Array(0x80000);   // 8 banks of 64k. GPU + zero page use bank 0
  const alu3 = 0x30000, alu2 = 0x20000, rom1 = 0x10000, FONT = 0x28000;

  // --- CPU registers ---------------------------------------------------------
  let A = 0, X = 0, Y = 0, HL = 0, PC = 0, PG = 0xFF, S = 0, V = 0, E = 0;
  let zl = 0;            // Z bit latched from the previous instruction
  let cyc = 0;           // cycles since reset
  let vcyc = 0;          // cycle of the last V load (H counter was preset to 0xF0)
  let kbdtx = 0;         // 1 = host pulls PS/2 data low
  let cpuN = 1;          // 8080 context to watch in the debugger
  let bpPC = -1, stepping = false, stopped = false, lastPC = -1;

  // --- PS/2 keyboard ---------------------------------------------------------
  // Real device timing (~12.5 kHz clock). The host inhibits it by holding the
  // clock low; an interrupted byte is sent again.
  const Q = 165;                         // quarter bit, 20 us
  const kb = { q: [], st: 0, t: 0, bit: 0, ph: 0, clk: 1, dat: 1, highAt: 0, next: 0, rx: 0, later: [] };
  function kbParity(b) { b ^= b >> 4; b ^= b >> 2; b ^= b >> 1; return (~b) & 1; }
  function kbBit(b, i) { return i === 0 ? 0 : i < 9 ? (b >> (i - 1)) & 1 : i === 9 ? kbParity(b) : 1; }
  function kbRun() {                     // advance the device to the current cycle
    const hostClk = !(E & 0x20);         // 1 = clock released
    for (;;) {
      if (kb.st === 0) {
        while (kb.later.length && kb.later[0].at <= cyc) { kb.q.push(kb.later.shift().b); kb.next = Math.max(kb.next, cyc); }
        if (!hostClk) return;
        if (kbdtx) {                     // request to send from the host
          if (opts.keyboard === false) return;                          // nothing is plugged in
          if (cyc < kb.highAt + 4000) return;
          kb.st = 2; kb.bit = 0; kb.ph = 0; kb.rx = 0; kb.t = cyc; continue;
        }
        if (!kb.q.length) return;
        const at = Math.max(kb.highAt + 500, kb.next);
        if (cyc < at) return;
        kb.st = 1; kb.bit = 0; kb.ph = 0; kb.t = at; continue;
      }
      if (cyc < kb.t + Q) return;
      kb.t += Q;
      if (kb.st === 1) {                 // device -> host
        if (kb.ph === 0) kb.dat = kbBit(kb.q[0], kb.bit);
        else if (kb.ph === 1) kb.clk = 0;
        else if (kb.ph === 3) kb.clk = 1;
        if (++kb.ph === 4) {
          kb.ph = 0;
          if (++kb.bit === 11) { kb.q.shift(); kb.st = 0; kb.dat = 1; kb.next = kb.t + 5000; }
        }
      } else {                           // host -> device: 8 data, parity, stop, ack
        if (kb.ph === 1) { kb.clk = 0; if (kb.bit === 10) kb.dat = 0; }
        else if (kb.ph === 3) {
          kb.clk = 1;
          if (kb.bit < 8) kb.rx |= (kbdtx ? 0 : 1) << kb.bit;
        }
        if (++kb.ph === 4) {
          kb.ph = 0;
          if (++kb.bit === 11) {
            kb.dat = 1; kb.st = 0; kb.next = kb.t + 4000;
            kb.q.push(0xFA);
            if (kb.rx === 0xFF) kb.later.push({ at: cyc + HZ * 0.4, b: 0xAA });
          }
        }
      }
    }
  }
  // A full buffer drops presses, never releases, so keys cannot stick.
  function key(codes) {
    kbRun();
    if (!kb.q.length) kb.next = Math.max(kb.next, cyc);              // cannot start in the past
    if (kb.q.length < 24 || codes.includes(0xF0)) for (const c of codes) kb.q.push(c);
  }

  // --- Serial port -----------------------------------------------------------
  // The HAL moves one bit per block (4 lines, or 3 lines at VGA60), so the bit
  // time follows the video mode. At VGA60 that is 10.6k rather than 9600 baud.
  let serialOut = opts.onSerial || null;
  const ser = { rx: [], rxAt: -1, rxB: 0, rxGap: 0, txLow: -1, txN: 0, txB: 0, brk: false, on: true };
  function serBit() { return (ram[0xE1FF] >> 4) <= 2 ? 774 : 860; }
  function serRx() {
    if (ser.rxAt < 0) {
      if (!ser.rx.length || (E & 0x10) || cyc < ser.rxGap) return 1;  // RTS high = wait
      ser.rxB = ser.rx.shift(); ser.rxAt = cyc;
    }
    const n = Math.floor((cyc - ser.rxAt) / serBit());
    if (n >= 10) { ser.rxAt = -1; ser.rxGap = cyc + serBit(); return 1; }
    return n === 0 ? 0 : n === 9 ? 1 : (ser.rxB >> (n - 1)) & 1;
  }
  function serTx() {                     // called once per scan line
    const tx = (E >> 3) & 1;
    if (ser.brk) { if (tx) ser.brk = false; return; }                // framing error: wait for idle
    if (ser.txLow < 0) { if (!tx) { ser.txLow = cyc; ser.txN = 0; ser.txB = 0; } return; }
    const n = (cyc - ser.txLow) / serBit();
    if (n >= ser.txN + 1.5) {
      if (ser.txN < 8) { ser.txB |= tx << ser.txN; ser.txN++; }
      else { ser.txLow = -1; if (!tx) ser.brk = true; else if (serialOut) serialOut(ser.txB); }
    }
  }

  function readE() {                     // DD7..4 = kbd clk, kbd data, CTS, RX
    kbRun();
    const clk = (E & 0x20) ? 0 : kb.clk, dat = kbdtx ? 0 : kb.dat;
    return clk << 7 | dat << 6 | (ser.on ? 0 : 0x20) | serRx() << 4 | 0x0F;
  }

  // --- GPU -------------------------------------------------------------------
  // Loading V restarts the line: 16 blank cycles (H = F0..FF, during which the
  // audio latch is refreshed from [FFFF]) and then one byte per cycle from H=0.
  const FW = 242 * 4, FH = 800;
  let fb = new Uint32Array(FW * FH);     // being drawn; the whole line, borders included
  let front = new Uint32Array(FW * FH);  // last complete frame
  let row = 0, inSync = false, frames = 0, lines = 0, lineCyc = 215, frameCyc = 0, fcyc0 = 0;
  let lastLines = 0, rowsShown = 0;
  const lo = new Uint32Array(256), hi = new Uint32Array(8);
  for (let i = 0; i < 256; i++) {        // 3:3:2 resistor DAC, levels from build/color.rb
    const r = Math.round((i & 7) * 255 / 7), g = Math.round((i >> 3 & 7) * 255 / 7);
    const b = Math.min(255, Math.round((i >> 6) * 204 / 637 * 255));
    lo[i] = (0xFF000000 | b << 16 | g << 8 | r) >>> 0;
  }
  for (let i = 0; i < 8; i++) hi[i] = (0xFF000000 | (i & 4 ? 0xFF0000 : 0) | (i & 2 ? 0xFF00 : 0) | (i & 1 ? 0xFF : 0)) >>> 0;

  function drawLine() {
    if (row >= FH) return;
    let o = row * FW;
    const v = V << 8, s = FONT | (S & 31) << 8, n = 240;
    const text = E & 0x80, vdac = E & 0x40;
    // The shift register lags the color latch by one fetch, so a glyph is shown
    // with the color byte that follows it, while its font/dither bits (3 and 7)
    // come from the color byte before it. docs/video.drawio shows the same.
    // Byte k is on screen from (k + 1) * 4 dots after blanking ends.
    if (text) {
      for (let k = 0; k < 12; k++) fb[o++] = 0xFF000000;
      for (let p = 1; p < n - 1; p += 2) {
        const f = ram[v | p + 1], w = ram[v | p - 1];
        if (vdac) {
          const g = rom[s | (w & 0x80) << 7 | (w & 8) << 10 | ram[v | p]];
          const fg = hi[f >> 4 & 7], bg = hi[f & 7];
          fb[o] = g & 128 ? fg : bg; fb[o + 1] = g & 64 ? fg : bg;
          fb[o + 2] = g & 32 ? fg : bg; fb[o + 3] = g & 16 ? fg : bg;
          fb[o + 4] = g & 8 ? fg : bg; fb[o + 5] = g & 4 ? fg : bg;
          fb[o + 6] = g & 2 ? fg : bg; fb[o + 7] = g & 1 ? fg : bg;
        } else fb.fill(lo[f], o, o + 8);
        o += 8;
      }
    } else if (vdac) {
      for (let k = 0; k < 4; k++) fb[o++] = 0xFF000000;
      for (let p = 0; p < n; p++) {
        const f = ram[v | p], w = p > 1 ? ram[v | p - 2] : 0;
        const g = rom[s | (w & 0x80) << 7 | (w & 8) << 10 | (p ? ram[v | p - 1] : 0)];
        const fg = hi[f >> 4 & 7], bg = hi[f & 7];
        fb[o] = g & 128 ? fg : bg; fb[o + 1] = g & 64 ? fg : bg;
        fb[o + 2] = g & 32 ? fg : bg; fb[o + 3] = g & 16 ? fg : bg;
        o += 4;
      }
    } else {
      for (let k = 0; k < 4; k++) fb[o++] = 0xFF000000;
      for (let p = 0; p < n; p++) {
        const c = lo[ram[v | p]];
        fb[o] = c; fb[o + 1] = c; fb[o + 2] = c; fb[o + 3] = c;
        o += 4;
      }
    }
  }

  // Audio: signed 8-bit level sampled once per line, handed over with its length.
  const AN = 8192, abuf = new Int8Array(AN), alen = new Uint16Array(AN);
  let aw = 0;

  function loadV(d) {
    V = d;
    lineCyc = cyc - vcyc; vcyc = cyc; lines++;
    const vis = S & 0x40;
    if (vis) { drawLine(); row++; }
    if (!(S & 0x20)) {
      if (!inSync) {
        inSync = true; frames++; rowsShown = Math.min(row, FH); row = 0;
        const f = front; front = fb; fb = f;
        frameCyc = cyc - fcyc0; fcyc0 = cyc; lastLines = lines; lines = 0;
      }
    } else inSync = false;
    abuf[aw & AN - 1] = ram[0xFFFF]; alen[aw & AN - 1] = lineCyc > 60000 ? 0 : lineCyc; aw++;
    serTx();
  }

  // Attributes of the running video mode, latched when the firmware warm starts.
  const mode = { n: 62, text: true, vdac: true, left: 6, w: 80, h: 37 };
  function latchMode() {
    const n = ram[0xB1FF] & 63, a = alu3 | 0xC600 | n * 4;
    mode.n = n; mode.text = !!(rom[a + 1] & 0x80); mode.vdac = !!(rom[a + 1] & 0x40);
    mode.left = rom[a + 1] & 63; mode.w = rom[a + 2]; mode.h = rom[a + 3];
    mode.seq = (mode.seq | 0) + 1;
  }

  // --- Register loads --------------------------------------------------------
  function loadPG(d) {
    PG = d; PC = 0;
    if (d === 0x83) latchMode();
    // An execute page starts an 8080 instruction; [PC] already points at it.
    if ((bpPC >= 0 || stepping) && (E & 7) === cpuN && (d >= 0x92 && d <= 0xDF || d >= 4 && d <= 0x7F)) {
      const pc = ram[0xFAFF] << 8 | ram[0xFBFF];
      if (pc !== lastPC) {
        lastPC = pc;
        if (stepping || pc === bpPC) { stopped = true; stepping = false; }
      }
    }
  }
  function loadE(d) {
    kbRun();
    const was = E & 0x20; E = d;
    if (was && !(d & 0x20)) kb.highAt = cyc;
    if (!was && (d & 0x20) && kb.st === 1) { kb.st = 0; kb.clk = kb.dat = 1; }  // inhibited: resend
  }
  function loadS(d) {
    // PS/2 transmit is D7 of S, wired to the carry of the low H counter: data is
    // pulled low only if S is loaded while H[3:0] is 15.
    const h = (0xF0 + (cyc - vcyc) - 1) & 15;
    kbRun();
    kbdtx = h === 15 ? 1 : 0;
    S = d;
  }
  function dst(i, d) {
    switch (i) {
      case 8: X = d; break;
      case 9: loadE(d); break;
      case 10: loadS(d); break;
      case 11: loadV(d); break;
      case 12: Y = d; break;
      case 13: HL = d; break;
      case 14: PC = d; break;
      case 15: loadPG(d); break;
      default: if (i && out.onPort) out.onPort(i, d);  // O1-O7, expansion header
    }
  }

  // --- CPU -------------------------------------------------------------------
  function run(until) {
    stopped = false;
    while (cyc < until && !stopped) {
      const b0 = rom[PG << 8 | PC]; PC = PC + 1 & 255;
      if (b0 & 0x80) {
        const op = b0 >> 5 & 3;
        if (op < 2) {
          if (op === 0 && !(b0 & 0x10)) cyc++;                       // NOP
          else if (op === 1 && (b0 >> 4 & 1) !== A >> 7) { PC = PC + 1 & 255; cyc++; }  // skipped
          else {                                                     // LD, LDP, LDN
            const d = rom[PG << 8 | PC]; PC = PC + 1 & 255; cyc += 2;
            switch (b0 & 3) { case 0: Y = d; break; case 1: HL = d; break; case 2: PC = d; break; default: loadPG(d); }
          }
        } else {                                                     // FNH, one byte
          const s = b0 & 0x10 ? ram[Y << 8 | (zl ? 255 : X)] : A;
          const d = rom[alu3 | 0xF000 | (HL & 0xF0) << 4 | s]; cyc += 2;
          if (op === 2) A = d;
          switch (b0 & 3) { case 0: Y = d; break; case 1: HL = d; break; case 2: PC = d; break; default: loadPG(d); }
          if (!(b0 & 4)) ram[Y << 8 | (b0 & 8 ? 255 : X)] = d;
        }
        zl = b0 & 8;
        continue;
      }
      const b1 = rom[PG << 8 | PC]; PC = PC + 1 & 255;
      const fn = (b1 & 0xF0) << 8, i = b0 & 3 | (b1 & 3) << 2;
      const x = b0 & 8 ? 255 : X, bank = b1 & 4 ? 0 : (E & 7) << 16;
      let s;
      switch (b0 >> 4 & 1 | b1 >> 2 & 2) {
        case 0: s = out.readPort ? out.readPort(i) : 0xFF; break;    // expansion input
        case 1: s = -1; break;
        case 2: s = A; break;
        default: s = ram[bank | Y << 8 | x];
      }
      let d;
      switch (b0 >> 5) {
        case 0:                                                      // low nibble, then high
          cyc += 3; if (s < 0) s = readE();
          A = rom[alu3 | fn | (HL & 15) << 8 | s];
          if (i !== 15 && i !== 11 && i !== 10 && i !== 9) dst(i, A);
          cyc++;
          A = d = rom[alu2 | fn | (HL & 0xF0) << 4 | A]; break;
        case 1: cyc += 3; if (s < 0) s = readE(); d = rom[alu3 | fn | (HL & 15) << 8 | s]; break;
        case 2: cyc += 3; if (s < 0) s = readE(); A = d = rom[alu3 | fn | (HL & 0xF0) << 4 | s]; break;
        default: cyc += 3; if (s < 0) s = readE(); d = rom[rom1 | fn | (HL & 0xF0) << 4 | s];
      }
      switch (i) { case 0: break; case 12: Y = d; break; case 13: HL = d; break; case 8: X = d; break; default: dst(i, d); }
      if (!(b0 & 4)) ram[(b1 & 4 ? 0 : (E & 7) << 16) | Y << 8 | (b0 & 8 ? 255 : X)] = d;
      zl = b0 & 8;
    }
    return cyc;
  }

  function reset() {                     // reset button: RAM (battery backed) survives
    A = X = Y = HL = PC = S = V = 0; E = 0x20; PG = 0xFF; zl = 0;
    kbdtx = 0; vcyc = cyc;
    kb.q.length = 0; kb.later.length = 0; kb.st = 0; kb.clk = kb.dat = 1;
    ser.rx.length = 0; ser.rxAt = ser.txLow = -1;
  }

  // --- Drive A: (RAM disk) ---------------------------------------------------
  // 250 tracks x 8 records of 128 bytes over banks 4-7, each record guarded by
  // two check bytes that the disk quadrants verify (src/os/disk.asm).
  const lfsr = i => i >> 1 ^ (i & 1 ? 0x8E : 0);                     // LFSR in build/alu_hex.rb
  function recAddr(r) {
    const t = r >> 3, s = r & 7;
    return { bank: (4 | s & 3) << 16, page: t + 1, half: s >> 2 };
  }
  function putRec(r, data) {
    const { bank, page, half } = recAddr(r), a = bank | page << 8 | half << 7;
    let h = 0, l = 0;
    for (let i = 0; i < 128; i++) { const d = data[i]; ram[a + i] = d; h ^= d; l = lfsr(l ^ d); }
    const e = bank | 251 + half * 2 << 8 | page + half;             // D has rolled over for half 1
    ram[e] = h; ram[e + 256] = l; ram[bank | 0xFEFF] = 1;            // ECC pages need a re-check
  }
  function getRec(r) {
    const { bank, page, half } = recAddr(r), a = bank | page << 8 | half << 7;
    return ram.slice(a, a + 128);
  }
  const DIRS = 64, BLK = 2048;
  function formatA() {
    const r = new Uint8Array(128); for (let i = 0; i < 128; i += 32) r[i] = 0xE5;
    for (let i = 0; i < 16; i++) putRec(i, r);
    for (let b = 4; b < 8; b++) ram[b << 16 | 0xFDFF] = 0;
  }
  function readDir() {
    const d = new Uint8Array(BLK);
    for (let i = 0; i < 16; i++) d.set(getRec(i), i * 128);
    return d;
  }
  function formatted() {                 // every entry is erased or has a sane user number
    const d = readDir();
    for (let i = 0; i < DIRS; i++) {
      const u = d[i * 32]; if (u === 0xE5) continue;
      if (u > 31) return false;
      for (let k = 1; k < 12; k++) if ((d[i * 32 + k] & 127) < 32) return false;
    }
    return true;
  }
  function fcbName(name) {               // without the characters that end a name on the command line, and _ is one of them
    const m = name.toUpperCase().replace(/^.*[\\/]/, '').match(/^(.*?)(?:\.([^.]*))?$/);
    const cl = s => (s || '').replace(/[^A-Z0-9$#@!%()\-+&]/g, '');
    return [(cl(m[1]) || 'FILE').slice(0, 8).padEnd(8), cl(m[2]).slice(0, 3).padEnd(3)];
  }
  function listA() {
    const d = readDir(), f = {};
    for (let i = 0; i < DIRS; i++) {
      const e = d.subarray(i * 32, i * 32 + 32); if (e[0] !== 0) continue;
      const nm = String.fromCharCode(...e.subarray(1, 12)).replace(/[\x80-\xff]/g, c => String.fromCharCode(c.charCodeAt(0) & 127));
      const recs = (e[12] & 31 | e[14] << 5) * 128 + e[15];
      f[nm] = Math.max(f[nm] || 0, recs);
    }
    return Object.keys(f).sort().map(n => ({ name: n.slice(0, 8).trim() + (n.slice(8).trim() ? '.' + n.slice(8).trim() : ''), size: f[n] * 128 }));
  }
  // The four disk processes verify their own check bytes now and then. Records that change under a
  // running check look like a broken disk, so let all four get back to waiting for a command first.
  function settle() {
    for (let i = 0; i < 4000 && !stopped && [4, 5, 6, 7].some(b => ram[0xFFF0 | b] !== 255); i++) run(cyc + 2000);
  }
  function writeFile(name, data) {       // returns the 8.3 name, or throws when full
    settle();
    if (!formatted()) formatA();
    const [n, x] = fcbName(name), d = readDir(), used = new Uint8Array(125); used[0] = 1;
    const nb = [...n + x].map(c => c.charCodeAt(0));
    for (let i = 0; i < DIRS; i++) {     // drop an existing copy, note blocks in use
      const e = d.subarray(i * 32, i * 32 + 32); if (e[0] === 0xE5) continue;
      if (e[0] === 0 && nb.every((c, k) => (e[1 + k] & 127) === c)) { e[0] = 0xE5; continue; }
      for (let k = 16; k < 32; k++) if (e[k] && e[k] < 125) used[e[k]] = 1;
    }
    const recs = Math.ceil(data.length / 128), exts = Math.max(1, Math.ceil(recs / 256));
    const free = []; for (let b = 1; b < 125; b++) if (!used[b]) free.push(b);
    const slots = []; for (let i = 0; i < DIRS && slots.length < exts; i++) if (d[i * 32] === 0xE5) slots.push(i);
    if (free.length < Math.ceil(recs / 16) || slots.length < exts) throw new Error('Drive A: is full');
    for (let r = 0; r < recs; r++) {
      const b = free[r >> 4], buf = new Uint8Array(128).fill(0x1A);
      buf.set(data.subarray(r * 128, r * 128 + 128)); putRec(b * 16 + (r & 15), buf);
    }
    for (let x2 = 0; x2 < exts; x2++) {
      const e = d.subarray(slots[x2] * 32, slots[x2] * 32 + 32), left = Math.min(256, recs - x2 * 256);
      e.fill(0); e.set(nb, 1);
      const last = left > 128 ? 1 : 0, ext = x2 * 2 + last;          // two 16k extents per entry
      e[12] = ext & 31; e[14] = ext >> 5; e[15] = left - last * 128;
      for (let k = 0; k < Math.ceil(left / 16); k++) e[16 + k] = free[x2 * 16 + k];
    }
    for (let i = 0; i < 16; i++) putRec(i, d.subarray(i * 128, i * 128 + 128));
    return n.trim() + (x.trim() ? '.' + x.trim() : '');
  }
  function readFile(name) {
    const [n, x] = fcbName(name), nb = [...n + x].map(c => c.charCodeAt(0)), d = readDir(), out = [];
    for (let i = 0; i < DIRS; i++) {
      const e = d.subarray(i * 32, i * 32 + 32);
      if (e[0] !== 0 || !nb.every((c, k) => (e[1 + k] & 127) === c)) continue;
      const n0 = (e[12] & 31 | e[14] << 5) >> 1, cnt = (e[12] & 1) * 128 + e[15];
      for (let r = 0; r < cnt; r++) out[n0 * 256 + r] = getRec(e[16 + (r >> 4)] * 16 + (r & 15));
    }
    const u = new Uint8Array(out.length * 128); out.forEach((r, i) => u.set(r, i * 128)); return u;
  }

  // True when the console cursor sits right after a bare CP/M prompt.
  function atPrompt() {
    if (!mode.text) return false;
    const y = ram[0xADFF] << 8, l = ram[0xA8FF], ch = c => ram[y | (c * 2 + 1 & 255)];
    return ram[0xACFF] === l + 3 && /[a-d]/i.test(String.fromCharCode(ch(l + 1))) && ch(l + 2) === 0x3E;
  }

  // --- 8080 state for the debugger -------------------------------------------
  function regs() {                      // live zero page, or the context's saved column
    const live = (E & 7) === cpuN, c = live ? 0xFF : 0xF0 | cpuN;
    const z = y => ram[y << 8 | c], w = y => z(y) << 8 | z(y + 1);
    return { live, cpu: cpuN, a: z(0xF0), f: z(0xF1), bc: w(0xF2), de: w(0xF4), hl: w(0xF6), sp: w(0xF8), pc: w(0xFA) };
  }

  // The picture area for the current mode, in dots: the console's columns plus
  // the one-column margin the firmware clears on each side.
  function view() {
    const k = mode.text ? 8 : 4;
    return { x: mode.left * k + 4, w: (mode.w + 2) * k, h: rowsShown || 1 };
  }

  const out = {
    view, HZ, ram, rom, FW, FH, mode, abuf, alen, AN,
    onPort: null, readPort: null,
    run, reset, key, serial: b => ser.rx.push(b & 255),
    formatA, formatted, listA, writeFile, readFile, regs, atPrompt,
    step() { stepping = true; stopped = false; },
    get fb() { return front; }, get cyc() { return cyc; }, get stopped() { return stopped; },
    get frames() { return frames; }, get rows() { return rowsShown; }, get aw() { return aw; },
    get timing() { return { lineCyc, lines: lastLines, frameCyc, lineHz: HZ / lineCyc, hz: HZ / frameCyc }; },
    get native() { return { A, X, Y, HL, PC, PG, S, V, E }; },
    set cpu(n) { cpuN = n; lastPC = -1; }, get cpu() { return cpuN; },
    set breakpoint(a) { bpPC = a; lastPC = -1; }, get breakpoint() { return bpPC; },
    set onSerial(f) { serialOut = f; },
    set serialOn(v) { ser.on = v; }
  };
  reset();
  return out;
}
if (typeof module !== 'undefined') module.exports = createNovasaur;
