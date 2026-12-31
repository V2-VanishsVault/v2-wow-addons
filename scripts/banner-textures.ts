#!/usr/bin/env bun
/**
 * The textures of Lustre's Banners and Scenes page (ADR-0142), drawn by code and our own work.
 *
 *   bun scripts/banner-textures.ts build    write addons/Lustre/Textures/banners/
 *   bun scripts/banner-textures.ts check    fail when a file is missing, stale, too many, or the budget is broken
 *   bun scripts/banner-textures.ts sheet    draw every style for every banner into dist/sheets/banners.png
 *
 * They are not in Textures/Manifest.lua: the Lua files in Banners/ name them.
 *
 * Paper, wood and steel have their own colors. The rest is gray with the shape in alpha, and the game colors it: a tint
 * multiplies, so what is white here takes the color and what is black stays black. Each piece carries its own dark
 * edge or shadow, so it stays in sight on snow.
 */
import {
  existsSync,
  mkdirSync,
  readdirSync,
  readFileSync,
  unlinkSync,
  writeFileSync,
} from "node:fs";
import { join, resolve } from "node:path";
import { decodePng, packPng } from "./png.ts";
import { clamp01, gauss, mix, mod, once, sdSegment, smoothstep, TAU } from "./texture-kit.ts";

export const OUT = resolve(import.meta.dir, "../addons/Lustre/Textures/banners");
/** What all files together may take. */
export const BUDGET = 512 * 1024;

/** The numbers Banners/Styles.lua shares with the drawings, as parts of a file: banner-textures.test.ts compares them. */
export const SHAPES = {
  /** The brush: how much of the file of its mask, from the left, is solid before the ragged front begins. */
  brushFront: 0.8,
  /** The points of the constellation, from the middle: parts of the banner's width and height. */
  stars: [
    [-0.46, -0.12],
    [-0.37, 0.3],
    [-0.25, 0.4],
    [-0.12, 0.33],
    [0, 0.44],
    [0.13, 0.34],
    [0.26, 0.41],
    [0.38, 0.27],
    [0.46, -0.1],
    [0.34, -0.38],
    [0.14, -0.43],
    [-0.13, -0.43],
    [-0.33, -0.37],
  ],
} as const;

export type Drawing = { name: string; w: number; h: number; pixels: () => Uint8Array };

type Rgb = readonly [number, number, number];
/** Color and alpha of a point, all 0 to 1. A lone number is a gray. */
type Tone = readonly [number | Rgb, number];

/** steps: how many shades a grainy picture may have. Fewer make a much smaller file, and the grain hides them. */
const draw = (
  name: string,
  w: number,
  h: number,
  at: (x: number, y: number) => Tone,
  steps = 255,
): Drawing => ({
  name,
  w,
  h,
  pixels: once(() => {
    const out = new Uint8Array(w * h * 4);
    const level = (v: number) => Math.round((255 * Math.round(steps * clamp01(v))) / steps);
    for (let y = 0; y < h; y++)
      for (let x = 0; x < w; x++) {
        const [color, alpha] = at(x + 0.5, y + 0.5);
        const a = level(alpha);
        if (a === 0) continue;
        const rgb = typeof color === "number" ? [color, color, color] : color;
        out.set([...rgb.map(level), a], (y * w + x) * 4);
      }
    return out;
  }),
});

/** A color over a black shadow. */
const over = (cover: number, color: number | Rgb, shadow: number): Tone => {
  const alpha = cover + shadow * (1 - cover);
  if (alpha <= 0) return [0, 0];
  const share = cover / alpha;
  if (typeof color === "number") return [color * share, alpha];
  return [[color[0] * share, color[1] * share, color[2] * share], alpha];
};
const scale = (c: Rgb, by: number): Rgb => [c[0] * by, c[1] * by, c[2] * by];
const blend = (a: Rgb, b: Rgb, t: number): Rgb => [
  mix(a[0], b[0], t),
  mix(a[1], b[1], t),
  mix(a[2], b[2], t),
];

const hash = (i: number, j: number): number => {
  const v = Math.sin(i * 127.1 + j * 311.7) * 43758.5453;
  return v - Math.floor(v);
};
const noise = (x: number, y: number): number => {
  const [i, j] = [Math.floor(x), Math.floor(y)];
  const [u, v] = [smoothstep(0, 1, x - i), smoothstep(0, 1, y - j)];
  return mix(mix(hash(i, j), hash(i + 1, j), u), mix(hash(i, j + 1), hash(i + 1, j + 1), u), v);
};
const cloud = (x: number, y: number): number =>
  0.5 * noise(x, y) +
  0.25 * noise(2 * x + 9, 2 * y + 4) +
  0.15 * noise(4 * x + 3, 4 * y + 7) +
  0.1 * noise(8 * x, 8 * y + 5);

