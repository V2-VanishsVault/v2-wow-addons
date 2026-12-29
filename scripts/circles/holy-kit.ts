// Pens, straps, soft light and small shapes of the two holy circles. Units: portrait radii; widths: texels of a 512 canvas.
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
import { shrink } from "./shrink.ts";
export type Cut = "l" | "m" | "s";
export type N = number | ((u: number) => number);
const f = (v: N, u: number) => (typeof v === "number" ? v : v(u));
export const swell =
  (w: number, lo = 0.3) =>
  (u: number) =>
    w * (lo + (1 - lo) * Math.sin(Math.PI * u));
export type F = (x: number, y: number) => P;
export class Pen {
  p: Plane;
  k: number;
  constructor(
    public size: number,
    public half: number,
    public w = 1,
    ss = size > 300 ? 4 : 6,
  ) {
    this.p = new Plane(size * ss);
    this.k = this.p.n / 2 / half;
  }
  X = (a: P): P => [this.p.n / 2 + a[0] * this.k, this.p.n / 2 - a[1] * this.k];
  W = (w: number) => ((w * this.p.n) / 512) * this.w;
  path(q: P[], w: N, a: N = 1, erase = false) {
    const n = q.length - 1;
    let A = this.X(q[0]);
    for (let i = 0; i < n; i++) {
      const B = this.X(q[i + 1]);
      this.p.seg(
        A[0],
        A[1],
        B[0],
        B[1],
        this.W(f(w, i / n)),
        this.W(f(w, (i + 1) / n)),
        f(a, i / n),
        f(a, (i + 1) / n),
        erase,
      );
      A = B;
    }
  }
  arc(r: number | ((u: number) => number), a0: number, a1: number, w: N, a: N = 1) {
    const n = Math.max(14, Math.round(Math.abs(a1 - a0) * 1.3));
    this.path(
      Array.from({ length: n + 1 }, (_, i) => pol(f(r, i / n), a0 + ((a1 - a0) * i) / n)),
      w,
      a,
    );
  }
  circle(r: number, w: N, a: N = 1, c: P = [0, 0]) {
    const n = Math.max(40, Math.round(r * 260));
    this.path(
      Array.from({ length: n + 1 }, (_, i) => {
        const q = pol(r, (i * 360) / n);
        return [q[0] + c[0], q[1] + c[1]] as P;
      }),
      w,
      a,
    );
  }
  dot(c: P, r: number, a = 1, erase = false) {
    const q = this.X(c),
      w = r * 2 * this.k;
    this.p.seg(q[0], q[1], q[0], q[1], w, w, a, a, erase);
  }
  /** Local frame: x along the ring clockwise, y outward. */
  at(r: number, deg: number, k = 1): F {
    return (x, y) => {
      const c = pol(r, deg),
        s = Math.sin(deg * D),
        o = Math.cos(deg * D);
      return [c[0] + k * (x * o + y * s), c[1] + k * (-x * s + y * o)];
    };
  }
  fill(q: P[], a = 1) {
    const d = this.p.d;
    scan(this.p.n, q.map(this.X), (i) => {
      d[i] = Math.max(d[i], a);
    });
  }
  /** Clears a shape, so that what is drawn next lies over what was there. */
  cover(q: P[]) {
    const d = this.p.d;
    scan(this.p.n, q.map(this.X), (i) => {
      d[i] = 0;
    });
  }
  star(F: F, long: number, wide: number, a = 1, core = 0.16) {
    const pts: P[] = [],
      R = [long, wide, long, wide],
      v = [
        [0, 1],
        [1, 0],
        [0, -1],
        [-1, 0],
      ];
    for (let q = 0; q < 4; q++)
      for (let i = 0; i < 10; i++) {
        const t = i / 10,
          x = Math.cos(t * 90 * D) ** 4,
          y = Math.sin(t * 90 * D) ** 4,
          m = v[q],
          n = v[(q + 1) % 4];
        pts.push(
          F(
            m[0] * R[q] * x + n[0] * R[(q + 1) % 4] * y,
            m[1] * R[q] * x + n[1] * R[(q + 1) % 4] * y,
          ),
        );
      }
    this.fill(pts, a);
    this.dot(F(0, 0), core * long, a);
  }
  /** Pointed leaf from a to b, bowed sideways, filled. */
  leaf(F: F, a: P, b: P, wide: number, bow = 0, al = 1) {
    const n = 16,
      dx = b[0] - a[0],
      dy = b[1] - a[1],
      l = Math.hypot(dx, dy),
      nx = -dy / l,
      ny = dx / l;
    const side = (s: number) =>
      Array.from({ length: n + 1 }, (_, i) => {
        const u = i / n,
          h = Math.sin(Math.PI * u) * (bow + s * wide * (1 - 0.35 * u));
        return F(a[0] + dx * u + nx * h, a[1] + dy * u + ny * h);
      });
    this.fill([...side(1), ...side(-1).reverse()], al);
  }
  local(F: F, q: P[], w: N, a: N = 1) {
    this.path(
      (q.length > 2 ? curve(q, 12) : q).map((p) => F(p[0], p[1])),
      w,
      a,
    );
  }
  /** Averages down and softens, so that hairlines do not step when they turn. */
  done(soft = this.size > 300 ? 0.55 : 0.45) {
    const s = this.p.n / this.size;
    return this.p
      .down(s)
      .blur(soft)
      .map((v) => Math.min(1, v * 1.22));
  }
}
/** A soft picture from a function of radius and angle (0..360 clockwise from the top). */
export const light = (
  n: number,
  half: number,
  g: (r: number, a: number, x: number, y: number) => number,
) =>
  new Plane(n).map((_, x, y) => {
    const X = ((x + 0.5 - n / 2) / n) * 2 * half,
      Y = ((n / 2 - y - 0.5) / n) * 2 * half,
      r = Math.hypot(X, Y);
    return (
      g(r, (Math.atan2(X, Y) / D + 360) % 360, X, Y) *
      Math.min(1, Math.max(0, (half * 0.985 - r) / 0.1))
    );
  });
