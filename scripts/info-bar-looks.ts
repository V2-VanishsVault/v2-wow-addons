/**
 * What the Info Bar needs beside its realistic looks (tools/info-bar-art/, ADR-0141): the sky behind the clock's line,
 * and the frame round a bar. Both are drawn here.
 *
 * The frame's light comes from exactly the top left. Looks.lua lays it round the bar with its four sides, lit at the
 * top and left, on a bar that lies and on one that stands.
 */
import { clamp01, gauss, mix, mod, once, type Picture, smoothstep, TAU } from "./texture-kit.ts";

export const LOOK_W = 512;
export const LOOK_H = 64;
/** Drawn at twice the size and made smaller, so that thin lines stay smooth. */
const SS = 2;

type Rgb = readonly [number, number, number];
/** One point of a material. h is its height in texels; c its color, glow the light it gives, both linear. */
type Spot = { h: number; c: Rgb; gloss?: number; glow?: Rgb; a?: number };
type Material = (x: number, y: number) => Spot;

const linear = (v: number): number => (v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4);
const screen = (v: number): number =>
  v <= 0.0031308 ? v * 12.92 : 1.055 * Math.min(1, v) ** (1 / 2.4) - 0.055;
const hex = (c: number): Rgb => [
  linear(((c >> 16) & 255) / 255),
  linear(((c >> 8) & 255) / 255),
  linear((c & 255) / 255),
];
const blend = (a: Rgb, b: Rgb, t: number): Rgb => [
  mix(a[0], b[0], t),
  mix(a[1], b[1], t),
  mix(a[2], b[2], t),
];
const times = (a: Rgb, k: number): Rgb => [a[0] * k, a[1] * k, a[2] * k];
const plus = (a: Rgb, b: Rgb): Rgb => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
const _NONE: Rgb = [0, 0, 0];

// ---------------------------------------------------------------------------------------------------------------
// Noise. Everything wraps along x after 512 texels: a cell's width must divide 512.
// ---------------------------------------------------------------------------------------------------------------

function hash(x: number, y: number, seed: number): number {
  let h =
    Math.imul(x | 0, 0x27d4eb2d) ^ Math.imul(y | 0, 0x165667b1) ^ Math.imul(seed | 0, 0x9e3779b1);
  h = Math.imul(h ^ (h >>> 15), 0x85ebca6b);
  h = Math.imul(h ^ (h >>> 13), 0xc2b2ae35);
  return ((h ^ (h >>> 16)) >>> 0) / 4294967296;
}
/** A list of random numbers for a seed. */
const dice = (seed: number) => {
  let n = 0;
  return (from = 0, to = 1): number => mix(from, to, hash(n++, 17, seed));
};
const fade = (t: number): number => t * t * t * (t * (t * 6 - 15) + 10);

/** Gradient noise, about -1 to 1. */
function noise(x: number, y: number, cw: number, ch: number, seed: number): number {
  const [u, v] = [x / cw, y / ch];
  const [x0, y0] = [Math.floor(u), Math.floor(v)];
  const [fx, fy] = [u - x0, v - y0];
  const n = Math.round(LOOK_W / cw);
  const corner = (i: number, j: number): number => {
    const a = hash(mod(x0 + i, n), y0 + j, seed) * TAU;
    return Math.cos(a) * (fx - i) + Math.sin(a) * (fy - j);
  };
  const [sx, sy] = [fade(fx), fade(fy)];
  return 1.5 * mix(mix(corner(0, 0), corner(1, 0), sx), mix(corner(0, 1), corner(1, 1), sx), sy);
}
function fbm(x: number, y: number, cw: number, ch: number, octaves: number, seed: number): number {
  let [sum, norm, amp] = [0, 0, 1];
  for (let i = 0; i < octaves; i++) {
    sum += amp * noise(x, y, cw / 2 ** i, ch / 2 ** i, seed + 31 * i);
    norm += amp;
    amp *= 0.5;
  }
  return sum / norm;
}
/** Sharp crests, 0 to 1. */
const _crest = (
  x: number,
  y: number,
  cw: number,
  ch: number,
  octaves: number,
  seed: number,
): number => 1 - Math.min(1, 2.2 * Math.abs(fbm(x, y, cw, ch, octaves, seed)));