/** The distance to a box with its middle at 0, less than 0 inside. */
const box = (x: number, y: number, w: number, h: number, round = 0): number => {
  const [dx, dy] = [Math.abs(x) - w + round, Math.abs(y) - h + round];
  return Math.hypot(Math.max(dx, 0), Math.max(dy, 0)) + Math.min(Math.max(dx, dy), 0) - round;
};
/** A line of that half width at a distance, and the soft dark round it. */
const inked = (d: number, half: number, gray = 1, soft = 5, dark = 0.6): Tone =>
  over(1 - smoothstep(half - 0.6, half + 0.6, d), gray, dark * gauss(Math.max(0, d - half), soft));

// ---------------------------------------------------------------------------------------------------------------
// The scroll
// ---------------------------------------------------------------------------------------------------------------

const PAPER: Rgb = [0.93, 0.83, 0.62];
const SCORCH: Rgb = [0.44, 0.25, 0.1];

/** Paper at a spot, 512 to a banner's width: its grain, stains and fibers. */
const sheet = (x: number, y: number): Rgb => {
  const stain = cloud(x / 70 + 2, y / 48 + 5);
  const grain = noise(x / 2.1, y / 1.7);
  const fiber = noise(x / 16 + 30, y / 1.4 + 0.12 * x);
  const c = blend(PAPER, SCORCH, 0.46 * smoothstep(0.5, 0.86, stain));
  return scale(c, 0.9 + 0.1 * grain + 0.09 * (fiber - 0.5) + 0.12 * (0.55 - stain));
};

const paper = draw(
  "paper",
  512,
  256,
  (x, y) => {
    const torn = (row: number) =>
      7 * noise(x / 34, row) + 4 * noise(x / 9, row + 3) + 2 * noise(x / 3, row + 6);
    const top = y - (20 + torn(11));
    const low = 256 - 24 - torn(51) - y;
    const d = Math.min(top, low);
    const cover = smoothstep(-0.7, 0.9, d);
    const shadow = top < 0 ? 0 : 0.55 * gauss(Math.max(0, -low - 2), 6) * smoothstep(0, 9, 256 - y);
    // The burned rim, then a lit edge just inside it where the sheet has a thickness.
    let c = blend(sheet(x, y), SCORCH, 0.85 * gauss(Math.max(0, d), 6 + 5 * noise(x / 20, 90)));
    c = scale(c, 1 + 0.22 * gauss(top - 3.4, 1.1) - 0.2 * gauss(low - 1.5, 1.6));
    // It bends down into the two rolls, and a soft light lies on its middle.
    const side = Math.min(x, 512 - x);
    c = scale(c, mix(0.5, 1, smoothstep(6, 62, side)) * (1 + 0.07 * gauss(y - 118, 50)));
    return over(cover, c, Math.max(shadow, 0.3 * gauss(Math.max(0, -d), 4)));
  },
  44,
);

/** One roll: paper wound round a rod of dark wood with brass knobs. */
const roll = draw(
  "roll",
  64,
  256,
  (x, y) => {
    const from = Math.min(y, 256 - y);
    const u = (x - 32) / 32;
    // Lit from the upper left, as a round thing is.
    const round = (half: number, shine: number) => {
      const t = u / half;
      const n = Math.sqrt(Math.max(0, 1 - t * t));
      return 0.26 + 0.74 * clamp01(0.8 * n - 0.42 * t) + shine * gauss(t + 0.42, 0.13);
    };
    let half = 0;
    let c: Rgb = [0, 0, 0];
    const knob = Math.hypot((x - 32) / 10.5, (from - 14) / 10.5);
    if (from > 34) {
      half = 0.62 + 0.03 * noise(y / 24, 4) - 0.06 * gauss(from - 34, 2.2);
      c = scale(sheet(x + 300, y), round(half, 0.2));
      // The edge of the wound sheet runs along it as a thin dark line.
      c = scale(c, 1 - 0.32 * gauss(x - 43 - 1.6 * noise(y / 28, 8), 0.8));
      c = blend(c, SCORCH, 0.8 * gauss(from - 34, 3));
    } else if (from > 29) {
      half = 0.27;
      c = scale([0.52, 0.3, 0.15], round(half, 0.3) * (0.85 + 0.3 * noise(x / 2, y / 14)));
    } else if (from > 24) {
      half = 0.42 - 0.012 * Math.abs(from - 26.5);
      c = scale([0.98, 0.78, 0.36], round(half, 0.9));
    } else if (knob < 1.05) {
      half = 0.33;
      const n = Math.sqrt(Math.max(0, 1 - knob * knob));
      const shine = gauss(Math.hypot((x - 28) / 10.5, (y - (y < 128 ? 10.5 : 238.5)) / 10.5), 0.24);
      c = scale([0.95, 0.72, 0.3], 0.3 + 0.75 * n + 0.8 * shine);
    }
    const d = from > 24 || knob >= 1.05 ? (Math.abs(u) - half) * 32 : (knob - 1) * 10.5;
    const cover = half === 0 ? 0 : 1 - smoothstep(-0.8, 0.5, d);
    const wide = from > 34 ? 0.62 : from > 24 ? 0.36 : 0;
    const out = wide > 0 ? Math.max(0, (Math.abs(u) - wide) * 32) : Math.max(0, (knob - 1) * 10.5);
    const fade = smoothstep(0, 8, Math.min(x, 64 - x)) * smoothstep(0, 4, from);
    return over(cover, c, 0.6 * gauss(out, 4) * fade);
  },
  52,
);

