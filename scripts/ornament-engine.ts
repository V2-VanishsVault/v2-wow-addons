/**
 * A small sculpting kit for the portrait ornaments, our own work. Every ornament is a list of parts
 * (outlines and ribbons) written as coordinates; each part is lit like carved metal from its distance
 * to the outline. Deterministic: no randomness, no source images.
 *
 * Space: the portrait ring's outer edge is the unit circle, y up, for a ring on the RIGHT end of a
 * bar (the bar runs off to the left). The image spans +-HALF, so the ring fills 0.45 of its half-size.
 *
 * Two pictures come out: "base" (kind tinted) and "shine" (kind highlight: white, laid
 * over it in a light tint, because multiplying by a tint can never make a highlight brighter than it).
 */
import { clamp01, mix, smoothstep } from "./texture-kit.ts";

export type Pt = readonly [number, number, number?]; // third = 1: a sharp corner
export type ShapeName = "round" | "square" | "angled";
export const HALF = 1 / 0.45;
export const EYE: Pt = [-0.0996 * 2 * HALF, 0.285 * 2 * HALF];
const SQ = 0.886;
const LEAN = 0.21;
/** Polar: degrees clockwise from the top, radius in ring radii. */
export const P = (deg: number, r: number): [number, number] => {
  const a = (deg * Math.PI) / 180;
  return [Math.sin(a) * r, Math.cos(a) * r];
};

/** How far the opening's outline is from the middle in a direction. */
function reach(shape: ShapeName, dx: number, dy: number): number {
  if (shape === "round") return 1;
  // Half-planes: left, top, bottom, and the outer side, leaning in toward the bottom when angled.
  let t = Math.min(SQ / Math.max(1e-6, Math.abs(dy)), dx < 0 ? SQ / -dx : 1e9);
  if (dx > 0) {
    if (shape === "square") t = Math.min(t, SQ / dx);
    else {
      const den = dx - LEAN * dy;
      if (den > 0) t = Math.min(t, (SQ * (1 - LEAN)) / den);
    }
  }
  return t;
}
/** Moves a point drawn round the circle to the same distance outside a square. Softened at corners. */
export function warp(shape: ShapeName, x: number, y: number): [number, number] {
  if (shape === "round") return [x, y];
  const r = Math.hypot(x, y) || 1e-6;
  const a = Math.atan2(y, x);
  let sum = 0;
  let w = 0;
  for (let i = -6; i <= 6; i++) {
    const k = Math.exp(-(i * i) / 14);
    sum += k * reach(shape, Math.cos(a + i * 0.035), Math.sin(a + i * 0.035));
    w += k;
  }
  const s = (sum / w + (r - 1)) / r;
  return [x * s, y * s];
}
/** True where the ring and the picture are: nothing is drawn there. */
export function inOpening(shape: ShapeName, x: number, y: number): boolean {
  const r = Math.hypot(x, y);
  return r < 0.975 * reach(shape, x / (r || 1), y / (r || 1));
}

/** Catmull-Rom through the points; a corner (third value 1) breaks the tangent. */
export function curve(pts: readonly Pt[], closed = true, steps = 12): [number, number][] {
  const n = pts.length;
  const out: [number, number][] = [];
  const at = (i: number) =>
    (closed ? pts[(i + n) % n] : pts[Math.max(0, Math.min(n - 1, i))]) as Pt;
  for (let i = 0; i < (closed ? n : n - 1); i++) {
    const b = at(i);
    const c = at(i + 1);
    const a = b[2] ? b : at(i - 1);
    const d = c[2] ? c : at(i + 2);
    const len = Math.hypot(c[0] - b[0], c[1] - b[1]);
    const tan = (p: Pt, q: Pt, scale: number): [number, number] => {
      const l = Math.hypot(q[0] - p[0], q[1] - p[1]) || 1;
      return [((q[0] - p[0]) / l) * len * scale, ((q[1] - p[1]) / l) * len * scale];
    };
    const m1 = tan(a, c, 1);
    const m2 = tan(b, d, 1);
    for (let k = 0; k < steps; k++) {
      const t = k / steps;
      const t2 = t * t;
      const t3 = t2 * t;
      const h1 = 2 * t3 - 3 * t2 + 1;
      const h2 = t3 - 2 * t2 + t;
      const h3 = -2 * t3 + 3 * t2;
      const h4 = t3 - t2;
      out.push([
        h1 * b[0] + h2 * m1[0] + h3 * c[0] + h4 * m2[0],
        h1 * b[1] + h2 * m1[1] + h3 * c[1] + h4 * m2[1],
      ]);
    }
  }
  if (!closed) out.push([pts[n - 1]![0], pts[n - 1]![1]]);
  return out;
}

