#!/usr/bin/env bun
/**
 * The textures of Lustre's Cursor page (ADR-0155), drawn by code and our own work.
 *
 *   bun scripts/cursor-textures.ts build    write addons/Lustre/Textures/cursor/
 *   bun scripts/cursor-textures.ts check    fail when a file is missing, stale, too many, or the budget is broken
 *   bun scripts/cursor-textures.ts sheet    draw every look on light, mid and dark into dist/sheets/cursor.png
 *
 * They are not in Textures/Manifest.lua: the Lua files in Cursor/ name them.
 *
 * Most are gray with the shape in alpha, and the game colors them. A tint multiplies, so what is white here takes the
 * color and what is black stays black: that is how each piece carries its own dark edge, and stays in sight on snow.
 * The same file laid once more with ADD gives light, because its black adds nothing.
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

export const OUT = resolve(import.meta.dir, "../addons/Lustre/Textures/cursor");
/** What all files together may take. */
export const BUDGET = 300 * 1024;

/** The numbers Cursor/Around.lua and Cursor/Ring.lua share with the drawings: cursor-textures.test.ts compares them. */
export const SHAPES = {
  /** Where the line of a ring lies, from the middle, as a part of the file. */
  ringRadius: 0.42,
  /** Where the crest of a wave lies. */
  waveRadius: 0.42,
  /** The five widths of the ring's line, as parts of the file. */
  thickness: [0.014, 0.024, 0.038, 0.056, 0.08],
} as const;

export type Drawing = { name: string; w: number; h: number; pixels: () => Uint8Array };

/** gray and alpha of a point, both 0 to 1. */
type Tone = readonly [number, number];
const draw = (name: string, w: number, h: number, at: (x: number, y: number) => Tone): Drawing => ({
  name,
  w,
  h,
  pixels: once(() => {
    const out = new Uint8Array(w * h * 4);
    for (let y = 0; y < h; y++)
      for (let x = 0; x < w; x++) {
        const [gray, alpha] = at(x + 0.5, y + 0.5);
        const a = Math.round(255 * clamp01(alpha));
        if (a === 0) continue;
        const v = Math.round(255 * clamp01(gray));
        out.set([v, v, v, a], (y * w + x) * 4);
      }
    return out;
  }),
});

/** Color over a shadow: how much of a point the color covers and how gray it is, then the shadow's strength. */
const over = (color: number, gray: number, shadow: number): Tone => {
  const c = clamp01(color);
  const a = c + clamp01(shadow) * (1 - c);
  return a <= 0 ? [0, 0] : [(gray * c) / a, a];
};
/** A shape from its distance in texels, below 0 inside: a hard edge, then a shadow that ends after `soft`. */
const edged = (d: number, gray: number, soft: number, dark = 0.8): Tone =>
  over(0.5 - d, gray, dark * (1 - smoothstep(0.5, soft, d)));

const hash = (i: number, j: number): number => {
  const n = Math.sin(i * 127.1 + j * 311.7) * 43758.5453;
  return n - Math.floor(n);
};
const noise = (x: number, y: number): number => {
  const [i, j] = [Math.floor(x), Math.floor(y)];
  const [u, v] = [smoothstep(0, 1, x - i), smoothstep(0, 1, y - j)];
  return mix(mix(hash(i, j), hash(i + 1, j), u), mix(hash(i, j + 1), hash(i + 1, j + 1), u), v);
};

const S = 64;
const C = S / 2;
const L = 256;
const M = L / 2;
/** Clear at the edge of the file, so that nothing is cut off. */
const inside = (r: number, half: number): number => 1 - smoothstep(half * 0.86, half * 0.98, r);

/** Runes of the Elder Futhark as strokes "x,y x,y", 1 high and up to 0.7 wide: f, a, r, g, h, z, s, d. */
const RUNES = [
  "0,0 0,1 / 0,.38 .6,.06 / 0,.66 .6,.34",
  "0,0 0,1 / 0,.05 .5,.32 / 0,.35 .5,.62",
  "0,1 0,0 .5,.25 0,.5 .55,1",
  "0,0 .7,1 / .7,0 0,1",
  "0,0 0,1 / .6,0 .6,1 / 0,.32 .6,.62",
  ".35,0 .35,1 / 0,.05 .35,.42 .7,.05",
  ".55,0 0,.42 .55,.58 0,1",
  "0,0 0,1 .7,0 .7,1 0,0",
].map((rune) =>
  rune
    .split(" / ")
    .map((s) => s.split(" ").map((p) => p.split(",").map(Number) as [number, number])),
);