// ---------------------------------------------------------------------------------------------------------------
// The circle of runes
// ---------------------------------------------------------------------------------------------------------------

/** Letters of our own, strokes in a cell 4 wide and 6 high. */
const RUNES: readonly (readonly (readonly [number, number, number, number])[])[] = [
  [
    [2, 0, 2, 6],
    [2, 1, 4, 3],
    [2, 5, 0, 3],
  ],
  [
    [0, 0, 0, 6],
    [0, 0, 4, 2],
    [4, 2, 0, 4],
  ],
  [
    [0, 6, 2, 0],
    [2, 0, 4, 6],
    [1, 3.4, 3, 3.4],
  ],
  [
    [0, 0, 4, 6],
    [4, 0, 0, 6],
    [2, 3, 2, 6],
  ],
  [
    [1, 0, 1, 6],
    [1, 2, 4, 0],
    [1, 4, 4, 6],
  ],
  [
    [2, 0, 4, 3],
    [4, 3, 2, 6],
    [2, 6, 0, 3],
    [0, 3, 2, 0],
  ],
  [
    [0, 0, 4, 0],
    [2, 0, 2, 6],
    [0, 4, 2, 6],
    [2, 6, 4, 4],
  ],
  [
    [0, 0, 0, 6],
    [4, 0, 4, 6],
    [0, 2, 4, 4],
  ],
  [
    [1, 0, 4, 2],
    [4, 2, 1, 3],
    [1, 3, 4, 6],
    [1, 0, 1, 6],
  ],
];

const MARKS = 27;
const circle = draw(
  "circle",
  512,
  512,
  (px, py) => {
    const [x, y] = [px - 256, py - 256];
    const r = Math.hypot(x, y);
    const turn = mod(Math.atan2(y, x), TAU);
    let d = Math.abs(r - 236) - 1.5;
    d = Math.min(d, Math.abs(r - 226) - 0.4, Math.abs(r - 183) - 1.1);
    // Short strokes between the outer two lines, a long one every fourth.
    const cell = TAU / 108;
    const k = Math.round(turn / cell);
    const along = (turn - k * cell) * r;
    if (r > 224 && r < 238) d = Math.min(d, Math.abs(along) - 0.5);
    // The letters, upright from the middle.
    const each = TAU / MARKS;
    const n = Math.floor(turn / each);
    const u = (turn - (n + 0.5) * each) * 204;
    const v = 204 - r;
    if (Math.abs(v) < 22)
      for (const [ax, ay, bx, by] of RUNES[(n * 4) % RUNES.length] ?? [])
        d = Math.min(
          d,
          sdSegment(u, v, (ax - 2) * 3.7, (ay - 3) * 4.2, (bx - 2) * 3.7, (by - 3) * 4.2) - 1.25,
        );
    // Four gems on the outer line.
    const q = mod(turn + TAU / 8, TAU / 4) - TAU / 8;
    const gem = Math.abs(q * r) + Math.abs(r - 236) - 9;
    d = Math.min(d, gem);
    const worn = 0.78 + 0.22 * noise(px / 26, py / 26);
    return over(
      (1 - smoothstep(-0.5, 0.9, d)) * worn,
      1,
      0.5 * gauss(Math.max(0, d), 5) * smoothstep(255, 246, r),
    );
  },
  40,
);

