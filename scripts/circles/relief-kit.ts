// Solid things for the class circles of the pack: shapes with height, lit like metal, stone and ice. Each gives two
// pictures: the body (where the thing is, for a deep color) and the light on it (for a pale one, laid over the body).
// Units are portrait radii with y up; angles are in degrees, clockwise from the top. The canvas is that of martial-kit.
import { clamp, type Drawn, type Layer, len, type P, Plane, pol, ss } from "./light.ts";
import { bloom, type Cut, HALF, shipped, soft } from "./martial-kit.ts";

/** Distance to a shape's edge, minus inside. It may leave a place along (u, 0 to 1) and across (v) in `hit`. */
export type Shape = (x: number, y: number) => number;
export const hit = { u: 0, v: 0 };
/** The three cuts. b = how much bolder thin lines are. */
export const LEVELS: Cut[] = [
  { size: 512, lvl: 0, b: 1 },
  { size: 256, lvl: 1, b: 1.45 },
  { size: 128, lvl: 2, b: 2.3 },
];
const N = 1024;
const K = N / 2 / HALF;

/** A closed polygon. */
export function poly(q: P[]): Shape {
  return (x, y) => {
    let d = Number.POSITIVE_INFINITY;
    let inside = false;
    for (let i = 0, j = q.length - 1; i < q.length; j = i++) {
      const [ax, ay] = q[i];
      const [bx, by] = q[j];
      const ex = bx - ax;
      const ey = by - ay;
      const wx = x - ax;
      const wy = y - ay;
      const t = clamp((wx * ex + wy * ey) / (ex * ex + ey * ey || 1e-9));
      d = Math.min(d, (wx - ex * t) ** 2 + (wy - ey * t) ** 2);
      if (ay > y !== by > y && x < ((bx - ax) * (y - ay)) / (by - ay) + ax) inside = !inside;
    }
    return inside ? -Math.sqrt(d) : Math.sqrt(d);
  };
}
/** A line with a width that changes along it. hit.u runs from start to end, hit.v is the distance to its left. */
export function ribbon(q: P[], w: (u: number) => number): Shape {
  const n = q.length - 1;
  return (x, y) => {
    let best = Number.POSITIVE_INFINITY;
    for (let i = 0; i < n; i++) {
      const [ax, ay] = q[i];
      const ex = q[i + 1][0] - ax;
      const ey = q[i + 1][1] - ay;
      const l2 = ex * ex + ey * ey || 1e-9;
      const t = clamp(((x - ax) * ex + (y - ay) * ey) / l2);
      const px = x - ax - ex * t;
      const py = y - ay - ey * t;
      const r = Math.sqrt(px * px + py * py);
      const u = (i + t) / n;
      const d = r - w(u);
      if (d < best) {
        best = d;
        hit.u = u;
        hit.v = ex * py - ey * px > 0 ? r : -r;
      }
    }
    return best;
  };
}
export const disc =
  (c: P, r: number): Shape =>
  (x, y) =>
    Math.hypot(x - c[0], y - c[1]) - r;
export const band =
  (r0: number, r1: number, c: P = [0, 0]): Shape =>
  (x, y) =>
    Math.abs(Math.hypot(x - c[0], y - c[1]) - (r0 + r1) / 2) - (r1 - r0) / 2;
/** The outline of a line with a width that changes, as a polygon. */
export function outline(q: P[], left: (u: number) => number, right = left): P[] {
  const n = q.length - 1;
  const side = (f: (u: number) => number, s: number) =>
    q.map((p, i): P => {
      const a = q[Math.max(0, i - 1)];
      const b = q[Math.min(n, i + 1)];
      const l = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1;
      const h = (f(i / n) * s) / l;
      return [p[0] - (b[1] - a[1]) * h, p[1] + (b[0] - a[0]) * h];
    });
  return [...side(left, 1), ...side(right, -1).reverse()];
}
export const steps = (n: number, f: (u: number) => P): P[] =>
  Array.from({ length: n + 1 }, (_, i) => f(i / n));
/** A frame of its own on the ring: x along it clockwise, y outward. */
export const frame = (r: number, deg: number) => {
  const c = pol(r, deg);
  const [s, o] = pol(1, deg);
  return (x: number, y: number): P => [c[0] + x * o + y * s, c[1] - x * s + y * o];
};
/** The smallest box round points: middle and half-width. */
export function around(q: P[], more = 0.08): [number, number, number] {
  const xs = q.map((p) => p[0]);
  const ys = q.map((p) => p[1]);
  const x0 = Math.min(...xs);
  const x1 = Math.max(...xs);
  const y0 = Math.min(...ys);
  const y1 = Math.max(...ys);
  return [(x0 + x1) / 2, (y0 + y1) / 2, Math.max(x1 - x0, y1 - y0) / 2 + more];
}

