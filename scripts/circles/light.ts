// What the class circles share. Units are portrait radii with y up; angles are in degrees, clockwise from the top.
import type { P, Plane } from "./summoner-raster.ts";

export { curve, type P, Plane } from "./summoner-raster.ts";

/** A layer as it ships: a square picture's 8-bit alpha. */
export type Layer = { size: number; alpha: Uint8Array };
/** A design's layers by name, without the design's own name in front. */
export type Drawn = Map<string, Layer>;

export const D = Math.PI / 180;
export const pol = (r: number, deg: number): P => [r * Math.sin(deg * D), r * Math.cos(deg * D)];
export const len = (p: P) => Math.hypot(p[0], p[1]);
export const clamp = (v: number, a = 0, b = 1) => Math.max(a, Math.min(b, v));
/** Smoothstep: 0 below a, 1 above b. */
export const ss = (a: number, b: number, v: number) => {
  const t = clamp((v - a) / (b - a));
  return t * t * (3 - 2 * t);
};
/** Random numbers from 0 to 1, the same ones for the same seed. */
export const rnd = (seed: number) => {
  let s = seed;
  return () => {
    s = (s + 0x6d2b79f5) | 0;
    let t = Math.imul(s ^ (s >>> 15), 1 | s);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
};

/** Calls `put` for every pixel inside a closed shape (even-odd), row by row; points are in pixels. */
export function scan(n: number, pts: P[], put: (i: number, x: number, y: number) => void) {
  const ys = pts.map((p) => p[1]);
  const last = Math.min(n - 1, Math.max(...ys));
  for (let y = Math.max(0, Math.floor(Math.min(...ys))); y <= last; y++) {
    const xs: number[] = [];
    const c = y + 0.5;
    for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) {
      const [xi, yi] = pts[i];
      const [xj, yj] = pts[j];
      if (yi > c !== yj > c) xs.push(((xj - xi) * (c - yi)) / (yj - yi) + xi);
    }
    xs.sort((a, b) => a - b);
    for (let k = 0; k + 1 < xs.length; k += 2)
      for (let x = Math.max(0, Math.round(xs[k])); x < Math.min(n, Math.round(xs[k + 1])); x++)
        put(y * n + x, x, y);
  }
}

/** Rounds to a number of equal steps, which packs smaller. */
export const stepped = (v: number, steps: number) => Math.round(v * steps) / steps;
/** A finished picture: `level` maps each strength; `bare` empties the outermost pixels, so no edge shows. */
export function finish(p: Plane, level: (v: number) => number, bare = false): Layer {
  const n = p.n;
  const alpha = Uint8Array.from(p.d, (v, i) => {
    const x = i % n;
    const y = Math.floor(i / n);
    if (bare && (x === 0 || y === 0 || x === n - 1 || y === n - 1)) return 0;
    return Math.round(level(clamp(v)) * 255);
  });
  return { size: n, alpha };
}
