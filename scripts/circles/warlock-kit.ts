// Shared tools of the two warlock circles: noise, smoke (sheets carried by a curling flow), a frayed pen and the thorn script.
import {
  clamp,
  curve,
  D,
  finish,
  type Layer,
  len,
  type P,
  Plane,
  pol,
  ss,
  stepped,
} from "./light.ts";

// gradient noise, about -1..1
const perm = new Uint16Array(65536);
{
  let s = 9176;
  for (let i = 0; i < 65536; i++) {
    s = (s * 1103515245 + 12345) & 0x7fffffff;
    perm[i] = (s >> 8) & 0xffff;
  }
}
const G = Array.from({ length: 64 }, (_, i) => [
  Math.cos((i / 32) * Math.PI),
  Math.sin((i / 32) * Math.PI),
]);
export function noise(x: number, y: number, z = 0) {
  const X = Math.floor(x),
    Y = Math.floor(y),
    u = x - X,
    v = y - Y,
    f = (t: number) => t * t * t * (t * (t * 6 - 15) + 10);
  const g = (i: number, j: number) => {
    const h = perm[(perm[(X + i + z * 7919) & 65535] + (Y + j) * 131) & 65535] & 63;
    return G[h][0] * (u - i) + G[h][1] * (v - j);
  };
  const a = f(u),
    b = f(v);
  return (
    1.5 * ((g(0, 0) * (1 - a) + g(1, 0) * a) * (1 - b) + (g(0, 1) * (1 - a) + g(1, 1) * a) * b)
  );
}
export const fbm = (x: number, y: number, z = 0, o = 4) => {
  let s = 0,
    a = 0.55;
  for (let i = 0; i < o; i++, a *= 0.5, x = x * 2.03 + 11.3, y = y * 2.03 - 5.1)
    s += a * noise(x, y, z + i);
  return s;
};
/** Noise along a line, 0..1. */
export const along = (u: number, freq: number, z: number) =>
  clamp(0.5 + 0.75 * fbm(u * freq, z * 3.7, z, 3));

export class Canvas {
  p: Plane;
  k: number;
  constructor(
    public n: number,
    public half: number,
    public ss: number,
  ) {
    this.p = new Plane(n * ss);
    this.k = this.p.n / 2 / half;
  }
  X = (a: P): P => [this.p.n / 2 + a[0] * this.k, this.p.n / 2 - a[1] * this.k];
  /** Widths in thousandths of R. */
  line(
    pts: P[],
    w: (i: number, u: number) => number,
    a: (i: number, u: number) => number = () => 1,
  ) {
    const n = pts.length - 1;
    let A = this.X(pts[0]),
      wa = w(0, 0) * 0.001 * this.k,
      aa = a(0, 0);
    for (let i = 1; i <= n; i++) {
      const B = this.X(pts[i]),
        wb = w(i, i / n) * 0.001 * this.k,
        ab = a(i, i / n);
      if (aa > 0.01 || ab > 0.01) this.p.seg(A[0], A[1], B[0], B[1], wa, wb, aa, ab);
      A = B;
      wa = wb;
      aa = ab;
    }
  }
  poly(pts: P[], a = 1) {
    this.p.poly(pts.map(this.X), a);
  }
  done(soft = 0.5) {
    return this.p
      .down(this.ss)
      .blur(soft)
      .map((v) => Math.min(1, v * 1.15));
  }
}
/** Local frame at (r, deg): x along the ring, y outward. */
export const frame = (r: number, deg: number, k: number) => {
  const c = pol(r, deg),
    s = Math.sin(deg * D),
    o = Math.cos(deg * D);
  return (x: number, y: number): P => [c[0] + k * (x * o + y * s), c[1] + k * (-x * s + y * o)];
};
export const smooth = (c: P[], n = 20) => {
  for (let k = 0; k < n; k++)
    c = c.map((p, i) =>
      i && i < c.length - 1
        ? [(c[i - 1][0] + 2 * p[0] + c[i + 1][0]) / 4, (c[i - 1][1] + 2 * p[1] + c[i + 1][1]) / 4]
        : p,
    );
  return c;
};

