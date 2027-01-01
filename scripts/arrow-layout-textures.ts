#!/usr/bin/env bun
/**
 * The textures of the Ring and the Pill, two layouts for the arrows that show the way. Drawn by code, our own work.
 *
 *   bun scripts/arrow-layout-textures.ts build    write addons/Lustre/Textures/arrow-layout/
 *   bun scripts/arrow-layout-textures.ts check    fail when a file is missing, stale, too many, or the budget is broken
 *   bun scripts/arrow-layout-textures.ts sheet    draw both layouts at their real size into dist/sheets/arrow-layouts.png
 *
 * They are not in Textures/Manifest.lua: ArrowLayout.lua names them. The dial has its own colors. The others are gray
 * with the shape in alpha, and the game colors them: what is black here stays black, so each carries its dark edge.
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
import { clamp01, gauss, mix, once, smoothstep } from "./texture-kit.ts";

export const OUT = resolve(import.meta.dir, "../addons/Lustre/Textures/arrow-layout");
/** What all files together may take. */
export const BUDGET = 96 * 1024;

/** Where things lie, as parts of the file. ArrowLayout.lua shares EDGE: arrow-layout-textures.test.ts compares them. */
export const SHAPES = {
  /** The outer edge of the dial. Outside it is only its shadow. */
  edge: 0.45,
  /** The middle of the thin ring, and how wide it is. */
  ring: 0.433,
  line: 0.02,
} as const;

export type Drawing = { name: string; side: number; pixels: () => Uint8Array };
type Rgba = readonly [number, number, number, number];

/** at gives red, green, blue and alpha of a point, all 0 to 1. Each pixel is the mean of 3 by 3 points. */
const draw = (name: string, side: number, at: (x: number, y: number) => Rgba): Drawing => ({
  name,
  side,
  pixels: once(() => {
    const out = new Uint8Array(side * side * 4);
    const N = 3;
    for (let y = 0; y < side; y++)
      for (let x = 0; x < side; x++) {
        const sum = [0, 0, 0, 0];
        for (let j = 0; j < N; j++)
          for (let i = 0; i < N; i++) {
            const c = at(x + (i + 0.5) / N, y + (j + 0.5) / N);
            const a = clamp01(c[3]);
            for (let k = 0; k < 3; k++) sum[k] = (sum[k] ?? 0) + clamp01(c[k] ?? 0) * a;
            sum[3] = (sum[3] ?? 0) + a;
          }
        const a = sum[3] ?? 0;
        const alpha = Math.round((255 * a) / N ** 2);
        if (alpha === 0) continue;
        const color = [0, 1, 2].map((k) => Math.round((255 * (sum[k] ?? 0)) / a));
        out.set([...color, alpha], (y * side + x) * 4);
      }
    return out;
  }),
});

const S = 256;
const M = S / 2;
/** A gray shape over its own soft shadow. */
const over = (shape: number, gray: number, shadow: number): Rgba => {
  const a = shape + shadow * (1 - shape);
  const v = a <= 0 ? 0 : (gray * shape) / a;
  return [v, v, v, a];
};