/** How far a point is from the middle of the nearest stroke of its rune, in texels. */
function runeFrom(x: number, y: number): number {
  const strokes = RUNES[Math.floor(y / S) * 4 + Math.floor(x / S)] ?? [];
  const wide = Math.max(...strokes.flat().map(([u]) => u));
  const [px, py] = [(mod(x, S) - C) / 38 + wide / 2, (mod(y, S) - C) / 38 + 0.5];
  let d = Infinity;
  for (const s of strokes)
    for (let i = 1; i < s.length; i++) {
      const [a, b] = [s[i - 1], s[i]];
      if (a && b) d = Math.min(d, sdSegment(px, py, a[0], a[1], b[0], b[1]));
    }
  return d * 38;
}

/** Three curved arms that run out and get thin. way = 1 for those that trail when it turns to the left. */
const swirl =
  (way: number) =>
  (x: number, y: number): Tone => {
    const [dx, dy] = [(x - M) * way, M - y];
    const r = Math.hypot(dx, dy) / M;
    const arm = TAU / 3;
    // Across the arm, in texels.
    const turn = mod(Math.atan2(dy, dx) + 2.5 * Math.log(r + 0.05) + arm / 2, arm) - arm / 2;
    const across = (Math.abs(turn) * r * M) / Math.hypot(1, 2.5);
    const width = 11 * smoothstep(0.2, 0.5, r) * (1 - smoothstep(0.5, 0.88, r));
    if (width < 0.4) return [0, 0];
    return edged(across - width, mix(0.72, 1, 1 - across / (width + 1)), 7, 0.75);
  };

/** A sector that is brightest at its front edge and fades out behind it. way = 1: it turns to the left. */
const sweep =
  (way: number) =>
  (x: number, y: number): Tone => {
    const [dx, dy] = [x - M, (M - y) * way];
    const r = Math.hypot(dx, dy);
    const behind = mod(-Math.atan2(dy, dx), TAU);
    const ends = smoothstep(20, 34, r) * (1 - smoothstep(112, 122, r));
    const ahead = behind > TAU / 2 ? (TAU - behind) * r : 0;
    const front = ahead > 0 ? 1 - smoothstep(0, 1.5, ahead) : 1;
    const fan = ahead > 0 ? 0 : clamp01(1 - behind / 1.9) ** 1.5;
    const line = 1 - smoothstep(3, 5, behind * r);
    const shadow = ahead > 0 ? 0.6 * (1 - smoothstep(0, 7, ahead)) : 0.6 * fan;
    return over(ends * front * Math.max(0.66 * fan, line), 1, ends * shadow);
  };

const RIBBON = 64;