/** The nearest two of points strewn over cells: their distances in cells, and what is needed to tell cells apart. */
function _cells(x: number, y: number, cw: number, ch: number, seed: number) {
  const [u, v] = [x / cw, y / ch];
  const n = Math.round(LOOK_W / cw);
  let [f1, f2, id, dx, dy] = [9, 9, 0, 0, 0];
  for (let j = -1; j <= 1; j++)
    for (let i = -1; i <= 1; i++) {
      const [cx, cy] = [Math.floor(u) + i, Math.floor(v) + j];
      const px = u - cx - 0.1 - 0.8 * hash(mod(cx, n), cy, seed);
      const py = v - cy - 0.1 - 0.8 * hash(mod(cx, n), cy, seed + 7);
      const d = Math.hypot(px, py);
      if (d < f1) [f2, f1, id, dx, dy] = [f1, d, hash(mod(cx, n), cy, seed + 13), px, py];
      else if (d < f2) f2 = d;
    }
  return { f1, f2, id, dx, dy };
}

/** How far a point is from the nearer long edge. */
const inward = (y: number): number => Math.min(y, LOOK_H - y);
/** The distance along x to the nearest of points that repeat, signed. */
const every = (x: number, period: number, at = 0): number =>
  mod(x - at + period / 2, period) - period / 2;
/** 1 on a line w wide round d = 0, soft over about a texel. */
const _stroke = (d: number, w: number): number =>
  1 - smoothstep(w / 2 - 0.5, w / 2 + 0.5, Math.abs(d));
const _inside = (d: number): number => 1 - smoothstep(-0.5, 0.5, d);
/** A round head: its height at distance d from its middle. */
const _dome = (d: number, r: number): number => Math.sqrt(Math.max(0, 1 - (d / r) ** 2));
/** 1 near the long edges, 0 where the words are. */
const _outer = (y: number): number => 1 - smoothstep(9, 20, inward(y));

// ---------------------------------------------------------------------------------------------------------------
// Light
// ---------------------------------------------------------------------------------------------------------------

const LIGHT = (() => {
  const n = Math.hypot(0.5, 0.5, 0.8);
  return [-0.5 / n, -0.5 / n, 0.8 / n] as const;
})();
const HALF = (() => {
  const n = Math.hypot(LIGHT[0], LIGHT[1], LIGHT[2] + 1);
  return [LIGHT[0] / n, LIGHT[1] / n, (LIGHT[2] + 1) / n] as const;
})();

function _draw(material: Material): Uint8Array {
  const [w, h] = [LOOK_W * SS, LOOK_H * SS];
  const spots: Spot[] = [];
  for (let j = 0; j < h; j++)
    for (let i = 0; i < w; i++) {
      const [x, y] = [(i + 0.5) / SS, (j + 0.5) / SS];
      const spot = material(x, y);
      // Every strip rounds off at its long edges.
      spot.h -= 2.2 * Math.exp(-inward(y) / 1.6);
      spots.push(spot);
    }
  const at = (i: number, j: number): Spot =>
    spots[Math.max(0, Math.min(h - 1, j)) * w + mod(i, w)] as Spot;
  const out = new Uint8Array(LOOK_W * LOOK_H * 4);
  for (let y = 0; y < LOOK_H; y++)
    for (let x = 0; x < LOOK_W; x++) {
      const sum = [0, 0, 0, 0];
      for (let j = y * SS; j < (y + 1) * SS; j++)
        for (let i = x * SS; i < (x + 1) * SS; i++) {
          const spot = at(i, j);
          const nx = ((at(i - 1, j).h - at(i + 1, j).h) * SS) / 2;
          const ny = ((at(i, j - 1).h - at(i, j + 1).h) * SS) / 2;
          const n = Math.hypot(nx, ny, 1);
          const facing = Math.max(0, (nx * LIGHT[0] + ny * LIGHT[1] + LIGHT[2]) / n);
          const gloss = spot.gloss ?? 0;
          const mirror = Math.max(0, (nx * HALF[0] + ny * HALF[1] + HALF[2]) / n);
          const flat = HALF[2] ** 24;
          const shine = gloss * Math.max(0, mirror ** 24 - flat) * 0.55;
          const shade =
            (0.3 + (0.7 * facing) / LIGHT[2]) * (0.72 + 0.28 * smoothstep(0, 12, inward(y + 0.5)));
          const a = spot.a ?? 1;
          for (let k = 0; k < 3; k++)
            sum[k] = (sum[k] ?? 0) + a * ((spot.c[k] ?? 0) * shade + shine + (spot.glow?.[k] ?? 0));
          sum[3] = (sum[3] ?? 0) + a;
        }
      const o = (y * LOOK_W + x) * 4;
      const total = sum[3] as number;
      for (let k = 0; k < 3; k++)
        out[o + k] = Math.round(255 * screen(clamp01((sum[k] as number) / Math.max(total, 1e-6))));
      out[o + 3] = Math.round((255 * total) / SS ** 2);
    }
  return out;
}

