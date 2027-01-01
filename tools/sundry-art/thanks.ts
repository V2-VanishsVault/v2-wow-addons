#!/usr/bin/env bun
/**
 * Draws the two small textures of Sundry's thank-you card (addons/Sundry/ThanksCard.lua), white on nothing. The card
 * tints them with the class color.
 *
 *   bun tools/sundry-art/thanks.ts build      writes them into addons/Sundry/Media
 *   bun tools/sundry-art/thanks.ts check      draws them again and compares each pixel
 */
import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { decodePng, packPng } from "../../scripts/png.ts";

const MEDIA = join(import.meta.dir, "../../addons/Sundry/Media");
/** So many points a side for each pixel. */
const FINE = 4;

const clamp = (v: number): number => Math.max(0, Math.min(1, v));

/** How bright a point is, 0 to 1. x and y run from -1 to 1. */
type Shape = (x: number, y: number) => number;

/** A star with four long rays and a soft heart. It is dark at the edge of the file, so nothing is cut off. */
const spark: Shape = (x, y) => {
  const far = Math.hypot(x, y);
  const end = clamp(1 - far) ** 1.5;
  const ray = (along: number, across: number): number =>
    Math.exp(-((across / (0.018 + 0.07 * clamp(1 - Math.abs(along)) ** 3)) ** 2)) * end;
  return clamp(Math.max(ray(x, y), ray(y, x)) + 0.9 * Math.exp(-((far / 0.16) ** 2)) * end);
};

/** A thin ring for the portrait, with a soft light around it. The hole is 0.72 of the file. */
const ring: Shape = (x, y) => {
  const far = Math.hypot(x, y);
  const line = clamp((0.045 - Math.abs(far - 0.765)) / 0.012);
  const outside = far > 0.765 ? 0.5 * clamp((0.99 - far) / 0.225) ** 2 : 0;
  return clamp(Math.max(line, outside));
};

function draw(size: number, shape: Shape): Uint8Array {
  const rgba = new Uint8Array(size * size * 4).fill(255);
  for (let row = 0; row < size; row++) {
    for (let column = 0; column < size; column++) {
      let sum = 0;
      for (let i = 0; i < FINE * FINE; i++) {
        const x = column + ((i % FINE) + 0.5) / FINE;
        const y = row + (Math.floor(i / FINE) + 0.5) / FINE;
        sum += shape((x / size) * 2 - 1, (y / size) * 2 - 1);
      }
      rgba[(row * size + column) * 4 + 3] = Math.round((sum / (FINE * FINE)) * 255);
    }
  }
  return rgba;
}

const FILES = [
  { name: "thanks-spark.png", size: 64, shape: spark },
  { name: "thanks-ring.png", size: 128, shape: ring },
];

const mode = process.argv[2];
if (mode !== "build" && mode !== "check") {
  console.error("usage: bun tools/sundry-art/thanks.ts build | check");
  process.exit(1);
}
for (const { name, size, shape } of FILES) {
  const path = join(MEDIA, name);
  const rgba = draw(size, shape);
  if (mode === "build") {
    writeFileSync(path, packPng(size, size, rgba));
    console.log(`wrote ${name}`);
  } else {
    const there = decodePng(readFileSync(path));
    const same = there.width === size && Buffer.from(there.rgba).equals(Buffer.from(rgba));
    console.log(`${name}: ${same ? "same" : "DIFFERENT"}`);
    if (!same) process.exitCode = 1;
  }
}