/** Two squares laid over each other and a ring, for the inner circle that turns the other way. */
const starred = draw(
  "circle-star",
  512,
  512,
  (px, py) => {
    const [x, y] = [px - 256, py - 256];
    const r = Math.hypot(x, y);
    let d = Math.min(Math.abs(r - 228) - 1.4, Math.abs(r - 118) - 1.2, Math.abs(r - 106) - 0.4);
    for (const skip of [3]) {
      for (let i = 0; i < 8; i++) {
        const [a, b] = [(i / 8) * TAU, ((i + skip) / 8) * TAU];
        d = Math.min(
          d,
          sdSegment(
            x,
            y,
            228 * Math.cos(a),
            228 * Math.sin(a),
            228 * Math.cos(b),
            228 * Math.sin(b),
          ) - 1.1,
        );
      }
    }
    for (let i = 0; i < 8; i++) {
      const a = (i / 8) * TAU;
      d = Math.min(d, Math.hypot(x - 228 * Math.cos(a), y - 228 * Math.sin(a)) - 8);
    }
    return over(
      1 - smoothstep(-0.5, 0.9, d),
      1,
      0.45 * gauss(Math.max(0, d), 5) * smoothstep(255, 246, r),
    );
  },
  40,
);

// ---------------------------------------------------------------------------------------------------------------
// The ribbon
// ---------------------------------------------------------------------------------------------------------------

/** Silk at a spot: long soft folds that run down and across it. */
const silk = (x: number, y: number): number => {
  const s = x + 0.55 * y;
  const wave = Math.sin(s / 47) + 0.6 * Math.sin(s / 21 + 1.3) + 0.35 * Math.sin(s / 11 + y / 60);
  return 0.5 + 0.5 * Math.tanh(1.1 * wave);
};
const ribbon = draw(
  "ribbon",
  1024,
  256,
  (px, py) => {
    const u = Math.abs(px - 512);
    // The front, a little fuller in its middle.
    const bend = 4 * Math.cos((u / 400) * (Math.PI / 2));
    const front = box(u, py - 118 + bend * 0.4, 400, 78 + bend);
    // The tail behind it, lower, with a notch.
    const drop = 164 + 6 * Math.sin((u - 350) / 26);
    const notch = 503 - 44 * (1 - Math.abs(py - drop) / 62);
    const tail = Math.max(Math.abs(py - drop) - 62, 336 - u, u - notch);
    // Where the front is folded back: a dark three-cornered piece between the two.
    const under = py - 118 - 78;
    const fold = Math.max(under - (u - 336) * 0.47, 336 - u, u - 400, -under - 3);
    const weave = 0.97 + 0.03 * Math.sin(py * 2.2) * Math.sin(px * 1.1);
    const stitch = (d: number) =>
      gauss(d + 11, 1.3) * (0.55 + 0.45 * Math.sign(Math.sin(px / 3.4)));
    const hem = (d: number) => gauss(d + 4, 1.8);
    let cover = 1 - smoothstep(-0.7, 0.7, tail);
    let gray = (0.2 + 0.42 * silk(px, py)) * mix(0.42, 1, smoothstep(392, 442, u));
    gray += 0.4 * hem(tail) + 0.25 * stitch(tail);
    if (fold < 0.7) {
      const c = 1 - smoothstep(-0.7, 0.7, fold);
      gray = mix(gray, 0.13, c);
      cover = Math.max(cover, c);
    }
    if (front < 0.7) {
      const c = 1 - smoothstep(-0.7, 0.7, front);
      // Calm and deep where the words stand, silk toward the ends.
      const quiet = 1 - smoothstep(210, 390, u);
      const t = (py - 40) / 156;
      let g = mix(
        0.24 + 0.5 * silk(px, py),
        0.3 + 0.1 * silk(px, py) + 0.13 * gauss(t - 0.16, 0.17),
        quiet,
      );
      g *= 1 - 0.35 * smoothstep(0.72, 1, t);
      g = g * weave + 0.5 * hem(front) + 0.42 * stitch(front);
      gray = mix(gray, g, c);
      cover = Math.max(cover, c);
    }
    const d = Math.min(front, tail);
    const low = Math.min(
      box(u, py - 126, 398, 78),
      Math.max(Math.abs(py - drop - 7) - 60, 340 - u, u - notch),
    );
    const edge = smoothstep(0, 12, Math.min(px, 1024 - px, py, 256 - py));
    return over(
      cover,
      gray,
      (0.5 * gauss(Math.max(0, low), 7) + 0.35 * gauss(Math.max(0, d), 3)) * edge,
    );
  },
  90,
);

// ---------------------------------------------------------------------------------------------------------------
// The brush
// ---------------------------------------------------------------------------------------------------------------

