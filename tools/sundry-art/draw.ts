#!/usr/bin/env bun
/**
 * Draws pouch.png, the picture of Sundry's icon: a small leather pouch tied with a cord, 400 by 400, in gray on
 * nothing. Only its light and dark count: scripts/jewel.ts gives it the colors and the tile.
 *
 *   bun tools/sundry-art/draw.ts      then: bun scripts/icons.ts build
 *
 * Each part is a surface with a height at every point. The light is worked out from how the surface leans.
 */
import { writeFileSync } from "node:fs";
import { join } from "node:path";
import { packPng } from "../../scripts/png.ts";

const SIZE = 400;
/** So many points a side for each pixel. */
const FINE = 3;
const MIDDLE = 200;
/** Where the cord ties the neck. */
const NECK = 142;
const WIDEST = 268;
const BOTTOM = 384;

type Surface = {
  /** The height at a point, or null outside the part. */
  height: (x: number, y: number) => number | null;
  /** How bright the material is, 0 to 1, and how much it shines. */
  tone: number;
  shine: number;
  /** Extra shade at a point, 0 to 1: where little light gets in. */
  shade?: (x: number, y: number) => number;
};

const clamp = (v: number, low = 0, high = 1): number => Math.max(low, Math.min(high, v));
const smooth = (a: number, b: number, v: number): number => {
  const t = clamp((v - a) / (b - a));
  return t * t * (3 - 2 * t);
};
/** A soft fold: round on top, narrow in the valley. */
const fold = (v: number): number => Math.abs(Math.cos(v)) ** 0.7;

/** Half the sack's width at a height of the picture. */
function sackWidth(y: number): number {
  if (y > WIDEST) return 158 * clamp(1 - ((y - WIDEST) / (BOTTOM - WIDEST)) ** 2.3) ** 0.5;
  return 52 + 106 * Math.sin((Math.PI / 2) * clamp((y - NECK) / (WIDEST - NECK))) ** 1.15;
}

const sack: Surface = {
  height(x, y) {
    if (y < NECK || y > BOTTOM) return null;
    const w = sackWidth(y);
    const u = (x - MIDDLE) / w;
    if (Math.abs(u) >= 1) return null;
    const round = Math.sqrt(1 - u * u) * w * 0.72;
    // The folds run down from the cord and fade out.
    const depth = 24 * (1 - smooth(NECK + 8, NECK + 170, y));
    return round + depth * fold(Math.asin(u) * 4.5 + 0.35 + 0.25 * Math.sin(y / 31));
  },
  tone: 0.74,
  shine: 0.42,
  shade: (x, y) =>
    0.6 * (1 - smooth(NECK, NECK + 42, y)) +
    0.12 * smooth(330, BOTTOM, y + Math.abs(x - MIDDLE) / 9),
};

/** The frill over the cord: it opens like a fan, and its upper edge goes in waves. */
const frill: Surface = {
  height(x, y) {
    if (y > NECK + 4) return null;
    const t = clamp((NECK - y) / 96);
    const w = 50 + 62 * t ** 1.25;
    const u = (x - MIDDLE) / w;
    if (Math.abs(u) >= 1) return null;
    const turn = Math.asin(u) * 3.5;
    if (y < 48 + 15 * (1 - fold(turn)) + 22 * u * u) return null;
    return Math.sqrt(1 - u * u) * w * 0.55 + (8 + 15 * t) * fold(turn);
  },
  tone: 1,
  shine: 0.5,
  shade: (_, y) => 0.55 * smooth(NECK - 34, NECK, y),
};