export const DRAWINGS: readonly Drawing[] = [
  // Light round a piece, for ADD: a hot middle and a wide soft fall.
  draw("glow", S, S, (x, y) => {
    const r = Math.hypot(x - C, y - C);
    return [1, (0.62 * gauss(r, 5.5) + 0.42 * gauss(r, 12)) * inside(r, C)];
  }),
  // A soft point without an edge of its own, for pieces that overlap. Its shadow is a file of its own, laid under all.
  draw("dot", S, S, (x, y) => [1, 1 - smoothstep(9, 24, Math.hypot(x - C, y - C))]),
  draw("shade", S, S, (x, y) => [0, 0.72 * (1 - smoothstep(12, 31, Math.hypot(x - C, y - C)))]),
  // A bead, lit from the top left.
  draw("orb", S, S, (x, y) => {
    const [dx, dy] = [(x - C) / 21, (y - C) / 21];
    const r = Math.hypot(dx, dy);
    const nz = Math.sqrt(Math.max(0, 1 - r * r));
    const light = Math.max(0, -0.45 * dx - 0.55 * dy + 0.7 * nz);
    return edged((r - 1) * 21, 0.24 + 0.84 * light, 8, 0.85);
  }),
  // The light on a bead, for ADD, 2.1 times as large as it: a small highlight at the top left, light that comes round the
  // far edge, and a glow outside.
  draw("gleam", S, S, (x, y) => {
    const [dx, dy] = [x - C, y - C];
    const r = Math.hypot(dx, dy);
    const spot = 0.95 * gauss(Math.hypot(dx + 3.4, dy + 4), 1.9);
    const rim = 0.4 * gauss(r - 8.6, 1.3) * smoothstep(0, 9, dx + dy);
    const halo = 0.5 * gauss(Math.max(0, r - 8), 6) * smoothstep(4, 11, r);
    return [1, (spot + rim + halo) * inside(r, C)];
  }),
  // A cut star that tumbles: each of its four points is a ridge with a light and a dark side.
  draw("facet", S, S, (x, y) => {
    const [px, py] = [(x - C) / 30, (y - C) / 30];
    const [dx, dy] = [Math.abs(px), Math.abs(py)];
    const [long, short] = [Math.max(dx, dy), Math.min(dx, dy)];
    // Straight sides from each point to a waist between them.
    const waist = 0.23;
    const slope = Math.hypot(1 - waist, waist);
    const d = ((short * (1 - waist) + long * waist - waist) / slope) * 30;
    // Lit from the top left: the side of a ridge that faces it is bright.
    const across = dx > dy ? -Math.sign(py) : -Math.sign(px);
    const ridge = 0.5 + 0.5 * across * smoothstep(0, 0.035, short);
    const gray = mix(0.5, 1, ridge) + 0.3 * (1 - smoothstep(0, 0.2, Math.hypot(px, py)));
    const [t, a] = edged(d, clamp01(gray), 5, 0.9);
    return [t, a * inside(Math.hypot(x - C, y - C), C + 1)];
  }),
  // Its glint, for ADD: a hot middle with four thin rays.
  draw("glint", S, S, (x, y) => {
    const [dx, dy] = [Math.abs(x - C), Math.abs(y - C)];
    const r = Math.hypot(dx, dy);
    const ray = (along: number, off: number) =>
      gauss(off, 1.5 * (1 - along / C) + 0.5) * (1 - along / C) ** 1.6;
    const core = 0.7 * gauss(r, 3.6) + 0.3 * gauss(r, 9);
    return [1, (core + 0.85 * Math.max(ray(dx, dy), ray(dy, dx))) * inside(r, C)];
  }),
  // A star with four points.
  draw("star", S, S, (x, y) => {
    const [dx, dy] = [Math.abs(x - C) / 29, Math.abs(y - C) / 29];
    const k = (Math.sqrt(dx) + Math.sqrt(dy)) ** 2;
    const slope = Math.hypot(1 + Math.sqrt(dy / (dx + 0.02)), 1 + Math.sqrt(dx / (dy + 0.02)));
    const d = ((k - 0.94) / slope) * 29;
    const [t, a] = edged(d, 1, 5, 0.85);
    return [t, a * inside(Math.hypot(x - C, y - C), C + 1)];
  }),
  // Cut into stone and filled with light: brightest along the middle of a stroke.
  draw("runes", 4 * S, 2 * S, (x, y) => {
    const d = runeFrom(x, y);
    return edged(d - 3.3, mix(1, 0.62, smoothstep(0.6, 3.3, d)), 6.5, 0.9);
  }),
  // The light of the same runes, for ADD: a hot line in each stroke, and a glow round it.
  draw("runes-light", 4 * S, 2 * S, (x, y) => {
    const d = runeFrom(x, y);
    const [cx, cy] = [Math.abs(mod(x, S) - C), Math.abs(mod(y, S) - C)];
    const edge = 1 - smoothstep(C - 7, C - 1, Math.max(cx, cy));
    return [1, (0.55 * gauss(d, 1.5) + 0.4 * gauss(d, 6)) * edge];
  }),
  // An arrowhead that points to the left, with a notch behind.
  draw("mark", S, S, (x, y) => {
    const [dx, dy] = [(x - 15) * 1.15, Math.abs(y - C) * 1.15];
    const lean = Math.hypot(1, 0.52);
    const d = Math.max((dy - 0.52 * dx) / lean, (dx - 38 + 0.75 * (20 - dy)) / 1.25);
    return edged(d / 1.15, mix(0.8, 1, 1 - dy / 24), 6, 0.9);
  }),
  // A flake of fire, its tip up.
  draw("ember", S, S, (x, y) => {
    const v = (y - 6) / 48;
    const half = 14 * Math.sin(Math.PI * clamp01(v) ** 1.25) ** 0.85;
    const d = Math.abs(x - C + 4 * Math.sin(v * 5)) - half;
    const [t, a] = edged(d, mix(1, 0.6, Math.abs(x - C) / 13), 6, 0.8);
    return [t, a * smoothstep(-0.06, 0.12, v) * (1 - smoothstep(1.02, 1.16, v))];
  }),
  // A spark in flight to the right: a hot head and a thin tail.
  draw("streak", S, S, (x, y) => {
    const along = (x - 5) / 54;
    const half = 7.5 * clamp01(along) ** 1.3 * Math.sqrt(clamp01((1 - along) * 5));
    const d = Math.abs(y - C) - half;
    const [t, a] = edged(d, 1, 6, 0.85);
    return [t, a * smoothstep(0, 0.35, along) * (1 - smoothstep(0.99, 1.07, along))];
  }),
  draw("swirl", L, L, swirl(1)),
  draw("swirl-back", L, L, swirl(-1)),
  draw("sweep", L, L, sweep(1)),
  draw("sweep-back", L, L, sweep(-1)),
  // The crest of a ring that spreads.
  draw("wave", L, L, (x, y) => {
    const d = Math.abs(Math.hypot(x - M, y - M) - SHAPES.waveRadius * L);
    return over(1 - smoothstep(3, 8, d), 1, 0.7 * (1 - smoothstep(6, 17, d)));
  }),
  // A cloud, lit from above.
  draw("puff", 128, 128, (x, y) => {
    const r = Math.hypot(x - 64, y - 64) / 64;
    const n =
      0.55 * noise(x / 21 + 3, y / 21) +
      0.3 * noise(x / 10, y / 10 + 7) +
      0.15 * noise(x / 5, y / 5);
    const body = smoothstep(0.3, 0.95, n * 0.8 + 0.75 * (1 - r)) * (1 - smoothstep(0.45, 0.96, r));
    const dark = smoothstep(0.2, 0.7, n * 0.8 + 0.75 * (1 - r)) * (1 - smoothstep(0.5, 0.98, r));
    return over(body, clamp01(0.82 + 0.6 * (n - 0.42) + 0.2 * (1 - y / 64)), 0.4 * dark);
  }),
  // Across a ribbon: shadow, color, a brighter middle.
  draw("ribbon", 8, RIBBON, (_x, y) => {
    const d = Math.abs(y - RIBBON / 2);
    return over(
      1 - smoothstep(18, 21, d),
      mix(1, 0.72, smoothstep(6, 19, d)),
      0.8 * (1 - smoothstep(20, 31, d)),
    );
  }),
  // Across a trail of light: no edge at all. Tinted black it is the shadow under one.
  draw("beam", 8, RIBBON, (_x, y) => {
    const d = Math.abs(y - RIBBON / 2);
    return [1, gauss(d, 11) * (1 - smoothstep(26, 31.5, d))];
  }),
  ...SHAPES.thickness.map((thick, i) =>
    draw(`ring-${i + 1}`, L, L, (x, y) => {
      const d = Math.abs(Math.hypot(x - M, y - M) - SHAPES.ringRadius * L);
      const half = (thick * L) / 2;
      return edged(d - half, mix(1, 0.8, d / half), 5.5, 0.75);
    }),
  ),
  draw("ring-glow", 128, 128, (x, y) => {
    const r = Math.hypot(x - 64, y - 64);
    return [1, 0.75 * gauss(r - SHAPES.ringRadius * 128 * 0.8, 6) * inside(r, 64)];
  }),
  // The pointer of the live example.
  draw("pointer", 32, 32, (x, y) => {
    const [px, py] = [(x - 6) * 1.15, (y - 5) * 1.15];
    const head = Math.max(-px, (px - py) / Math.SQRT2, (py + 0.42 * px - 21) / 1.085);
    const tail = sdSegment(px, py, 6, 13, 11, 24) - 2.2;
    return edged(Math.min(head, tail) / 1.15, 0.94, 2.4, 1);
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
  if (command === "build") console.log(`cursor: ${DRAWINGS.length} files, ${build()} bytes`);
  else if (command === "check") {
    const { problems, bytes } = check();
    for (const problem of problems)
      console.error(`cursor: ${problem}; run bun scripts/cursor-textures.ts build`);
    if (problems.length > 0) process.exit(1);
    console.log(`cursor check: OK (${bytes} bytes)`);
  } else if (command === "sheet") (await import("./cursor-sheet.ts")).sheet();
  else {
    console.error("usage: bun scripts/cursor-textures.ts build | check | sheet");
    process.exit(1);
  }
}