/** A stroke from left to right. dry: how early its bristles part. The gray is wet ink: a sheen on near black. */
const stroke = (
  name: string,
  w: number,
  h: number,
  thick: number,
  dry: number,
  seed: number,
  drops: number,
) =>
  draw(
    name,
    w,
    h,
    (px, py) => {
      const s = px / w;
      const mid = h * (0.5 + 0.05 * Math.sin(s * 3.6 + 0.5) - 0.03 * s);
      const half =
        h *
        thick *
        (0.86 + 0.14 * Math.sin(s * 5 + seed)) *
        Math.sqrt(smoothstep(0.012, 0.085, s)) *
        mix(1, 0.72, smoothstep(0.55, 1, s));
      const t = (py - mid) / Math.max(1, half); // -1 to 1 across the stroke
      // Each hair of the brush, and how it wanders and runs out.
      const hair = 0.6 * noise(t * 17 + seed, s * 2.2) + 0.4 * noise(t * 43, s * 5 + seed);
      const wet = noise(t * 7 + 3 * seed, s * 7);
      const ends = 0.985 - dry * hair - 0.07 * Math.abs(t) ** 1.5;
      const start = 0.02 + 0.045 * noise(t * 13, seed) + 0.05 * Math.abs(t) ** 3;
      const rim = 1 + 0.09 * (noise(s * 60, seed) - 0.5) + 0.06 * (hair - 0.5);
      const side = 1 - smoothstep(rim - 2.6 / Math.max(2, half), rim, Math.abs(t));
      const along = smoothstep(start, start + 0.012, s) * (1 - smoothstep(ends - 0.05, ends, s));
      const gaps =
        1 - smoothstep(0.5, 0.68, hair) * smoothstep(0.68, 0.98, s + 0.16 * (wet - 0.5)) * 0.95;
      let cover = half > 1 ? side * along * gaps : 0;
      for (let i = 0; i < drops; i++) {
        const [a, b, c] = [hash(i, seed), hash(i, seed + 1), hash(i, seed + 2)];
        const x = w * (0.06 + 0.9 * a);
        const y = mid + (b < 0.5 ? -1 : 1) * h * (thick + 0.05 + 0.1 * hash(i, seed + 3));
        const r = 1.2 + 4.5 * c * c;
        if (y > r + 3 && y < h - r - 3)
          cover = Math.max(
            cover,
            1 - smoothstep(r - 0.8, r + 0.8, Math.hypot(px - x, (py - y) * 1.1)),
          );
      }
      // Ink gathers at the rim of a stroke, and lies thinner in it.
      const sheen =
        0.4 + 0.42 * hair + 0.2 * gauss(t + 0.45, 0.2) - 0.35 * smoothstep(0.75, 1, Math.abs(t));
      const thin = mix(0.95, 1, smoothstep(0.3, 0.9, Math.abs(t))) * mix(0.95, 1, wet);
      return [clamp01(sheen), cover * thin];
    },
    28,
  );

const brushMask = draw("brush-mask", 256, 128, (x, y) => {
  const s = x / 256;
  const front = SHAPES.brushFront + 0.17 * (0.6 * noise(y / 9, 1) + 0.4 * noise(y / 3, 2)) + 0.02;
  return [1, (1 - smoothstep(front - 0.05, front, s)) * smoothstep(0, 0.01, s)];
});

// ---------------------------------------------------------------------------------------------------------------
// The metal plate
// ---------------------------------------------------------------------------------------------------------------

/** The plate's outline: a box whose corners are cut out round. */
const plateShape = (x: number, y: number, w: number, h: number, bite: number): number =>
  Math.max(box(x, y, w, h), bite - Math.hypot(Math.abs(x) - w, Math.abs(y) - h));
/** How far a point is from it outside, for its shadow. */
const plateAway = (x: number, y: number, w: number, h: number, bite: number): number => {
  const [u, v] = [Math.abs(x) - w, Math.abs(y) - h];
  if (u <= -bite || v <= -bite) return box(x, y, w, h);
  const r = Math.hypot(u, v);
  return r < bite && u < 0 && v < 0
    ? bite - r
    : Math.min(Math.hypot(u + bite, v), Math.hypot(u, v + bite));
};
const PLATE = (x: number, y: number) => plateShape(x, y, 494, 106, 30);
const FIELD = (x: number, y: number) => plateShape(x, y, 458, 78, 26);

