// Small vector rasteriser: tapered round strokes with exact edge coverage on a supersampled float plane.
export type P = [number, number];
export const TAU = Math.PI * 2;
export const polar = (r: number, deg: number): P => [
  r * Math.cos((deg * Math.PI) / 180),
  r * Math.sin((deg * Math.PI) / 180),
]; // y up

export class Plane {
  d: Float32Array;
  constructor(
    public n: number,
    public half: number,
  ) {
    this.d = new Float32Array(n * n);
  } // half = canvas half width in R
  get k() {
    return this.n / 2 / this.half;
  }
  // Stroke piece from a to b; w = full widths in R. mode: 1 = lighten to alpha, 0 = erase
  seg(a: P, b: P, wa: number, wb: number, al = 1, erase = false) {
    const { n, k, d } = this,
      c = n / 2;
    const ax = c + a[0] * k,
      ay = c - a[1] * k,
      bx = c + b[0] * k,
      by = c - b[1] * k;
    const ra = (wa * k) / 2,
      rb = (wb * k) / 2,
      m = Math.max(ra, rb) + 1.5;
    const x0 = Math.max(0, Math.floor(Math.min(ax, bx) - m)),
      x1 = Math.min(n - 1, Math.ceil(Math.max(ax, bx) + m));
    const y0 = Math.max(0, Math.floor(Math.min(ay, by) - m)),
      y1 = Math.min(n - 1, Math.ceil(Math.max(ay, by) + m));
    const dx = bx - ax,
      dy = by - ay,
      L = dx * dx + dy * dy || 1e-9;
    for (let y = y0; y <= y1; y++)
      for (let x = x0; x <= x1; x++) {
        const px = x + 0.5 - ax,
          py = y + 0.5 - ay;
        const t = Math.max(0, Math.min(1, (px * dx + py * dy) / L));
        const cov = ra + (rb - ra) * t + 0.5 - Math.hypot(px - dx * t, py - dy * t);
        if (cov <= 0) continue;
        const v = Math.min(1, cov) * al,
          i = y * n + x;
        if (erase) d[i] *= 1 - v;
        else if (v > d[i]) d[i] = v;
      }
  }
  path(
    p: P[],
    w: number | ((t: number, i: number) => number),
    al: number | ((t: number) => number) = 1,
    erase = false,
  ) {
    const m = p.length - 1;
    const W = typeof w === "number" ? () => w : w,
      A = typeof al === "number" ? () => al : al;
    for (let i = 0; i < m; i++)
      this.seg(p[i], p[i + 1], W(i / m, i), W((i + 1) / m, i + 1), A((i + 0.5) / m), erase);
  }
  arc(
    r: number,
    a0: number,
    a1: number,
    w: number | ((t: number) => number),
    al: number | ((t: number) => number) = 1,
    c: P = [0, 0],
  ) {
    const s = Math.max(8, Math.ceil((Math.abs(a1 - a0) * r) / 1.5)),
      p: P[] = [];
    for (let i = 0; i <= s; i++) {
      const q = polar(r, a0 + ((a1 - a0) * i) / s);
      p.push([q[0] + c[0], q[1] + c[1]]);
    }
    this.path(p, w, al);
  }
  circle(c: P, r: number, w: number, al = 1) {
    this.arc(r, 0, 360, w, al, c);
  }
  disc(c: P, r: number, al = 1, erase = false) {
    this.seg(c, c, r * 2, r * 2, al, erase);
  }
  // Four-point star: arms with hollow sides; the arm along rot is the long one
  star(c: P, r: number, rot = 0, al = 1, fat = 0.2, side = 0.6) {
    for (let i = 0; i < 4; i++) {
      const L = i % 2 ? r * side : r,
        e = polar(L, rot + i * 90),
        p: P[] = [];
      for (let j = 0; j <= 24; j++) p.push([c[0] + (e[0] * j) / 24, c[1] + (e[1] * j) / 24]);
      this.path(p, (t) => r * fat * (1 - t) ** 2.2 + 0.006 * (1 - t), al);
    }
  }
  // Crescent opening towards deg
  moon(c: P, r: number, deg: number, al = 1) {
    const p: P[] = [];
    for (let i = 0; i <= 40; i++) {
      const q = polar(r, deg + 38 + (284 * i) / 40);
      p.push([c[0] + q[0], c[1] + q[1]]);
    }
    this.path(p, (t) => 0.003 + r * 0.62 * Math.sin(Math.PI * t) ** 1.2, al);
  }
  // Multiply by a function of the radius: works at any turn, so one layer can duck under another's ring
  radial(f: (r: number) => number) {
    const { n, k, d } = this;
    for (let y = 0; y < n; y++)
      for (let x = 0; x < n; x++)
        if (d[y * n + x]) d[y * n + x] *= f(Math.hypot(x + 0.5 - n / 2, y + 0.5 - n / 2) / k);
  }
  down(f: number) {
    const o = new Plane(this.n / f, this.half),
      m = o.n;
    for (let y = 0; y < m; y++)
      for (let x = 0; x < m; x++) {
        let s = 0;
        for (let j = 0; j < f; j++)
          for (let i = 0; i < f; i++) s += this.d[(y * f + j) * this.n + x * f + i];
        o.d[y * m + x] = s / f / f;
      }
    return o;
  }
}
export function blur(src: Float32Array, n: number, sigma: number) {
  const r = Math.ceil(sigma * 3),
    g: number[] = [];
  let s = 0;
  for (let i = -r; i <= r; i++) {
    const v = Math.exp((-i * i) / 2 / sigma / sigma);
    g.push(v);
    s += v;
  }
  let a = src;
  for (const [sx, sy] of [
    [1, 0],
    [0, 1],
  ]) {
    const o = new Float32Array(n * n);
    for (let y = 0; y < n; y++)
      for (let x = 0; x < n; x++) {
        let v = 0;
        for (let i = -r; i <= r; i++) {
          const X = x + i * sx,
            Y = y + i * sy;
          if (X >= 0 && Y >= 0 && X < n && Y < n) v += a[Y * n + X] * g[i + r];
        }
        o[y * n + x] = v / s;
      }
    a = o;
  }
  return a;
}
