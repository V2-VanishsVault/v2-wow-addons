#!/usr/bin/env bun
/**
 * The pictures of Lustre's shapes for the unit frames (docs/plan/unit-shapes.md), drawn by code and our own work.
 *
 *   bun scripts/shape-textures.ts build    write them into dist/shapes/
 *   bun scripts/shape-textures.ts check    draw them again and fail when a file there is missing, stale or too many
 *   bun scripts/shape-textures.ts sheet    draw every end in its border into dist/sheets/shapes*.png
 *
 * They do not ship yet: the owner first tries in the game whether DaylightUI's masks take another picture at all. Then OUT
 * becomes addons/Lustre/Textures/shapes, and shape-textures.test.ts runs check().
 *
 * Masks: per shape, end and size one that keeps what lies inside the outline and one that stops short of it. The shape
 * lies in a quarter of the picture, beside a clear rim; the rest is solid. Shadows: per shape and reach one picture of
 * the whole right end, turned round for the left. All are white, and only their alpha counts.
 *
 * addons/Lustre/Shapes/Profiles.lua has the same shapes and numbers, and lays the pictures; shape-textures.test.ts
 * compares the two.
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
import { clamp01, once, sdSegment, smoothstep } from "./texture-kit.ts";

export const OUT = resolve(import.meta.dir, "../dist/shapes");
/** What all files together may take: 0.25 MiB. */
export const BUDGET = Math.floor(0.25 * 1024 * 1024);

/**
 * The drawings, not the player's choices: an angled end is "upper" (that corner is out) on one side of a frame and
 * "lower" on the other, as Inward in Profiles.lua says. A straight end has none. `at`: how far in the outline lies at a
 * height from 0 (top) to 1, as a share of the cut, and `depth` the cut by default, as a share of the height.
 */
export type Shape = { id: string; depth: number; at: (t: number) => number };
export const SHAPES: readonly Shape[] = [
  { id: "upper", depth: 0.5, at: (t) => t },
  { id: "lower", depth: 0.5, at: (t) => 1 - t },
  { id: "spear", depth: 0.4, at: (t) => Math.abs(2 * t - 1) },
  { id: "round", depth: 0.5, at: (t) => 1 - Math.sqrt(Math.max(0, 1 - (2 * t - 1) ** 2)) },
  { id: "cut", depth: 0.3, at: (t) => Math.max(0, 1 - 3 * Math.min(t, 1 - t)) },
  { id: "notch", depth: 0.3, at: (t) => 1 - Math.abs(2 * t - 1) },
  { id: "saber", depth: 0.55, at: (t) => 1 - Math.sqrt(Math.max(0, 1 - t * t)) },
  { id: "saberup", depth: 0.55, at: (t) => 1 - Math.sqrt(Math.max(0, 1 - (1 - t) ** 2)) },
];
/** The share of a mask the shape lies in, and its clear rim. */
export const END = 1 / 4;
export const RIM = 1 / 32;
export const SIZES = [32, 64, 128, 256] as const;
/** How far a shadow reaches, as shares of the frame's height. */
export const REACHES = [0.06, 0.09, 0.135, 0.2, 0.3, 0.45] as const;
const SHADOW_SIZE = 128;

export type Side = "left" | "right";
export type Drawing = { name: string; w: number; h: number; pixels: () => Uint8Array };

const white = (size: number, alpha: (x: number, y: number) => number): Uint8Array => {
  const out = new Uint8Array(size * size * 4).fill(255);
  for (let y = 0; y < size; y++)
    for (let x = 0; x < size; x++)
      out[(y * size + x) * 4 + 3] = Math.round(255 * clamp01(alpha(x, y)));
  return out;
};

/** Rows the outline is looked up at in one row of pixels; across a row its share of a pixel is exact. */
const ROWS = 16;

function mask(shape: Shape, stop: boolean, side: Side, size: number): Drawing {
  return {
    name: `${shape.id}-${stop ? "stop" : "keep"}-${side === "left" ? "l" : "r"}-${size}`,
    w: size,
    h: size,
    pixels: once(() => {
      // From the clear side, in pixels: where the picture begins to be solid.
      const edges = Array.from({ length: size }, (_, y) =>
        Array.from({ length: ROWS }, (_, i) => {
          const at = shape.at((y + (i + 0.5) / ROWS) / size);
          return size * (RIM + END * (stop ? 1 - at : at));
        }),
      );
      // A right end is clear on its right, and what stops there on its left.
      const turned = (side === "right") !== stop;
      return white(size, (x, y) => {
        const from = turned ? size - 1 - x : x;
        let sum = 0;
        for (const edge of edges[y] ?? []) sum += clamp01(from + 1 - edge);
        return sum / ROWS;
      });
    }),
  };
}

/** Under the border a shadow is solid to this depth and gone at the other, as shares of the frame's height. */
const UNDER = [0.035, 0.06] as const;

function shadow(shape: Shape, reach: number, i: number): Drawing {
  return {
    name: `${shape.id}-shadow-${i + 1}`,
    w: SHADOW_SIZE,
    h: SHADOW_SIZE,
    pixels: once(() => {
      // In heights of the frame: x in from the end, y down from the top. The frame goes on far past the picture.
      const line: [number, number][] = [[9, 0]];
      for (let n = 0; n <= 96; n++) line.push([shape.depth * shape.at(n / 96), n / 96]);
      line.push([9, 1]);
      const [wide, tall] = [shape.depth + reach, 1 + 2 * reach];
      return white(SHADOW_SIZE, (px, py) => {
        const x = shape.depth - ((px + 0.5) / SHADOW_SIZE) * wide;
        const y = ((py + 0.5) / SHADOW_SIZE) * tall - reach;
        let far = Number.POSITIVE_INFINITY;
        for (let n = 1; n < line.length; n++) {
          const [a, b] = [line[n - 1] ?? [0, 0], line[n] ?? [0, 0]];
          far = Math.min(far, sdSegment(x, y, a[0], a[1], b[0], b[1]));
        }
        const inside = y > 0 && y < 1 && x > shape.depth * shape.at(y);
        return inside ? 1 - smoothstep(UNDER[0], UNDER[1], far) : 1 - far / reach;
      });
    }),
  };
}

export const DRAWINGS: readonly Drawing[] = SHAPES.flatMap((shape) => [
  ...[false, true].flatMap((stop) =>
    (["left", "right"] as const).flatMap((side) =>
      SIZES.map((size) => mask(shape, stop, side, size)),
    ),
  ),
  ...REACHES.map((reach, i) => shadow(shape, reach, i)),
]);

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
    if (name.endsWith(".png") && !DRAWINGS.some((d) => fileOf(d) === name))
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
  if (command === "build") console.log(`shapes: ${DRAWINGS.length} files, ${build()} bytes`);
  else if (command === "check") {
    const { problems, bytes } = check();
    for (const problem of problems)
      console.error(`shapes: ${problem}; run bun scripts/shape-textures.ts build`);
    if (problems.length > 0) process.exit(1);
    console.log(`shapes check: OK (${bytes} bytes)`);
  } else if (command === "sheet") (await import("./shape-sheet.ts")).sheet();
  else {
    console.error("usage: bun scripts/shape-textures.ts build | check | sheet");
    process.exit(1);
  }
}