const plate = draw(
  "plate",
  1024,
  256,
  (px, py) => {
    const [x, y] = [px - 512, py - 124];
    const d = PLATE(x, y);
    const f = FIELD(x, y);
    const slope = (shape: (a: number, b: number) => number) => {
      const gx = shape(x + 0.7, y) - shape(x - 0.7, y);
      const gy = shape(x, y + 0.7) - shape(x, y - 0.7);
      return (-0.45 * gx - gy) / 1.55; // light from above, a little from the left
    };
    // Steel, brushed along its length, with a few long scratches and spots of age.
    const brushed = 0.6 * noise(px / 46, py * 1.1) + 0.4 * noise(px / 13 + 7, py * 0.9 + 31);
    const age = cloud(px / 60 + 4, py / 44);
    let g =
      0.42 + 0.2 * (brushed - 0.5) + 0.13 * gauss(y + 62, 34) - 0.16 * smoothstep(0.55, 0.8, age);
    if (d > -11) g += 0.5 * slope(PLATE) * smoothstep(-11, -6, d) + 0.05;
    if (f > -1 && f < 6) g += -0.34 * slope(FIELD) * (1 - smoothstep(4, 6, f));
    // The field is sunk and dark: the words stand there.
    const sunk = 1 - smoothstep(-0.8, 0.8, f);
    const deep =
      0.13 + 0.075 * (brushed - 0.5) + 0.05 * gauss(y - 40, 40) - 0.09 * gauss(y + 78, 13);
    g = mix(g, deep, sunk);
    // Rivets on the rim, at the middle of the short sides and along the long ones.
    for (const [rx, ry] of [
      [476, 0],
      [476, -48],
      [476, 48],
      [300, 92],
      [100, 92],
    ] as const) {
      const [ex, ey] = [Math.abs(x) - rx, ry === 92 ? Math.abs(y) - 92 : y - ry];
      const e = Math.hypot(ex, ey);
      if (e < 9) {
        const lit = clamp01(
          0.5 - 0.09 * (x < 0 ? -ex : ex) - 0.12 * (ry === 92 && y < 0 ? -ey : ey),
        );
        g = mix(g, 0.16 + 0.7 * lit, 1 - smoothstep(4.4, 5.6, e));
        g *= 1 - 0.55 * gauss(e - 6.4, 1.1);
      }
    }
    const scratch = gauss(y + 0.12 * x - 60, 0.7) + gauss(y - 0.2 * x + 88, 0.6);
    g += 0.12 * scratch * noise(px / 30, 3) * (1 - 0.6 * sunk);
    const cold = blend([1, 1, 1], [0.84, 0.92, 1.04], 0.7);
    const cover = 1 - smoothstep(-0.7, 0.7, d);
    const low = plateAway(x, y - 8, 494, 106, 30);
    const edge = smoothstep(0, 10, Math.min(px, 1024 - px, py, 256 - py));
    return over(cover, scale(cold, clamp01(g)), 0.62 * gauss(Math.max(0, low), 6) * edge);
  },
  52,
);

/** What is engraved in the plate and filled with color: a line round the field, and leaves in its ends. */
const engraving = draw(
  "plate-inlay",
  1024,
  256,
  (px, py) => {
    const [x, y] = [px - 512, py - 124];
    const f = FIELD(x, y);
    let d = Math.min(Math.abs(f + 7) - 1.5, Math.abs(f + 13) - 0.45);
    // A stem from the middle of each end, with leaves that curl to both sides.
    const u = 446 - Math.abs(x);
    const v = Math.abs(y);
    if (u > 0 && u < 130 && v < 66) {
      for (let i = 0; i < 4; i++) {
        const [cx, cy, r] = [24 + i * 20, 13 + (3 - i) * 9.5, 9 + (3 - i) * 2.6];
        const [ex, ey] = [u - cx, v - cy];
        const e = Math.hypot(ex, ey);
        const spin = mod(Math.atan2(ey, ex) + 2.2, TAU) / TAU;
        d = Math.min(d, Math.abs(e - r * mix(0.25, 1, spin)) - mix(0.7, 1.9, spin));
      }
      d = Math.min(d, sdSegment(u, v, 12, 0, 104, 0) - mix(1.8, 0.4, clamp01(u / 104)));
      d = Math.min(d, Math.abs(u - 110) + v - 6);
    }
    const cover = 1 - smoothstep(-0.6, 0.7, d);
    // The upper wall of a groove lies in the dark, its lower one catches the light.
    return over(cover, 0.86 + 0.14 * noise(px / 8, py / 8), 0.75 * gauss(Math.max(0, d), 1.7));
  },
  48,
);

// ---------------------------------------------------------------------------------------------------------------
// What more than one style and the scenes share
// ---------------------------------------------------------------------------------------------------------------

const line = (w: number, h: number, x: number, y: number, half: number): Tone => {
  const u = Math.abs(x - w / 2) / (w / 2);
  const thin = half * (1 - 0.7 * u);
  return over(
    (1 - smoothstep(thin - 0.6, thin + 0.6, Math.abs(y - h / 2))) * (1 - smoothstep(0.55, 0.98, u)),
    1,
    0.55 * gauss(y - h / 2, 4) * (1 - smoothstep(0.5, 0.97, u)),
  );
};

