// The pen of the druid's, hunter's and shaman's circles: strokes of light with varying width.
import {
  clamp,
  curve,
  D,
  type Drawn,
  finish,
  type P,
  Plane,
  pol,
  scan,
  ss,
  stepped,
} from "./light.ts";
import { spark } from "./summoner.ts";
export const HALF = 2.25,
  TAU = Math.PI * 2;
export const mix = (a: number, b: number, t: number) => a + (b - a) * t;
export type F = number | ((u: number) => number);
const f = (v: F, u: number) => (typeof v === "number" ? v : v(u));
export const swell =
  (w: number, lo = 0.3, at = 0.5) =>
  (u: number) =>
    w * (lo + (1 - lo) * Math.sin(Math.PI * u ** (Math.log(0.5) / Math.log(at))));
export const taper =
  (a: number, b: number, e = 1) =>
  (u: number) =>
    a + (b - a) * u ** e;
export type Cut = 0 | 1 | 2;
export class Pen {
  p: Plane;
  k: number;
  /** w: how much bolder than drawn. */
  constructor(
    public size = 512,
    public ss = 4,
    public w = 1,
  ) {
    this.p = new Plane(size * ss);
    this.k = this.p.n / 2 / HALF;
  }
  X = (a: P): P => [this.p.n / 2 + a[0] * this.k, this.p.n / 2 - a[1] * this.k];
  W = (w: number) => (w * this.p.n) / 512;
  path(pts: P[], w: F, a: F = 1, erase = false, raw = false) {
    const n = pts.length - 1,
      q = raw ? 1 : this.w;
    for (let i = 0; i < n; i++) {
      const A = this.X(pts[i]),
        B = this.X(pts[i + 1]);
      this.p.seg(
        A[0],
        A[1],
        B[0],
        B[1],
        this.W(f(w, i / n)) * q,
        this.W(f(w, (i + 1) / n)) * q,
        f(a, i / n),
        f(a, (i + 1) / n),
        erase,
      );
    }
  }
  line(pts: P[], w: F, a: F = 1, step = 14) {
    this.path(curve(pts, step), w, a);
  }
  arc(r: number, a0: number, a1: number, w: F, a: F = 1, bend: (u: number) => number = () => 0) {
    const n = Math.max(12, Math.round(Math.abs(a1 - a0) * r));
    this.path(
      Array.from({ length: n + 1 }, (_, i) => pol(r + bend(i / n), a0 + ((a1 - a0) * i) / n)),
      w,
      a,
    );
  }
  dot(c: P, r: number, a = 1) {
    const q = this.X(c),
      w = r * 2 * this.k;
    this.p.seg(q[0], q[1], q[0], q[1], w, w, a, a);
  }
  hole(c: P, r: number, a = 1) {
    const q = this.X(c),
      w = r * 2 * this.k;
    this.p.seg(q[0], q[1], q[0], q[1], w, w, a, a, true);
  }
  /** Fill (or wipe) a closed shape; shade gives the light at a point. */
  fill(pts: P[], a: number | ((p: P) => number) = 1, wipe = false) {
    const d = this.p.d,
      n = this.p.n;
    scan(n, pts.map(this.X), (i, x, y) => {
      const v =
        typeof a === "number" ? a : a([(x + 0.5 - n / 2) / this.k, (n / 2 - y - 0.5) / this.k]);
      if (wipe) d[i] *= 1 - v;
      else if (v > d[i]) d[i] = v;
    });
  }
  /** Four thin rays with hollow sides. */
  star(c: P, long: number, wide = long * 0.55, rot = 0, a = 1) {
    const R = [long, wide, long, wide],
      v = [
        [0, 1],
        [1, 0],
        [0, -1],
        [-1, 0],
      ],
      pts: P[] = [],
      s = Math.sin(rot * D),
      o = Math.cos(rot * D);
    for (let q = 0; q < 4; q++)
      for (let i = 0; i < 12; i++) {
        const t = (i / 12) * 90 * D,
          X = Math.cos(t) ** 4.4,
          Y = Math.sin(t) ** 4.4,
          m = v[q],
          n = v[(q + 1) % 4],
          r = R[q],
          z = R[(q + 1) % 4],
          x = m[0] * r * X + n[0] * z * Y,
          y = m[1] * r * X + n[1] * z * Y;
        pts.push([c[0] + x * o + y * s, c[1] - x * s + y * o]);
      }
    this.fill(pts, a);
    this.dot(c, long * 0.15, a);
  }
  done(soft = 0.56) {
    const q = this.p.down(this.ss);
    return q.blur(this.size > 300 ? soft : soft * 0.85).map((v) => Math.min(1, v * 1.2));
  }
}
/** Offsets of a curve to its sides; w(u) in radii. */
export function side(q: P[], w: (u: number) => number): P[] {
  const n = q.length - 1;
  return q.map((p, i) => {
    const a = q[Math.max(0, i - 1)],
      b = q[Math.min(n, i + 1)],
      dx = b[0] - a[0],
      dy = b[1] - a[1],
      l = Math.hypot(dx, dy) || 1;
    return [p[0] - (dy / l) * w(i / n), p[1] + (dx / l) * w(i / n)];
  });
}
/** Local frame at (r, deg): x clockwise along the ring, y outward; bent with the ring. */
export const bent =
  (r: number, deg: number, k = 1) =>
  (x: number, y: number): P =>
    pol(r + y * k, deg + (x * k) / r / D);