export const DRAWINGS: readonly Drawing[] = [
  // The dark glass: a little light from above, darker toward its edge, and a soft shadow on the ground around it.
  draw("dial", S, (x, y) => {
    const [dx, dy] = [(x - M) / S, (y - M) / S];
    const r = Math.hypot(dx, dy);
    const disc = 1 - smoothstep(SHAPES.edge - 0.003, SHAPES.edge, r);
    const shadow = 0.5 * (1 - smoothstep(SHAPES.edge, 0.5, r)) ** 1.5;
    const top = clamp01(0.5 - dy / (2 * SHAPES.edge));
    const light = 0.05 + 0.055 * top ** 1.5;
    // The fall of light inside the ring, as on a shallow bowl: dark under the upper edge, lit at the lower one.
    const near = smoothstep(0.3, SHAPES.edge, r);
    const bowl = near * (dy > 0 ? 0.05 * (dy / SHAPES.edge) : 0.035 * (dy / SHAPES.edge));
    const v = Math.max(0, light + bowl);
    const a = disc * 0.9 + shadow * (1 - disc);
    return [v * 0.92 * disc, v * 0.97 * disc, v * 1.18 * disc, a];
  }),
  // The thin ring. Brighter above than below, so that it looks like an edge and not like a drawn circle.
  draw("ring", S, (x, y) => {
    const [dx, dy] = [(x - M) / S, (y - M) / S];
    const d = Math.abs(Math.hypot(dx, dy) - SHAPES.ring);
    const line = 1 - smoothstep(SHAPES.line / 2 - 0.004, SHAPES.line / 2 + 0.002, d);
    const gray = mix(1, 0.62, smoothstep(-0.35, 0.4, dy));
    return over(line, gray, 0.55 * gauss(d, 0.014));
  }),
  // The mark for north, at the top: a small wedge on the ring that points out. The whole file turns.
  draw("north", S, (x, y) => {
    const [dx, dy] = [Math.abs(x - M) / S, (y - M) / S];
    const [tip, foot, half] = [-0.48, -0.368, 0.058];
    const along = (dy - tip) / (foot - tip);
    const slope = Math.hypot(1, half / (foot - tip));
    // A notch in its foot, so that it reads as a pointer.
    const back = dy - (foot - 0.024 * (1 - dx / half));
    const d = Math.max((dx - half * along) / slope, back);
    const shape = 1 - smoothstep(-0.002, 0.002, d);
    const inside = smoothstep(-0.497, -0.485, dy);
    return over(shape, x < M ? 1 : 0.78, 0.9 * inside * (1 - smoothstep(0, 0.016, d)));
  }),
  // The square at the left end of the Pill, for the accent color: a wash with a brighter edge.
  draw("tile", 64, (x, y) => {
    const q = [Math.abs(x - 32) - 19, Math.abs(y - 32) - 19] as const;
    const d = Math.hypot(Math.max(q[0], 0), Math.max(q[1], 0)) + Math.min(Math.max(...q), 0) - 11;
    const shape = 1 - smoothstep(-0.5, 0.5, d);
    const edge = smoothstep(-2.6, -1.6, d);
    const wash = mix(0.3, 0.17, y / 64);
    return [1, 1, 1, shape * mix(wash, mix(0.62, 0.34, y / 64), edge)];
  }),
  // Up a floor, beside the distance; turned over for down.
  draw("floor", 64, (x, y) => {
    const dx = Math.abs(x - 32);
    const arm = (top: number) => Math.abs((y - top - dx * 0.8) / Math.hypot(1, 0.8)) - 4;
    const d = Math.max(Math.min(arm(15), arm(32)), dx - 20);
    return over(1 - smoothstep(-0.6, 0.6, d), 1, 0.8 * (1 - smoothstep(0, 5, d)));
  }),
];

const fileOf = (d: Drawing) => `${d.name}.png`;

export function build(): number {
  mkdirSync(OUT, { recursive: true });
  let bytes = 0;
  for (const d of DRAWINGS) {
    const file = packPng(d.side, d.side, d.pixels());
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
    if (width !== d.side || height !== d.side || !rgba.every((v, i) => v === want[i]))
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
  if (command === "build") console.log(`arrow-layout: ${DRAWINGS.length} files, ${build()} bytes`);
  else if (command === "check") {
    const { problems, bytes } = check();
    for (const problem of problems)
      console.error(`arrow-layout: ${problem}; run bun scripts/arrow-layout-textures.ts build`);
    if (problems.length > 0) process.exit(1);
    console.log(`arrow-layout check: OK (${bytes} bytes)`);
  } else if (command === "sheet") (await import("./arrow-layout-sheet.ts")).sheet();
  else {
    console.error("usage: bun scripts/arrow-layout-textures.ts build | check | sheet");
    process.exit(1);
  }
}
