// A small vector rasterizer: every shape is an analytic distance, merged by "brightest wins",
// drawn on a 4x grid with antialiased edges and then averaged down. No dependencies.
export type P = [number, number];
export type W = [number, number, number, number?]; // x, y, width, brightness
export const HALF = 2.2; // canvas half width, in portrait radii
const clamp = (v: number, a = 0, b = 1) => Math.max(a, Math.min(b, v));

export class Field {
  n: number;
  k: number;
  d: Float32Array;
  constructor(
    public size = 512,
    public ss = 4,
  ) {
    this.n = size * ss;
    this.k = this.n / (2 * HALF);
    this.d = new Float32Array(this.n * this.n);
  }
  private box(
    x0: number,
    y0: number,
    x1: number,
    y1: number,
    sd: (x: number, y: number) => number,
    val: number,
    erase = false,
  ) {
    const { n, k, d } = this,
      p = 2 / k;
    const ax = Math.max(0, Math.floor((x0 - p + HALF) * k)),
      bx = Math.min(n - 1, Math.ceil((x1 + p + HALF) * k));
    const ay = Math.max(0, Math.floor((HALF - y1 - p) * k)),
      by = Math.min(n - 1, Math.ceil((HALF - y0 + p) * k));
    for (let j = ay; j <= by; j++)
      for (let i = ax; i <= bx; i++) {
        const c = clamp(0.5 - sd((i + 0.5) / k - HALF, HALF - (j + 0.5) / k) * k);
        if (c <= 0) continue;
        const o = j * n + i;
        if (erase) d[o] *= 1 - c * val;
        else if (c * val > d[o]) d[o] = c * val;
      }
  }
  seg(a: W, b: W, v = 1) {
    const [ax, ay, aw, av = 1] = a,
      [bx, by, bw, bv = 1] = b,
      m = Math.max(aw, bw) / 2;
    const dx = bx - ax,
      dy = by - ay,
      l = dx * dx + dy * dy || 1e-12;
    this.box(
      Math.min(ax, bx) - m,
      Math.min(ay, by) - m,
      Math.max(ax, bx) + m,
      Math.max(ay, by) + m,
      (x, y) => {
        const t = clamp(((x - ax) * dx + (y - ay) * dy) / l);
        return Math.hypot(x - ax - dx * t, y - ay - dy * t) - (aw + (bw - aw) * t) / 2;
      },
      (v * (av + bv)) / 2,
    );
  }
  /** Wipes a strip along a path, for the gap where one line passes under another. */
  cut(p: P[], w: number) {
    for (let i = 1; i < p.length; i++) {
      const [a, b] = [p[i - 1], p[i]],
        dx = b[0] - a[0],
        dy = b[1] - a[1],
        l = dx * dx + dy * dy || 1e-12,
        m = w / 2;
      this.box(
        Math.min(a[0], b[0]) - m,
        Math.min(a[1], b[1]) - m,
        Math.max(a[0], b[0]) + m,
        Math.max(a[1], b[1]) + m,
        (x, y) => {
          const t = clamp(((x - a[0]) * dx + (y - a[1]) * dy) / l);
          return Math.hypot(x - a[0] - dx * t, y - a[1] - dy * t) - m;
        },
        1,
        true,
      );
    }
  }
  over(o: Field) {
    for (let i = 0; i < this.d.length; i++) if (o.d[i] > this.d[i]) this.d[i] = o.d[i];
  }
  path(p: W[], v = 1) {
    for (let i = 1; i < p.length; i++) this.seg(p[i - 1], p[i], v);
  }
  disc(x: number, y: number, r: number, v = 1) {
    this.box(x - r, y - r, x + r, y + r, (a, b) => Math.hypot(a - x, b - y) - r, v);
  }
  clear(x: number, y: number, r: number, v = 1) {
    this.box(x - r, y - r, x + r, y + r, (a, b) => Math.hypot(a - x, b - y) - r, v, true);
  }
  ring(x: number, y: number, r: number, w: number, v = 1) {
    this.box(
      x - r - w,
      y - r - w,
      x + r + w,
      y + r + w,
      (a, b) => Math.abs(Math.hypot(a - x, b - y) - r) - w / 2,
      v,
    );
  }
  /** Disc minus a disc shifted along `dir` (radians, 0 = right). */
  crescent(x: number, y: number, r: number, dir: number, shift = 0.45, cut = 0.88, v = 1) {
    const cx = x + Math.cos(dir) * r * shift,
      cy = y + Math.sin(dir) * r * shift;
    this.box(
      x - r,
      y - r,
      x + r,
      y + r,
      (a, b) => Math.max(Math.hypot(a - x, b - y) - r, r * cut - Math.hypot(a - cx, b - cy)),
      v,
    );
  }
  /** Four-pointed star with hollow sides. */
  star(x: number, y: number, r: number, rot = 0, v = 1, long = 1) {
    const c = Math.cos(rot),
      s = Math.sin(rot);
    this.box(
      x - r * long,
      y - r * long,
      x + r * long,
      y + r * long,
      (a, b) => {
        const u = Math.abs((a - x) * c + (b - y) * s) / r,
          w = Math.abs(-(a - x) * s + (b - y) * c) / (r * long);
        return (Math.sqrt(u) + Math.sqrt(w) - 1) * r * 0.45;
      },
      v,
    );
  }
  down(): Float32Array {
    const { size, ss, n, d } = this,
      out = new Float32Array(size * size);
    for (let y = 0; y < size; y++)
      for (let x = 0; x < size; x++) {
        let s = 0;
        for (let j = 0; j < ss; j++)
          for (let i = 0; i < ss; i++) s += d[(y * ss + j) * n + x * ss + i];
        out[y * size + x] = s / (ss * ss);
      }
    return out;
  }
}
export function blur(src: Float32Array, n: number, sigma: number): Float32Array {
  const r = Math.ceil(sigma * 3),
    g = Array.from({ length: 2 * r + 1 }, (_, i) =>
      Math.exp(-((i - r) ** 2) / (2 * sigma * sigma)),
    );
  const s = g.reduce((a, b) => a + b);
  let a = src;
  for (const [sx, sy] of [
    [1, n],
    [n, 1],
  ]) {
    const o = new Float32Array(n * n);
    for (let j = 0; j < n; j++)
      for (let i = 0; i < n; i++) {
        let v = 0;
        for (let t = -r; t <= r; t++) {
          const q = i + t;
          if (q >= 0 && q < n) v += a[j * sy + q * sx] * g[t + r];
        }
        o[j * sy + i * sx] = v / s;
      }
    a = o;
  }
  return a;
}
/** 8-bit alpha, the outermost texels clear. */
export function bytes(a: Float32Array, n: number): Uint8Array {
  const p = new Uint8Array(n * n);
  for (let i = 0; i < n * n; i++) {
    const x = i % n,
      y = (i / n) | 0;
    p[i] = x && y && x < n - 1 && y < n - 1 ? Math.round(clamp(a[i]) * 255) : 0;
  }
  return p;
}