export const both = (a: Plane, b: Plane, k = 1) =>
  a.map((v, x, y) => {
    const s = b.d[y * a.n + x] * k;
    return Math.min(1, v + s * (1 - v));
  });

/** Straps: closed curves drawn as woven bands. */
export type Strap = {
  q: P[];
  h: (u: number) => number;
  draw: (p: Pen, s: Strap, i0: number, i1: number) => void;
};
export const offset = (q: P[], i: number, h: number): P => {
  const n = q.length,
    a = q[(i - 1 + n) % n],
    b = q[(i + 1) % n],
    l = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1;
  return [q[(i + n) % n][0] - ((b[1] - a[1]) / l) * h, q[(i + n) % n][1] + ((b[0] - a[0]) / l) * h];
};
export function weave(p: Pen, S: Strap[], gap: number, reach = 1) {
  const cross: { a: [number, number]; b: [number, number] }[] = [];
  const hit = (a: P, b: P, c: P, d: P) => {
    const x = (o: P, m: P, n: P) => (m[0] - o[0]) * (n[1] - o[1]) - (m[1] - o[1]) * (n[0] - o[0]);
    return x(a, b, c) * x(a, b, d) < 0 && x(c, d, a) * x(c, d, b) < 0;
  };
  for (let s = 0; s < S.length; s++)
    for (let t = s; t < S.length; t++) {
      const A = S[s].q,
        B = S[t].q;
      for (let i = 0; i < A.length; i++)
        for (let j = s === t ? i + 2 : 0; j < B.length; j++) {
          if (Math.abs(A[i][0] - B[j][0]) + Math.abs(A[i][1] - B[j][1]) > 0.12) continue;
          if (s === t && i === 0 && j === B.length - 1) continue;
          if (hit(A[i], A[(i + 1) % A.length], B[j], B[(j + 1) % B.length]))
            cross.push({ a: [s, i], b: [t, j] });
        }
    }
  for (const s of S) s.draw(p, s, 0, s.q.length);
  // Every band goes over and under in turn: number the meetings along each, then settle the bands against each other.
  const order = S.map((_, s) =>
    cross
      .flatMap((c, k) => [
        ...(c.a[0] === s ? [{ k, end: 0, i: c.a[1] }] : []),
        ...(c.b[0] === s ? [{ k, end: 1, i: c.b[1] }] : []),
      ])
      .sort((x, y) => x.i - y.i),
  );
  const flip: (number | undefined)[] = S.map(() => undefined),
    par = (s: number, k: number, end: number) =>
      order[s].findIndex((o) => o.k === k && o.end === end) % 2;
  for (let r = 0; r < S.length; r++) {
    if (flip[r] === undefined) flip[r] = 0;
    for (let g = 0; g < S.length; g++)
      cross.forEach((c, k) => {
        const [s, t] = [c.a[0], c.b[0]],
          x = par(s, k, 0),
          y = par(t, k, 1);
        if (flip[s] !== undefined && flip[t] === undefined) flip[t] = (x + flip[s]! + y + 1) % 2;
        else if (flip[t] !== undefined && flip[s] === undefined)
          flip[s] = (y + flip[t]! + x + 1) % 2;
      });
  }
  cross.forEach((c, k) => {
    const over = (par(c.a[0], k, 0) + flip[c.a[0]]!) % 2 ? c.a : c.b,
      under = over === c.a ? c.b : c.a,
      s = S[over[0]],
      U = S[under[0]],
      n = s.q.length,
      u = over[1] / n;
    const st = Math.hypot(
      s.q[over[1]][0] - s.q[(over[1] + 1) % n][0],
      s.q[over[1]][1] - s.q[(over[1] + 1) % n][1],
    );
    const d1 = [
        s.q[(over[1] + 1) % n][0] - s.q[over[1]][0],
        s.q[(over[1] + 1) % n][1] - s.q[over[1]][1],
      ],
      m = U.q.length,
      d2 = [
        U.q[(under[1] + 1) % m][0] - U.q[under[1]][0],
        U.q[(under[1] + 1) % m][1] - U.q[under[1]][1],
      ];
    const sin = Math.max(
      0.45,
      Math.abs(d1[0] * d2[1] - d1[1] * d2[0]) / Math.hypot(...(d1 as P)) / Math.hypot(...(d2 as P)),
    );
    const e = Math.ceil(((U.h(under[1] / m) + gap) * reach) / sin / st),
      mid = over[1];
    const strip = Array.from({ length: 2 * e + 1 }, (_, i) => s.q[(mid - e + i + n) % n]),
      wide = (2 * (s.h(u) + gap) * p.k) / (p.p.n / 512) / p.w;
    // cut with flat ends, so the under band stops along the over band's own edge
    for (let i = 0; i < strip.length - 1; i++) p.path([strip[i], strip[i + 1]], wide, 1, true);
    const pad = Math.ceil((((wide * p.w) / 512) * 2 * p.half) / 2 / st) + 1;
    s.draw(p, s, mid - e - pad, mid + e + pad);
  });
}
export const loop = (n: number, g: (t: number) => P) =>
  Array.from({ length: n }, (_, i) => g(i / n));
