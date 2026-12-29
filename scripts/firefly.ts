/**
 * Lightning Bug's pictures (ADR-0129), made from one of the flying bugs of its mascot's picture,
 * tools/lightning-bug-art/firefly.png (clear background, no halo). This adds a thin warm rim, so the dark body shows
 * on a dark screen, and yellow light around the lit abdomen, and makes it as small as needed.
 * scripts/icons.ts writes and checks the files.
 */
import { readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { shrink } from "./picture.ts";
import { decodePng } from "./png.ts";

const ART = join(resolve(import.meta.dir, ".."), "tools", "lightning-bug-art", "firefly.png");
/** The art's width and height, which is also the stores' size. */
export const ART_SIZE = 400;
/** The middle of the lit abdomen in the art. Button.lua puts the pulsing light there too. */
export const LIT = { x: 265, y: 278 } as const;
/** How far the light reaches: it ends just inside the picture. */
const REACH = 114;
const LIGHT = [255, 226, 70] as const;
const RIM = [255, 222, 150] as const;
const RIM_WIDTH = 7;

let art: Float64Array | undefined;

/** The finished picture at the art's size: red, green and blue times alpha, then alpha, 0 to 1. */
function picture(): Float64Array {
  if (art) return art;
  const { width, height, rgba } = decodePng(new Uint8Array(readFileSync(ART)));
  if (width !== ART_SIZE || height !== ART_SIZE)
    throw new Error(`${ART}: expected ${ART_SIZE} x ${ART_SIZE}`);
  const alpha = (x: number, y: number): number =>
    x < 0 || y < 0 || x >= width || y >= height ? 0 : (rgba[(y * width + x) * 4 + 3] ?? 0) / 255;
  const out = new Float64Array(width * height * 4);
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      const i = (y * width + x) * 4;
      const bug = alpha(x, y);
      const far = Math.hypot(x - LIT.x, y - LIT.y) / REACH;
      const light = far < 1 ? 0.8 * (1 - far) ** 1.3 : 0;
      let rim = 0;
      if (bug < 1) {
        for (let dy = -RIM_WIDTH; dy <= RIM_WIDTH; dy++) {
          for (let dx = -RIM_WIDTH; dx <= RIM_WIDTH; dx++) {
            const d = Math.hypot(dx, dy);
            if (d < RIM_WIDTH) rim = Math.max(rim, alpha(x + dx, y + dy) * (1 - d / RIM_WIDTH));
          }
        }
        rim *= 0.75;
      }
      for (let c = 0; c < 4; c++) {
        const of = (color: readonly number[]) => (c < 3 ? (color[c] ?? 0) / 255 : 1);
        const own = c < 3 ? (rgba[i + c] ?? 0) / 255 : 1;
        const under = of(RIM) * rim + of(LIGHT) * light * (1 - rim);
        out[i + c] = own * bug + under * (1 - bug);
      }
    }
  }
  art = out;
  return out;
}

/** The bug at size x size as RGBA bytes. */
export const firefly = (size: number): Uint8Array => shrink(picture(), ART_SIZE, size);

/** The soft round light the button pulses, white, so the button gives it its color. */
export function glow(size: number): Uint8Array {
  const out = new Uint8Array(size * size * 4).fill(255);
  const middle = size / 2;
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const far = Math.hypot(x + 0.5 - middle, y + 0.5 - middle) / (middle - 1);
      out[(y * size + x) * 4 + 3] = far < 1 ? Math.round(255 * (1 - far) ** 1.6) : 0;
    }
  }
  return out;
}