/** The pentagram: five bowed sides, one unbroken line, straight and thorn-sharp at the tips and pushed outward in the
 *  middle, so that the five crossings clear the portrait. u of the crossing where a side dives under is `under`. */
export function pentagram(tip: number, cross: number, sharp: number, off = 0, N = 900) {
  const need = cross * Math.cos(36 * D) - tip * Math.cos(72 * D);
  const sides: { q: P[]; n: P[]; over: number; under: number; k: number }[] = [];
  for (let i = 0; i < 5; i++) {
    const a0 = i * 144,
      a = pol(tip, a0),
      b = pol(tip, a0 + 144),
      m = pol(1, a0 + 72);
    const q = Array.from({ length: N + 1 }, (_, j) => {
      const u = j / N,
        h = (need * 1.06 + off) * (4 * u * (1 - u)) ** sharp;
      return [a[0] + (b[0] - a[0]) * u + m[0] * h, a[1] + (b[1] - a[1]) * u + m[1] * h] as P;
    });
    const n = q.map((_, j) => {
      const A = q[Math.max(0, j - 1)],
        B = q[Math.min(N, j + 1)],
        l = Math.hypot(B[0] - A[0], B[1] - A[1]);
      return [-(B[1] - A[1]) / l, (B[0] - A[0]) / l] as P;
    }); // points outward
    const find = (deg: number) => {
      let best = 0,
        d = 9;
      const t = pol(1, deg);
      q.forEach((p, j) => {
        const e = Math.hypot(p[0] / len(p) - t[0], p[1] / len(p) - t[1]);
        if (e < d) {
          d = e;
          best = j;
        }
      });
      return best;
    };
    sides.push({ q, n, over: find(a0 + 36), under: find(a0 + 108), k: i });
  }
  return sides;
}
export const shift = (q: P[], n: P[], f: (i: number) => number) =>
  q.map((p, i) => {
    const d = f(i);
    return [p[0] + n[i][0] * d, p[1] + n[i][1] * d] as P;
  });

/** Smoke. Every point of a line is carried off by a curling flow; the sheets it leaves fold over themselves, and the folds
 *  are the bright wisps. gate(i) 0..1: how much pours from point i. */