/** z = a e^(i k1 t) + b e^(-i k2 t): star-like knots with k1 + k2 points, the first at `turn` degrees. */
export const knot = (k1: number, k2: number, a: number, b: number, turn = 0, n = 900) =>
  loop(n, (t) => {
    const x = a * Math.sin(k1 * t * 2 * Math.PI) - b * Math.sin(k2 * t * 2 * Math.PI),
      y = a * Math.cos(k1 * t * 2 * Math.PI) + b * Math.cos(k2 * t * 2 * Math.PI),
      c = Math.cos(turn * D),
      s = Math.sin(turn * D);
    return [x * c + y * s, -x * s + y * c];
  });

export const bloom = (a: Plane, half: number, k = [0.6, 0.6, 0.5], s = [1.8, 5, 13]) => {
  const m = a.n > 256 ? a.down(2) : a,
    q = m.n / 512,
    b = s.map((v) => m.blur(v * q));
  return light(m.n, half, () => 1).map((v, x, y) => {
    const i = y * m.n + x;
    return v * Math.min(1, k[0] * b[0].d[i] + k[1] * b[1].d[i] + k[2] * b[2].d[i]);
  });
};
/** The shimmer's wedge of light: one broad ray, and a faint narrow one across from it. */
export const wedge = (n: number, wide = 42) =>
  light(n, 1, (_r, a) => {
    const d = Math.min(a, 360 - a);
    return d < wide ? Math.cos((d / wide) * 90 * D) ** 2 : 0;
  });