export const flat =
  (c: P, deg: number, k = 1) =>
  (x: number, y: number): P => {
    const s = Math.sin(deg * D),
      o = Math.cos(deg * D);
    return [c[0] + k * (x * o + y * s), c[1] + k * (-x * s + y * o)];
  };
const h2 = (x: number, y: number, s: number) => {
  const v = Math.sin(x * 127.1 + y * 311.7 + s * 74.7) * 43758.5453;
  return v - Math.floor(v);
};
export const noise = (x: number, y: number, s = 0) => {
  const X = Math.floor(x),
    Y = Math.floor(y),
    u = ss(0, 1, x - X),
    v = ss(0, 1, y - Y);
  return mix(mix(h2(X, Y, s), h2(X + 1, Y, s), u), mix(h2(X, Y + 1, s), h2(X + 1, Y + 1, s), u), v);
};
export const fbm = (x: number, y: number, s = 0, o = 4) => {
  let f = 0,
    a = 0.5,
    t = 0;
  for (let i = 0; i < o; i++) {
    f += a * noise(x, y, s + i * 3);
    t += a;
    a *= 0.5;
    x = x * 2.03 + 11;
    y = y * 2.03 + 5;
  }
  return f / t;
};
const rim = (r: number) => clamp((0.985 - r) / 0.06);
export const draw = (n: number, f: (r: number, deg: number, x: number, y: number) => number) =>
  new Plane(n).map((_, i, j) => {
    const X = (i + 0.5 - n / 2) / (n / 2),
      Y = (n / 2 - j - 0.5) / (n / 2),
      r = Math.hypot(X, Y);
    return clamp(f(r * HALF, Math.atan2(X, Y) / D, X * HALF, Y * HALF)) * rim(r);
  });
/** Colored light around lines: three blurs, brightest close by. */
export const bloom = (a: Plane, n = 128, g = [0.75, 0.6, 0.55]) => {
  let q = a;
  while (q.n > n * 2) q = q.down(2);
  const k = q.n / 512,
    b = [2, 5.5, 14].map((s) => q.blur(s * k));
  const o = q.map((_, x, y) => {
    const i = y * q.n + x,
      r = Math.hypot(x + 0.5 - q.n / 2, y + 0.5 - q.n / 2) / (q.n / 2);
    return Math.min(1, g[0] * b[0].d[i] + g[1] * b[1].d[i] + g[2] * b[2].d[i]) * rim(r);
  });
  return q.n > n ? o.down(q.n / n) : o;
};
export const both = (...a: Plane[]) =>
  a[0].map((_v, x, y) => Math.max(...a.map((p) => p.d[y * p.n + x])));
export const wedge = (n = 128, half = 42) =>
  draw(n, (_r, d) => (Math.abs(d) < half ? Math.cos((Math.abs(d) / half) * 90 * D) ** 2 : 0));
/** Smoke for lines to pass through: never fully dark, so nothing is ever cut in two. */
export const veil = (n = 128, scale = 1.7, seed = 1, lo = 0.1) =>
  draw(n, (_r, _d, x, y) => {
    const wx = fbm(x * scale + 9, y * scale, seed + 20, 2) - 0.5,
      wy = fbm(x * scale, y * scale + 7, seed + 40, 2) - 0.5;
    return (
      lo +
      (1 - lo) * ss(0.34, 0.62, fbm(x * scale + 2.2 * wx + 20, y * scale + 2.2 * wy + 20, seed, 3))
    );
  });
/** Fifteen strengths of light, closest together where it is faint: the steps cannot be seen in lines this fine. */
const LEVELS = [0, 0.035, 0.07, 0.105, 0.14, 0.18, 0.23, 0.3, 0.39, 0.49, 0.6, 0.7, 0.8, 0.9, 1];
const nearest = (v: number) =>
  Math.fround(LEVELS.reduce((a, b) => (Math.abs(b - v) < Math.abs(a - v) ? b : a)));
/** Finishes the layers, and adds the wedge and the spark, which are the same in all three. */
export function shipped(art: Record<string, Plane>): Drawn {
  const all = Object.entries({ ...art, wedge: wedge(64), spark: spark(48) });
  return new Map(
    all.map(([n, p]) => {
      const soft = /glow|bloom|wedge|veil|spark/.test(n);
      return [n, finish(p, (v) => (v < 0.012 ? 0 : soft ? stepped(v, 48) : nearest(v)), true)];
    }),
  );
}
