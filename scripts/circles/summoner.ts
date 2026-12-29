// The Summoner mage circle: draws its layers as 8-bit alpha. scripts/circles/build.ts shrinks and writes them.
import type { Layers } from "./build.ts";
import { bytes, curve, type P, Plane } from "./summoner-raster.ts";
import { FINE, FINE2, FINE3, LONG, lay, MID, SHORT } from "./summoner-script.ts";

const HALF = 2.25; // the canvas is 4.5 R wide; R is the portrait's radius
const D = Math.PI / 180;
export type Set = { size: number; ss: number; w: number; small: boolean; mid?: boolean };
const pol = (r: number, deg: number): P => [r * Math.sin(deg * D), r * Math.cos(deg * D)]; // 0 at the top, clockwise

/** A touch of softness, so hairlines do not break into steps when the ring is turned. */
const fine = (p: Plane) => p.blur(p.n > 300 ? 0.56 : 0.48).map((v) => Math.min(1, v * 1.2));

/** A width or a strength: one number, or one for every point along a line (0 to 1). */
type Along = number | ((u: number) => number);

class Pen {
  p: Plane;
  k: number;
  constructor(public s: Set) {
    this.p = new Plane(s.size * s.ss);
    this.k = this.p.n / 2 / HALF;
  }
  X = (a: P): P => [this.p.n / 2 + a[0] * this.k, this.p.n / 2 - a[1] * this.k];
  W = (w: number) => (w * this.k * HALF * 2) / 512; // widths are given in texels of a 512 canvas
  path(pts: P[], w: Along, a: Along = 1, erase = false) {
    const f = (v: Along, u: number) => (typeof v === "number" ? v : v(u)),
      n = pts.length - 1;
    for (let i = 0; i < n; i++) {
      const A = this.X(pts[i]),
        B = this.X(pts[i + 1]);
      this.p.seg(
        A[0],
        A[1],
        B[0],
        B[1],
        this.W(f(w, i / n)) * this.s.w,
        this.W(f(w, (i + 1) / n)) * this.s.w,
        f(a, i / n),
        f(a, (i + 1) / n),
        erase,
      );
    }
  }
  circle(r: number, w: Along, a: Along = 1, c: P = [0, 0]) {
    const n = Math.max(48, Math.round(r * 260));
    this.path(
      Array.from({ length: n + 1 }, (_, i) => {
        const q = pol(r, (i * 360) / n);
        return [q[0] + c[0], q[1] + c[1]] as P;
      }),
      w,
      a,
    );
  }
  arc(r: number, a0: number, a1: number, w: Along, a: Along = 1, bulge = 0) {
    const n = Math.max(12, Math.round(Math.abs(a1 - a0) * r));
    this.path(
      Array.from({ length: n + 1 }, (_, i) =>
        pol(r + bulge * Math.sin((Math.PI * i) / n), a0 + ((a1 - a0) * i) / n),
      ),
      w,
      a,
    );
  }
  dot(c: P, r: number, a = 1) {
    const q = this.X(c),
      w = r * 2 * this.k;
    this.p.seg(q[0], q[1], q[0], q[1], w, w, a, a);
  }
  hole(c: P, r: number) {
    const q = this.X(c),
      w = r * 2 * this.k;
    this.p.seg(q[0], q[1], q[0], q[1], w, w, 1, 1, true);
  }
  /** Shapes in a local frame: x along the ring, y outward, centered at (r, deg). */
  frame(r: number, deg: number, k: number) {
    return (x: number, y: number): P => {
      const c = pol(r, deg),
        s = Math.sin(deg * D),
        o = Math.cos(deg * D);
      return [c[0] + k * (x * o + y * s), c[1] + k * (-x * s + y * o)];
    };
  }
  star(F: (x: number, y: number) => P, long: number, wide: number, a = 1, waist = 0.17) {
    // four thin curved rays
    const pts: P[] = [],
      R = [long, wide, long, wide];
    for (let q = 0; q < 4; q++)
      for (let i = 0; i < 10; i++) {
        const t = i / 10,
          e = 4.2,
          x = Math.cos(t * 90 * D) ** e,
          y = Math.sin(t * 90 * D) ** e;
        const v = [
            [0, 1],
            [1, 0],
            [0, -1],
            [-1, 0],
          ],
          m = v[q],
          n = v[(q + 1) % 4];
        pts.push(
          F(
            m[0] * R[q] * x + n[0] * R[(q + 1) % 4] * y,
            m[1] * R[q] * x + n[1] * R[(q + 1) % 4] * y,
          ),
        );
      }
    this.p.poly(pts.map(this.X), a);
    this.dot(
      F(0, 0),
      waist * long * Math.hypot(...(((a, b) => [a[0] - b[0], a[1] - b[1]])(F(1, 0), F(0, 0)) as P)),
      a,
    );
  }
  moon(F: (x: number, y: number) => P, r: number, cut: number, a = 1) {
    // horns point to +y
    const pts: P[] = [],
      h = Math.acos(cut / (2 * r)); // both circles have radius r
    for (let i = 0; i <= 40; i++) {
      const t = -h + ((2 * Math.PI - 2 * h) * -i) / 40;
      pts.push([r * Math.sin(-t), r * Math.cos(t)]);
    }
    const lo: P[] = [];
    for (let i = 0; i <= 40; i++) {
      const t = h + ((2 * Math.PI - 2 * h) * i) / 40;
      lo.push([r * Math.sin(t), r * Math.cos(t)]);
    }
    const hi: P[] = [];
    for (let i = 0; i <= 40; i++) {
      const t = Math.PI + (Math.PI - h) - (2 * (Math.PI - h) * i) / 40;
      hi.push([r * Math.sin(t), cut + r * Math.cos(t)]);
    }
    this.p.poly(
      [...lo, ...hi].map((q) => this.X(F(q[0], q[1]))),
      a,
    );
  }
  local(F: (x: number, y: number) => P, pts: P[], w: Along, a: Along = 1) {
    this.path(
      curve(pts, 12).map((q) => F(q[0], q[1])),
      w,
      a,
    );
  }
}
export const SAT = 1.79,
  ARC = 1.825;
