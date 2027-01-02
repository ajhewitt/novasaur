// Tables of the tracker, and the code that is the same for voices 1 to 3.
'use strict';
const WHITE = [0, 2, 4, 5, 7, 9, 11], FIRST = 24, LAST = 91, COL = 5;      // C1 to G6: 40 white keys, 160 columns
const rgb = (r, g, b) => b << 6 | g << 3 | r;                              // 0-7, 0-7, 0-3
const page = (name, bytes) => {
  let s = `${name}:`;
  for (let i = 0; i < bytes.length; i += 16) s += `${i ? '\n' : ''}        DB      ${[...bytes.slice(i, i + 16)].join(',')}`;
  return s + '\n';
};
const table = (size, f) => Uint8Array.from({ length: size }, (_, i) => f(i) & 255);

// --- The piano ---------------------------------------------------------------
// A white key has four columns: a gap, then three of its own. A black key covers the last one and the gap after
// it. So every note has two columns that belong to nobody else, and that is where it falls.
const visible = n => { while (n < FIRST) n += 12; while (n > LAST) n -= 12; return n; };
const whites = n => 7 * Math.floor((n - FIRST) / 12) + WHITE.filter(k => k < n % 12).length;     // white keys to the left
const black = n => !WHITE.includes(n % 12);
const column = n => COL + 4 * whites(n) + (black(n) ? -1 : 1);
const blackAfter = n => !black(n) && black(n + 1) && n + 1 <= LAST;

const LANE = rgb(0, 0, 1), OCTAVE = rgb(1, 1, 1), GAP = rgb(4, 4, 2), WHITEKEY = 255, BLACK1 = rgb(1, 1, 1), BLACK2 = 0;
const lanes = new Uint8Array(256), keys1 = new Uint8Array(256), keys2 = new Uint8Array(256);
for (let c = 0; c < 160; c++) {
  lanes[COL + c] = c % 28 ? 0 : OCTAVE;
  keys1[COL + c] = keys2[COL + c] = c % 4 ? WHITEKEY : GAP;
}
for (let n = FIRST; n <= LAST; n++) if (black(n)) {
  const x = column(n);
  lanes[x] = lanes[x + 1] = LANE; keys1[x] = BLACK1; keys1[x + 1] = BLACK2;
}
const notes = new Uint8Array(256);
for (let n = 0; n < 128; n++) {
  const v = visible(n);
  notes[n] = column(v); notes[n + 128] = black(v) ? 0 : blackAfter(v) ? 2 : 3;
}
const COLORS = [[0, 0], [rgb(1, 7, 3), rgb(0, 4, 2)], [rgb(7, 5, 0), rgb(5, 2, 0)], [rgb(7, 3, 3), rgb(4, 0, 2)], [rgb(3, 3, 2), rgb(2, 2, 1)]];
const LINES = [rgb(3, 0, 1), rgb(1, 2, 1)];

// --- The sounds --------------------------------------------------------------
const SINE = 0, SAW = 1, SQUARE = 2, NOISE = 14;
// Sustain level, decay, release, wave. 15 in the last place of PROGRAMS: no sound
const INSTRUMENTS = [
  [3, 1, 5, SAW],       //  0 piano
  [0, 1, 1, SINE],      //  1 bells, mallets
  [12, 1, 8, SQUARE],   //  2 organ
  [4, 2, 6, SAW],       //  3 guitar
  [8, 1, 8, SQUARE],    //  4 bass
  [10, 1, 3, SAW],      //  5 strings
  [12, 1, 3, SINE],     //  6 voices, pads
  [10, 2, 6, SAW],      //  7 brass
  [11, 1, 6, SQUARE],   //  8 reed
  [13, 1, 6, SINE],     //  9 flutes
  [12, 1, 6, SQUARE],   // 10 lead
  [12, 1, 6, SAW],      // 11 lead
  [6, 1, 2, SAW],       // 12 effects
  [2, 2, 5, SAW],       // 13 plucked
  [0, 4, 4, SINE],      // 14 tuned drums
  [0, 0, 0, SINE]
];
const programs = new Uint8Array(256);
for (let p = 0; p < 128; p++) programs[p] = p === 45 || p === 46 ? 13 : p >= 52 && p <= 54 ? 6 : p === 81 ? 11
  : [0, 1, 2, 3, 4, 5, 5, 7, 8, 9, 10, 6, 12, 13, 14, 15][p >> 3];
