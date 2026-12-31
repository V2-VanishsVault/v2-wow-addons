/**
 * The border styles' shading, our own work (ADR-0051), drawn by code. scripts/textures.ts writes the files.
 *
 * A "relief" is a signed shape, -1 (black) to 1 (white): RGB is black or white and its size is alpha.
 * Laid with BLEND over a band of any color, so the band's own color (threat red too) always shows.
 *
 *   <style>-strip    64 x 32: four 8-texel columns (top, bottom, side, angled side), then the same four
 *                    for a band of 2 or 3 pixels; v runs from the outer edge to the inner one
 *   <style>-corner   128 x 64: eight 16-texel cells by curve radius over band width (RATIOS); rows top
 *                    left, bottom left, then both again for a thin band
 *   <style>-ring     128 x 64: the left half of a portrait's ring in four cells by radius over band
 *                    width (RING_RATIOS); the last cell is the thin one
 *   gem              32 x 32: a cut gem in grays with a black edge, tinted by the game. The Jeweled
 *                    border is Bezel plus this gem, so it needs no files of its own.
 *
 *   shine-strip, shine-corner   the same cells in white light, soft at both rims: what the Shine lays
 *                    over any style, with ADD (ADR-0132). shine-band is its mask: a slanted soft line.
 *
 * To add a style: its key in BORDER_STYLES and its profile in PROFILES.
 */
import { clamp01, gauss, mix, once, type Picture, smoothstep } from "./texture-kit.ts";

/** The styles with shading files of their own. */
export const BORDER_STYLES = ["bezel", "neon", "double"] as const;
export type BorderStyle = (typeof BORDER_STYLES)[number];

type Relief = (x: number, y: number) => number;
type Side = "t" | "b" | "s"; // the light comes from straight above, so both sides share one shading
type Profile = (d: number, side: Side) => number;

/** Straight lines between [position, value] points. */
const curve = (points: readonly (readonly [number, number])[]) => (d: number) => {
  let last = points[0] ?? [0, 0];
  for (const p of points) {
    if (d <= p[0])
      return p[0] === last[0] ? p[1] : mix(last[1], p[1], (d - last[0]) / (p[0] - last[0]));
    last = p;
  }
  return last[1];
};

/** Curve radius over band width, one per corner cell. The Lua that lays the borders out holds the same list. */
export const RATIOS = [0.5, 0.75, 1, 1.5, 2, 3, 4.5, 8] as const;
export const RING_RATIOS = [3.2, 4.6, 6.5, 11] as const;
const STRIP = 32;
const CELL = 16; // corners are drawn at 2 to 26 pixels
const SIDES: readonly Side[] = ["t", "b", "s", "s"];

const bezel: Record<Side, (d: number) => number> = {
  t: curve([
    [0, 0.8],
    [0.16, 0.62],
    [0.34, 0.26],
    [0.65, 0.02],
    [1, -0.26],
  ]),
  b: curve([
    [0, -0.5],
    [0.3, -0.26],
    [0.65, -0.04],
    [0.86, 0.16],
    [1, 0.3],
  ]),
  s: curve([
    [0, 0.34],
    [0.25, 0.16],
    [0.6, 0],
    [1, -0.16],
  ]),
};
/** A lit tube: a white-hot core, its color, dark glass at both rims. */
const neon = (d: number) => {
  const core = 0.94 * gauss(d - 0.5, 0.13);
  const rim = -0.62 * (1 - smoothstep(0, 0.3, Math.min(d, 1 - d)));
  return core > 0.12 ? core : rim + core;
};
/** Two lines of the band's own color with a black groove between; the light is on each line's upper lip. */
const groove = (d: number, first: number, second: number) =>
  d < 0.34
    ? mix(first, first * 0.3, d / 0.34)
    : d < 0.39
      ? mix(first * 0.3, -0.92, (d - 0.34) / 0.05)
      : d < 0.61
        ? -0.92
        : d < 0.66
          ? mix(-0.92, second, (d - 0.61) / 0.05)
          : mix(second, second * 0.4, (d - 0.66) / 0.34);
const double: Record<Side, readonly [number, number]> = {
  t: [0.5, 0.2],
  b: [0.1, 0.4],
  s: [0.25, 0.25],
};
export type Drawn = { full: Profile; thin: Profile };
/** thin: a band of 2 or 3 pixels. Two soft tones at most, the same on edges, corners, angled ends and rings. */
export const PROFILES: Record<BorderStyle, Drawn> = {
  bezel: {
    full: (d, s) => bezel[s](d),
    thin: (d, s) => mix(s === "t" ? 0.5 : s === "b" ? 0.05 : 0.25, s === "b" ? 0.1 : -0.12, d),
  },
  neon: { full: (d) => neon(d), thin: () => 0.5 },
  double: {
    full: (d, s) => groove(d, ...double[s]),
    thin: (d, s) => mix(double[s][0], -0.8, smoothstep(0.3, 0.75, d)),
  },
};
/** An angled piece has no mask in the game, so its shading is gone by its rims and leaves no steps there. */
const rims = (d: number) => smoothstep(0, 0.12, d) * smoothstep(0, 0.12, 1 - d);

