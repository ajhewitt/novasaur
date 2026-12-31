// Sounds of Pest Ctrl, 4800 samples per second, 4 bits each (audio mode 7).
// A page is 240 bytes = 480 samples = 100 ms = one sixteenth at 150 beats per minute.
'use strict';
const OV = 10,
  FS = 4800,
  SR = FS * OV,
  PAGE = 480;
const CODE = [0, 1, 3, 7, 15, 31, 63, 127, -128, -64, -32, -16, -8, -4, -2, -1];
let seed = 1;
const srand = s => {
    seed = s;
  },
  rnd = () => {
    seed = (seed * 1103515245 + 12345) & 0x7fffffff;
    return (seed / 0x7fffffff) * 2 - 1;
  };
// ---- filters
const lp = (x, fc, q = 0.707) => {
  const o = new Float64Array(x.length);
  let x1 = 0,
    x2 = 0,
    y1 = 0,
    y2 = 0;
  for (let i = 0; i < x.length; i++) {
    const f = typeof fc === 'function' ? fc(i / SR) : fc;
    if (i % 16 === 0 || typeof fc !== 'function' || !lp.c) {
      const w = (2 * Math.PI * Math.min(f, SR * 0.45)) / SR,
        a = Math.sin(w) / (2 * q),
        c = Math.cos(w),
        n = 1 + a;
      lp.c = [(1 - c) / 2 / n, (1 - c) / n, (1 - c) / 2 / n, (-2 * c) / n, (1 - a) / n];
    }
    const [b0, b1, b2, a1, a2] = lp.c,
      y = b0 * x[i] + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2;
    x2 = x1;
    x1 = x[i];
    y2 = y1;
    y1 = y;
    o[i] = y;
  }
  lp.c = null;
  return o;
};
const hp = (x, fc) => {
  const l = lp(x, fc);
  return x.map((v, i) => v - l[i]);
};
const bp = (x, f1, f2) => lp(hp(x, f1), f2);
const make = (ms, f) => {
  const n = Math.round((ms * SR) / 1000),
    o = new Float64Array(n);
  for (let i = 0; i < n; i++) o[i] = f(i / SR, i);
  return o;
};
const mix = (...a) => {
  const n = Math.max(...a.map(x => x.length)),
    o = new Float64Array(n);
  for (const x of a) for (let i = 0; i < x.length; i++) o[i] += x[i];
  return o;
};
const gain = (x, g) => x.map((v, i) => v * (typeof g === 'function' ? g(i / SR) : g));
const drive = (x, g) => x.map(v => Math.tanh(v * g));
const osc = (f, shape, ph = 0) => {
  let p = ph;
  return t => {
    p += (typeof f === 'function' ? f(t) : f) / SR;
    p -= Math.floor(p);
    return shape === 'saw'
      ? 2 * p - 1
      : shape === 'sq'
        ? p < 0.5
          ? 1
          : -1
        : shape === 'pul'
          ? p < 0.25
            ? 1
            : -1
          : shape === 'tri'
            ? 4 * Math.abs(p - 0.5) - 1
            : Math.sin(2 * Math.PI * p);
  };
};
const exp = tau => t => Math.exp(-t / tau);
// 10 : 1, windowed sinc
const FIR = (() => {
  const N = 161,
    h = [];
  let s = 0;
  for (let i = 0; i < N; i++) {
    const k = i - (N - 1) / 2,
      x = (k * 2 * 2250) / SR,
      w = 0.42 - 0.5 * Math.cos((2 * Math.PI * i) / (N - 1)) + 0.08 * Math.cos((4 * Math.PI * i) / (N - 1));
    h[i] = (k ? Math.sin(Math.PI * x) / (Math.PI * x) : 1) * w;
    s += h[i];
  }
  return h.map(v => v / s);
})();
const down = x => {
  const n = Math.round(x.length / OV),
    o = new Float64Array(n);
  for (let i = 0; i < n; i++) {
    let s = 0;
    for (let k = 0; k < FIR.length; k++) {
      const j = i * OV + k - 80;
      if (j >= 0 && j < x.length) s += x[j] * FIR[k];
    }
    o[i] = s;
  }
  return o;
};
// ---- quantise with the error pushed upwards; peak = largest value
function quant(x, peak = 127, shape = 0.7) {
  const o = new Uint8Array(x.length);
  let e = 0,
    err = 0,
    pow = 0;
  for (let i = 0; i < x.length; i++) {
    const w = Math.max(-128, Math.min(127, x[i] * peak)),
      t = w + shape * e;
    let b = 0,
      d = 1e9;
    for (let c = 0; c < 16; c++) {
      const q = Math.abs(CODE[c] - t);
      if (q < d) {
        d = q;
        b = c;
      }
    }
    e = Math.max(-40, Math.min(40, t - CODE[b]));
    o[i] = b;
    err += (CODE[b] - w) ** 2;
    pow += w * w;
  }
  quant.snr = 10 * Math.log10(pow / err);
  return o;
}
// ---- instruments (each gives samples at SR, level about 1)
const hz = n => 440 * 2 ** ((n - 69) / 12);
// a power chord through a distorted amplifier: root, fifth, octave
const chord = (n, ms, seedPh = 0.1) => {
  const f = hz(n),
    a = osc(f, 'saw', seedPh),
    b = osc(f * 1.4983, 'saw', 0.37),
    c = osc(f * 2.003, 'saw', 0.71),
    d = osc(f * 0.5, 'sq', 0.2);
  let x = make(ms, t => a(t) * 0.8 + b(t) * 0.6 + c(t) * 0.45 + d(t) * 0.25);
  x = lp(x, 2600);
  x = drive(x, 5);
  return gain(
    lp(hp(x, 90), t => 2300 - 500 * Math.min(1, t / 0.2)),
    t => 0.62 * (1 - 0.35 * Math.min(1, t / 0.3))
  );
};
// the same string, muted with the palm
const mute = (n, ms) => {
  const f = hz(n),
    a = osc(f, 'saw', 0.1),
    b = osc(f * 1.4983, 'saw', 0.4);
  let x = make(ms, t => a(t) + b(t) * 0.5);
  x = drive(lp(x, 1500), 5);
  return gain(
    lp(x, t => 350 + 1500 * Math.exp(-t / 0.022)),
    t => 0.95 * Math.exp(-t / 0.075)
  );
};
const kick = () =>
  drive(
    make(
      100,
      (() => {
        const o = osc(t => 48 + 150 * Math.exp(-t / 0.018), 'sin', 0.02);
        return t => o(t) * Math.exp(-t / 0.06) + (t < 0.004 ? rnd() * 0.5 : 0);
      })()
    ),
    2.2
  );
const snare = () => {
  const n = bp(
      make(100, () => rnd()),
      700,
      2300
    ),
    b = osc(t => 190 + 90 * Math.exp(-t / 0.012), 'sin');
  return mix(
    gain(n, t => 1.9 * Math.exp(-t / 0.036)),
    make(100, t => b(t) * 0.8 * Math.exp(-t / 0.028))
  );
};
const hat = () =>
  gain(
    hp(
      make(40, () => rnd()),
      1500
    ),
    t => 0.9 * Math.exp(-t / 0.009)
  );
module.exports = { OV, FS, SR, PAGE, CODE, srand, rnd, lp, hp, bp, make, mix, gain, drive, osc, exp, down, quant, hz, chord, mute, kick, snare, hat };