export class Smoke {
  p: Plane;
  k: number;
  vx: Float32Array;
  vy: Float32Array;
  M = 512;
  constructor(
    public n: number,
    public half: number,
    seed: number,
    freq: number,
    public drift: (x: number, y: number) => P,
    curl = 1,
  ) {
    this.p = new Plane(n);
    this.k = n / 2 / half;
    const M = this.M;
    this.vx = new Float32Array(M * M);
    this.vy = new Float32Array(M * M);
    const psi = new Float32Array((M + 1) * (M + 1)),
      c = (2 * half) / M;
    for (let y = 0; y <= M; y++)
      for (let x = 0; x <= M; x++) {
        const X = -half + x * c,
          Y = half - y * c;
        psi[y * (M + 1) + x] =
          (noise(X * freq, Y * freq, seed) +
            0.3 * noise(X * freq * 2.1 + 7, Y * freq * 2.1, seed + 1)) /
          freq;
      }
    for (let y = 0; y < M; y++)
      for (let x = 0; x < M; x++) {
        const i = y * (M + 1) + x,
          d = drift(-half + x * c, half - y * c);
        this.vx[y * M + x] = (curl * (psi[i] - psi[i + M + 1])) / c + d[0];
        this.vy[y * M + x] = (-curl * (psi[i + 1] - psi[i])) / c + d[1];
      }
  }
  flow(a: P): P {
    const M = this.M,
      x = ((a[0] + this.half) / 2 / this.half) * M - 0.5,
      y = ((this.half - a[1]) / 2 / this.half) * M - 0.5,
      X = clamp(Math.floor(x), 0, M - 2),
      Y = clamp(Math.floor(y), 0, M - 2),
      u = clamp(x - X),
      v = clamp(y - Y),
      i = Y * M + X,
      g = (d: Float32Array) =>
        (d[i] * (1 - u) + d[i + 1] * u) * (1 - v) + (d[i + M] * (1 - u) + d[i + M + 1] * u) * v;
    return [g(this.vx), g(this.vy)];
  }
  put(x: number, y: number, w: number) {
    const n = this.n;
    x = x * this.k + n / 2 - 0.5;
    y = n / 2 - y * this.k - 0.5;
    const X = Math.floor(x),
      Y = Math.floor(y);
    if (X < 0 || Y < 0 || X >= n - 1 || Y >= n - 1) return;
    const u = x - X,
      v = y - Y,
      i = Y * n + X,
      d = this.p.d;
    d[i] += w * (1 - u) * (1 - v);
    d[i + 1] += w * u * (1 - v);
    d[i + n] += w * (1 - u) * v;
    d[i + n + 1] += w * u * v;
  }
  pour(
    pts: P[],
    gate: (i: number) => number,
    o: { life: number; dt?: number; fade?: number; w?: number; fine?: number },
  ) {
    const dt = o.dt ?? 0.009,
      step = 0.7 / this.k;
    let rnd = 12345;
    const next = () => {
      rnd = (rnd * 16807) % 2147483647;
      return rnd / 2147483647;
    };
    const fine: [P, number][] = [];
    for (let i = 0; i < pts.length - 1; i++) {
      const a = pts[i],
        b = pts[i + 1],
        l = Math.hypot(b[0] - a[0], b[1] - a[1]),
        m = Math.max(1, Math.ceil(l / step));
      for (let j = 0; j < m; j++)
        fine.push([[a[0] + ((b[0] - a[0]) * j) / m, a[1] + ((b[1] - a[1]) * j) / m], i + j / m]);
    }
    for (const [p0, i] of fine) {
      const g = gate(Math.floor(i));
      if (g < 0.02) continue;
      let [x, y] = p0;
      const T = o.life * (0.25 + 0.75 * g),
        n = Math.ceil(T / dt);
      {
        const v = this.flow([x, y]),
          j = next() * dt;
        x += v[0] * j;
        y += v[1] * j;
      } // a random start inside the step, or the steps show as a mesh
      for (let s = 0; s < n; s++) {
        const v = this.flow([x, y]);
        x += v[0] * dt;
        y += v[1] * dt;
        const l = Math.hypot(v[0], v[1]) * dt * this.k;
        this.put(x, y, (o.w ?? 1) * g * (1 - s / n) ** (o.fade ?? 1.4) * Math.min(1.5, l));
      }
    }
  }
  done(gain: number, down: number, soft = 0, gamma = 1) {
    let p = this.p;
    if (soft) p = p.blur(soft);
    return p.map((v) => (1 - Math.exp(-gain * v)) ** gamma).down(down);
  }
}
export const edge = (p: Plane, from = 0.93) =>
  p.map(
    (v, x, y) =>
      v * (1 - ss(from, 0.995, Math.hypot(x + 0.5 - p.n / 2, y + 0.5 - p.n / 2) / (p.n / 2))),
  );
export const clearInside = (p: Plane, half: number, a: number, b: number) =>
  p.map(
    (v, x, y) =>
      v * ss(a, b, (Math.hypot(x + 0.5 - p.n / 2, y + 0.5 - p.n / 2) / (p.n / 2)) * half),
  );
export const most = (...p: Plane[]) =>
  p[0].map((_, x, y) => Math.max(...p.map((q) => q.d[y * q.n + x])));
export const sum = (...p: [Plane, number][]) =>
  p[0][0].map((_, x, y) => clamp(p.reduce((s, [q, k]) => s + k * q.d[y * q.n + x], 0)));
/** The mask that turns the other way: slow clumps, never quite empty, so lines thin but do not vanish. */
export function veil(n: number, freq: number, low: number, seed: number) {
  return new Plane(n).map((_, x, y) => {
    const X = (x + 0.5) / n - 0.5,
      Y = (y + 0.5) / n - 0.5,
      wx = 0.35 * fbm(X * freq + 3, Y * freq, seed + 20, 2),
      wy = 0.35 * fbm(X * freq, Y * freq + 8, seed + 30, 2),
      f = fbm(X * freq + wx, Y * freq + wy, seed, 3);
    return (low + (1 - low) * ss(-0.28, 0.3, f)) * (1 - ss(0.44, 0.485, Math.hypot(X, Y)));
  });
}
export const wedge = (n: number, half = 40) =>
  new Plane(n).map((_, x, y) => {
    const X = x + 0.5 - n / 2,
      Y = n / 2 - y - 0.5,
      a = Math.abs(Math.atan2(X, Y)) / D,
      r = Math.hypot(X, Y) / (n / 2);
    return (a < half ? Math.cos((a / half) * 90 * D) ** 2 : 0) * (1 - ss(0.93, 0.99, r));
  });
