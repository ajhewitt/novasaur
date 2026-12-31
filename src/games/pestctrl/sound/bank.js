// The instruments of the soundtrack: 4800 samples per second, 4 bits each (audio mode 7), two samples per byte.
// A note is a chain of segments. Loops hold a whole number of periods, so they go on for ever without a click
'use strict';
const S = require('./synth.js'),
  { FS, SR, OV, lp, hp, bp, make, mix, gain, drive, osc, down, CODE } = S;
const hz = n => 440 * 2 ** ((n - 69) / 12),
  E2 = 40,
  NAMES = ['E', 'F', 'Gb', 'G', 'Ab', 'A', 'Bb', 'B', 'C', 'Db', 'D', 'Eb']; // semitones above E
const rms = x => Math.sqrt(x.reduce((s, v) => s + v * v, 0) / x.length) || 1,
  clip = (x, g) => {
    const r = rms(x);
    return x.map(v => Math.tanh((v / r) * g));
  };
const steps = (x, l) =>
  x.map((v, i) => {
    let a = 0;
    for (const [ms, g] of l) if (i >= ms * 4.8) a = g;
    return v * a;
  }); // [from ms, level]
const bytes = q => {
  if (q.length & 1) throw Error('odd');
  const b = new Uint8Array(q.length / 2);
  for (let i = 0; i < b.length; i++) b[i] = q[2 * i] | (q[2 * i + 1] << 4);
  return b;
};
const Q = (x, peak = 1, shape = 0.3) => {
  const q = S.quant(x, peak, shape);
  q.snr = S.quant.snr;
  return q;
};
// half the level: the code next to it
const half = b =>
  b.map(v => {
    const h = c => (c ? (c < 8 ? c - 1 : (c + 1) & 15) : 0);
    return h(v & 15) | (h(v >> 4) << 4);
  });
const log = {},
  out = {},
  put = (name, q, cents) => {
    log[name] = [q.snr, q.length / 2, cents];
    out[name] = bytes(q);
  };
