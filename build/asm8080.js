#!/usr/bin/env node
// 8080 assembler for the sources of this repository. They are written for ASM80 (asm80.com),
// and this gives the same bytes from the command line. Needs Node 18 or later, nothing else.
// Like there, a division keeps its fraction until the whole expression is done.
//
//   build/asm8080.js program.asm program.com     plain bytes from the first address on
//   build/asm8080.js program.asm program.hex     Intel HEX
//
// As a module: assemble(text) returns { org, bytes, symbols, memory, warnings }.
'use strict';

const REG = { B: 0, C: 1, D: 2, E: 3, H: 4, L: 5, M: 6, A: 7 };
const PAIR = { B: 0, BC: 0, D: 1, DE: 1, H: 2, HL: 2, SP: 3 };
const STACK = { B: 0, BC: 0, D: 1, DE: 1, H: 2, HL: 2, PSW: 3, A: 3 };

// name: [code, operands]
//   r  register in bits 0-2     d  register in bits 3-5     n  0-7 in bits 3-5
//   p  pair in bits 4-5         s  the same for the stack   b  byte     w  word
const OPS = {
  NOP: [0x00], RLC: [0x07], RRC: [0x0F], RAL: [0x17], RAR: [0x1F], DAA: [0x27], CMA: [0x2F], STC: [0x37], CMC: [0x3F],
  HLT: [0x76], RET: [0xC9], XTHL: [0xE3], PCHL: [0xE9], XCHG: [0xEB], DI: [0xF3], SPHL: [0xF9], EI: [0xFB],
  MOV: [0x40, 'dr'], MVI: [0x06, 'db'], INR: [0x04, 'd'], DCR: [0x05, 'd'],
  LXI: [0x01, 'pw'], STAX: [0x02, 'p'], INX: [0x03, 'p'], DAD: [0x09, 'p'], LDAX: [0x0A, 'p'], DCX: [0x0B, 'p'],
  POP: [0xC1, 's'], PUSH: [0xC5, 's'], RST: [0xC7, 'n'],
  SHLD: [0x22, 'w'], LHLD: [0x2A, 'w'], STA: [0x32, 'w'], LDA: [0x3A, 'w'], JMP: [0xC3, 'w'], CALL: [0xCD, 'w'],
  OUT: [0xD3, 'b'], IN: [0xDB, 'b']
};
['ADD', 'ADC', 'SUB', 'SBB', 'ANA', 'XRA', 'ORA', 'CMP'].forEach((name, i) => { OPS[name] = [0x80 | i << 3, 'r']; });
['ADI', 'ACI', 'SUI', 'SBI', 'ANI', 'XRI', 'ORI', 'CPI'].forEach((name, i) => { OPS[name] = [0xC6 | i << 3, 'b']; });
['NZ', 'Z', 'NC', 'C', 'PO', 'PE', 'P', 'M'].forEach((name, i) => {
  OPS['R' + name] = [0xC0 | i << 3]; OPS['J' + name] = [0xC2 | i << 3, 'w']; OPS['C' + name] = [0xC4 | i << 3, 'w'];
});
const DIRECTIVES = new Set(['ORG', 'EQU', 'SET', 'DB', 'DW', 'DS', 'END', 'PROJECT']);
const NAME = /^[A-Z_?@][\w?@]*/i;

// --- Expressions ---------------------------------------------------------------
const BINARY = [
  { '|': (a, b) => a | b, OR: (a, b) => a | b },
  { '^': (a, b) => a ^ b, XOR: (a, b) => a ^ b },
  { '&': (a, b) => a & b, AND: (a, b) => a & b },
  { '+': (a, b) => a + b, '-': (a, b) => a - b },
  { '*': (a, b) => a * b, '/': (a, b) => a / b, '%': (a, b) => a % b, MOD: (a, b) => a % b,
    '<<': (a, b) => a << b, SHL: (a, b) => a << b, '>>': (a, b) => a >> b, SHR: (a, b) => a >> b }
];
const TOKEN = /\s*(?:'(.)'|"(.)"|(0X[0-9A-F]+|\d[0-9A-F]*[HOQBD]?)(?![\w])|(<<|>>|[-+*/%&|^~()$])|([A-Z_?@.][\w?@.]*))/iy;