export const DRAWINGS: readonly Drawing[] = [
  paper,
  roll,
  circle,
  starred,
  ribbon,
  stroke("stroke", 1024, 256, 0.4, 0.3, 5, 26),
  stroke("stroke-thin", 512, 64, 0.2, 0.5, 12, 0),
  brushMask,
  plate,
  engraving,
  // A night sky without an edge, for the constellation.
  draw(
    "night",
    512,
    128,
    (x, y) => {
      const [u, v] = [(x - 256) / 256, (y - 64) / 64];
      const away = Math.hypot(u, v * mix(1, 0.86, 1 - Math.abs(u)));
      // Two slow layers and a little of a finer one: veils of light, no speckle.
      const [p, q] = [x / 58 + 0.5 * noise(x / 40, y / 26), y / 30];
      const c =
        0.62 * noise(p + 8, q) + 0.28 * noise(2.1 * p, 2.1 * q + 3) + 0.1 * noise(5 * p, 5 * q);
      const body = 1 - smoothstep(0.42, 0.98, away + 0.34 * (c - 0.45));
      const glow = 0.16 + 0.62 * smoothstep(0.42, 0.85, c) * (1 - smoothstep(0.35, 0.95, away));
      return [glow, 0.86 * body * (1 - smoothstep(0.72, 0.99, Math.max(Math.abs(u), Math.abs(v))))];
    },
    46,
  ),
  // A star with four rays, white in its heart.
  draw("star", 64, 64, (x, y) => {
    const [u, v] = [Math.abs(x - 32), Math.abs(y - 32)];
    const r = Math.hypot(u, v);
    const rays =
      gauss(v, 0.6 + 1.3 * (1 - clamp01(u / 30))) * (1 - smoothstep(6, 30, u)) +
      gauss(u, 0.6 + 1.3 * (1 - clamp01(v / 30))) * (1 - smoothstep(6, 30, v));
    const cover =
      clamp01(rays + 1.4 * gauss(r, 3.4) + 0.3 * gauss(r, 8)) * (1 - smoothstep(25, 31, r));
    return over(cover, 1, 0.35 * gauss(r, 10) * (1 - smoothstep(24, 31, r)));
  }),
  // Dark behind words on open ground: no edge.
  draw("haze", 256, 64, (x, y) => {
    const [u, v] = [(x - 128) / 128, (y - 32) / 32];
    return [0, 0.82 * (1 - smoothstep(0.12, 0.97, Math.hypot(Math.abs(u) ** 1.4, v)))];
  }),
  // Dark behind the circle of runes, even to near its rim.
  draw("disc", 128, 128, (x, y) => [
    0,
    0.8 * (1 - smoothstep(0.78, 0.98, Math.hypot(x - 64, y - 64) / 64)),
  ]),
  draw("glow", 128, 128, (x, y) => {
    const r = Math.hypot(x - 64, y - 64) / 64;
    return [1, (1 - smoothstep(0, 0.97, r)) ** 1.6];
  }),
  // A line that runs out to both sides, with a gem in its middle.
  draw("rule", 256, 32, (x, y) => {
    const gem = Math.abs(x - 128) + Math.abs(y - 16) - 6.5;
    const gap = smoothstep(9, 13, Math.abs(x - 128));
    const [gray, alpha] = line(256, 32, x, y, 1.3);
    const cover = 1 - smoothstep(-0.6, 0.7, gem);
    if (cover > 0) return over(cover, gem < -3.2 ? 1 : 0.8, 0.6);
    return [gray, Math.max(alpha * gap, 0.55 * gauss(Math.max(0, gem), 3))];
  }),
  // A light that is moved over something. It leans.
  draw("sheen", 128, 64, (x, y) => {
    const d = x - 64 + (y - 32) * 0.5;
    return [
      1,
      (gauss(d, 9) + 0.35 * gauss(d - 24, 3)) * (1 - smoothstep(44, 62, Math.abs(x - 64))),
    ];
  }),
  // Cuts one half of something. Its rim is soft, so the cut is no hard line.
  draw("half-mask", 64, 64, (x, y) => [
    1,
    smoothstep(0, 1.6, x) *
      smoothstep(0, 1.6, 64 - x) *
      smoothstep(0, 1.6, y) *
      smoothstep(0, 1.6, 64 - y),
  ]),
  // The bar of a reputation: what it runs in, and the bar.
  draw("bar-back", 256, 16, (x, y) => {
    const d = box(x - 128, y - 8, 125, 5, 5);
    return over(
      1 - smoothstep(-0.6, 0.6, d),
      0.12 + 0.75 * gauss(d + 0.6, 0.7),
      0.4 * gauss(Math.max(0, d), 1.5),
    );
  }),
  draw("bar-fill", 8, 16, (_x, y) => [
    mix(1, 0.62, smoothstep(3, 14, y)) + 0.2 * gauss(y - 4, 1.6),
    1,
  ]),
  // The scenes.
  draw("mote", 32, 32, (x, y) => {
    const r = Math.hypot(x - 16, y - 16);
    return [1, clamp01(1.3 * gauss(r, 2.2) + 0.4 * gauss(r, 5.5)) * (1 - smoothstep(12, 15.5, r))];
  }),
  draw(
    "mist",
    256,
    64,
    (x, y) => {
      const [u, v] = [(x - 128) / 128, (y - 32) / 32];
      const c = cloud(x / 38 + 3, y / 17 + 2);
      const out =
        (1 - smoothstep(0.35, 0.98, Math.abs(u))) * (1 - smoothstep(0.1, 0.96, Math.abs(v)));
      return [1, 0.75 * smoothstep(0.3, 0.72, c) * out];
    },
    40,
  ),
  draw("ripple", 256, 64, (x, y) => {
    const [u, v] = [(x - 128) / 120, (y - 32) / 27];
    const r = Math.hypot(u, v);
    const d = (r - 0.92) * 27;
    const near = 0.55 + 0.45 * smoothstep(-0.8, 0.8, v);
    return [1, near * (0.9 * gauss(d, 1.3) + 0.35 * gauss((r - 0.68) * 27, 1.6))];
  }),
  draw("bubble", 64, 64, (x, y) => {
    const r = Math.hypot(x - 32, y - 32);
    const rim =
      0.8 * gauss(r - 25, 1.5) + 0.22 * smoothstep(8, 25, r) * (1 - smoothstep(25, 26.5, r));
    const light =
      gauss(Math.hypot(x - 23, (y - 21) * 1.3), 3.4) + 0.5 * gauss(Math.hypot(x - 42, y - 44), 2.2);
    return [1, clamp01(rim + light)];
  }),
  draw("thread", 256, 64, (x, y) => {
    const s = x / 256;
    const mid = 32 + 15 * Math.sin(s * 7.2) * (1 - 0.5 * s) + 4 * Math.sin(s * 19);
    const slope = (108 * Math.cos(s * 7.2) * (1 - 0.5 * s) + 76 * Math.cos(s * 19)) / 256;
    const d = Math.abs(y - mid) / Math.hypot(1, slope);
    const twist = 0.78 + 0.22 * Math.sin(x * 1.3 + y * 0.9);
    const out = smoothstep(0, 0.12, s) * (1 - smoothstep(0.88, 1, s));
    const [gray, alpha] = inked(d, 1.4, twist, 2, 0.35);
    return [gray, alpha * out];
  }),
];