/** A soul-fire ember: a small flame that leans and curls as it rises, on a round light. */
export function ember(n: number) {
  return new Plane(n).map((_, x, y) => {
    let v = 0;
    for (let q = 0; q < 9; q++) {
      const X = ((x + ((q % 3) + 0.5) / 3) / n) * 2 - 1,
        Y = 1 - ((y + (((q / 3) | 0) + 0.5) / 3) / n) * 2;
      const t = (Y + 0.34) / 1.16,
        c = 0.13 * Math.sin(t * 4.6) * t,
        w = t < 0 ? 0 : 0.155 * Math.sqrt(clamp(t * 5)) * (1 - clamp(t)) ** 1.25;
      const body =
        Math.exp(-(((X - c) / (w + 0.012)) ** 2) * 1.6) * (t > 0 && t < 1 ? 1 : 0) * (1 - t * 0.45);
      const r = Math.hypot(X, Y + 0.2);
      v += Math.min(
        1,
        body +
          1.05 * Math.exp(-((r / 0.13) ** 2)) +
          0.34 * Math.exp(-((r / 0.34) ** 2)) +
          0.55 * Math.exp(-((Math.hypot(X - 0.3, Y - 0.3) / 0.045) ** 2)) +
          0.4 * Math.exp(-((Math.hypot(X + 0.24, Y - 0.52) / 0.035) ** 2)),
      );
    }
    return (v / 9) * (1 - ss(0.84, 0.98, Math.hypot(x + 0.5 - n / 2, y + 0.5 - n / 2) / (n / 2)));
  });
}

