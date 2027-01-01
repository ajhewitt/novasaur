// pack(program) -> bytes that UNPACK turns into the program again, from the first byte to the last (made for the DMA instruction).
//   0            end
//   1-3F         that many bytes follow
//   40-7F, d     length - 2, distance - 1 in two bytes: copy from what is already there
//   80-FF, d     length - 2, distance - 1 in one byte
const LIT = 63,
  FARN = 65,
  NEARN = 129,
  TIME = 0.7; // a token more costs about as much time as half a byte more in the file
function pack(prog) {
  const b = Buffer.from(prog),
    N = b.length,
    H = new Map(),
    INF = 1e12;
  const cost = new Float64Array(N + 1).fill(INF),
    end = new Float64Array(N + 1).fill(INF),
    run = new Int32Array(N + 1),
    fe = new Array(N + 1);
  end[0] = 0;
  const last2 = new Map();
  for (let i = 0; i <= N; i++) {
    let bv = end[i],
      bs = i;
    for (let s = i - 1; s >= 0 && s > i - 4000; s--) {
      if (end[s] === INF) continue;
      const n = i - s,
        v = end[s] + n + Math.ceil(n / LIT) + TIME * 0.6;
      if (v < bv) {
        bv = v;
        bs = s;
      }
    }
    cost[i] = bv;
    run[i] = bs;
    if (i === N) break;
    const rel = (n, d) => {
      const c = bv + (d <= 256 ? 2 : 3) + TIME;
      if (c < end[i + n]) {
        end[i + n] = c;
        fe[i + n] = [n, d];
      }
    };
    if (i + 1 < N) {
      const k = b[i] | (b[i + 1] << 8),
        L = last2.get(k) || [];
      for (let j = L.length - 1; j >= 0; j--) {
        const d = i - L[j];
        if (d > 256) break;
        rel(2, d);
        break;
      }
      L.push(i);
      last2.set(k, L);
    }
    if (i + 2 < N) {
      const k = b[i] | (b[i + 1] << 8) | (b[i + 2] << 16),
        L = H.get(k) || [];
      let best = 2;
      for (let j = L.length - 1; j >= 0; j--) {
        const p = L[j],
          d = i - p;
        const max = d <= 256 ? NEARN : FARN;
        let n = 3;
        while (n < max && i + n < N && b[p + n] === b[i + n]) n++;
        if (n > best) {
          for (let q = best + 1; q <= n; q++) rel(q, d);
          best = n;
        }
        if (best >= NEARN) break;
      }
      L.push(i);
      H.set(k, L);
    }
  }
  const seq = [];
  let i = N;
  while (i > 0) {
    const s = run[i];
    if (s < i) {
      for (let e = i; e > s;) {
        const n = (e - s) % LIT || LIT;
        seq.push([e - n, e]);
        e -= n;
      }
      i = s;
      if (!i) break;
    }
    const f = fe[i];
    seq.push([-1, ...f]);
    i -= f[0];
  }
  seq.reverse();
  const o = [];
  let lits = 0,
    matches = 0;
  for (const q of seq) {
    if (q[0] < 0) {
      const [, n, d] = q;
      matches++;
      if (d <= 256) o.push(128 | (n - 2), d - 1);
      else o.push(64 | (n - 2), (d - 1) & 255, (d - 1) >> 8);
    } else {
      lits += q[1] - q[0];
      o.push(q[1] - q[0], ...b.subarray(q[0], q[1]));
    }
  }
  o.push(0);
  return { data: Buffer.from(o), lits, matches, runs: seq.length - matches };
}
function unpack(data, len) {
  const o = [];
  let r = 0;
  const get = () => data[r++];
  for (;;) {
    const t = get();
    if (!t) break;
    if (t < 64) {
      for (let i = 0; i < t; i++) o.push(get());
    } else {
      const n = (t & (t > 127 ? 127 : 63)) + 2;
      let d = get();
      if (t < 128) d |= get() << 8;
      for (let i = 0; i < n; i++) o.push(o[o.length - 1 - d]);
    }
  }
  return Buffer.from(o);
}
module.exports = { pack, unpack };