/** A cord along a line of points. Its strands lie aslant. */
function cord(
  points: readonly (readonly [number, number])[],
  radius: number,
  lift: number,
): Surface {
  const far = radius + 2;
  return {
    height(x, y) {
      let best = far;
      let along = 0;
      let run = 0;
      let side = 0;
      for (let i = 1; i < points.length; i++) {
        const [ax, ay] = points[i - 1] as readonly [number, number];
        const [bx, by] = points[i] as readonly [number, number];
        const long = Math.hypot(bx - ax, by - ay);
        const t = clamp(((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / (long * long));
        const off = Math.hypot(x - ax - t * (bx - ax), y - ay - t * (by - ay));
        if (off < best) {
          best = off;
          along = run + t * long;
          side = Math.sign((bx - ax) * (y - ay) - (by - ay) * (x - ax));
        }
        run += long;
      }
      if (best >= radius) return null;
      const strand = fold(((along + side * best * 0.9) / radius) * 1.5);
      return lift + Math.sqrt(1 - (best / radius) ** 2) * radius + strand * radius * 0.34;
    },
    tone: 0.98,
    shine: 0.5,
  };
}

/** A line of points on a curve between three. */
function bend(a: [number, number], b: [number, number], c: [number, number]): [number, number][] {
  return Array.from({ length: 17 }, (_, i) => {
    const t = i / 16;
    const at = (k: 0 | 1): number => (1 - t) ** 2 * a[k] + 2 * t * (1 - t) * b[k] + t ** 2 * c[k];
    return [at(0), at(1)];
  });
}

const ball = (cx: number, cy: number, r: number): Surface => ({
  height(x, y) {
    const d = Math.hypot(x - cx, y - cy);
    return d < r ? 110 + Math.sqrt(r * r - d * d) : null;
  },
  tone: 1,
  shine: 0.9,
});

/** From back to front. */
const PARTS: readonly Surface[] = [
  frill,
  sack,
  cord(bend([140, 138], [200, 160], [260, 138]), 15, 60),
  cord(bend([214, 152], [214, 196], [188, 232]), 9, 100),
  cord(bend([222, 152], [252, 186], [250, 246]), 9, 100),
  ball(186, 240, 17),
  ball(250, 254, 17),
  ball(218, 150, 21),
];

const unit = (x: number, y: number, z: number): [number, number, number] => {
  const long = Math.hypot(x, y, z);
  return [x / long, y / long, z / long];
};
const KEY = unit(-0.5, -0.62, 0.62);
const FILL = unit(0.85, 0.1, 0.42);
/** Halfway between the light and the eye: where a surface shines. */
const GLEAM = unit(KEY[0], KEY[1], KEY[2] + 1);

/** How bright a part is at a point. */
function lit(part: Surface, x: number, y: number, z: number): number {
  const step = 0.6;
  const lean = (dx: number, dy: number): number => {
    const a = part.height(x + dx, y + dy);
    const b = part.height(x - dx, y - dy);
    if (a !== null && b !== null) return (a - b) / (2 * step);
    return a !== null ? (a - z) / step : b !== null ? (z - b) / step : 0;
  };
  const n = unit(-lean(step, 0), -lean(0, step), 1);
  const dot = (l: readonly number[]): number =>
    n[0] * (l[0] ?? 0) + n[1] * (l[1] ?? 0) + n[2] * (l[2] ?? 0);
  const soft = 0.13 + 0.78 * clamp(dot(KEY) * 0.85 + 0.15) + 0.34 * clamp(dot(FILL));
  const gleam = part.shine * clamp(dot(GLEAM)) ** 22;
  return (part.tone * soft + gleam) * (1 - (part.shade?.(x, y) ?? 0));
}

/** The shadow a front part throws down and to the right onto what lies behind it. */
function shadow(behind: number, x: number, y: number): number {
  let covered = 0;
  for (let i = behind + 1; i < PARTS.length; i++)
    for (const d of [5, 9, 13])
      if (PARTS[i]?.height(x - d * 0.6, y - d) != null) covered = Math.max(covered, 1 - d / 22);
  return 1 - 0.55 * covered;
}

const rgba = new Uint8Array(SIZE * SIZE * 4);
for (let py = 0; py < SIZE; py++) {
  for (let px = 0; px < SIZE; px++) {
    let light = 0;
    let solid = 0;
    for (let s = 0; s < FINE * FINE; s++) {
      const x = px + ((s % FINE) + 0.5) / FINE;
      const y = py + (Math.floor(s / FINE) + 0.5) / FINE;
      for (let i = PARTS.length - 1; i >= 0; i--) {
        const part = PARTS[i] as Surface;
        const z = part.height(x, y);
        if (z === null) continue;
        light += clamp(lit(part, x, y, z) * (i < 2 ? shadow(i, x, y) : 1));
        solid++;
        break;
      }
    }
    if (!solid) continue;
    const o = (py * SIZE + px) * 4;
    rgba.fill(Math.round((light / solid) * 255), o, o + 3);
    rgba[o + 3] = Math.round((solid / FINE ** 2) * 255);
  }
}
writeFileSync(join(import.meta.dir, "pouch.png"), packPng(SIZE, SIZE, rgba));