type At = (d: number, x: number, y: number, u: number, v: number) => number;
export type Look = {
  /** Height over the ground, in portrait radii. Without it the thing is flat. */
  h?: At;
  /** The light on a flat place. */
  base?: number;
  /** How much a slope toward the light gains, and one away from it loses. */
  dif?: number;
  spec?: number;
  /** Multiplies the light: grain, scratches, fading. */
  tone?: At;
  /** A bright line along the edge: strength and half-width. */
  rim?: number;
  rw?: number;
  /** How far round it the things below lie in its shadow. */
  gap?: number;
  body?: number | At;
  clip?: Shape;
};
/** Bevelled edges w wide, flat between them. */
export const bevel =
  (w: number, up = 1): At =>
  (d) =>
    up * Math.min(w, Math.max(0, -d));
/** Round over its whole width w (half of the thing's width). */
export const round =
  (w: number, up = 1): At =>
  (d) => {
    const t = clamp(-d / w);
    return up * w * Math.sqrt(1 - (1 - t) ** 2);
  };

export class Relief {
  body = new Plane(N);
  light = new Plane(N);
  /** sun: "ring" lights every thing from outside, so that it may turn; "top" from the top left. */
  constructor(
    public c: Cut,
    public sun: "ring" | "top" = "ring",
  ) {}
  stamp(shape: Shape, box: [number, number, number] | null, o: Look) {
    const [bx, by, br] = box ?? [0, 0, HALF - 0.01];
    const x0 = Math.max(0, Math.floor((HALF + bx - br) * K));
    const x1 = Math.min(N - 1, Math.ceil((HALF + bx + br) * K));
    const y0 = Math.max(0, Math.floor((HALF - by - br) * K));
    const y1 = Math.min(N - 1, Math.ceil((HALF - by + br) * K));
    const w = x1 - x0 + 2;
    const t = y1 - y0 + 2;
    if (w < 3 || t < 3) return this;
    const dist = new Float32Array(w * t);
    const high = new Float32Array(w * t);
    const tone = new Float32Array(w * t).fill(1);
    const solid = new Float32Array(w * t);
    const near = 2 / K;
    for (let j = 0; j < t; j++)
      for (let i = 0; i < w; i++) {
        const x = (x0 + i + 0.5) / K - HALF;
        const y = HALF - (y0 + j + 0.5) / K;
        const q = j * w + i;
        hit.u = 0;
        hit.v = 0;
        const d = shape(x, y);
        const { u, v } = hit;
        dist[q] = d;
        if (d > near) continue;
        high[q] = o.h ? o.h(d, x, y, u, v) : 0;
        if (o.tone) tone[q] = o.tone(d, x, y, u, v);
        solid[q] = typeof o.body === "function" ? o.body(d, x, y, u, v) : (o.body ?? 1);
      }
    const gap = (o.gap ?? 0) * this.c.b ** 0.5;
    const rw = (o.rw ?? 0.012) * this.c.b;
    const L = this.light.d;
    const B = this.body.d;
    for (let j = 0; j < t - 1; j++)
      for (let i = 0; i < w - 1; i++) {
        const q = j * w + i;
        const d = dist[q];
        if (d > gap && d > near) continue;
        const X = x0 + i;
        const Y = y0 + j;
        const x = (X + 0.5) / K - HALF;
        const y = HALF - (Y + 0.5) / K;
        if (o.clip && o.clip(x, y) > 0) continue;
        const p = Y * N + X;
        if (gap > 0 && d > 0) L[p] *= ss(gap * 0.3, gap, d);
        const c = clamp(0.5 - d * K);
        if (c <= 0) continue;
        const gx = (high[q + 1] - high[q]) * K;
        const gy = (high[q] - high[q + w]) * K;
        const nz = 1 / Math.sqrt(1 + gx * gx + gy * gy);
        let lx = -0.5;
        let ly = 0.62;
        if (this.sun === "ring") {
          const r = Math.hypot(x, y) || 1;
          lx = (0.66 * x - 0.42 * y) / r;
          ly = (0.66 * y + 0.42 * x) / r;
        }
        const slope = -(gx * lx + gy * ly) * nz;
        let v = (o.base ?? 0.15) + (o.dif ?? 0.9) * slope;
        if (o.spec) v += o.spec * Math.max(0, slope * 0.62 + nz * 0.78) ** 24;
        v = Math.max(0, v) * tone[q];
        if (o.rim) v += o.rim * Math.exp(-((d / rw) ** 2)) * Math.min(1, tone[q] * 1.4);
        L[p] = L[p] * (1 - c) + c * clamp(v);
        const b = c * solid[q];
        if (b > B[p]) B[p] = b;
      }
    return this;
  }
  /** A line of light. body = how much of it is in the body too. erase: engraved instead. */
  line(
    q: P[],
    w: number | ((u: number) => number),
    a: number | ((u: number) => number) = 1,
    o: { body?: number; erase?: boolean } = {},
  ) {
    const n = q.length - 1;
    const f = (v: number | ((u: number) => number), u: number) =>
      typeof v === "number" ? v : v(u);
    const X = (p: P): P => [(HALF + p[0]) * K, (HALF - p[1]) * K];
    for (let i = 0; i < n; i++) {
      const [ax, ay] = X(q[i]);
      const [bx, by] = X(q[i + 1]);
      const wa = f(w, i / n) * K * this.c.b;
      const wb = f(w, (i + 1) / n) * K * this.c.b;
      const aa = f(a, i / n);
      const ab = f(a, (i + 1) / n);
      this.light.seg(ax, ay, bx, by, wa, wb, aa, ab, o.erase);
      if (o.body && !o.erase)
        this.body.seg(ax, ay, bx, by, wa, wb, aa * o.body, ab * o.body, false);
    }
    return this;
  }
  arc(
    r: number | ((u: number) => number),
    a0: number,
    a1: number,
    w: number | ((u: number) => number),
    a: number | ((u: number) => number) = 1,
    o: { body?: number; erase?: boolean } = {},
  ) {
    const n = Math.max(8, Math.ceil(Math.abs(a1 - a0) * 0.7));
    return this.line(
      steps(n, (u) => pol(typeof r === "number" ? r : r(u), a0 + (a1 - a0) * u)),
      w,
      a,
      o,
    );
  }
  dot(c: P, r: number, a = 1, body = 0) {
    return this.line([c, [c[0] + 1e-4, c[1]]], (r * 2) / this.c.b ** 0.5, a, { body });
  }
  /** A dome: a rivet, a boss. */
  dome(c: P, r: number, o: Look = {}) {
    return this.stamp(disc(c, r), [c[0], c[1], r + 0.06], {
      h: round(r, 0.9),
      base: 0.22,
      dif: 0.95,
      spec: 0.6,
      gap: 0.018,
      ...o,
    });
  }
  /** Fades or cuts what is drawn so far. */
  fade(f: (x: number, y: number, r: number) => number) {
    for (let j = 0; j < N; j++)
      for (let i = 0; i < N; i++) {
        const q = j * N + i;
        if (this.body.d[q] === 0 && this.light.d[q] === 0) continue;
        const x = (i + 0.5) / K - HALF;
        const y = HALF - (j + 0.5) / K;
        const v = f(x, y, len([x, y]));
        this.body.d[q] *= v;
        this.light.d[q] *= v;
      }
    return this;
  }
  /** The same thing seen in a mirror. */
  mirrored() {
    const o = new Relief(this.c, this.sun);
    for (const k of ["body", "light"] as const)
      for (let j = 0; j < N; j++)
        for (let i = 0; i < N; i++) o[k].d[j * N + i] = this[k].d[j * N + N - 1 - i];
    return o;
  }
}

type Out = Record<string, { p: Plane; steps?: number }>;
/** The pictures of one thing: <name>, -mid and -small for its light, -body and -body-small, and -glow round it. */
export function thing(
  out: Out,
  name: string,
  draw: (c: Cut) => Relief,
  o: { body?: boolean; glow?: [number, number] | null; steps?: number; large?: number } = {},
) {
  LEVELS.forEach((c, i) => {
    const r = draw(c);
    const size = i === 0 ? (o.large ?? c.size) : c.size;
    if (i !== 1 || !o.large)
      out[name + ["", "-mid", "-small"][i]] = {
        p: soft(r.light.down(N / size), 0.42, 1.12),
        steps: o.steps ?? 20,
      };
    if (o.body !== false && i !== 1)
      out[`${name}-body${i ? "-small" : ""}`] = { p: r.body.down(N / (i ? 128 : 256)), steps: 12 };
    if (i === 0 && o.glow !== null)
      out[`${name}-glow`] = { p: bloom(r.light.down(4), ...(o.glow ?? [0.8, 0.8])), steps: 40 };
  });
}
export const done = (out: Out): Drawn => shipped(out);
export type { Drawn, Layer };