function tokens(text) {
  const list = []; TOKEN.lastIndex = 0;
  while (TOKEN.lastIndex < text.trimEnd().length) {
    const m = TOKEN.exec(text);
    if (!m) throw new Error('cannot read ' + text.trim());
    if (m[1] !== undefined || m[2] !== undefined) list.push((m[1] ?? m[2]).charCodeAt(0));
    else if (m[3]) list.push(number(m[3].toUpperCase()));
    else list.push((m[4] || m[5]).toUpperCase());
  }
  return list;
}
function number(t) {
  const last = t.at(-1);
  const v = t.startsWith('0X') ? parseInt(t.slice(2), 16) : last === 'H' ? parseInt(t, 16) : last === 'Q' || last === 'O' ? parseInt(t, 8)
    : last === 'B' && /^[01]+B$/.test(t) ? parseInt(t, 2) : /^\d+D?$/.test(t) ? parseInt(t, 10) : NaN;
  if (Number.isNaN(v)) throw new Error('bad number ' + t);
  return v;
}
function evaluate(text, here, lookup) {
  const t = tokens(text); let i = 0;
  const unary = () => {
    const x = t[i++];
    if (typeof x === 'number') return x;
    if (x === '-') return -unary();
    if (x === '+') return unary();
    if (x === '~' || x === 'NOT') return ~unary();
    if (x === '$') return here;
    if (x === '(') { const v = level(0); if (t[i++] !== ')') throw new Error(') is missing'); return v; }
    if (x === undefined || !NAME.test(x)) throw new Error('something is missing in ' + text.trim());
    return lookup(x);
  };
  const level = n => {
    if (n === BINARY.length) return unary();
    let v = level(n + 1);
    while (typeof t[i] === 'string' && Object.hasOwn(BINARY[n], t[i])) { const f = BINARY[n][t[i++]]; v = f(v, level(n + 1)); }
    return v;
  };
  const v = level(0);
  if (i < t.length) throw new Error('cannot read ' + text.trim());
  return Math.trunc(v);
}

// --- Lines -----------------------------------------------------------------------
// Everything up to a comment, and the operands between the commas. Quotes protect both.
function withoutComment(line) {
  let quote = '';
  for (let i = 0; i < line.length; i++) {
    const c = line[i];
    if (quote) { if (c === quote) quote = ''; } else if (c === "'" || c === '"') quote = c; else if (c === ';') return line.slice(0, i);
  }
  return line;
}
function operands(text) {
  const list = []; let part = '', quote = '', depth = 0;
  for (const c of text) {
    if (quote) { if (c === quote) quote = ''; } else if (c === "'" || c === '"') quote = c; else if (c === '(') depth++; else if (c === ')') depth--;
    if (c === ',' && !quote && !depth) { list.push(part.trim()); part = ''; } else part += c;
  }
  if (part.trim()) list.push(part.trim());
  return list;
}
function parse(line) {
  let rest = withoutComment(line), label = '';
  const known = w => { const u = w.toUpperCase(); return OPS[u] || DIRECTIVES.has(u); };
  if (rest[0] === '*') return {};
  let m = rest.match(/^\s*([A-Z_?@][\w?@]*)\s*:/i) || rest.match(/^\s*([A-Z_?@][\w?@]*)(?=\s+(EQU|SET)\b)/i);
  if (!m) { m = rest.match(NAME); if (m && known(m[0])) m = null; }
  if (m) { label = (m[1] || m[0]).toUpperCase(); rest = rest.slice(m[0].length); }
  rest = rest.trim();
  if (!rest) return { label };
  m = rest.match(/^\.?([A-Z]\w*)\s*/i);
  if (!m) throw new Error('cannot read ' + rest);
  return { label, op: m[1].toUpperCase(), args: operands(rest.slice(m[0].length)) };
}