// ---- The thorn script: our own invented hand. Claws, barbs and curling lashes; it hangs from the ring like roots.
type K = ["b" | "c" | "t" | "h" | "d", ...P[]];
const L: Record<string, { w: number; s: K[] }> = {
  root: {
    w: 0.92,
    s: [
      ["c", [0.1, 1.36], [0.2, 0.5], [-0.16, -0.7]],
      ["t", [0.17, 0.56], [0.5, 0.12], [0.86, 0.36], [0.76, 0.84], [0.5, 0.74], [0.58, 0.5]],
    ],
  },
  rift: {
    w: 0.9,
    s: [
      ["c", [-0.04, 1.0], [0.3, 0.74], [0.44, 0.2], [0.96, -0.5]],
      ["c", [0.94, 1.5], [0.72, 0.86], [0.5, 0.62]],
      ["h", [0.4, 0.3], [0.2, 0.1], [-0.02, 0.22]],
    ],
  },
  pyre: {
    w: 0.8,
    s: [
      ["c", [0.3, -0.7], [0.16, 0.2], [-0.12, 0.96]],
      ["c", [0.3, -0.7], [0.52, 0.5], [0.3, 1.6]],
      ["c", [0.42, 0.2], [0.6, 0.4], [0.92, 0.5]],
    ],
  },
  reaper: {
    w: 1.0,
    s: [
      ["c", [-0.1, 0.84], [0.42, 1.36], [0.92, 0.92], [0.76, 0.16], [-0.1, -0.56]],
      ["h", [0.42, 1.22], [0.26, 0.74], [0.46, 0.36]],
      ["d", [0.46, 0.3]],
    ],
  },
  coil: {
    w: 0.94,
    s: [
      [
        "t",
        [1.3, 1.66],
        [0.5, 1.26],
        [0.06, 0.62],
        [0.26, 0.06],
        [0.74, 0.16],
        [0.72, 0.62],
        [0.4, 0.62],
        [0.42, 0.38],
      ],
    ],
  },
  crack: {
    w: 0.66,
    s: [
      ["c", [0.12, 1.5], [0.3, 1.06], [0.58, 0.76]],
      ["b", [0.6, 0.82], [0.3, 0.62], [0.04, 0.54]],
      ["c", [0.02, 0.58], [0.24, 0.1], [0.42, -0.78]],
    ],
  },
  twin: {
    w: 0.94,
    s: [
      ["c", [0.04, 1.14], [0.22, 0.4], [0.06, -0.5]],
      ["t", [0.46, 1.4], [0.66, 0.5], [0.94, -0.1], [0.66, -0.62], [0.08, -0.62], [-0.3, -0.36]],
      ["h", [0.17, 0.5], [0.4, 0.7], [0.6, 0.66]],
    ],
  },
  horns: {
    w: 0.96,
    s: [
      ["c", [0.4, -0.56], [0.02, 0.1], [-0.04, 1.06]],
      ["c", [0.22, 0.0], [0.86, 0.34], [0.78, 1.56]],
      ["d", [0.4, 0.7]],
    ],
  },
  briar: {
    w: 0.74,
    s: [
      ["b", [0.34, 1.66], [0.2, 0.5], [0.42, -0.86]],
      ["c", [0.24, 0.9], [0.46, 0.96], [0.76, 1.26]],
      ["c", [0.23, 0.5], [0.04, 0.54], [-0.2, 0.82]],
      ["c", [0.28, 0.1], [0.48, 0.1], [0.78, 0.36]],
    ],
  },
  serpent: {
    w: 0.96,
    s: [
      [
        "t",
        [-0.3, 1.3],
        [0.2, 1.36],
        [0.62, 1.0],
        [0.32, 0.56],
        [0.18, 0.16],
        [0.6, -0.1],
        [0.92, 0.24],
        [0.68, 0.42],
      ],
      ["d", [0.0, 0.5]],
    ],
  },
};
export const WORDS = [
  "root rift pyre",
  "coil briar reaper horns",
  "crack serpent twin",
  "horns root coil briar",
  "pyre reaper crack",
  "serpent rift horns root",
  "twin briar coil",
  "reaper pyre serpent crack",
  "rift horns twin",
  "briar root reaper coil",
];
export const SOME = [
  "root rift pyre",
  "coil briar horns",
  "crack serpent twin",
  "horns root coil",
  "pyre reaper crack",
  "serpent briar root",
  "twin coil pyre",
  "reaper horns serpent",
];
export const FEW = [
  "root coil",
  "briar horns",
  "reaper pyre",
  "serpent crack",
  "twin horns",
  "pyre coil",
  "rift briar",
  "root serpent",
];
export function write(
  words: string[],
  r0: number,
  total: number,
  start: number,
  thick: number,
  thin: number,
  gap: number,
  lashes = false,
) {
  const seps: number[] = [];
  let x = 0;
  const raw: { q: P[]; w: number[] }[] = [],
    slant = 0.16;
  const add = (kind: string, pts: P[], ox: number, m = 1) => {
    if (kind === "d") {
      const [px, py] = pts[0];
      raw.push({
        q: [
          [ox + px, py + 0.15],
          [ox + px + 0.015, py],
          [ox + px, py - 0.15],
        ],
        w: [thin * 0.5, thick * 1.05, thin * 0.5],
      });
      return;
    }
    const c = pts.length < 3 ? pts : smooth(curve(pts, 16), 14),
      n = c.length - 1;
    raw.push({
      q: c.map(([a, b]) => [ox + a + slant * (b - 0.4), b] as P),
      w: c.map((_, i) => {
        const u = i / n;
        return (
          (thin +
            (thick - thin) *
              (kind === "b"
                ? Math.sin(Math.PI * u) ** 0.9
                : kind === "c"
                  ? Math.min(1, u / 0.14) ** 0.8 * (1 - u) ** 0.8 * 1.15
                  : kind === "t"
                    ? Math.min(1, u / 0.2) * (1 - u) ** 0.7 * (0.7 + 0.3 * Math.sin(u * 9))
                    : 0)) *
          m
        );
      }),
    });
  };
  words.forEach((word, k) => {
    const x0 = x;
    for (const t of word.split(" ")) {
      for (const [kind, ...pts] of L[t].s as [string, ...P[]][]) add(kind, pts, x);
      x += L[t].w;
    }
    if (lashes) {
      const w = x - x0; // a long lash that starts under the word or over it and lets go in a curl
      if (k % 3 === 0)
        add(
          "t",
          [
            [-0.2, 0.1],
            [-0.5, 0.7],
            [-0.1, 1.5],
            [w * 0.4, 1.72],
            [w * 0.8, 1.62],
            [w + 0.3, 1.3],
            [w + 0.34, 0.96],
            [w + 0.1, 1.02],
          ],
          x0,
          0.8,
        );
      if (k % 3 === 1)
        add(
          "t",
          [
            [w + 0.1, 0.9],
            [w + 0.34, 0.3],
            [w - 0.1, -0.5],
            [w * 0.6, -0.76],
            [w * 0.2, -0.62],
            [-0.2, -0.3],
            [-0.12, -0.02],
            [0.06, -0.12],
          ],
          x0,
          0.8,
        );
      if (k % 3 === 2) {
        add(
          "t",
          [
            [-0.1, 0.4],
            [-0.42, 0.5],
            [-0.5, 1.0],
            [-0.2, 1.2],
            [-0.08, 0.94],
          ],
          x0,
          0.8,
        );
        add(
          "t",
          [
            [w - 0.05, 0.3],
            [w + 0.3, 0.1],
            [w + 0.3, -0.4],
            [w - 0.3, -0.7],
            [w - 1.2, -0.72],
          ],
          x0,
          0.8,
        );
      }
    }
    seps.push(x + gap / 2);
    x += gap;
  });
  const k = (r0 * total * D) / x,
    at = (p: P) => pol(r0 + p[1] * k, start + (p[0] * k) / r0 / D);
  return {
    strokes: raw.map((s) => ({
      q: s.q.map(at),
      w: s.w.map((v) => v * k * 1000),
    })),
    seps: seps.map((v) => start + (v * k) / r0 / D),
    k,
  };
}

