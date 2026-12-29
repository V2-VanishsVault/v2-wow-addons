// Shared tools of the warrior's and the rogue's circles: a light canvas in portrait radii, bloom, veils and flares.
import {
  clamp,
  D,
  type Drawn,
  finish,
  type P,
  Plane,
  pol,
  rnd,
  scan,
  ss,
  stepped,
} from "./light.ts";
export const HALF = 2.2;
export const add = (a: P, b: P, k = 1): P => [a[0] + b[0] * k, a[1] + b[1] * k];
const h2 = (x: number, y: number) => {
  let n = Math.imul(x, 374761393) + Math.imul(y, 668265263);
  n = Math.imul(n ^ (n >>> 13), 1274126177);
  return ((n ^ (n >>> 16)) >>> 0) / 4294967296;
};
export const noise = (x: number, y: number) => {
  const X = Math.floor(x),
    Y = Math.floor(y),
    s = (t: number) => t * t * (3 - 2 * t),
    u = s(x - X),
    v = s(y - Y);
  return (
    (h2(X, Y) * (1 - u) + h2(X + 1, Y) * u) * (1 - v) +
    (h2(X, Y + 1) * (1 - u) + h2(X + 1, Y + 1) * u) * v
  );
};
export const fbm = (x: number, y: number, o = 4) => {
  let f = 0,
    a = 0.5,
    t = 0;
  for (let i = 0; i < o; i++) {
    f += a * noise(x + 17.3 * i, y + 9.1 * i);
    t += a;
    a *= 0.5;
    x *= 2.03;
    y *= 2.03;
  }
  return f / t;
};
/** One cut of the art: lvl 0 large, 1 middle, 2 small. b = how much bolder its lines are. */
export type Cut = { size: number; lvl: 0 | 1 | 2; b: number };
export const CUTS: Cut[] = [
  { size: 512, lvl: 0, b: 1 },
  { size: 256, lvl: 1, b: 1.5 },
  { size: 128, lvl: 2, b: 2.3 },
];
type F = number | ((u: number) => number);
const val = (f: F, u: number) => (typeof f === "number" ? f : f(u));
export class Cv {
  p: Plane;
  k: number;
  ss: number;
  constructor(public c: Cut) {
    this.ss = c.size === 512 ? 4 : c.size === 256 ? 5 : 8;
    this.p = new Plane(c.size * this.ss);
    this.k = this.p.n / 2 / HALF;
  }
  X = (a: P): P => [this.p.n / 2 + a[0] * this.k, this.p.n / 2 - a[1] * this.k];
  /** A line through points; width in portrait radii (grown by the cut's boldness). */
  line(q: P[], w: F, a: F = 1, erase = false) {
    const n = q.length - 1;
    for (let i = 0; i < n; i++) {
      const A = this.X(q[i]),
        B = this.X(q[i + 1]);
      this.p.seg(
        A[0],
        A[1],
        B[0],
        B[1],
        val(w, i / n) * this.k * this.c.b,
        val(w, (i + 1) / n) * this.k * this.c.b,
        val(a, i / n),
        val(a, (i + 1) / n),
        erase,
      );
    }
    return this;
  }
  arc(r: F, a0: number, a1: number, w: F, a: F = 1) {
    const n = Math.max(10, Math.ceil(Math.abs(a1 - a0) * 0.9));
    return this.line(
      Array.from({ length: n + 1 }, (_, i) => pol(val(r, i / n), a0 + ((a1 - a0) * i) / n)),
      w,
      a,
    );
  }
  dot(c: P, r: number, a = 1, erase = false) {
    const q = this.X(c),
      w = r * 2 * this.k;
    this.p.seg(q[0], q[1], q[0], q[1], w, w, a, a, erase);
    return this;
  }
  /** Fills a shape. a may depend on the place. */
  fill(pts: P[], a: number | ((x: number, y: number) => number) = 1, erase = false) {
    const d = this.p.d;
    scan(this.p.n, pts.map(this.X), (i, x, y) => {
      const v = typeof a === "number" ? a : a((x + 0.5) / this.k - HALF, HALF - (y + 0.5) / this.k);
      if (erase) d[i] *= 1 - v;
      else if (v > d[i]) d[i] = v;
    });
    return this;
  }
  /** Four thin rays with hollow sides. */
  star(c: P, long: number, wide: number, deg = 0, a = 1) {
    const s = Math.sin(deg * D),
      o = Math.cos(deg * D),
      pts: P[] = [],
      R = [long, wide, long, wide],
      v = [
        [0, 1],
        [1, 0],
        [0, -1],
        [-1, 0],
      ];
    for (let q = 0; q < 4; q++)
      for (let i = 0; i < 12; i++) {
        const t = (i / 12) * 90 * D,
          x = Math.cos(t) ** 4.5,
          y = Math.sin(t) ** 4.5,
          m = v[q],
          n = v[(q + 1) % 4],
          S = R[(q + 1) % 4];
        const X = m[0] * R[q] * x + n[0] * S * y,
          Y = m[1] * R[q] * x + n[1] * S * y;
        pts.push([c[0] + X * o + Y * s, c[1] - X * s + Y * o]);
      }
    this.fill(pts, a);
    return this.dot(c, 0.13 * Math.min(long, wide * 1.6), a);
  }
  /** Every pixel between two distances: f(x, y, r, deg) gives light, the brightest wins. */
  each(
    r0: number,
    r1: number,
    f: (x: number, y: number, r: number, a: number) => number,
    box?: [number, number, number],
  ) {
    const n = this.p.n,
      d = this.p.d,
      [bx, by, br] = box ?? [0, 0, r1],
      lo = (v: number) => Math.max(0, Math.floor(v)),
      hi = (v: number) => Math.min(n, Math.ceil(v));
    for (let y = lo((HALF - by - br) * this.k); y < hi((HALF - by + br) * this.k); y++)
      for (let x = lo((HALF + bx - br) * this.k); x < hi((HALF + bx + br) * this.k); x++) {
        const X = (x + 0.5) / this.k - HALF,
          Y = HALF - (y + 0.5) / this.k,
          r = Math.sqrt(X * X + Y * Y);
        if (r < r0 || r > r1) continue;
        const v = f(X, Y, r, Math.atan2(X, Y) / D),
          i = y * n + x;
        if (v > d[i]) d[i] = Math.min(1, v);
      }
    return this;
  }
  over(o: Cv) {
    const a = this.p.d,
      b = o.p.d;
    for (let i = 0; i < a.length; i++) if (b[i] > a[i]) a[i] = b[i];
    return this;
  }
  out() {
    return this.p.down(this.ss);
  }
}
/** Hairlines need a soft edge or they show steps when turned. */
export const soft = (p: Plane, s = 0.55, up = 1.2) => p.blur(s).map((v) => Math.min(1, v * up));
export function half(p: Plane) {
  const n = p.n / 2,
    o = new Plane(n);
  for (let y = 0; y < n; y++)
    for (let x = 0; x < n; x++) {
      const i = y * 2 * p.n + x * 2;
      o.d[y * n + x] = (p.d[i] + p.d[i + 1] + p.d[i + p.n] + p.d[i + p.n + 1]) / 4;
    }
  return o;
}
/** The bloom of a line layer, 128 wide: tight light close to the lines, wide light around them. Fades out at the edge. */
export function bloom(p: Plane, near = 1, far = 1) {
  while (p.n > 256) p = half(p);
  const a = half(p.blur(1.7)),
    b = half(p).blur(4.6);
  return a.map((v, x, y) => {
    const r = (Math.hypot(x + 0.5 - 64, y + 0.5 - 64) / 64) * HALF;
    return (1 - Math.exp(-(v * near + b.d[y * 128 + x] * far * 1.5))) * (1 - ss(2.02, 2.19, r));
  });
}
export const px = (n: number, f: (x: number, y: number, r: number, a: number) => number) =>
  new Plane(n).map((_, i, j) => {
    const x = ((i + 0.5) / n - 0.5) * 2 * HALF,
      y = (0.5 - (j + 0.5) / n) * 2 * HALF;
    return clamp(f(x, y, Math.hypot(x, y), Math.atan2(x, y) / D));
  });