function strip(p: Drawn): Relief {
  return (x, y) => {
    const d = y / STRIP,
      k = Math.min(7, Math.floor(x / 8)),
      i = k % 4;
    return (k > 3 ? p.thin : p.full)(d, SIDES[i] ?? "t") * (i === 3 ? rims(d) : 1);
  };
}
function corner(p: Drawn): Relief {
  return (px, py) => {
    const q = RATIOS[Math.min(7, Math.floor(px / CELL))] ?? 1;
    const size = Math.max(1, q); // the cell, in band widths
    const row = Math.floor(py / CELL),
      bottom = row % 2 === 1,
      draw = row > 1 ? p.thin : p.full;
    const x = ((px % CELL) / CELL) * size;
    const v = ((py % CELL) / CELL) * size;
    const y = bottom ? size - v : v; // from the outer edge
    let d = Math.min(x, y);
    let w = y < x ? 1 : 0; // 1: lit as the top or bottom edge, 0: as the side
    if (x < q && y < q) {
      const h = Math.hypot(q - x, q - y);
      d = q - h;
      w = h > 0 ? ((q - y) / h) ** 2 : 0.5;
    }
    if (d < 0 || d > 1) return 0;
    return mix(draw(d, "s"), draw(d, bottom ? "b" : "t"), w);
  };
}
/** The left half of a ring: its middle is at the cell's right edge. */
function ring(p: Drawn): Relief {
  return (px, py) => {
    const cell = Math.min(3, Math.floor(px / 32)),
      q = RING_RATIOS[cell] ?? 4;
    // one clear texel round it, so no cell shows in its neighbor
    const x = (32 - (px % 32)) / 31,
      y = (32 - py) / 31,
      h = Math.hypot(x, y),
      d = (1 - h) * q;
    if (d < 0 || d > 1) return 0;
    const draw = cell === 3 ? p.thin : p.full;
    return mix(draw(d, "s"), draw(d, y > 0 ? "t" : "b"), (y / h) ** 2) * rims(d);
  };
}
/** A square-cut gem on its point: a flat table and four facets, lit from the top left. Gray level, or undefined. */
function gem(px: number, py: number): number | undefined {
  const x = px / 16 - 1,
    y = py / 16 - 1,
    m = Math.abs(x) + Math.abs(y);
  if (m > 0.98) return undefined;
  if (m > 0.8) return 0.03;
  if (m < 0.34) return 1;
  return y < 0 ? (x < 0 ? 0.94 : 0.76) : x < 0 ? 0.66 : 0.48;
}

function renderGem(): Uint8Array {
  const out = new Uint8Array(32 * 32 * 4),
    N = 4;
  for (let i = 0; i < 1024; i++) {
    let g = 0,
      n = 0;
    for (let k = 0; k < N * N; k++) {
      const v = gem(
        (i % 32) + ((k % N) + 0.5) / N,
        Math.floor(i / 32) + (Math.floor(k / N) + 0.5) / N,
      );
      if (v !== undefined) {
        g += v;
        n++;
      }
    }
    out.fill(n ? Math.round((255 * g) / n) : 0, i * 4, i * 4 + 3);
    out[i * 4 + 3] = Math.round((255 * n) / (N * N));
  }
  return out;
}

/** Straight RGBA, 4 by 4 samples a texel: light and dark are averaged by weight, never mixed to gray haze. */
export function renderRelief(width: number, height: number, relief: Relief): Uint8Array {
  const out = new Uint8Array(width * height * 4);
  const N = 4;
  for (let py = 0; py < height; py++)
    for (let px = 0; px < width; px++) {
      let light = 0,
        dark = 0;
      for (let j = 0; j < N; j++)
        for (let i = 0; i < N; i++) {
          const s = Math.max(-1, Math.min(1, relief(px + (i + 0.5) / N, py + (j + 0.5) / N)));
          if (s > 0) light += s;
          else dark -= s;
        }
      light /= N * N;
      dark /= N * N;
      const a = light + dark,
        k = (py * width + px) * 4;
      const g = a > 0 ? Math.round((255 * light) / a) : 255;
      out[k] = out[k + 1] = out[k + 2] = g;
      out[k + 3] = Math.round(255 * clamp01(a));
    }
  return out;
}

const relief = (name: string, width: number, height: number, shape: Relief): Picture => ({
  name,
  width,
  height,
  kind: "relief",
  pixels: once(() => renderRelief(width, height, shape)),
});

const soft = (d: number) => mix(0.3, 1, gauss(d - 0.5, 0.26));
export const SHINE: Drawn = { full: (d) => soft(d), thin: () => 0.85 };
/** From the middle of the slanted line to where its light ends, along x: REACH in addons/Lustre/Shine.lua. */
export const SHINE_REACH = 0.16;
const BAND = 128;

/** A mask: a line from the bottom left to the top right corner, white, its alpha soft to both sides. */
function renderBand(): Uint8Array {
  const out = new Uint8Array(BAND * BAND * 4).fill(255);
  for (let y = 0; y < BAND; y++)
    for (let x = 0; x < BAND; x++) {
      const off = Math.abs((x + y + 1) / BAND - 1);
      const light = gauss(off, SHINE_REACH / 2.3) * (1 - smoothstep(0.7, 1, off / SHINE_REACH));
      out[(y * BAND + x) * 4 + 3] = Math.round(255 * clamp01(light));
    }
  return out;
}

export const BORDER_PICTURES: readonly Picture[] = [
  ...BORDER_STYLES.flatMap((style) => [
    relief(`${style}-strip`, 64, 32, strip(PROFILES[style])),
    relief(`${style}-corner`, 128, 64, corner(PROFILES[style])),
    relief(`${style}-ring`, 128, 64, ring(PROFILES[style])),
  ]),
  relief("shine-strip", 64, 32, strip(SHINE)),
  relief("shine-corner", 128, 64, corner(SHINE)),
  { name: "shine-band", width: BAND, height: BAND, kind: "mask", pixels: once(renderBand) },
  { name: "gem", width: 32, height: 32, kind: "tinted", pixels: once(renderGem) },
];