/** Silk: many hairs along one line whose sway changes slowly from hair to hair, so together they are a folded veil of
 *  smoke, drawn tight at some places and blown wide at others. */
export function silk(
  m: Smoke,
  q: P[],
  n: P[],
  o: {
    hairs: number;
    wide: (i: number) => number;
    freq: number;
    z: number;
    a: (i: number) => number;
    turn?: number;
  },
) {
  const N = q.length - 1,
    sway = Math.ceil(N / 6),
    step = 0.8 / m.k;
  for (let h = 0; h < o.hairs; h++) {
    const c = h / (o.hairs - 1) - 0.5,
      key = Array.from({ length: sway + 2 }, (_, j) => {
        const u = (j * 6) / N;
        return (
          noise(u * o.freq + c * (o.turn ?? 1.3), o.z + c * 0.9, 80) * 1.25 +
          0.5 * noise(u * o.freq * 2.6 + c * 2, o.z + 9 + c * 1.4, 81) +
          c * 0.5
        );
      });
    const at = (i: number) => {
      const j = Math.floor(i / 6),
        t = i / 6 - j;
      return (key[j] * (1 - t) + key[j + 1] * t) * o.wide(Math.round(i));
    };
    let A: P | undefined;
    for (let i = 0; i <= N; i++) {
      const d = at(i),
        B: P = [q[i][0] + n[i][0] * d, q[i][1] + n[i][1] * d];
      if (A) {
        const l = Math.hypot(B[0] - A[0], B[1] - A[1]),
          s = Math.max(1, Math.ceil(l / step)),
          a = (o.a(i) * l * m.k) / s;
        if (a > 0.001)
          for (let j = 0; j < s; j++)
            m.put(A[0] + ((B[0] - A[0]) * j) / s, A[1] + ((B[1] - A[1]) * j) / s, a);
      }
      A = B;
    }
  }
}
export const normals = (q: P[]) =>
  q.map((_, j) => {
    const A = q[Math.max(0, j - 1)],
      B = q[Math.min(q.length - 1, j + 1)],
      l = Math.hypot(B[0] - A[0], B[1] - A[1]) || 1;
    return [-(B[1] - A[1]) / l, (B[0] - A[0]) / l] as P;
  });

