/**
 * Tests for the realistic bar textures as shipped (tools/bar-texture-art/build.ts cuts them, pinned-textures.json
 * holds their hashes): the bar's color and the words on it stay clear, and no end or join stands out. Whether the
 * files are what the originals give: `bun tools/bar-texture-art/build.ts check`.
 */
import { describe, expect, test } from "bun:test";
import { existsSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import { FLOOR, HIGH, OUT, STRIPS, WIDE } from "../tools/bar-texture-art/build.ts";
import { NEAREST } from "./bar-art-sheet.ts";
import { PINNED } from "./pinned-textures.ts";
import { decodePng } from "./png.ts";
import { OUT_DIR, PICTURES, TEXTURES } from "./textures.ts";

const NAMES = Object.keys(STRIPS).sort();
const file = (name: string): string => join(OUT, `${name}.png`);
const grays = NAMES.map((name) => {
  const { rgba, width, height } = decodePng(new Uint8Array(readFileSync(file(name))));
  return { name, width, height, rgba, gray: rgba.filter((_, i) => i % 4 === 0) };
});
/** The mean gray of the columns from one to another, 0 to 1. */
function mean(gray: Uint8Array, from: number, to: number): number {
  let sum = 0;
  for (let y = 0; y < HIGH; y++) for (let x = from; x < to; x++) sum += gray[y * WIDE + x] ?? 0;
  return sum / (to - from) / HIGH / 255;
}

describe("the realistic bar textures", () => {
  test("are 14, all pinned as bars, and share no name with another texture", () => {
    expect(NAMES.length).toBe(14);
    const pinned = PINNED.filter((p) => p.set === "bars");
    expect(pinned.map((p) => p.name)).toEqual(NAMES.map((name) => `bars/${name}`));
    for (const p of pinned) expect([p.kind, p.width, p.height]).toEqual(["bar", WIDE, HIGH]);
    const others = [...TEXTURES, ...PICTURES].map((t) => t.name.replace(/^bar-/, ""));
    for (const name of NAMES) {
      expect(others).not.toContain(name);
      expect(name).toMatch(/^[a-z]+(-[a-z]+)*$/);
      expect(name).not.toMatch(/daylight|vault|\bbar\b/);
    }
  });

  test("take less than 0.8 MiB", () => {
    const bytes = NAMES.reduce((sum, name) => sum + statSync(file(name)).size, 0);
    expect(bytes).toBeLessThan(0.8 * 1024 * 1024);
  });

  test("are opaque and gray, with no dark spots, and leave room above for the light", () => {
    for (const { name, width, height, rgba, gray } of grays) {
      expect([width, height]).toEqual([WIDE, HIGH]);
      expect(rgba.every((v, i) => (i % 4 === 3 ? v === 255 : v === rgba[i - (i % 4)]))).toBe(true);
      const middle = mean(gray, 0, WIDE);
      expect({ name, middling: middle > 0.68 && middle < 0.72 }).toEqual({ name, middling: true });
      expect(gray.reduce((least, v) => Math.min(least, v), 255)).toBeGreaterThanOrEqual(
        Math.floor(FLOOR * 255) - 1,
      );
    }
  });

  test("are as light at one end as at the other, so a nearly empty bar keeps its color", () => {
    for (const { name, gray } of grays)
      for (let n = 0; n < 8; n++) {
        const part = mean(gray, (n * WIDE) / 8, ((n + 1) * WIDE) / 8);
        expect({ name, n, even: Math.abs(part - 0.7) < 0.05 }).toEqual({ name, n, even: true });
      }
  });

  test("have no straight join: no column differs from the next far more than the others do", () => {
    for (const { name, gray } of grays) {
      const steps = Array.from({ length: WIDE - 1 }, (_, x) => {
        let sum = 0;
        for (let y = 0; y < HIGH; y++)
          sum += Math.abs((gray[y * WIDE + x] ?? 0) - (gray[y * WIDE + x + 1] ?? 0));
        return sum / HIGH;
      });
      const usual = [...steps].sort((a, b) => a - b)[Math.floor(steps.length * 0.95)] ?? 0;
      expect({ name, ok: Math.max(...steps) < 2.5 * usual }).toEqual({ name, ok: true });
    }
  });

  test("each has a drawn texture beside it on the sheet", () => {
    expect(Object.keys(NEAREST).sort()).toEqual(NAMES);
    for (const name of Object.values(NEAREST))
      expect(["tga", "png"].some((ext) => existsSync(join(OUT_DIR, `${name}.${ext}`)))).toBe(true);
  });
});