// one loop of P samples that holds g equal parts: only one part is quantized, so all parts are the same and pack well
const gcd = (a, b) => (b ? gcd(b, a % b) : a);
function tile(x, P, g, peak = 1, shape = 0.3) {
  const all = g;
  while (all % g || P % g || (P / g) & 1) g--;
  const u = P / g,
    q = Q(x.slice(0, 4 * u), peak, shape),
    o = new Uint8Array(P);
  for (let i = 0; i < P; i++) o[i] = q[3 * u + (i % u)];
  return Object.assign(o, { snr: q.snr });
}
// loop of whole units with an even number of samples, min to max bytes: the best tuning wins
function fit(unit, max = 120, min = 80) {
  let best = null;
  for (let n = 1; n < 400; n++) {
    const p = n * unit * FS,
      P = 2 * Math.round(p / 2);
    if (P / 2 > max) break;
    if (P / 2 < min) continue;
    const c = 1200 * Math.log2(p / P),
      s = Math.abs(c) + (P / 2) * 0.01;
    if (!best || s < best.s) best = { n, P, c, s };
  }
  if (!best) throw Error('no loop');
  return best;
}
// ---- a power chord: root, fifth, octave. 27 ms of attack, a loop, the same loop at half the level
function chord(semi) {
  const f0 = hz(E2 + semi),
    L = fit(2 / f0),
    f = (L.n * 2 * FS) / L.P,
    AT = 128,
    n = AT + 8 * L.P,
    k = NAMES[semi];
  S.srand(77);
  const a = osc(f, 'saw', 0.1),
    b = osc(f * 1.5, 'saw', 0.37),
    c = osc(f * 2, 'saw', 0.71),
    d = osc(f * 0.5, 'sq', 0.2);
  let x = make((n / FS) * 1000 + 20, t => a(t) * 0.8 + b(t) * 0.6 + c(t) * 0.45 + d(t) * 0.25);
  x = drive(lp(x, 2600), 5);
  x = lp(hp(x, 90), t => 1900 + 400 * Math.exp(-t / 0.02));
  let y = down(x);
  const r = rms(y.slice(AT + L.P, AT + 5 * L.P));
  y = y.map(v => Math.tanh((v / r) * 2.2));
  const st = y.slice(AT + 4 * L.P);
  put(k + ':a', Q(y.slice(0, AT), 63));
  put(k + ':1', tile(st, L.P, L.n, 63), L.c);
  out[k + ':2'] = half(out[k + ':1']);
}
// ---- the same string, muted with the palm
function mute(semi, len = 240, sound = 182) {
  S.srand(77);
  const x = clip(
      down(S.mute(E2 + semi, 100)).map((v, i) => v * Math.exp(i / 4800 / 0.075)),
      1.8
    ),
    q = Q(
      steps(x, [
        [0, 63],
        [42, 31],
        [62, 15],
        [70, 7]
      ]).slice(0, sound * 2)
    ),
    o = new Uint8Array(len * 2);
  o.set(q);
  put(NAMES[semi].toLowerCase(), Object.assign(o, { snr: q.snr }));
}
// ---- a melody note above root and fifth. Both parts are nearly square and have the same level, so their sum has only three
// values, and the four-bit samples have all three
function duo(name, semi, note, max = 180) {
  const level = 63;
  const f0 = hz(E2 + semi),
    unit = 2 / f0,
    m0 = hz(note) * unit;
  let best = null;
  for (let n = 1; n <= 16; n++) {
    const p = n * unit * FS,
      P = 2 * Math.round(p / 2);
    if (P / 2 > max) break;
    const m = Math.round(m0 * n),
      c = 1200 * Math.log2(m / (m0 * n)),
      c0 = 1200 * Math.log2(p / P),
      s = Math.max(0, Math.abs(c + c0) - 8) + Math.abs(c0) * 0.7 + (P / 2 < 56 ? 30 : 0) + P * 0.08;
    if (!best || s < best.s) best = { n, P, m, c, c0, s };
  }
  const { P, n, m } = best,
    f = (n * 2 * FS) / P,
    g = (m * FS) / P,
    ms = ((9 * P) / FS) * 1000;
  S.srand(77);
  const a = osc(f, 'saw', 0.1),
    b = osc(f * 1.5, 'saw', 0.37),
    l = osc(g, 'saw', 0.55),
    l2 = osc(g, 'pul', 0.2);
  const lo = clip(
      down(
        lp(
          hp(
            drive(
              lp(
                make(ms, t => a(t) * 0.8 + b(t) * 0.6),
                2600
              ),
              5
            ),
            90
          ),
          2000
        )
      ).slice(P, 8 * P),
      3
    ),
    hi = clip(
      down(
        lp(
          make(ms, t => l(t) + l2(t) * 0.5),
          2300
        )
      ).slice(P, 8 * P),
      3
    );
  put(name + '!', tile(lo.map((v, i) => (v + hi[i]) * (level + 0.5)).slice(2 * P), P, gcd(n, m)), best.c + best.c0);
  out[name] = half(out[name + '!']);
}
// ---- a soft single note that fades: the same loop at three levels
function soft(name, note, max = 100) {
  const L = fit(1 / hz(note), max, 50),
    f = (L.n * FS) / L.P,
    a = osc(f, 'tri', 0.1),
    b = osc(f * 2, 'sin', 0.2),
    c = osc(f * 3, 'sin', 0.3);
  const x = clip(down(make(((9 * L.P) / FS) * 1000, t => a(t) + b(t) * 0.4 + c(t) * 0.25)).slice(2 * L.P, 8 * L.P), 1.6);
  put(name + ':63', tile(x.slice(L.P), L.P, L.n, 63), L.c);
  out[name + ':31'] = half(out[name + ':63']);
  out[name + ':15'] = half(out[name + ':31']);
}
// ---- drums. K, S, H are those of the first version
const noise = ms => make(ms, () => S.rnd());
const drums = {
  K: [
    52,
    () =>
      steps(
        clip(
          down(S.kick()).map((v, i) => v * Math.exp(i / 4800 / 0.06)),
          1.6
        ),
        [
          [0, 127],
          [36, 63]
        ]
      )
  ],
  S: [
    58,
    () =>
      steps(
        clip(
          down(S.snare()).map((v, i) => v * Math.exp(i / 4800 / 0.036)),
          1.1
        ),
        [
          [0, 127],
          [22, 63],
          [40, 31]
        ]
      )
  ],
  q: [
    28,
    () => {
      const o = osc(t => 62 + 240 * Math.exp(-t / 0.007), 'sin', 0.02);
      return steps(clip(down(make(60, t => o(t) + (t < 0.003 ? S.rnd() * 0.8 : 0))), 1.8), [
        [0, 127],
        [17, 63]
      ]);
    }
  ],
  H: [
    11,
    () =>
      steps(
        clip(
          down(S.hat()).map((v, i) => v * Math.exp(i / 4800 / 0.009)),
          1.2
        ),
        [
          [0, 40],
          [6, 20]
        ]
      )
  ],
  O: [
    46,
    () =>
      steps(clip(down(hp(noise(60), 1500)), 1.3), [
        [0, 45],
        [12, 31],
        [28, 15],
        [40, 7]
      ])
  ],
  X: [
    100,
    () => {
      const k = down(S.kick()).map((v, i) => v * Math.exp(i / 4800 / 0.06)),
        n = clip(
          down(
            mix(
              bp(noise(110), 1100, 2300),
              gain(
                make(
                  110,
                  (t => {
                    const a = osc(1370, 'sq'),
                      b = osc(1970, 'sq', 0.3);
                    return t => a(t) + b(t);
                  })()
                ),
                0.35
              )
            )
          ),
          1.3
        ),
        kk = clip(k, 1.6);
      return steps(
        Float64Array.from({ length: 480 }, (_, i) => (i < 172 ? 0.62 * (kk[i] || 0) + 0.38 * n[i] : n[i])),
        [
          [0, 127],
          [36, 63],
          [64, 40],
          [84, 31]
        ]
      );
    }
  ],
  T: [50, () => tom(205, 130)],
  U: [50, () => tom(160, 100)],
  V: [50, () => tom(120, 74)],
  s: [
    30,
    () =>
      steps(
        clip(
          down(S.snare()).map((v, i) => v * Math.exp(i / 4800 / 0.036)),
          1.1
        ),
        [
          [0, 50],
          [10, 31],
          [20, 15]
        ]
      )
  ],
  k: [
    52,
    () =>
      steps(
        clip(
          down(S.kick()).map((v, i) => v * Math.exp(i / 4800 / 0.06)),
          1.2
        ),
        [
          [0, 63],
          [30, 31]
        ]
      )
  ]
};
const tom = (f1, f2) => {
  const o = osc(t => f2 + (f1 - f2) * Math.exp(-t / 0.03), 'sin'),
    n = lp(noise(90), 1600);
  const x = clip(down(make(90, (t, i) => o(t) + n[i] * 0.7 * Math.exp(-t / 0.008))), 1.5);
  return steps(x, [
    [0, 127],
    [28, 63],
    [44, 31]
  ]);
};
function drum(k) {
  S.srand(77 + k.charCodeAt(0) * (k === 'K' || k === 'S' || k === 'H' ? 0 : 1));
  const [ms, f] = drums[k],
    n = 2 * Math.round(ms * 2.4),
    x = f().slice(0, n),
    q = Q(x);
  for (let i = 0; i < 4; i++) if (k !== 'X') q[n - 1 - i] = Math.abs(CODE[q[n - 1 - i]]) > 15 ? q[n - 1 - i] : q[n - 1 - i];
  put('!' + k, q);
}
module.exports = { half, hz, E2, NAMES, chord, mute, duo, soft, drum, drums, out, log, CODE, S, rms };