const fileOf = (d: Drawing) => `${d.name}.png`;

export function build(): number {
  mkdirSync(OUT, { recursive: true });
  let bytes = 0;
  for (const d of DRAWINGS) {
    const file = packPng(d.w, d.h, d.pixels());
    writeFileSync(join(OUT, fileOf(d)), file);
    bytes += file.length;
  }
  for (const name of readdirSync(OUT))
    if (/\.(png|tga|blp)$/.test(name) && !DRAWINGS.some((d) => fileOf(d) === name))
      unlinkSync(join(OUT, name));
  return bytes;
}

/** What is wrong with the files, and how many bytes they take. Pixels count, not bytes: zlib versions differ. */
export function check(): { problems: string[]; bytes: number } {
  const problems: string[] = [];
  let bytes = 0;
  for (const d of DRAWINGS) {
    const path = join(OUT, fileOf(d));
    if (!existsSync(path)) {
      problems.push(`${path} is missing`);
      continue;
    }
    const file = new Uint8Array(readFileSync(path));
    bytes += file.length;
    const { width, height, rgba } = decodePng(file);
    const want = d.pixels();
    if (width !== d.w || height !== d.h || !rgba.every((v, i) => v === want[i]))
      problems.push(`${path} is stale`);
  }
  for (const name of existsSync(OUT) ? readdirSync(OUT) : [])
    if (!name.startsWith(".") && !DRAWINGS.some((d) => fileOf(d) === name))
      problems.push(`${join(OUT, name)} is not drawn by this script`);
  if (bytes > BUDGET) problems.push(`the files take ${bytes} bytes, more than ${BUDGET}`);
  return { problems, bytes };
}

if (import.meta.main) {
  const command = process.argv[2];
  if (command === "build") console.log(`banners: ${DRAWINGS.length} files, ${build()} bytes`);
  else if (command === "check") {
    const { problems, bytes } = check();
    for (const problem of problems)
      console.error(`banners: ${problem}; run bun scripts/banner-textures.ts build`);
    if (problems.length > 0) process.exit(1);
    console.log(`banners check: OK (${bytes} bytes)`);
  } else if (command === "sheet") (await import("./banner-sheet.ts")).sheet();
  else {
    console.error("usage: bun scripts/banner-textures.ts build | check | sheet");
    process.exit(1);
  }
}