// --- Two passes, or more while an EQU still looks ahead ---------------------------
function assemble(text) {
  const lines = text.split(/\r?\n/).map((source, i) => {
    try { return { ...parse(source), n: i + 1, source }; } catch (e) { throw new Error(`line ${i + 1}: ${e.message}`); }
  });
  let symbols = new Map(), memory, warnings;
  for (let pass = 0; ; pass++) {
    const old = symbols, last = pass > 0; let changed = false, unknown = null, here = 0;
    symbols = new Map(); memory = new Map(); warnings = [];
    const lookup = name => {
      if (symbols.has(name)) return symbols.get(name);
      if (old.has(name)) return old.get(name);
      unknown ??= name; return 0;
    };
    const define = (name, value, line) => {  // with a line: a second value is worth a warning
      if (line && symbols.has(name) && symbols.get(name) !== value) warnings.push(`line ${line}: ${name} gets a second value, it counts from here on`);
      symbols.set(name, value);
    };
    for (const { label, op, args, n, source } of lines) {
      if (op === 'END') { define('END', here); break; }         // src/os/disk.asm uses it as a symbol
      try {
        const at = here, value = t => evaluate(t, at, lookup);
        const byte = v => { memory.set(here & 0xFFFF, v & 0xFF); here++; };
        const word = v => { byte(v); byte(v >> 8); };
        if (op === 'EQU' || op === 'SET') { define(label, value(args[0] ?? ''), op === 'EQU' && n); continue; }
        if (label) define(label, at, n);
        if (!op || op === 'PROJECT') continue;
        if (op === 'ORG') { here = value(args[0]); continue; }
        if (op === 'DS') { const count = value(args[0]); for (let i = 0; i < count; i++) byte(args[1] ? value(args[1]) : 0); continue; }
        if (op === 'DW') { args.forEach(a => word(value(a))); continue; }
        if (op === 'DB') {
          for (const a of args) if (/^(['"])[^]{2,}\1$/.test(a) && !a.slice(1, -1).includes(a[0])) for (const c of a.slice(1, -1)) byte(c.charCodeAt(0)); else byte(value(a));
          continue;
        }
        if (!OPS[op]) throw new Error('unknown instruction ' + op);
        const [code, kinds = ''] = OPS[op];
        if (args.length !== kinds.length) throw new Error(`${op} takes ${kinds.length} operand${kinds.length === 1 ? '' : 's'}`);
        let first = code; const tail = [];
        [...kinds].forEach((kind, i) => {
          const a = args[i], name = a.toUpperCase();
          if (kind === 'b') tail.push(() => byte(value(a)));
          else if (kind === 'w') tail.push(() => word(value(a)));
          else if (kind === 'n') first |= (value(a) & 7) << 3;
          else {
            const v = (kind === 'p' ? PAIR : kind === 's' ? STACK : REG)[name];
            if (v === undefined) throw new Error(`${a} is not a register for ${op}`);
            first |= v << (kind === 'r' ? 0 : kind === 'd' ? 3 : 4);
          }
        });
        byte(first); tail.forEach(f => f());
      } catch (e) {
        throw new Error(`line ${n}: ${e.message}\n  ${source.trim()}`);
      }
    }
    if (last && unknown) throw new Error(unknown + ' is not defined');
    for (const [name, value] of symbols) if (old.get(name) !== value) changed = true;
    if (last && !changed) break;
    if (pass > 8) throw new Error('the symbols never settle');
  }
  const used = [...memory.keys()], org = used.length ? used.reduce((a, b) => Math.min(a, b)) : 0, end = used.reduce((a, b) => Math.max(a, b), 0);
  const bytes = Uint8Array.from({ length: used.length ? end - org + 1 : 0 }, (_, i) => memory.get(org + i) ?? 0);
  return { org, bytes, symbols: Object.fromEntries(symbols), memory, warnings };
}

function intelHex(memory) {
  const out = [], at = [...memory.keys()].sort((a, b) => a - b);
  const record = (...b) => out.push(':' + Buffer.from([...b, -b.reduce((x, y) => x + y, 0) & 255]).toString('hex').toUpperCase());
  for (let i = 0; i < at.length;) {
    let n = 1; while (n < 32 && at[i + n] === at[i] + n) n++;
    record(n, at[i] >> 8, at[i] & 255, 0, ...at.slice(i, i + n).map(a => memory.get(a))); i += n;
  }
  record(0, 0, 0, 1);
  return out.join('\n') + '\n';
}

module.exports = { assemble, intelHex };

if (require.main === module) {
  const fs = require('fs'), [from, to] = process.argv.slice(2);
  if (!to) { console.error('usage: asm8080.js program.asm program.com|program.hex'); process.exit(2); }
  try {
    const { org, bytes, memory, warnings } = assemble(fs.readFileSync(from, 'latin1'));
    warnings.forEach(w => console.error(`${from}, ${w}`));
    fs.writeFileSync(to, /\.hex$/i.test(to) ? intelHex(memory) : bytes);
    console.log(`${to}: ${bytes.length} bytes from ${org.toString(16).toUpperCase().padStart(4, '0')}`);
  } catch (e) {
    console.error(from + ', ' + e.message); process.exit(1);
  }
}