const TAU = 360,
  swell =
    (w: number, lo = 0.35) =>
    (u: number) =>
      w * (lo + (1 - lo) * Math.sin(Math.PI * u));
const S0 = (a: number, b: number, v: number) => {
  const t = Math.max(0, Math.min(1, (v - a) / (b - a)));
  return t * t * (3 - 2 * t);
};
const OFF = 47; // the second triangle stands 47 degrees on, not 60: two triangles, no hexagram
const len = (p: P) => Math.hypot(p[0], p[1]);
/** Light sinks a little where a line passes under the writing. */
const veil = (p: P, k: number) => 1 - k * S0(1.2, 1.32, len(p)) * (1 - S0(1.52, 1.66, len(p)));

/** A straight strong triangle with circled points, a bowed finer one with moons on its points, and the arcs between. */
export function star(s: Set) {
  const p = new Pen(s),
    big = !s.small && !s.mid,
    fineLine = !s.small;
  const side = (R: number, a0: number, bow: number) => {
    const a = pol(R, a0),
      b = pol(R, a0 + 120),
      n = pol(1, a0 + 60);
    return Array.from({ length: 241 }, (_, i) => {
      const u = i / 240,
        h = bow * 4 * u * (1 - u);
      return [a[0] + (b[0] - a[0]) * u + n[0] * h, a[1] + (b[1] - a[1]) * u + n[1] * h] as P;
    });
  };
  const thin = (w: number, lo: number, r: number) => (q: P) =>
    w + (lo - w) * S0(r, r + 0.3, len(q));
  type Line = { q: P[]; w: (q: P) => number; a: number; t: number };
  const L: Line[] = [];
  for (let i = 0; i < 3; i++) {
    L.push({ q: side(2.12, i * 120, 0), w: thin(s.small ? 2.9 : 2.7, 1.2, 1.8), a: 1, t: 0 });
    if (fineLine) L.push({ q: side(2.235, i * 120, 0), w: () => 0.95, a: 0.62, t: 0 });
    L.push({
      q: side(1.93, OFF + i * 120, 0.2),
      w: thin(s.small ? 2.2 : 1.8, 1.2, 1.7),
      a: s.small ? 0.95 : 0.9,
      t: 1,
    });
    if (big) L.push({ q: side(1.8, OFF + i * 120, 0.2), w: () => 0.9, a: 0.5, t: 1 });
  }
  const put = (l: Line, i0 = 0, i1 = 240) =>
    p.path(
      l.q.slice(i0, i1 + 1),
      (u: number) => l.w(l.q[Math.round(i0 + u * (i1 - i0))]),
      (u: number) => l.a * veil(l.q[Math.round(i0 + u * (i1 - i0))], s.small ? 0.25 : 0.45),
    );
  for (const l of L) put(l);
  // Woven: at each crossing of the two triangles one passes over, in turn.
  if (big) {
    const main = L.filter((l) => l.a > 0.85);
    let k = 0;
    for (const A of main.filter((l) => !l.t))
      for (const B of main.filter((l) => l.t))
        for (let i = 0; i < 240; i++) {
          const g = (q: P) =>
            (A.q[240][0] - A.q[0][0]) * (q[1] - A.q[0][1]) -
            (A.q[240][1] - A.q[0][1]) * (q[0] - A.q[0][0]);
          if (g(B.q[i]) * g(B.q[i + 1]) > 0 || len(B.q[i]) > 1.85) continue;
          const j = A.q.reduce(
            (m, q, n) =>
              Math.hypot(q[0] - B.q[i][0], q[1] - B.q[i][1]) <
              Math.hypot(A.q[m][0] - B.q[i][0], A.q[m][1] - B.q[i][1])
                ? n
                : m,
            0,
          );
          const [T, m] = k++ % 2 ? [A, j] : [B, i],
            i0 = Math.max(0, m - 6),
            i1 = Math.min(240, m + 6);
          p.path(T.q.slice(i0, i1 + 1), 7, 1, true);
          put(T, Math.max(0, i0 - 5), Math.min(240, i1 + 5));
        }
  }
  for (let i = 0; i < 3; i++) {
    const a = i * 120,
      m = a + OFF,
      wide = (m + a + 120) / 2,
      near = (a + m) / 2;
    // Long arcs that taper to a hair: one circle broken by the points, one swinging out past it.
    p.arc(ARC, a + 6.6, m - 3.2, swell(s.small ? 1.9 : 2, 0.3), 0.9);
    p.arc(ARC, m + 3.2, a + 113.4, swell(s.small ? 2.1 : 2.5, 0.3), 1);
    if (fineLine) p.arc(ARC, m + 5, a + 114, swell(1.35, 0.5), 0.8, 0.165);
    else p.arc(ARC, m + 6, a + 114, swell(1.6, 0.5), 0.5, 0.15);
    // The wide gap carries a moon, the narrow one a star; both hang on the arcs.
    const M = p.frame(fineLine ? 1.985 : 1.96, wide, 1);
    p.hole(M(0, 0), 0.088);
    p.moon(M, 0.066, 0.04);
    if (big) p.dot(M(0, 0.032), 0.013);
    if (big)
      for (const g of [-1, 1])
        for (const [d, r] of [
          [6.5, 0.015],
          [9.3, 0.01],
          [11.6, 0.007],
        ])
          p.dot(pol(1.99 - 0.009 * d + 0.012, wide + g * d), r);
    const N = p.frame(ARC, near, 1);
    p.hole(N(0, 0), 0.05);
    p.star(N, s.small ? 0.13 : 0.145, 0.06);
    if (big) {
      p.arc(ARC + 0.1, near - 9, near - 2.4, (u: number) => 0.4 + 1.1 * u, 0.7);
      p.arc(ARC + 0.1, near + 2.4, near + 9, (u: number) => 1.5 - 1.1 * u, 0.7);
    }
    if (big) {
      const W = [FINE, FINE2, FINE3][i],
        g = 0.062,
        l = (lay(W, 1, 0.24, 0.07).length * g) / 1.7 / D;
      write(p, s, W, 1.7, wide - l / 2 + 1, 0, 0.24, 0.07, 1, g, 0.85);
    }
    // Points of the bowed triangle: an open moon holding a light.
    const C = p.frame(1.985, m, 1);
    p.hole(C(0, 0.0), 0.125);
    p.moon(C, 0.125, s.small ? 0.062 : 0.05);
    const H = p.frame(2.035, m, 1);
    if (s.small) p.dot(H(0, 0.01), 0.032);
    else if (i === 0) {
      p.local(
        H,
        [
          [0, -0.05],
          [0.03, 0.02],
          [0, 0.12],
        ],
        swell(1.7, 0.3),
      );
      p.local(
        H,
        [
          [0, -0.05],
          [-0.03, 0.02],
          [0, 0.12],
        ],
        swell(1.1, 0.4),
      );
    } else if (i === 1) {
      p.circle(0.036, 1.1, 1, H(0, 0));
      p.dot(H(0, 0.075), 0.013);
    } else
      for (const [x, y] of [
        [-0.036, 0],
        [0.036, 0],
        [0, 0.055],
      ])
        p.dot(H(x, y), 0.017);
    if (big) p.dot(p.frame(2.17, m, 1)(0, 0), 0.011, 0.9);
  }
  // Points of the straight triangle: circles with a sigil each.
  const R = 0.19;
  for (let i = 0; i < 3; i++) {
    const F = p.frame(SAT, i * 120, R),
      c = F(0, 0),
      w = s.small ? 2.2 : 1.6;
    p.hole(c, R + 0.022);
    p.circle(R, s.small ? 2.2 : 2, 1, c);
    if (big) p.circle(R * 0.84, 0.9, 0.55, c);
    const loc = (q: P[], k = 1, a = 1) => p.local(F, q, swell(w * k, 0.3), a);
    if (i === 0) {
      // a flame held between two cupped blades
      loc(
        [
          [0.02, -0.34],
          [-0.2, 0],
          [0.1, 0.28],
          [0, 0.66],
        ],
        1.5,
      );
      loc(
        [
          [0.02, -0.34],
          [0.24, -0.06],
          [0.16, 0.2],
        ],
        1,
      );
      loc(
        [
          [-0.34, 0.42],
          [-0.6, -0.02],
          [-0.36, -0.48],
          [0.02, -0.62],
        ],
        1.35,
      );
      loc(
        [
          [0.42, 0.3],
          [0.6, -0.08],
          [0.4, -0.46],
          [0.02, -0.62],
        ],
        1.35,
      );
      if (!s.small) for (const g of [-1, 1]) p.dot(F(g * 0.34, 0.6 - 0.06 * g), 0.011);
    }
    if (i === 1) {
      // a spiral that lets go of a seed
      loc(
        [
          [0.56, -0.34],
          [0.08, -0.6],
          [-0.46, -0.32],
          [-0.48, 0.22],
          [-0.02, 0.5],
          [0.36, 0.2],
          [0.2, -0.16],
          [-0.12, -0.1],
          [-0.06, 0.12],
        ],
        1.5,
      );
      if (!s.small) p.dot(F(0.46, 0.4), 0.016);
    }
    if (i === 2) {
      // an endless ribbon with a seed in each loop, and one on either side
      p.path(
        Array.from({ length: 97 }, (_, q) => {
          const g = (q * Math.PI) / 48;
          return F(0.32 * Math.sin(2 * g), 0.62 * Math.cos(g));
        }),
        (u: number) => w * (0.75 + 0.5 * Math.sin(u * 4 * Math.PI)),
      );
      if (!s.small)
        for (const g of [-1, 1]) {
          p.dot(F(0, g * 0.38), 0.013);
          p.dot(F(g * 0.5, 0), 0.012);
        }
    }
  }
  return fine(p.p.down(s.ss));
}
const write = (
  p: Pen,
  s: Set,
  words: string[],
  r0: number,
  a0: number,
  span: number,
  thick: number,
  thin: number,
  gap: number,
  unit = 0,
  a = 1,
) => {
  const t = lay(words, gap, thick, thin),
    k = unit || (r0 * span * D) / t.length;
  const at = (x: number, y: number) =>
    pol(r0 + (y > 1.1 ? 1.1 + (y - 1.1) * 0.86 : y < 0 ? y * 0.86 : y) * k, a0 + (x * k) / r0 / D);
  for (const S of t.strokes)
    for (let i = 0; i < S.length - 1; i++) {
      const A = p.X(at(S[i].x, S[i].y)),
        B = p.X(at(S[i + 1].x, S[i + 1].y)),
        w = (v: number) => Math.max(p.W(0.8) * s.w, v * k * p.k);
      p.p.seg(A[0], A[1], B[0], B[1], w(S[i].w), w(S[i + 1].w), a, a);
    }
  return { k, seps: t.seps.map((x) => a0 + (x * k) / r0 / D) };
};
/** The script and the circles it runs between; swashes cross them. */
export function script(s: Set) {
  const p = new Pen(s),
    big = !s.small && !s.mid,
    r0 = 1.335;
  p.circle(1.205, big ? 1.3 : 1.5, 0.8);
  p.circle(1.65, big ? 1.7 : 1.9, 0.95);
  if (big) p.circle(1.625, 0.85, 0.4);
  const { k, seps } = write(
    p,
    s,
    s.small ? SHORT : s.mid ? MID : LONG,
    r0,
    0,
    TAU,
    s.small ? 0.24 : s.mid ? 0.25 : 0.215,
    s.small ? 0.07 : s.mid ? 0.06 : 0.036,
    s.small ? 0.8 : 1.05,
  );
  if (!s.small)
    seps.forEach((d, i) => {
      const F = p.frame(r0 + 0.5 * k, d, 1);
      if (i % 3 === 0) p.star(F, 0.07, 0.04);
      else if (i % 3 === 1) {
        p.dot(F(0, 0.03), 0.013);
        p.dot(F(0, -0.03), 0.013);
      } else p.moon((x, y) => F(y, -x), 0.032, 0.02);
    });
  return fine(p.p.down(s.ss));
}
/** The slow layer: circles off their center, so they meet and part with the rest, small moons on them. */
export function orbit(s: Set) {
  const p = new Pen(s);
  p.circle(1.115, 1.15, (u: number) => 0.5 + 0.4 * Math.cos(u * 2 * Math.PI));
  for (const [d, off, r, w] of [
    [20, 0.1, 1.94, 1.2],
    [160, 0.12, 1.9, 1],
    [275, 0.09, 1.97, 1.1],
  ]) {
    const c = pol(off, d),
      h: P = c;
    p.circle(
      r,
      (u: number) => w * (0.75 + 0.5 * Math.cos((u * 360 - d) * D)),
      (u: number) => 0.5 + 0.3 * Math.cos((u * 360 - d - 60) * D),
      h,
    );
    const b = pol(r, d + 75),
      B: P = [b[0] + c[0], b[1] + c[1]];
    p.hole(B, 0.05);
    p.circle(0.036, 1.1, 0.95, B);
    p.dot(B, 0.014);
    const e = pol(r, d + 200),
      E: P = [e[0] + c[0], e[1] + c[1]];
    p.dot(E, 0.02);
    const f = pol(r, d + 300),
      G: P = [f[0] + c[0], f[1] + c[1]],
      T = p.frame(len(G), Math.atan2(G[0], G[1]) / D, 1);
    p.hole(G, 0.055);
    p.moon((x, y) => T(y, -x), 0.04, 0.026);
  }
  return fine(p.p.down(s.ss));
}
const edge = (n: number) => (v: number, x: number, y: number) => {
  const r = Math.hypot(x + 0.5 - n / 2, y + 0.5 - n / 2) / (n / 2);
  return v * Math.min(1, Math.max(0, (0.985 - r) / 0.06));
};
/** Soft light around the lines: three blurs of the drawing, brightest close by. */
export function bloom(a: Plane) {
  const n = a.n,
    k = n / 512,
    b = [1.8, 5, 14].map((q) => a.blur(q * k));
  return a
    .map((_, x, y) => {
      const i = y * n + x;
      return Math.min(1, 0.6 * b[0].d[i] + 0.6 * b[1].d[i] + 0.55 * b[2].d[i]);
    })
    .map(edge(n));
}
export function glow(n: number) {
  // a breath of light on the floor, brightest where the script runs
  return new Plane(n)
    .map((_, x, y) => {
      const r = (Math.hypot(x + 0.5 - n / 2, y + 0.5 - n / 2) / (n / 2)) * HALF,
        g = (c: number, w: number) => Math.exp(-(((r - c) / w) ** 2));
      return 0.55 * g(1.42, 0.3) + 0.22 * g(1.8, 0.16) + 0.3 * g(1, 0.25);
    })
    .map(edge(n));
}
export const wedge = (n: number) =>
  new Plane(n).map((_, x, y) => {
    const X = x + 0.5 - n / 2,
      Y = n / 2 - y - 0.5,
      a = Math.abs(Math.atan2(X, Y)) / D,
      r = Math.hypot(X, Y) / (n / 2);
    return (
      (a < 42 ? Math.cos((a / 42) * 90 * D) ** 2 : 0) * Math.min(1, Math.max(0, (0.98 - r) / 0.05))
    );
  });