/** The veil's noise with dark places in it. It turns with the blades (same seconds), so whatever lies under them is cut
 * away round them: a true over and under between layers that turn at their own speeds. */
export const shade = (seed: number, f: number, lo: number, hole: Plane) => {
  while (hole.n > 128) hole = half(hole);
  const h = hole.blur(0.7);
  return px(128, (x, y, r) => {
    const wx = fbm(x * f * 0.7 + seed, y * f * 0.7) * 2.2,
      wy = fbm(x * f * 0.7, y * f * 0.7 + seed * 2) * 2.2;
    return (
      (lo + (1 - lo) * ss(0.36, 0.62, fbm(x * f + wx + seed, y * f + wy - seed, 3))) *
      (r < 2.2 ? 1 : 0)
    );
  }).map((v, x, y) => v * (1 - h.d[y * 128 + x]));
};
/** A flare: one long and one short ray crossed, thin, with a hot middle. */
export const flare = (
  n: number,
  o: { v: number; h: number; tilt: number; x?: number; motes?: number },
) => {
  const g = rnd(5),
    M = Array.from({ length: o.motes ?? 0 }, () => {
      const a = g() * 360,
        r = 0.25 + 0.5 * g();
      return [...pol(r, a), 0.018 + 0.02 * g()];
    });
  return new Plane(n).map((_, i, j) => {
    const x0 = ((i + 0.5) / n) * 2 - 1,
      y0 = 1 - ((j + 0.5) / n) * 2,
      c = Math.cos(o.tilt * D),
      s = Math.sin(o.tilt * D),
      x = x0 * c - y0 * s,
      y = x0 * s + y0 * c,
      r = Math.hypot(x, y),
      e = Math.max(0, 1 - r);
    const ray = (u: number, v: number, l: number) =>
        Math.exp(-((v / 0.03) ** 2) / (0.25 + Math.max(0, 1 - Math.abs(u) / l))) *
        Math.max(0, 1 - Math.abs(u) / l) ** 1.5,
      p = (x + y) / Math.SQRT2,
      q = (x - y) / Math.SQRT2;
    return (
      e ** 0.25 *
      Math.min(
        1,
        Math.exp(-((r / 0.07) ** 2)) +
          0.28 * Math.exp(-((r / 0.25) ** 2)) +
          ray(y, x, o.v) +
          ray(x, y, o.h) +
          (o.x ?? 0) * (ray(p, q, 0.45) + ray(q, p, 0.45)) +
          M.reduce(
            (a, [mx, my, w]) => a + 0.8 * Math.exp(-(((x0 - mx) ** 2 + (y0 - my) ** 2) / w ** 2)),
            0,
          ),
      )
    );
  });
};
/** The shimmer's mask: a wedge that leads sharply and trails off, or an even one. rest = what is left of it all round, so
 * lines that are drawn over still get some light added everywhere: over alone looks painted. */
export const wedge = (lead: number, trail: number, rest = 0) =>
  px(64, (_x, _y, r, a) => {
    const e = a > 0 ? a / lead : -a / trail;
    return (
      (rest + (1 - rest) * (e < 1 ? 0.5 + 0.5 * Math.cos(e * Math.PI) : 0)) *
      (1 - ss(2.03, 2.14, r))
    );
  });
/** Finishes the layers; `steps` is how many strengths of light one keeps, 255 when it is not named. */
export const shipped = (art: Record<string, { p: Plane; steps?: number }>): Drawn =>
  new Map(
    Object.entries(art).map(([n, { p, steps = 255 }]) => [
      n,
      finish(p, (v) => stepped(v, steps), true),
    ]),
  );
