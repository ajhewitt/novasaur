// 8080 disassembler with the Novasaur's extended opcodes, see docs/extended-opcodes.md.
const disasm = (() => {
  const R = 'BCDEHLMA'.split(''), P = ['B', 'D', 'H', 'SP'], Q = ['B', 'D', 'H', 'PSW'], C = ['NZ', 'Z', 'NC', 'C', 'PO', 'PE', 'P', 'M'];
  const AL = ['ADD', 'ADC', 'SUB', 'SBB', 'ANA', 'XRA', 'ORA', 'CMP'], AI = ['ADI', 'ACI', 'SUI', 'SBI', 'ANI', 'XRI', 'ORI', 'CPI'];
  const Z = { 0x22: 'SHLD', 0x2A: 'LHLD', 0x32: 'STA', 0x3A: 'LDA', 0xC3: 'JMP', 0xCD: 'CALL' };
  const O = { 0x00: 'NOP', 0x07: 'RLC', 0x0F: 'RRC', 0x17: 'RAL', 0x1F: 'RAR', 0x27: 'DAA', 0x2F: 'CMA', 0x37: 'STC', 0x3F: 'CMC', 0x76: 'HLT', 0xC9: 'RET', 0xE3: 'XTHL', 0xE9: 'PCHL', 0xEB: 'XCHG', 0xF9: 'SPHL', 0xF3: 'DI', 0xFB: 'EI', 0x08: 'DSUB' };
  const DD = { 2: 'clrln', 4: 'mvctx', 5: 'cmdsnd', 7: 'signal', 8: 'ipcsnd', 9: 'ipcrcv', 0x10: 'sersend', 0x11: 'serrecv', 0x12: 'dma', 0x14: 'dsksend', 0x15: 'dskrecv', 0x16: 'dskchk', 0x17: 'chksum', 0x18: 'shmrd', 0x19: 'shmwr', 0x1A: 'rand', 0x1C: 'saa', 0x50: 'glyph', 0x51: 'xid', 0x54: 'sin', 0x59: 'vspr', 0xC0: 'libid', 0xC1: 'veye', 0xC2: 'view', 0xC3: 'vmap' };
  const ED = { 1: 'copyrom', 3: 'reboot', 6: 'yield', 0x0A: 'recsend', 0x0B: 'recxfer', 0x0C: 'recrecv', 0x10: 'bcda', 0x11: 'secs', 0x12: 'mins', 0x13: 'dayhr', 0x55: 'vfill', 0x56: 'blit', 0x57: 'sprite', 0x58: 'grab' };
  const FD = { 2: 'bootcpu', 0x52: 'mul', 0x53: 'muls' };
  const h = (n, w) => n.toString(16).toUpperCase().padStart(w, '0');
  return (rd, pc) => {                   // -> [text, length]
    const b = rd(pc), n = rd(pc + 1), w = n | rd(pc + 2) << 8, d = b >> 3 & 7, s = b & 7, p = b >> 4 & 3;
    if (b === 0xDD) {
      const g = n & 3;
      if (n >= 0x40 && n < 0x50) return [(n < 0x44 ? 'voice ' : n < 0x48 ? 'goff ' : n === 0x48 ? 'level ' : n < 0x4C ? 'note ' : 'gon ') + (n === 0x48 ? 3 : g), 2];
      if (n >= 0x70 && n < 0x80 && s !== 6) return [n < 0x78 ? 'MOV vid,' + R[n & 7] : 'MOV ' + R[n & 7] + ',vid', 2];
      return [DD[n] || 'dd ' + h(n, 2), 2];
    }
    if (b === 0xED) return [ED[n] || 'ed ' + h(n, 2), 2];
    if (b === 0xFD && FD[n]) return [FD[n], 2];
    if (O[b]) return [O[b], 1];
    if (Z[b]) return [Z[b] + ' ' + h(w, 4), 3];
    if (b < 0x40) switch (b & 15) {
      case 1: return ['LXI ' + P[p] + ',' + h(w, 4), 3];
      case 2: return ['STAX ' + P[p], 1]; case 10: return ['LDAX ' + P[p], 1];
      case 3: return ['INX ' + P[p], 1]; case 11: return ['DCX ' + P[p], 1]; case 9: return ['DAD ' + P[p], 1];
      default: if (s === 4) return ['INR ' + R[d], 1]; if (s === 5) return ['DCR ' + R[d], 1];
        if (s === 6) return ['MVI ' + R[d] + ',' + h(n, 2), 2]; return ['NOP', 1];
    }
    if (b < 0x80) return ['MOV ' + R[d] + ',' + R[s], 1];
    if (b < 0xC0) return [AL[d] + ' ' + R[s], 1];
    if (b === 0xDB || b === 0xD3) return [(b === 0xDB ? 'IN ' : 'OUT ') + h(n, 2), 2];
    if (s === 0) return ['R' + C[d], 1]; if (s === 2) return ['J' + C[d] + ' ' + h(w, 4), 3];
    if (s === 4) return ['C' + C[d] + ' ' + h(w, 4), 3]; if (s === 6) return [AI[d] + ' ' + h(n, 2), 2];
    if (s === 7) return ['RST ' + d, 1]; if ((b & 15) === 1) return ['POP ' + Q[p], 1]; if ((b & 15) === 5) return ['PUSH ' + Q[p], 1];
    return ['NOP', 1];
  };
})();