/** The five signs that stand on the tips, inside whatever horns the design gives them. F: x along the ring, y outward. */
export function heart(c: Canvas, F: (x: number, y: number) => P, i: number, k = 1) {
  const st = (q: P[], m: number, claw = true) =>
    c.line(
      smooth(curve(q, 16), 8).map(([x, y]) => F(x, y)),
      (_, u) =>
        (5 +
          m *
            (claw ? Math.min(1, u / 0.1) ** 0.7 * (1 - u) ** 0.7 : Math.sin(Math.PI * u) ** 0.8)) *
        k,
    );
  const gem = (x: number, y: number, w: number, h: number) =>
    c.poly(
      [
        [x, y - h],
        [x + w * k, y],
        [x, y + h],
        [x - w * k, y],
      ].map((p) => F(p[0], p[1])),
    );
  if (i === 0) {
    gem(0, 0.2, 0.024, 0.14);
    gem(0, 0.2, 0.045, 0.022);
  } // a thorn star
  if (i === 1) {
    st(
      [
        [-0.085, 0.17],
        [0, 0.225],
        [0.085, 0.17],
      ],
      13,
      false,
    );
    st(
      [
        [-0.085, 0.17],
        [0, 0.115],
        [0.085, 0.17],
      ],
      13,
      false,
    );
    gem(0, 0.17, 0.012, 0.05);
  } // a slit eye
  if (i === 2)
    st(
      [
        [0.03, 0.36],
        [-0.06, 0.25],
        [-0.04, 0.12],
        [0.055, 0.11],
        [0.055, 0.19],
        [0.005, 0.18],
      ],
      23,
    ); // a coil
  if (i === 3) {
    gem(0, 0.12, 0.021, 0.055);
    gem(-0.05, 0.2, 0.014, 0.038);
    gem(0.05, 0.21, 0.014, 0.038);
    gem(0, 0.3, 0.013, 0.05);
  } // four drops
  if (i === 4) {
    st(
      [
        [0.06, 0.29],
        [-0.05, 0.23],
        [-0.04, 0.1],
        [0.065, 0.1],
      ],
      25,
      false,
    );
    gem(0.03, 0.19, 0.015, 0.034);
  } // a sickle and its drop
}

/** One wisp of smoke that leaves a line at p0: tangent at first, then it sways off, opens from a hair to a soft folded
 *  ribbon and winds up as it fades. */
