/**
 * Tests for Lustre's bar textures of 512 x 64: they are the approved drawings, and nothing in them hides text or
 * the bar's fill. The four of scripts/sharp-textures.ts are much sharper than the soft ones of the same ideas.
 * What holds for every strip, these too, is in bar-textures.test.ts.
 */
import { describe, expect, test } from "bun:test";
import { createHash } from "node:crypto";
import { STRIP_PICTURES } from "./bar-textures.ts";
import { SHARP_H, SHARP_PICTURES, SHARP_W } from "./sharp-textures.ts";
import type { Picture } from "./texture-kit.ts";
import { PICTURES, render, TEXTURES } from "./textures.ts";

/** Drawing them takes some seconds on a fast Mac, once per run. */
const SLOW = 120_000;
const graysOf = (rgba: Uint8Array): Uint8Array => rgba.filter((_, i) => i % 4 === 0);
const meanOf = (values: ArrayLike<number>): number =>
  Array.from(values).reduce((sum, v) => sum + v, 0) / values.length;

// SHA-256 (the first 16 digits) of the grays of a strip.
const APPROVED: Record<string, string> = {
  "arcane-circle": "ffd4ecd2e5af924a",
  "bar-smoke": "f45a0de6d3ba680c",
  "beaten-metal": "f6bab7a794d41ad1",
  "futhark-runes": "a5fb2421e133c92b",
  "holy-beams": "688eac5acc821921",
  moonscript: "3a7d64b8f3c9694e",
  "torn-parchment": "aae2b2d867821c4a",
  wisps: "51f1439325591787",
};
/** All of that size, in file-name order. */
const LARGE = PICTURES.filter((p) => p.kind === "bar" && p.width === SHARP_W);

/** The soft strip with the same idea as each sharp one: from bar-textures.ts, or drawn in textures.ts. */
const SOFT: Record<string, string> = {
  "bar-smoke": "shadow",
  "beaten-metal": "hammered",
  "holy-beams": "holy",
  "torn-parchment": "parchment",
};

type Image = { width: number; height: number; grays: Uint8Array };
const imageOf = (p: Picture): Image => ({ ...p, grays: graysOf(p.pixels()) });

/**
 * How sharp a strip looks on a large unit frame, 760 x 76 pixels: the mean step (0 to 255) from a pixel to
 * its neighbors, over the steepest twentieth of the bar. A blurred picture has no steep places.
 */
function sharpness({ width, height, grays }: Image): number {
  const [w, h] = [760, 76];
  const at = (x: number, y: number): number =>
    grays[
      Math.max(0, Math.min(height - 1, y)) * width + Math.max(0, Math.min(width - 1, x))
    ] as number;
  const shown = Float64Array.from({ length: w * h }, (_, i) => {
    const u = (((i % w) + 0.5) * width) / w - 0.5;
    const v = ((Math.floor(i / w) + 0.5) * height) / h - 0.5;
    const [x, y] = [Math.floor(u), Math.floor(v)];
    const row = (j: number): number => at(x, j) * (x + 1 - u) + at(x + 1, j) * (u - x);
    return row(y) * (y + 1 - v) + row(y + 1) * (v - y);
  });
  const steps: number[] = [];
  for (let y = 0; y < h - 1; y++)
    for (let x = 0; x < w - 1; x++) {
      const here = shown[y * w + x] as number;
      const right = shown[y * w + x + 1] as number;
      const below = shown[(y + 1) * w + x] as number;
      steps.push(Math.hypot(right - here, below - here));
    }
  steps.sort((a, b) => b - a);
  return meanOf(steps.slice(0, Math.floor(steps.length / 20)));
}

function softSharpness(name: string): number {
  const strip = STRIP_PICTURES.find((p) => p.name === SOFT[name]);
  if (strip) return sharpness(imageOf(strip));
  const drawn = TEXTURES.find((t) => t.name === SOFT[name]);
  if (!drawn) throw new Error(`no soft strip for ${name}`);
  return sharpness({ ...drawn, grays: graysOf(render(drawn)) });
}

describe("the large strips", () => {
  test(
    "are the approved drawings, texel for texel",
    () => {
      const drawn: Record<string, string> = {};
      for (const flat of LARGE) {
        expect([flat.width, flat.height]).toEqual([SHARP_W, SHARP_H]);
        const hash = createHash("sha256").update(graysOf(flat.pixels()));
        drawn[flat.name] = hash.digest("hex").slice(0, 16);
      }
      expect(drawn).toEqual(APPROVED);
    },
    SLOW,
  );

  test(
    "of sharp-textures.ts have edges at least four times as steep as the soft ones",
    () => {
      for (const flat of SHARP_PICTURES) {
        const now = sharpness(imageOf(flat));
        // 30 to 58 when this was set; the soft ones have 2 to 11.
        expect({ name: flat.name, sharp: now > 28 }).toEqual({ name: flat.name, sharp: true });
        expect({ name: flat.name, gain: now > 4 * softSharpness(flat.name) }).toEqual({
          name: flat.name,
          gain: true,
        });
      }
    },
    SLOW,
  );

  test(
    "leave text and the fill clear: no dark spots, and room above for the light",
    () => {
      for (const flat of LARGE) {
        const { grays } = imageOf(flat);
        const mean = meanOf(grays) / 255;
        expect({ name: flat.name, middling: mean > 0.64 && mean < 0.745 }).toEqual({
          name: flat.name,
          middling: true,
        });
        const darkest = grays.reduce((least, v) => Math.min(least, v), 255);
        expect(darkest).toBeGreaterThanOrEqual(0.415 * 255);
      }
    },
    SLOW,
  );
});