export function spark(n: number) {
  const h = n / 2;
  return new Plane(n).map((_, x, y) => {
    const X = (x + 0.5 - h) / h,
      Y = (y + 0.5 - h) / h,
      r = Math.hypot(X, Y),
      ray = (u: number, v: number, l: number, w: number) =>
        Math.exp(-((v / (w * (1 - Math.min(1, Math.abs(u) / l)) + 1e-4)) ** 2)) *
        Math.max(0, 1 - Math.abs(u) / l);
    const q = Math.SQRT1_2;
    return Math.min(
      1,
      (ray(Y, X, 0.96, 0.075) +
        ray(X, Y, 0.72, 0.065) +
        0.55 * ray((X + Y) * q, (X - Y) * q, 0.38, 0.06) +
        0.55 * ray((X - Y) * q, (X + Y) * q, 0.38, 0.06) +
        1.1 * Math.exp(-((r / 0.13) ** 2)) +
        0.32 * Math.exp(-((r / 0.36) ** 2))) *
        Math.min(1, Math.max(0, (0.97 - r) / 0.1)),
    );
  });
}
export function summoner(layers: Layers) {
  const L: Set = { size: 512, ss: 8, w: 1, small: false },
    M: Set = { size: 256, ss: 8, w: 1.12, small: false, mid: true };
  const S: Set = { size: 256, ss: 8, w: 1.42, small: true },
    T: Set = { size: 128, ss: 16, w: 1.42 * 1.33, small: true };
  const o: Record<string, Plane> = {
    star: star(L),
    script: script(L),
    orbit: orbit(L),
    "star-mid": star(M),
    "script-mid": script(M),
    "orbit-mid": orbit(M),
    "star-small": star(S),
    "script-small": script(S),
    "star-tiny": star(T),
    "script-tiny": script(T),
  };
  for (const n of ["star", "script"]) o[`${n}-bloom`] = bloom(o[n]);
  o.glow = glow(512);
  o.wedge = wedge(512);
  o.spark = spark(64);
  for (const [n, p] of Object.entries(o)) layers.set(`summoner-${n}`, bytes(p));
}