/** Soft cloud for the veil: noise that has no seam, light around a middle gray. */
export function veil(n: number, seed: number, lo: number, freq = 5) {
  const h = (x: number, y: number) => {
    const s = Math.sin(x * 127.1 + y * 311.7 + seed * 74.7) * 43758.5453;
    return s - Math.floor(s);
  };
  const g = (x: number, y: number) => {
    const X = Math.floor(x),
      Y = Math.floor(y),
      s = (t: number) => t * t * t * (t * (t * 6 - 15) + 10),
      u = s(x - X),
      v = s(y - Y);
    return (
      (h(X, Y) * (1 - u) + h(X + 1, Y) * u) * (1 - v) +
      (h(X, Y + 1) * (1 - u) + h(X + 1, Y + 1) * u) * v
    );
  };
  return light(n, 1, (_r, _a, x, y) => {
    const wx = g(x * freq * 0.7 + 3, y * freq * 0.7) * 1.1,
      wy = g(x * freq * 0.7, y * freq * 0.7 + 8) * 1.1,
      v =
        0.62 * g(x * freq + 9 + wx, y * freq + 9 + wy) +
        0.38 * g(x * freq * 2.1 + wy, y * freq * 2.1 + wx + 20);
    return lo + (1 - lo) * ss(0.3, 0.68, v);
  });
}
export const spark = (n: number, long = 0.96, across = 0.7, diag = 0.38) =>
  light(n, 1, (r, _a, x, y) => {
    const ray = (u: number, v: number, l: number, w: number) =>
        Math.exp(-((v / (w * (1 - Math.min(1, Math.abs(u) / l)) + 1e-4)) ** 2)) *
        Math.max(0, 1 - Math.abs(u) / l),
      q = Math.SQRT1_2;
    return Math.min(
      1,
      ray(y, x, long, 0.07) +
        ray(x, y, across, 0.06) +
        0.5 * ray((x + y) * q, (x - y) * q, diag, 0.06) +
        0.5 * ray((x - y) * q, (x + y) * q, diag, 0.06) +
        1.1 * Math.exp(-((r / 0.12) ** 2)) +
        0.3 * Math.exp(-((r / 0.36) ** 2)),
    );
  });
/** The largest size in pixels a layer is shown at. The veil is laid over 1.3 times the canvas; the cuts are in `shipped`. */
const SHOWN: Record<string, number> = {
  spark: 40,
  wedge: 420,
  veil: 420 * 1.3,
};
/** Shrinks and finishes the layers. */
export function shipped(art: Record<string, Plane>): Drawn {
  const out: Drawn = new Map();
  for (const [k, p] of Object.entries(art)) {
    const glow = k.endsWith("-glow"),
      soft = glow || /halo|wedge|veil/.test(k);
    const px = SHOWN[k] ?? (k.endsWith("-mid") ? 290 : k.endsWith("-small") ? 165 : 440);
    const kept = shrink(
      { size: p.n, alpha: Float32Array.from(p.d, (v) => clamp(v) * 255) },
      Math.round(px),
      glow ? 32 : soft ? 8 : 5,
    );
    const q = new Plane(kept.size);
    q.d = kept.alpha.map((v) => v / 255);
    const steps = glow ? 40 : soft ? 48 : k === "wings" ? 11 : 15;
    out.set(
      k,
      finish(q, (v) => stepped(v, steps), true),
    );
  }
  return out;
}