export function wispPath(
  p0: P,
  h0: number,
  side: number,
  L: number,
  curl: number,
  lean = 0.6,
  M = 150,
) {
  let [x, y] = p0;
  const q: P[] = [[x, y]];
  for (let i = 1; i <= M; i++) {
    const u = i / M,
      h = h0 + side * (lean * ss(0, 0.18, u) - lean * 0.7 * ss(0.2, 0.5, u) + curl * u ** 2.4);
    x += (Math.cos(h) * L) / M;
    y += (Math.sin(h) * L) / M;
    q.push([x, y]);
  }
  return q;
}
export function ribbon(m: Smoke, q: P[], w: number, a: number, ph: number, hairs: number) {
  const n = normals(q),
    N = q.length - 1,
    step = 0.7 / m.k;
  for (let h = 0; h < hairs; h++) {
    const c = h / (hairs - 1) - 0.5,
      streak = 0.25 + 1.5 * ss(-0.25, 0.5, noise(c * 9, ph * 3.3, 83));
    let A: P | undefined;
    for (let i = 0; i <= N; i++) {
      const u = i / N,
        W = w * (0.05 + 1.1 * u ** 1.1) * (0.75 + 0.5 * noise(u * 3, ph * 2, 84)),
        d =
          W *
          (0.8 * c +
            0.3 * Math.sin(6.28 * (c * 0.9 + u * 1.1) + ph) +
            0.12 * Math.sin(6.28 * (c * 2.3 - u * 1.7) + ph * 2)),
        x = q[i][0] + n[i][0] * d,
        y = q[i][1] + n[i][1] * d,
        t0 = 0.11 * u; // it spreads as it goes, and the air pulls it about
      const B: P = [
        x + t0 * noise(x * 3.1, y * 3.1, 85) + t0 * 0.5 * noise(x * 7, y * 7, 86),
        y + t0 * noise(x * 3.1, y * 3.1, 87) + t0 * 0.5 * noise(x * 7, y * 7, 88),
      ];
      if (A) {
        const l = Math.hypot(B[0] - A[0], B[1] - A[1]),
          s = Math.max(1, Math.ceil(l / step)),
          t = (a * streak * ss(0, 0.06, u) * (1 - u) ** 1.15 * l * m.k) / s;
        if (t > 0)
          for (let j = 0; j < s; j++)
            m.put(A[0] + ((B[0] - A[0]) * j) / s, A[1] + ((B[1] - A[1]) * j) / s, t);
      }
      A = B;
    }
  }
}
/** For small portraits: ten lone claws instead of writing, each one or two tapered strokes. */
export function claws(c: Canvas, r: number, start: number, w: number, k: number) {
  const forms: P[][][] = [
    [
      [
        [-0.13, 0.15],
        [0.03, 0.17],
        [0.1, 0.02],
        [0.02, -0.18],
      ],
    ],
    [
      [
        [0.12, 0.17],
        [-0.08, 0.1],
        [-0.1, -0.07],
        [0.05, -0.15],
        [0.12, -0.03],
      ],
    ],
    [
      [
        [-0.1, 0.17],
        [-0.06, 0],
        [-0.12, -0.16],
      ],
      [
        [0.1, 0.19],
        [0.13, 0.02],
        [0.03, -0.17],
      ],
    ],
    [
      [
        [0.14, 0.14],
        [0.0, 0.19],
        [-0.07, 0.05],
        [0.05, -0.04],
        [-0.05, -0.18],
      ],
    ],
    [
      [
        [-0.12, -0.13],
        [0.02, -0.17],
        [0.11, -0.02],
        [0.03, 0.18],
      ],
      [
        [-0.05, 0.05],
        [-0.09, 0.13],
        [-0.06, 0.19],
      ],
    ],
  ];
  for (let i = 0; i < 10; i++) {
    const F = frame(r, start + i * 36, k * (i % 2 ? 0.92 : 1.06));
    for (const s of forms[i % 5])
      c.line(
        smooth(curve(i % 4 > 1 ? s.map(([x, y]) => [-x, y] as P) : s, 16), 8).map((p) =>
          F(p[0], p[1]),
        ),
        (_, u) => 8 + w * Math.min(1, u / 0.3) ** 0.8 * (1 - u) ** 0.8,
      );
  }
}

/** Halves a picture while, drawn px wide, 99 of 100 lit pixels stay within `tol` of 255. It samples more coarsely than shrink.ts,
 *  and the approved sizes and pixels of these two circles come from it. */
function shrink(p: Plane, px: number, tol: number) {
  const n = Math.round(px),
    c = Math.cos(0.3),
    s = Math.sin(0.3),
    draw = (q: Plane) => {
      const o = new Float32Array(n * n);
      for (let y = 0; y < n; y++)
        for (let x = 0; x < n; x++) {
          let v = 0;
          for (let j = 0; j < 4; j++) {
            const X = (x + ((j % 2) + 0.5) / 2) / n - 0.5,
              Y = (y + ((j >> 1) + 0.5) / 2) / n - 0.5;
            v += q.at((X * c + Y * s + 0.5) * q.n, (-X * s + Y * c + 0.5) * q.n);
          }
          o[y * n + x] = (v / 4) * 255;
        }
      return o;
    };
  const ref = draw(p);
  let keep = p;
  while (keep.n > 32) {
    const h = keep.down(2),
      d = draw(h),
      e: number[] = [];
    for (let i = 0; i < d.length; i++) if (ref[i] > 2 || d[i] > 2) e.push(Math.abs(d[i] - ref[i]));
    e.sort((a, b) => a - b);
    if (e[Math.floor(e.length * 0.99)] > tol) break;
    keep = h;
  }
  return keep;
}

/** The finished picture of a drawing that is shown at most px wide. `rough` adds a little noise, which hides the steps of soft smoke. */
export function shipped(
  drawn: Plane,
  px: number,
  tol: number,
  steps: number,
  rough = false,
): Layer {
  let p = shrink(drawn, px, tol);
  let z = 77;
  if (rough)
    p = p.map((v) => {
      if (v < 0.03) return v;
      z = (z * 16807) % 2147483647;
      return v + (z / 2147483647 - 0.5) / steps;
    });
  return finish(p, (v) => (v < 0.022 ? 0 : stepped(v, steps)));
}
