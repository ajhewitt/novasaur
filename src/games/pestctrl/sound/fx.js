// the effects, pages of 100 ms, on the levels of the four-bit samples
const S = require('./synth.js'),
  { SR, make, mix, gain, lp, hp, bp, osc, down } = S;
const sat = (x, g = 2) => {
  const r = Math.sqrt(x.reduce((a, b) => a + b * b, 0) / x.length) || 1;
  return x.map(v => Math.tanh((v / r) * g));
};
const env = l => t => {
  let a = 0;
  for (const [ms, g] of l) if (t * 1000 >= ms) a = g;
  return a;
}; // steps: [from ms, level]
const lev = (x, l) => {
  const e = env(l);
  return x.map((v, i) => v * e(i / 4800));
};
const noise = ms => make(ms, () => S.rnd());
const join = (...a) => {
  const n = a.reduce((s, x) => s + x.length, 0),
    o = new Float64Array(n);
  let i = 0;
  for (const x of a) {
    o.set(x, i);
    i += x.length;
  }
  return o;
};
const cut = (x, a, b) => x.slice(Math.round(a * 4.8), Math.round(b * 4.8));
const voice = (f, ms, f1, f2) => {
  const o = osc(f, 'pul'),
    x = make(ms, t => o(t) + S.rnd() * 0.15);
  return mix(gain(bp(x, f1 * 0.8, f1 * 1.25), 1.6), gain(bp(x, f2 * 0.85, f2 * 1.2), 1.2), gain(lp(x, 300), 0.5));
};
const FX = {
  shot() {
    const th = osc(t => 55 + 170 * Math.exp(-t / 0.02), 'sin'),
      n = lp(noise(200), t => 500 + 1900 * Math.exp(-t / 0.035));
    return lev(
      sat(
        down(
          mix(
            gain(n, 2.2),
            make(200, t => th(t) * 1.1 * Math.exp(-t / 0.09))
          )
        ),
        1.8
      ),
      [
        [0, 127],
        [50, 63],
        [88, 31],
        [125, 15],
        [160, 7],
        [185, 3]
      ]
    );
  },
  hit() {
    const a = cut(FX.shot(), 0, 55),
      v = osc(t => 90, 'sin'),
      o = osc(t => 1500 - 3600 * t + 240 * v(t), 'sq');
    return join(
      a,
      lev(sat(down(make(145, t => o(t) + S.rnd() * 0.3)), 2), [
        [0, 63],
        [70, 31],
        [115, 15],
        [135, 7]
      ])
    );
  },
  kill() {
    const a = cut(FX.shot(), 0, 60),
      w = osc(t => 38, 'sin'),
      o = osc(t => 130 + 1150 * Math.exp(-t / 0.09) + (60 + 220 * Math.exp(-t / 0.1)) * w(t), 'saw'),
      am = osc(t => 27, 'sq');
    return join(
      a,
      lev(sat(down(make(340, t => (o(t) + S.rnd() * 0.55) * (am(t) > 0 ? 1 : 0.35))), 2), [
        [0, 100],
        [90, 63],
        [190, 31],
        [270, 15],
        [320, 7]
      ])
    );
  },
  empty() {
    const n = hp(noise(100), 1200);
    return lev(sat(down(n), 1.5), [
      [0, 63],
      [4, 15],
      [8, 0],
      [34, 45],
      [38, 7],
      [42, 0]
    ]);
  },
  bite() {
    const o = osc(t => 120 - 260 * t, 'saw'),
      r = osc(t => 31, 'sq'),
      n = bp(noise(200), 500, 2200);
    const x = down(make(200, (t, i) => (o(t) * 0.9 + n[i] * 1.8) * (r(t) > 0 ? 1 : 0.25)));
    return lev(sat(x, 2), [
      [0, 127],
      [28, 31],
      [62, 127],
      [92, 63],
      [130, 31],
      [170, 15],
      [190, 7]
    ]);
  },
  spit() {
    const n = bp(noise(90), 500, 2300),
      m = lp(noise(90), t => 600 + 17000 * t),
      o = osc(t => 260 + 900 * Math.exp(-t / 0.022), 'sq');
    return join(
      lev(sat(down(mix(n, gain(m, 1.5))), 1.6), [
        [0, 31],
        [25, 63],
        [60, 100]
      ]),
      lev(sat(down(make(110, t => o(t) + S.rnd() * 0.4)), 2), [
        [0, 100],
        [35, 63],
        [62, 31],
        [85, 15],
        [100, 7]
      ])
    );
  },
  hurt() {
    const k = S.kick(),
      v = voice(t => 150 - 260 * t, 200, 520, 1000);
    return lev(
      sat(
        down(
          mix(
            gain(k, 1.4),
            gain(v, t => 1.4 * Math.min(1, t / 0.02))
          )
        ),
        2
      ),
      [
        [0, 127],
        [45, 100],
        [110, 63],
        [150, 31],
        [180, 15],
        [192, 7]
      ]
    );
  },
  death() {
    const tr = osc(t => 9 + 8 * t, 'sin'),
      v = voice(t => (210 - 250 * t) * (1 + 0.06 * tr(t)), 500, 640, 1100),
      n = lp(noise(500), 900);
    return lev(
      sat(
        down(
          mix(
            v,
            gain(n, t => 0.25 + t * 1.1)
          )
        ),
        2
      ),
      [
        [0, 127],
        [200, 100],
        [320, 63],
        [400, 31],
        [450, 15],
        [480, 7]
      ]
    );
  },
  pick() {
    const f = [659.3, 987.8, 1318.5],
      o = osc(t => f[Math.min(2, (t / 0.05) | 0)], 'sq');
    return lev(sat(down(make(200, t => o(t))), 1.5), [
      [0, 63],
      [42, 31],
      [50, 63],
      [92, 31],
      [100, 63],
      [135, 31],
      [165, 15],
      [188, 7]
    ]);
  },
  wave() {
    const a = osc(t => 164.8, 'saw'),
      b = osc(t => 233.1, 'saw'),
      c = osc(t => 82.4, 'sq'),
      up = osc(t => 330 + (t > 0.2 ? 120 : 0), 'sq');
    const x = down(
      lp(
        make(400, t => a(t) + b(t) + c(t) * 0.6 + up(t) * 0.35),
        2300
      )
    );
    return lev(sat(x, 2.5), [
      [0, 100],
      [140, 31],
      [165, 0],
      [200, 100],
      [330, 63],
      [365, 31],
      [385, 15]
    ]);
  }
};
// ---- new in the big version
const more = {
  // machine gun: shorter, harder and with some metal in it
  mgun() {
    const th = osc(t => 70 + 260 * Math.exp(-t / 0.012), 'sin'),
      ring = osc(t => 620 + 900 * Math.exp(-t / 0.01), 'sq'),
      n = lp(noise(100), t => 900 + 1500 * Math.exp(-t / 0.02));
    return lev(
      sat(
        down(
          mix(
            gain(n, 1.9),
            make(100, t => th(t) * 1.3 * Math.exp(-t / 0.04) + ring(t) * 0.55 * Math.exp(-t / 0.03))
          )
        ),
        2
      ),
      [
        [0, 127],
        [24, 63],
        [46, 31],
        [66, 15],
        [84, 7]
      ]
    );
  },
  // plasma: falls from high up, two voices that beat against each other
  plas() {
    const v = osc(t => 31, 'sin'),
      a = osc(t => 170 + 1900 * Math.exp(-t / 0.07) + (20 + 140 * Math.exp(-t / 0.1)) * v(t), 'saw'),
      b = osc(t => 85 + 960 * Math.exp(-t / 0.07), 'sq');
    return lev(sat(down(make(300, t => a(t) + b(t) * 0.8 + S.rnd() * 0.12)), 2), [
      [0, 63],
      [12, 127],
      [95, 63],
      [165, 31],
      [225, 15],
      [270, 7]
    ]);
  },
  // the ball bursts
  blast() {
    const o = osc(t => 38 + 120 * Math.exp(-t / 0.06), 'sin'),
      n = lp(noise(300), t => 260 + 2100 * Math.exp(-t / 0.07)),
      c = osc(t => 300 * Math.exp(-t / 0.05) + 44, 'saw');
    return lev(
      sat(
        down(
          mix(
            gain(n, 2.6),
            make(300, t => o(t) * 1.5 * Math.exp(-t / 0.16) + c(t) * 0.4 * Math.exp(-t / 0.08))
          )
        ),
        2.4
      ),
      [
        [0, 127],
        [120, 100],
        [165, 63],
        [210, 31],
        [255, 15],
        [284, 7]
      ]
    );
  },
  // a door: the motor, a hiss, then it stops with a clank
  door() {
    const m = osc(t => 62 + 60 * Math.min(1, t / 0.2), 'saw'),
      g = osc(t => 41, 'sq'),
      h = bp(noise(300), 900, 2100),
      k = osc(t => 240 + 500 * Math.exp(-(t - 0.24) / 0.01), 'sq');
    return lev(
      sat(
        down(
          make(300, (t, i) =>
            t < 0.24
              ? (m(t) * 1.1 + h[i] * 0.9) * (g(t) > 0 ? 1 : 0.55)
              : k(t) * Math.exp(-(t - 0.24) / 0.018) + h[i] * 2 * Math.exp(-(t - 0.24) / 0.008)
          )
        ),
        2
      ),
      [
        [0, 31],
        [30, 63],
        [195, 31],
        [238, 127],
        [256, 63],
        [272, 31],
        [286, 7]
      ]
    );
  },
  // the elevator starts: a jolt, then the motor speeds up
  lift() {
    const j = osc(t => 45 + 120 * Math.exp(-t / 0.02), 'sin'),
      f = t => (t < 0.06 ? 55 : 55 + 75 * Math.min(1, (t - 0.06) / 0.25)),
      a = osc(f, 'saw'),
      b = osc(t => f(t) * 1.51, 'saw', 0.3),
      c = osc(t => f(t) * 3.02, 'sq', 0.2);
    return lev(
      sat(
        down(
          lp(
            make(300, t => j(t) * 2.4 * Math.exp(-t / 0.035) + a(t) * 0.8 + b(t) * 0.6 + c(t) * 0.25),
            1500
          )
        ),
        2
      ),
      [
        [0, 127],
        [50, 63],
        [180, 31],
        [250, 15],
        [285, 7]
      ]
    );
  },
  // it is there: a bell
  ding() {
    const a = osc(1046.5, 'sin'),
      b = osc(1568, 'sin', 0.2),
      c = osc(2093, 'sin', 0.4),
      d = osc(523.25, 'sin', 0.1);
    return lev(sat(down(make(200, t => a(t) + b(t) * 0.6 * Math.exp(-t / 0.12) + c(t) * 0.5 * Math.exp(-t / 0.05) + d(t) * 0.35)), 1.1), [
      [0, 127],
      [45, 63],
      [100, 31],
      [145, 15],
      [180, 7]
    ]);
  },
  // his fist in the air
  swing() {
    const n = bp(noise(100), 380, 1500),
      m = lp(noise(100), t => 500 + 2600 * Math.sin(Math.PI * Math.min(1, t / 0.085)));
    return lev(sat(down(make(100, (t, i) => n[i] * 0.9 + m[i] * 1.2)), 1.5), [
      [0, 7],
      [10, 15],
      [24, 31],
      [40, 63],
      [60, 31],
      [76, 15],
      [90, 7]
    ]);
  },
  // a ball of fire
  fire() {
    const n = lp(noise(300), t => 350 + 2000 * Math.sin(Math.PI * Math.min(1, t / 0.26))),
      o = osc(t => 70 + 260 * Math.exp(-t / 0.05), 'saw'),
      r = osc(t => 23, 'tri');
    return lev(sat(down(make(300, (t, i) => n[i] * 2.4 * (1 + 0.35 * r(t)) + o(t) * 0.9 * Math.exp(-t / 0.12))), 2.2), [
      [0, 63],
      [18, 127],
      [110, 100],
      [160, 63],
      [205, 31],
      [250, 15],
      [282, 7]
    ]);
  },
  // the queen has seen him
  roar() {
    const g = osc(t => 27 + 9 * t, 'sq'),
      v = voice(t => 78 + 95 * Math.sin(Math.PI * Math.min(1, t / 0.46)) + 8 * Math.sin(t * 70), 500, 430, 980),
      n = bp(noise(500), 250, 1500);
    return lev(sat(down(make(500, (t, i) => (v[i] * 1.5 + n[i] * 0.7) * (g(t) > 0 ? 1 : 0.45))), 2.4), [
      [0, 63],
      [40, 127],
      [330, 100],
      [390, 63],
      [430, 31],
      [462, 15],
      [485, 7]
    ]);
  },
  // and this is her end
  fall() {
    const w = osc(t => 17 + 30 * t, 'sin'),
      s = osc(t => 120 + 1500 * Math.exp(-t / 0.16) + (40 + 260 * Math.exp(-t / 0.2)) * w(t), 'saw'),
      q = osc(t => 60 + 750 * Math.exp(-t / 0.16), 'sq'),
      n = lp(noise(600), t => 500 + 1700 * Math.exp(-t / 0.3)),
      am = osc(t => 33 - 20 * t, 'sq'),
      b = osc(t => 40 + 110 * Math.exp(-Math.max(0, t - 0.4) / 0.03), 'sin');
    return lev(
      sat(
        down(
          make(600, (t, i) =>
            t < 0.4
              ? (s(t) + q(t) * 0.7 + n[i] * 1.2) * (am(t) > 0 ? 1 : 0.4)
              : b(t) * 2 * Math.exp(-(t - 0.4) / 0.09) + n[i] * 3 * Math.exp(-(t - 0.4) / 0.05)
          )
        ),
        2.2
      ),
      [
        [0, 127],
        [250, 100],
        [330, 63],
        [400, 127],
        [455, 63],
        [510, 31],
        [560, 15],
        [588, 7]
      ]
    );
  }
};
Object.assign(FX, more);
const LEN = {
  shot: 2,
  hit: 2,
  kill: 4,
  empty: 1,
  bite: 2,
  spit: 2,
  hurt: 2,
  death: 5,
  pick: 2,
  wave: 4,
  mgun: 1,
  plas: 3,
  blast: 3,
  door: 3,
  lift: 3,
  ding: 2,
  swing: 1,
  fire: 3,
  roar: 5,
  fall: 6
};
const out = {};
for (const k in FX) {
  S.srand(4242);
  const x = FX[k](),
    n = LEN[k] * 480,
    y = new Float64Array(n);
  for (let i = 0; i < Math.min(n, x.length); i++) y[i] = x[i];
  const q = S.quant(y, 1, 0.3);
  q.snr = S.quant.snr;
  for (let i = n - 6; i < n; i++) q[i] = 0;
  out[k] = q;
}
module.exports = { FX: out, LEN };
if (require.main === module) {
  const { wav } = require('./wav.js');
  const v = [];
  for (const k in out) {
    const w = [...out[k]].map(q => S.CODE[q]);
    console.log(
      k.padEnd(6),
      ((w.length / 4.8) | 0) + ' ms',
      'peak',
      Math.max(...w.map(Math.abs)),
      'rms',
      Math.sqrt(w.reduce((a, b) => a + b * b, 0) / w.length).toFixed(0),
      'snr',
      out[k].snr.toFixed(1)
    );
    v.push(...w, ...Array(480).fill(0));
  }
  wav((process.argv[2] || '.') + '/effects.wav', v);
}
