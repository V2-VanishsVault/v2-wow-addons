// A small light-drawing rasterizer: every mark is a chain of round-ended segments with varying width and alpha.
export type P = [number, number];
export class Plane {
  d: Float32Array;
  constructor(public n: number) {
    this.d = new Float32Array(n * n);
  }
  /** One tapered capsule; coordinates in pixels of this plane. erase: takes light away instead. */
  seg(
    ax: number,
    ay: number,
    bx: number,
    by: number,
    wa: number,
    wb: number,
    aa: number,
    ab: number,
    erase = false,
  ) {
    const n = this.n,
      m = Math.max(wa, wb) / 2 + 1.5;
    const x0 = Math.max(0, Math.floor(Math.min(ax, bx) - m)),
      x1 = Math.min(n - 1, Math.ceil(Math.max(ax, bx) + m));
    const y0 = Math.max(0, Math.floor(Math.min(ay, by) - m)),
      y1 = Math.min(n - 1, Math.ceil(Math.max(ay, by) + m));
    const dx = bx - ax,
      dy = by - ay,
      l2 = dx * dx + dy * dy || 1e-9;
    for (let y = y0; y <= y1; y++)
      for (let x = x0; x <= x1; x++) {
        const px = x + 0.5 - ax,
          py = y + 0.5 - ay,
          t = Math.max(0, Math.min(1, (px * dx + py * dy) / l2));
        const e = (wa + (wb - wa) * t) / 2 - Math.hypot(px - t * dx, py - t * dy) + 0.5;
        if (e <= 0) continue;
        const c = Math.min(1, e) * (aa + (ab - aa) * t),
          i = y * n + x;
        if (erase) this.d[i] *= 1 - c;
        else if (c > this.d[i]) this.d[i] = c;
      }
  }
  poly(pts: P[], a = 1) {
    // even-odd fill, 4 x 4 samples
    let y0 = 1e9,
      y1 = -1e9,
      x0 = 1e9,
      x1 = -1e9;
    for (const [x, y] of pts) {
      y0 = Math.min(y0, y);
      y1 = Math.max(y1, y);
      x0 = Math.min(x0, x);
      x1 = Math.max(x1, x);
    }
    for (let y = Math.max(0, Math.floor(y0)); y <= Math.min(this.n - 1, y1); y++)
      for (let x = Math.max(0, Math.floor(x0)); x <= Math.min(this.n - 1, x1); x++) {
        let c = 0;
        for (let s = 0; s < 16; s++) {
          const px = x + ((s % 4) + 0.5) / 4,
            py = y + ((s >> 2) + 0.5) / 4;
          let inside = false;
          for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) {
            const [xi, yi] = pts[i],
              [xj, yj] = pts[j];
            if (yi > py !== yj > py && px < ((xj - xi) * (py - yi)) / (yj - yi) + xi)
              inside = !inside;
          }
          if (inside) c++;
        }
        const v = (c / 16) * a,
          i = y * this.n + x;
        if (v > this.d[i]) this.d[i] = v;
      }
  }
  down(k: number) {
    const m = this.n / k,
      o = new Plane(m);
    for (let y = 0; y < m; y++)
      for (let x = 0; x < m; x++) {
        let s = 0;
        for (let j = 0; j < k; j++)
          for (let i = 0; i < k; i++) s += this.d[(y * k + j) * this.n + x * k + i];
        o.d[y * m + x] = s / k / k;
      }
    return o;
  }
  blur(sigma: number) {
    const n = this.n,
      r = Math.ceil(sigma * 3),
      k = Array.from({ length: 2 * r + 1 }, (_, i) =>
        Math.exp(-((i - r) ** 2) / 2 / sigma / sigma),
      ),
      t = k.reduce((a, b) => a + b);
    let src = this.d;
    for (const [sx, sy] of [
      [1, 0],
      [0, 1],
    ]) {
      const out = new Float32Array(n * n);
      for (let y = 0; y < n; y++)
        for (let x = 0; x < n; x++) {
          let s = 0;
          for (let i = -r; i <= r; i++) {
            const X = x + i * sx,
              Y = y + i * sy;
            if (X >= 0 && Y >= 0 && X < n && Y < n) s += src[Y * n + X] * k[i + r];
          }
          out[y * n + x] = s / t;
        }
      src = out;
    }
    const o = new Plane(n);
    o.d = src as Float32Array<ArrayBuffer>;
    return o;
  }
  map(f: (v: number, x: number, y: number) => number) {
    const o = new Plane(this.n);
    for (let i = 0; i < this.d.length; i++)
      o.d[i] = f(this.d[i], i % this.n, Math.floor(i / this.n));
    return o;
  }
  /** Bilinear, no mipmaps: what the client does with a PNG or TGA. */
  at(x: number, y: number) {
    x -= 0.5;
    y -= 0.5;
    const n = this.n,
      X = Math.floor(x),
      Y = Math.floor(y),
      u = x - X,
      v = y - Y;
    const g = (a: number, b: number) =>
      a < 0 || b < 0 || a >= n || b >= n ? 0 : this.d[b * n + a];
    return (
      (g(X, Y) * (1 - u) + g(X + 1, Y) * u) * (1 - v) +
      (g(X, Y + 1) * (1 - u) + g(X + 1, Y + 1) * u) * v
    );
  }
}
export const bytes = (p: Plane): Uint8Array =>
  Uint8Array.from(p.d, (v) => Math.round(Math.max(0, Math.min(1, v)) * 255));
/** Smooth curve through points (centripetal Catmull-Rom). */
export function curve(p: P[], step = 14): P[] {
  const q: P[] = [
      [2 * p[0][0] - p[1][0], 2 * p[0][1] - p[1][1]],
      ...p,
      [2 * p.at(-1)![0] - p.at(-2)![0], 2 * p.at(-1)![1] - p.at(-2)![1]],
    ],
    out: P[] = [];
  for (let i = 0; i < q.length - 3; i++) {
    const [a, b, c, d] = q.slice(i, i + 4),
      T = (u: P, v: P) => Math.sqrt(Math.hypot(u[0] - v[0], u[1] - v[1])) || 1e-6;
    const t1 = T(a, b),
      t2 = t1 + T(b, c),
      t3 = t2 + T(c, d);
    for (let s = 0; s < step; s++) {
      const t = t1 + ((t2 - t1) * s) / step,
        L = (u: P, v: P, x: number, y: number): P => [
          (u[0] * (y - t) + v[0] * (t - x)) / (y - x),
          (u[1] * (y - t) + v[1] * (t - x)) / (y - x),
        ];
      const A = L(a, b, 0, t1),
        B = L(b, c, t1, t2),
        C = L(c, d, t2, t3);
      out.push(L(L(A, B, 0, t2), L(B, C, t1, t3), t1, t2));
    }
  }
  out.push(p.at(-1)!);
  return out;
}