// ---------------------------------------------------------------------------------------------------------------
// The sky of the clock, and the frame
// ---------------------------------------------------------------------------------------------------------------

export const SKY_W = 512;
export const SKY_H = 32;

/** Hours, and the color of the sky then: high up, and low over the ground. */
const HOURS: readonly (readonly [number, number, number])[] = [
  [0, 0x070b1e, 0x101a3a],
  [4, 0x0a1130, 0x1b2852],
  [5.3, 0x1f2c5e, 0x7c4a72],
  [6.3, 0x4a64a4, 0xf0955c],
  [7.4, 0x5f93d0, 0xf6cf98],
  [9.5, 0x4a94de, 0xa5d3f2],
  [12, 0x3f8fe2, 0xa9dbf8],
  [15, 0x4690d8, 0xb0d6ee],
  [17.2, 0x5482bc, 0xf3c983],
  [18.4, 0x54508c, 0xf07a48],
  [19.4, 0x2f2c62, 0x9a4468],
  [20.6, 0x111a42, 0x2c2c5a],
  [24, 0x070b1e, 0x101a3a],
];

function sky(): Uint8Array {
  const roll = dice(141);
  const stars = Array.from({ length: 130 }, () => [
    roll(-150, 150),
    roll(1, 28),
    roll(0.35, 0.75),
    roll(0.25, 1),
  ]);
  const out = new Uint8Array(SKY_W * SKY_H * 4);
  for (let py = 0; py < SKY_H; py++)
    for (let px = 0; px < SKY_W; px++) {
      const [x, y] = [px + 0.5, py + 0.5];
      const hour = (24 * x) / SKY_W;
      const i = HOURS.findIndex((stop) => stop[0] > hour);
      const [from, to] = [HOURS[i - 1], HOURS[i]] as [(typeof HOURS)[0], (typeof HOURS)[0]];
      const t =
        smoothstep(from[0], to[0], hour) * 0.5 + (0.5 * (hour - from[0])) / (to[0] - from[0]);
      let c = blend(
        blend(hex(from[1]), hex(to[1]), t),
        blend(hex(from[2]), hex(to[2]), t),
        smoothstep(0.05, 1, y / SKY_H),
      );
      const dark = Math.min(hour, 24 - hour);
      const shown = 1 - smoothstep(3.8, 5.8, dark);
      if (shown > 0)
        for (const [sx, sy, r, power] of stars as [number, number, number, number][]) {
          const d = Math.hypot(every(x, SKY_W, sx), y - sy);
          if (d < 4) c = plus(c, times(hex(0xe2ecff), power * shown * gauss(d, r)));
        }
      // Thin clouds by day, lit from below when the sun is low.
      const day = smoothstep(5.4, 7, hour) * (1 - smoothstep(17.6, 19.6, hour));
      const cloud = smoothstep(0.12, 0.6, fbm(x, y, 64, 9, 4, 142)) * day * 0.5;
      c = blend(c, blend(hex(0xfff6ea), hex(from[2]), 0.25), cloud);
      const o = (py * SKY_W + px) * 4;
      for (let k = 0; k < 3; k++) out[o + k] = Math.round(255 * screen(clamp01(c[k] as number)));
      out[o + 3] = 255;
    }
  return out;
}

/** The frame: a rounded molding, gray, from outside (top) to inside. Looks.lua colors it and lays the four sides. */
const TRIM: readonly number[] = [18, 150, 255, 214, 150, 92, 40, 12];
function trim(): Uint8Array {
  const out = new Uint8Array(8 * 8 * 4);
  for (let i = 0; i < 64; i++) {
    const row = Math.floor(i / 8);
    const gray = TRIM[row] as number;
    // The last row is the shadow the frame throws on the material.
    out.set([gray, gray, gray, row === 7 ? 120 : 255], i * 4);
  }
  return out;
}

export const LOOK_PICTURES: readonly Picture[] = [
  { name: "infobar/sky", width: SKY_W, height: SKY_H, kind: "art", tile: "x", pixels: once(sky) },
  { name: "infobar/trim", width: 8, height: 8, kind: "tinted", pixels: once(trim) },
];
