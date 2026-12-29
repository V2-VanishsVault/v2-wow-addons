/**
 * The icons of Lustre and Guide Tandem (ADR-0130, ADR-0131): a photorealistic, colorless object, tinted from top to
 * bottom with the orange, coral, purple and blue of DaylightUI's plugins, on the dark rounded tile
 * they share. The gem has a glint. Only the light and dark of the picture count; the colors are ours, so they match exactly.
 * scripts/icons.ts writes and checks the files.
 */
import { readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { shrink } from "./picture.ts";
import { decodePng } from "./png.ts";

const TOOLS = join(resolve(import.meta.dir, ".."), "tools");
const SIZE = 400;
type Color = readonly [number, number, number];
/** The blend, from top to bottom. */
const COLORS: readonly Color[] = [
  [255, 154, 31],
  [240, 100, 79],
  [162, 94, 199],
  [30, 144, 255],
];

interface Subject {
  /** The picture, 400 x 400, under tools/. */
  art: string;
  /** Where each color stands on the object, from 0 at its top to 1 at its bottom. */
  stops: readonly [number, number, number, number];
  /** How much smaller than the art the object is, and how far down it moves. */
  scale: number;
  down: number;
  /** Only the gem sparkles. */
  glint?: { x: number; y: number; arm: number };
}
/** The gem's tip is narrow, so its blue starts early. */
const GEM: Subject = {
  art: "lustre-art/icon/diamond.png",
  stops: [0, 0.3, 0.58, 0.86],
  scale: 0.86,
  down: 14,
  glint: { x: 336, y: 66, arm: 42 },
};
/** The arrow is widest at its bottom, so its colors are spread evenly. */
const ARROW: Subject = {
  art: "guide-tandem-art/arrow.png",
  stops: [0.04, 0.36, 0.66, 0.96],
  scale: 0.88,
  down: 0,
};
const TILE: Color = [20, 20, 22];
/** The tile's margin and the radius of its corners. */
const MARGIN = 16;
const RADIUS = 88;
/** Under this light the color darkens to the shadow, over it the color goes to white. */
const FULL = 0.6;
const SHADOW = 0.36;
/** How white the brightest spot gets. */
const WHITE = 0.72;

function blend(stops: Subject["stops"], t: number): Color {
  let from = stops[0];
  let a = COLORS[0] as Color;
  for (const [n, to] of stops.entries()) {
    const b = COLORS[n] as Color;
    if (t <= to && to > from) {
      const k = Math.max(0, (t - from) / (to - from));
      return [a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k];
    }
    from = to;
    a = b;
  }
  return a;
}

/** How solid the tile is at a point, with a soft edge of one pixel. */
function tile(x: number, y: number): number {
  const half = SIZE / 2 - MARGIN - RADIUS;
  const dx = Math.max(0, Math.abs(x + 0.5 - SIZE / 2) - half);
  const dy = Math.max(0, Math.abs(y + 0.5 - SIZE / 2) - half);
  return Math.max(0, Math.min(1, RADIUS + 0.5 - Math.hypot(dx, dy)));
}

/** The glint: a thin four-pointed star with a soft middle. */
function glint(at: NonNullable<Subject["glint"]>, x: number, y: number): number {
  const dx = Math.abs(x + 0.5 - at.x) / at.arm;
  const dy = Math.abs(y + 0.5 - at.y) / at.arm;
  const star = Math.max(0, Math.min(1, (1 - (Math.sqrt(dx) + Math.sqrt(dy))) * 5));
  return Math.max(star, 0.55 * Math.max(0, 1 - Math.hypot(dx, dy) * 1.5) ** 2);
}

const made = new Map<Subject, Float64Array>();

/** The finished picture: red, green and blue times alpha, then alpha, 0 to 1. */
function picture(subject: Subject): Float64Array {
  const before = made.get(subject);
  if (before) return before;
  const { art, stops, scale, down } = subject;
  const { width, height, rgba } = decodePng(new Uint8Array(readFileSync(join(TOOLS, art))));
  if (width !== SIZE || height !== SIZE) throw new Error(`${art}: expected ${SIZE} x ${SIZE}`);
  const at = (i: number, c: number): number => rgba[i * 4 + c] ?? 0;
  const light = (i: number): number => 0.3 * at(i, 0) + 0.59 * at(i, 1) + 0.11 * at(i, 2);
  const lights: number[] = [];
  let top = SIZE;
  let tip = 0;
  for (let i = 0; i < SIZE * SIZE; i++) {
    if (at(i, 3) < 200) continue;
    top = Math.min(top, Math.floor(i / SIZE));
    tip = Math.max(tip, Math.floor(i / SIZE));
    lights.push(light(i));
  }
  lights.sort((a, b) => a - b);
  const part = (p: number): number => lights[Math.floor(p * (lights.length - 1))] ?? 0;
  const dark = part(0.02);
  const bright = part(0.995);
  const tint = (i: number): number[] => {
    const l = Math.max(0, Math.min(1, (light(i) - dark) / (bright - dark)));
    return blend(stops, (Math.floor(i / SIZE) - top) / (tip - top)).map((v) =>
      l < FULL
        ? (v / 255) * (SHADOW + ((1 - SHADOW) * l) / FULL)
        : v / 255 + (1 - v / 255) * WHITE * ((l - FULL) / (1 - FULL)) ** 1.3,
    );
  };
  const middle = (top + tip) / 2;
  const out = new Float64Array(SIZE * SIZE * 4);
  for (let y = 0; y < SIZE; y++) {
    for (let x = 0; x < SIZE; x++) {
      const ground = tile(x, y);
      if (ground <= 0) continue;
      const color = TILE.map((v) => v / 255);
      // The object, read between four pixels of the art.
      const u = (x - SIZE / 2) / scale + SIZE / 2;
      const v = (y - SIZE / 2 - down) / scale + middle;
      const [u0, v0] = [Math.floor(u), Math.floor(v)];
      const sum = [0, 0, 0, 0];
      for (const [px, py] of [
        [u0, v0],
        [u0 + 1, v0],
        [u0, v0 + 1],
        [u0 + 1, v0 + 1],
      ] as const) {
        if (px < 0 || py < 0 || px >= SIZE || py >= SIZE) continue;
        const i = py * SIZE + px;
        const w = (1 - Math.abs(u - px)) * (1 - Math.abs(v - py)) * (at(i, 3) / 255);
        if (w <= 0) continue;
        const c = tint(i);
        for (let k = 0; k < 3; k++) sum[k] = (sum[k] ?? 0) + (c[k] ?? 0) * w;
        sum[3] = (sum[3] ?? 0) + w;
      }
      const shine = subject.glint ? glint(subject.glint, x, y) : 0;
      const o = (y * SIZE + x) * 4;
      for (let k = 0; k < 3; k++) {
        const lit = (color[k] ?? 0) * (1 - (sum[3] ?? 0)) + (sum[k] ?? 0);
        out[o + k] = (lit + (1 - lit) * shine) * ground;
      }
      out[o + 3] = ground;
    }
  }
  made.set(subject, out);
  return out;
}

/** Lustre's icon at size x size as RGBA bytes. */
export const jewel = (size: number): Uint8Array => shrink(picture(GEM), SIZE, size);
/** Guide Tandem's icon at size x size as RGBA bytes. */
export const arrow = (size: number): Uint8Array => shrink(picture(ARROW), SIZE, size);