export type Look = {
  /** The part's own brightness, 0..1. */
  tone?: number;
  /** How deep the bevel runs in from the outline. */
  bevel?: number;
  /** chisel = flat facets meeting on a ridge; round = a soft body. */
  form?: "chisel" | "round";
  /** Width of the dark line round the part. */
  ink?: number;
  shine?: number;
  /** Extra brightness by position (unwarped for ribbons: u along 0..1, v across -1..1). */
  grain?: (a: number, b: number) => number;
  /** Light the part as one swelling round this point (drawn space) instead of from its outline. */
  dome?: readonly [number, number, number];
};

const LIGHT = (() => {
  const l = [-0.45, 0.68, 0.58];
  const n = Math.hypot(...(l as [number, number, number]));
  return l.map((v) => v / n) as [number, number, number];
})();

export class Canvas {
  readonly n: number;
  readonly lum: Float32Array;
  readonly shi: Float32Array;
  readonly a: Float32Array;
  /** Where the opening is, found once per sample: 0 not asked yet, 1 outside it, 2 inside. */
  private readonly open: Uint8Array;
  constructor(
    readonly shape: ShapeName,
    readonly size = 256,
    readonly ss = 4,
  ) {
    this.n = size * ss;
    this.lum = new Float32Array(this.n * this.n);
    this.shi = new Float32Array(this.n * this.n);
    this.a = new Float32Array(this.n * this.n);
    this.open = new Uint8Array(this.n * this.n);
  }
  /** The image's half-extent in ring radii, the same for the three shapes. */
  readonly half = HALF;
  private each(box: number[], fn: (x: number, y: number, i: number) => void) {
    const { n, half } = this;
    const px = (v: number) => ((v + half) / (2 * half)) * n;
    const x0 = Math.max(0, Math.floor(px(box[0]!)));
    const x1 = Math.min(n - 1, Math.ceil(px(box[2]!)));
    const y0 = Math.max(0, Math.floor(px(-box[3]!)));
    const y1 = Math.min(n - 1, Math.ceil(px(-box[1]!)));
    for (let j = y0; j <= y1; j++)
      for (let i = x0; i <= x1; i++) {
        const k = j * n + i;
        if (this.open[k] === 2) continue;
        const x = ((i + 0.5) / n) * 2 * half - half;
        const y = half - ((j + 0.5) / n) * 2 * half;
        if (this.open[k] === 0) {
          this.open[k] = inOpening(this.shape, x, y) ? 2 : 1;
          if (this.open[k] === 2) continue;
        }
        fn(x, y, k);
      }
  }
  private put(
    i: number,
    nx: number,
    ny: number,
    nz: number,
    look: Look,
    extra: number,
    edge: number,
  ) {
    const tone = look.tone ?? 0.8;
    const l = Math.max(0, nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]);
    // A cool bounce from below right keeps the shaded side colored after the tint.
    const bounce = Math.max(0, nx * 0.6 - ny * 0.6) * 0.22;
    // Lifted midtones: the tint multiplies this gray, so a mid gray would halve the player's color.
    // Creases stay dark (v near 0) and a lit face stops short of white to keep the modelling.
    const raw = Math.min(1.15, tone * (0.36 + 0.84 * l + bounce) * extra);
    let v = 0.97 * (raw / 1.15) ** 0.48;
    const spec = Math.max(0, 2 * l * nz - LIGHT[2]);
    let s =
      (look.shine ?? 0.7) *
      (spec ** 9 * 0.95 + smoothstep(0.82, 1, l) * 0.16) *
      Math.min(1.2, extra);
    const ink = look.ink ?? 0.022;
    const k = smoothstep(ink * 0.55, ink * 1.25, edge);
    v = mix(0.09, v, k);
    s *= k;
    this.lum[i] = clamp01(v);
    this.shi[i] = clamp01(s);
    this.a[i] = 1;
  }

  /** A closed outline. */
  part(pts: readonly Pt[], look: Look = {}, smoothCurve = true) {
    const raw = smoothCurve ? curve(pts) : dense(pts);
    const poly = raw.map(([x, y]) => warp(this.shape, x, y));
    const m = poly.length;
    // The outline as flat arrays, from its last point round to its last point: m edges.
    const xs = Float64Array.from([poly[m - 1]!, ...poly], (p) => p[0]);
    const ys = Float64Array.from([poly[m - 1]!, ...poly], (p) => p[1]);
    const box = bounds(poly, 0);
    const bevel = look.bevel ?? 0.12;
    this.each(box, (x, y, i) => {
      // Most samples of the box are outside, so the cheap test runs alone first.
      let inside = false;
      for (let k = 0; k < m; k++) {
        const ay = ys[k]!;
        const cy = ys[k + 1]!;
        if (ay > y !== cy > y && x < ((xs[k + 1]! - xs[k]!) * (y - ay)) / (cy - ay) + xs[k]!)
          inside = !inside;
      }
      if (!inside) return;
      let best = 1e9;
      let bx = 0;
      let by = 0;
      for (let k = 0; k < m; k++) {
        const ax = xs[k]!;
        const ay = ys[k]!;
        const ex = xs[k + 1]! - ax;
        const ey = ys[k + 1]! - ay;
        const t = clamp01(((x - ax) * ex + (y - ay) * ey) / (ex * ex + ey * ey || 1));
        const qx = ax + ex * t;
        const qy = ay + ey * t;
        const d = (x - qx) * (x - qx) + (y - qy) * (y - qy);
        if (d < best) {
          best = d;
          bx = qx;
          by = qy;
        }
      }
      const d = Math.sqrt(best) || 1e-6;
      const ox = (bx - x) / d;
      const oy = (by - y) / d;
      const t = clamp01(d / bevel);
      if (look.dome) {
        const [cx, cy] = warp(this.shape, look.dome[0], look.dome[1]);
        let nx = (x - cx) / look.dome[2];
        let ny = (y - cy) / look.dome[2];
        const l = Math.max(1, Math.hypot(nx, ny) / 0.93);
        nx /= l;
        ny /= l;
        this.put(i, nx, ny, Math.sqrt(1 - nx * nx - ny * ny), look, look.grain?.(x, y) ?? 1, d);
        return;
      }
      const tilt =
        look.form === "chisel"
          ? 0.62 * (1 - smoothstep(0.92, 1, t))
          : 0.92 * Math.sqrt(1 - t) * (1 - 0.3 * t);
      this.put(
        i,
        ox * tilt,
        oy * tilt,
        Math.sqrt(1 - tilt * tilt),
        look,
        look.grain?.(x, y) ?? 1,
        d,
      );
    });
  }

  /** A tapering body along a line. width is the half-width at 0..1 along it. */
  ribbon(pts: readonly Pt[], width: (u: number) => number, look: Look = {}) {
    const line = curve(pts, false, 14).map(([x, y]) => warp(this.shape, x, y));
    const at = [0];
    for (let i = 1; i < line.length; i++)
      at.push(
        at[i - 1]! + Math.hypot(line[i]![0] - line[i - 1]![0], line[i]![1] - line[i - 1]![1]),
      );
    const total = at[at.length - 1]!;
    let wide = 0;
    for (let i = 0; i <= 40; i++) wide = Math.max(wide, width(i / 40));
    // How far a sample may be from the line and still be in the body, squared, with some to spare.
    const far = (wide * 1.1) ** 2;
    const reachOut = wide * 1.1;
    const n = line.length;
    const xs = Float64Array.from(line, (p) => p[0]);
    const ys = Float64Array.from(line, (p) => p[1]);
    this.each(bounds(line, wide), (x, y, i) => {
      let best = 1e9;
      let u = 0;
      let nx = 0;
      let ny = 0;
      let side = 1;
      for (let k = 1; k < n; k++) {
        const ay = ys[k - 1]!;
        const cy = ys[k]!;
        if ((y - ay > reachOut && y - cy > reachOut) || (ay - y > reachOut && cy - y > reachOut))
          continue;
        const ax = xs[k - 1]!;
        const cx = xs[k]!;
        if ((x - ax > reachOut && x - cx > reachOut) || (ax - x > reachOut && cx - x > reachOut))
          continue;
        const ex = cx - ax;
        const ey = cy - ay;
        const t = clamp01(((x - ax) * ex + (y - ay) * ey) / (ex * ex + ey * ey || 1));
        const dx = x - ax - ex * t;
        const dy = y - ay - ey * t;
        // Too far to be in the body, or to beat the nearest piece so far, however wide it is here.
        if (dx * dx + dy * dy > far * Math.min(1, best * best)) continue;
        const uu = (at[k - 1]! + (at[k]! - at[k - 1]!) * t) / total;
        const d = Math.hypot(dx, dy) / Math.max(1e-4, width(uu));
        if (d < best) {
          best = d;
          u = uu;
          const l = Math.hypot(dx, dy) || 1e-6;
          nx = dx / l;
          ny = dy / l;
          side = ex * dy - ey * dx > 0 ? 1 : -1;
        }
      }
      if (best >= 1) return;
      const tilt = 0.95 * best ** 1.4;
      const edge = (1 - best) * width(u);
      this.put(
        i,
        nx * tilt,
        ny * tilt,
        Math.sqrt(1 - tilt * tilt),
        look,
        look.grain?.(u, side * best) ?? 1,
        edge,
      );
    });
  }

  /** An angry eye: a bright almond with a slit, tilted down toward the snout. */
  eye(at: Pt, r: number, tilt = 0.5) {
    const [cx, cy] = warp(this.shape, at[0], at[1]);
    const ca = Math.cos(tilt);
    const sa = Math.sin(tilt);
    this.each([cx - 2 * r, cy - 2 * r, cx + 2 * r, cy + 2 * r], (x, y, i) => {
      const u = ((x - cx) * ca + (y - cy) * sa) / (r * 1.45);
      const v = (-(x - cx) * sa + (y - cy) * ca) / r;
      const lid = v > 0 ? 0.5 * (1 - u * u) : 0.85 * (1 - u * u);
      const d = lid - Math.abs(v); // inside the almond
      const t = smoothstep(0, 0.14, d);
      if (d < -0.28 || Math.abs(u) > 1.25) return;
      const slit = smoothstep(0.13, 0.24, Math.abs(u + 0.02) + Math.abs(v) * 0.12);
      this.lum[i] = mix(0.05, mix(0.08, 1, slit), t);
      this.shi[i] = t * slit * 0.62;
    });
  }

  /** A hard white point of light. */
  glint(at: Pt, r: number) {
    const [cx, cy] = warp(this.shape, at[0], at[1]);
    this.each([cx - r, cy - r, cx + r, cy + r], (x, y, i) => {
      const k = 1 - smoothstep(0.4, 1, Math.hypot(x - cx, y - cy) / r);
      this.shi[i] = Math.max(this.shi[i]!, k);
    });
  }

  /** The dark socket and the gem at a point: the spot DaylightUI lights under threat. */
  gem(at: Pt, r: number, look: Look = {}) {
    const [cx, cy] = warp(this.shape, at[0], at[1]);
    this.each([cx - r, cy - r, cx + r, cy + r], (x, y, i) => {
      const dx = (x - cx) / r;
      const dy = (y - cy) / r;
      const d = Math.hypot(dx, dy);
      if (d >= 1) return;
      const low = smoothstep(-0.4, 0.75, dx * 0.45 - dy * 0.7);
      const t = 1 - smoothstep(0.62, 0.78, d);
      this.lum[i] = mix(0.06, mix(0.62, 1, low) * (look.tone ?? 1), t);
      this.shi[i] = Math.max(
        t * low * 0.55,
        1 - smoothstep(0.16, 0.3, Math.hypot(dx + 0.25, dy - 0.28)),
      );
      this.a[i] = 1;
    });
  }

  /** Averages down to the final size: base (gray) and shine (white), straight alpha. */
  finish(): { size: number; base: Uint8Array; shine: Uint8Array } {
    const { size, ss, n } = this;
    const base = new Uint8Array(size * size * 4);
    const shine = new Uint8Array(size * size * 4).fill(255);
    for (let y = 0; y < size; y++)
      for (let x = 0; x < size; x++) {
        let a = 0;
        let l = 0;
        let s = 0;
        for (let j = 0; j < ss; j++)
          for (let i = 0; i < ss; i++) {
            const k = (y * ss + j) * n + x * ss + i;
            a += this.a[k]!;
            l += this.lum[k]! * this.a[k]!;
            s += this.shi[k]! * this.a[k]!;
          }
        const o = (y * size + x) * 4;
        const g = a > 0 ? Math.round((l / a) * 255) : 0;
        base[o] = base[o + 1] = base[o + 2] = g;
        base[o + 3] = Math.round((a / (ss * ss)) * 255);
        shine[o + 3] = Math.round((s / (ss * ss)) * 255);
      }
    return { size, base, shine };
  }
}

function dense(pts: readonly Pt[]): [number, number][] {
  const out: [number, number][] = [];
  pts.forEach((p, i) => {
    const q = pts[(i + 1) % pts.length]!;
    for (let k = 0; k < 6; k++) out.push([mix(p[0], q[0], k / 6), mix(p[1], q[1], k / 6)]);
  });
  return out;
}
function bounds(pts: readonly (readonly [number, number])[], pad: number): number[] {
  let [a, b, c, d] = [1e9, 1e9, -1e9, -1e9];
  for (const [x, y] of pts) {
    a = Math.min(a, x);
    b = Math.min(b, y);
    c = Math.max(c, x);
    d = Math.max(d, y);
  }
  return [a - pad, b - pad, c + pad, d + pad];
}