// Drums of voice 0: wave, release, then after so many frames another wave or the end, loudness. Last: which line goes
// across the screen. Wave 0 has the frequency of the picture on this voice, 75 Hz
const END = 0x80, DRUMS = [
  [NOISE, 1, 1, END, 0, 0],
  [NOISE, 4, 1, SINE, 15, 1],  // 1 bass drum
  [SINE, 3, 1, NOISE, 15, 2],  // 2 snare drum
  [NOISE, 5, 3, END, 9, 0],    // 3 closed hi-hat
  [NOISE, 2, 0, END, 9, 0],    // 4 open hi-hat, ride
  [NOISE, 1, 0, END, 14, 2],   // 5 crash
  [NOISE, 3, 1, SINE, 13, 0],  // 6 toms
  [NOISE, 6, 2, END, 13, 0]    // 7 claves, clap, small things
];
const KIT = { 35: 1, 36: 1, 37: 7, 38: 2, 39: 7, 40: 2, 41: 6, 42: 3, 43: 6, 44: 3, 45: 6, 46: 4, 47: 6, 48: 6, 49: 5, 50: 6, 51: 4, 52: 5, 53: 4,
  54: 3, 55: 5, 56: 7, 57: 5, 58: 4, 59: 4, 60: 7, 61: 7, 62: 7, 63: 7, 64: 7, 65: 7, 66: 7, 67: 7, 68: 7, 69: 3, 70: 3, 75: 7, 76: 7, 77: 7, 80: 3, 81: 4 };
for (const [n, d] of Object.entries(KIT)) programs[128 + +n] = d;
const release = r => -r * 8;                                               // what the register of the HAL holds
// Level of a note from volume (12 is the usual 100) and velocity, both 0 to 15. At most 12, the drums need the rest
const levels = table(256, i => {
  const v = i >> 4, e = i & 15;
  return v ? Math.max(2, Math.min(12, Math.round(12 * (0.3 + 0.7 * Math.min(1, v / 12)) * (0.25 + 0.75 * e / 14)))) << 4 : 0;
});
const scale = table(256, i => Math.round((i >> 4) * (i & 15) / 15));

// --- Voices 1 to 3 -----------------------------------------------------------
const hex = n => '0' + n.toString(16).toUpperCase() + 'H', op = n => hex(n << 8 | 0xDD);
const voices = [1, 2, 3].map(v => `;
; VOICE ${v}: NOTE B, LEVEL+INSTRUMENT C
;
NOTE${v}:  MOV     A, C
        ANI     0FH
        ADD     A
        ADD     A
        ADI     INSTR&0FFH
        MOV     L, A
        MVI     H, INSTR>>8
        MOV     A, C
        ANI     0F0H
        ORA     M
        MOV     E, A
        MVI     D, SCALE>>8
        LDAX    D
        MOV     D, A            ;SUSTAIN, AS LOUD AS THE NOTE
        INR     L
        MOV     E, M            ;DECAY. THE GATE OPENS DURING A RELEASE, SO IT IS ONE
        INR     L
        MOV     A, M            ;THE REAL RELEASE IS FOR LATER
        STA     REL${v}
        INR     L
        MOV     A, M            ;WAVE
        DW      ${op(0x44 + v)}          ;GATE OFF
        DW      ${op(0x40 + v)}          ;VOICE
        MOV     A, B
        DW      ${op(0x48 + v)}          ;NOTE
        MOV     A, C
        ANI     0F0H
        MOV     C, A
        IN      WAVE0+${7 * v}
        ORA     C               ;NOW, NOT WITH THE NEXT STEP OF THE ENVELOPE
        OUT     WAVE0+${7 * v}
        DW      ${op(0x4C + v)}          ;GATE ON
        MVI     A, ${COLORS[v][0]}
        JMP     KEYQ
STOP${v}:  DW      ${op(0x44 + v)}
        LDA     REL${v}
        OUT     WAVE0+${7 * v + 4}
        XRA     A
        JMP     KEYQ
`).join('');

const data = `;
; ---------------------------------------------------------------------
; TABLES, EACH OF THEM IN ONE PAGE
; ---------------------------------------------------------------------
;
BLACK1  EQU     ${BLACK1}
BLACK2  EQU     ${BLACK2}
LINE1   EQU     ${LINES[0]}
LINE2   EQU     ${LINES[1]}
        ORG     ($+255)&0FF00H
${page('NX', notes)}${page('LANES', lanes)}${page('KEYS1', keys1)}${page('KEYS2', keys2)}${page('PROGS', programs)}${page('LEVELS', levels)}${page('SCALE', scale)
}${page('INSTR', INSTRUMENTS.flatMap(([s, d, r, w]) => [s, d, release(r) & 255, w]))}${page('DRUMS', DRUMS.flatMap(d => [...d.slice(0, 5), 0, 0, 0]))}${page('DRLINE', DRUMS.map(d => d[5]))
}${page('COLORS', COLORS.flat())}        ORG     ($+255)&0FF00H
`;

module.exports = { voices, data, column: n => column(visible(n)), COLORS, INSTRUMENTS, DRUMS, programs, levels, scale };
