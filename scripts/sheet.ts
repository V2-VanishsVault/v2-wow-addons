#!/usr/bin/env bun
/**
 * Contact sheets: pictures drawn the way the game shows them, to judge them before they ship. The files may
 * be anywhere, so new art can be laid beside ours.
 *
 *   bun scripts/sheet.ts bar [file...]         each texture on a wide and a small bar, in three colors.
 *                                              Default: Lustre's bar textures
 *   bun scripts/sheet.ts portrait [file...]    each portrait image on a stand-in portrait, at three sizes.
 *                                              Default: Lustre's realistic images
 *
 * Writes dist/sheets/<kind>.png (gitignored) and prints the rows in order. Textures are read as the game
 * reads them: 2 by 2 texels for each screen pixel, no smaller copies. For the circles, draw the layers with
 * scripts/circles/build.ts.
 */
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { basename, join, resolve } from "node:path";
import { inOpening, type ShapeName } from "./ornament-engine.ts";
import { PINNED } from "./pinned-textures.ts";
import { decodePng, encodePng } from "./png.ts";
import { clamp01 } from "./texture-kit.ts";
import { decodeTga, fileName, OUT_DIR, PICTURES, TEXTURES } from "./textures.ts";

const ROOT = resolve(import.meta.dir, "..");
type Rgb = readonly [number, number, number];
type Image = { width: number; height: number; rgba: Uint8Array };

const GROUND: Rgb = [27, 29, 36];
const TINTS: readonly Rgb[] = [
  [70, 160, 255],
  [220, 60, 50],
  [90, 200, 90],
];
const GAP = 10;

class Sheet {
  readonly rgba: Uint8Array;
  constructor(
    readonly width: number,
    readonly height: number,
  ) {
    this.rgba = new Uint8Array(width * height * 4);
    for (let i = 0; i < this.rgba.length; i += 4) this.rgba.set([...GROUND, 255], i);
  }
  /** Lays a color, 0 to 255, over one pixel. */
  blend(x: number, y: number, color: Rgb, alpha: number): void {
    const i = (y * this.width + x) * 4;
    for (let k = 0; k < 3; k++)
      this.rgba[i + k] = this.rgba[i + k]! * (1 - alpha) + color[k]! * alpha;
  }
}

function open(file: string): Image {
  const bytes = new Uint8Array(readFileSync(file));
  return file.endsWith(".tga") ? decodeTga(bytes) : decodePng(bytes);
}

/** The texel mix at u, v (0 to 1): red, green, blue and alpha, 0 to 255. */
function sample({ width, height, rgba }: Image, u: number, v: number): number[] {
  const x = u * width - 0.5;
  const y = v * height - 0.5;
  const at = (n: number, size: number) => Math.max(0, Math.min(size - 1, n));
  const out = [0, 0, 0, 0];
  for (const [i, j] of [
    [0, 0],
    [1, 0],
    [0, 1],
    [1, 1],
  ] as const) {
    const col = Math.floor(x) + i;
    const row = Math.floor(y) + j;
    const share = (1 - Math.abs(x - col)) * (1 - Math.abs(y - row));
    const texel = (at(row, height) * width + at(col, width)) * 4;
    for (let k = 0; k < 4; k++) out[k]! += share * rgba[texel + k]!;
  }
  return out;
}

/** A row per texture, a column per bar: 240 x 24 in each color, then 110 x 10. */
function bars(images: readonly Image[]): Sheet {
  const columns = [
    ...TINTS.map((tint) => ({ width: 240, height: 24, tint })),
    ...TINTS.map((tint) => ({ width: 110, height: 10, tint })),
  ];
  const wide = columns.reduce((sum, c) => sum + c.width + GAP, GAP);
  const sheet = new Sheet(wide, images.length * (24 + GAP) + GAP);
  images.forEach((image, row) => {
    let left = GAP;
    for (const { width, height, tint } of columns) {
      const top = GAP + row * (24 + GAP) + (24 - height) / 2;
      for (let y = 0; y < height; y++)
        for (let x = 0; x < width; x++) {
          const c = sample(image, (x + 0.5) / width, (y + 0.5) / height);
          const lit = [0, 1, 2].map((k) => (c[k]! * tint[k]!) / 255) as unknown as Rgb;
          sheet.blend(left + x, top + y, lit, c[3]! / 255);
        }
      left += width + GAP;
    }
  });
  return sheet;
}

/** A portrait image is drawn round a ring whose radius is this share of half the picture. */
const RING = 0.45;
/** How much of the picture the ring's opening is. */
const OPENING = 0.772;

/** A row per image, on a plain portrait with a plain ring, 160, 96 and 64 pixels across. */
function portraits(images: readonly { image: Image; shape: ShapeName }[]): Sheet {
  const radii = [80, 48, 32];
  const cell = (r: number) => Math.ceil((2 * r) / RING);
  const wide = radii.reduce((sum, r) => sum + cell(r) + GAP, GAP);
  const high = cell(radii[0]!) + GAP;
  const sheet = new Sheet(wide, images.length * high + GAP);
  images.forEach(({ image, shape }, row) => {
    let left = GAP;
    for (const r of radii) {
      const size = cell(r);
      const top = GAP + row * high + Math.floor((high - GAP - size) / 2);
      for (let y = 0; y < size; y++)
        for (let x = 0; x < size; x++) {
          const nx = (x + 0.5 - size / 2) / r;
          const ny = (size / 2 - y - 0.5) / r;
          if (inOpening(shape, nx, ny)) sheet.blend(left + x, top + y, [52, 58, 84], 1);
          const c = sample(image, (x + 0.5) / size, (y + 0.5) / size);
          sheet.blend(left + x, top + y, c as unknown as Rgb, c[3]! / 255);
          // The game draws the ring over the image.
          if (inOpening(shape, nx, ny) && !inOpening(shape, nx / OPENING, ny / OPENING)) {
            const gray = 120 + 50 * clamp01(0.5 + ny / 2);
            sheet.blend(left + x, top + y, [gray, gray, gray], 1);
          }
        }
      left += size + GAP;
    }
  });
  return sheet;
}

const shapeOf = (file: string): ShapeName =>
  file.includes("-square") ? "square" : file.includes("-angled") ? "angled" : "round";

function main([kind, ...asked]: string[]): number {
  if (kind !== "bar" && kind !== "portrait") {
    console.error("usage: bun scripts/sheet.ts bar | portrait [file...]");
    return 1;
  }
  const ours =
    kind === "bar"
      ? [
          ...TEXTURES.filter((t) => t.kind === "bar").map(fileName),
          ...PICTURES.filter((p) => p.kind === "bar").map((p) => `${p.name}.png`),
        ].sort()
      : PINNED.filter((p) => p.set === "real").map((p) => `${p.name}.png`);
  const files = asked.length > 0 ? asked : ours.map((name) => join(OUT_DIR, name));
  const sheet =
    kind === "bar"
      ? bars(files.map(open))
      : portraits(files.map((file) => ({ image: open(file), shape: shapeOf(basename(file)) })));
  const out = join(ROOT, "dist", "sheets", `${kind}.png`);
  mkdirSync(join(out, ".."), { recursive: true });
  writeFileSync(out, encodePng(sheet.width, sheet.height, sheet.rgba));
  files.forEach((file, i) => {
    console.log(`${i + 1}. ${basename(file)}`);
  });
  console.log(`sheet: ${out}`);
  return 0;
}

if (import.meta.main) process.exitCode = main(process.argv.slice(2));
