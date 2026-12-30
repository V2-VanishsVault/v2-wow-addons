/**
 * Tests for the art of Day and Night (ADR-0143): the scenes are as they were built and within their budget, a landscape
 * is clear above and whole below, the day goes on over midnight, and each mask lies inside its file.
 */
import { describe, expect, test } from "bun:test";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { hash, LANDS, OUT, RING, SHIPPED, SKIES } from "../tools/day-arc-art/build.ts";
import { decodeBlp } from "./blp.ts";
import { ARC_PICTURES, ARC_SHAPES, RING as CUT } from "./day-arc-textures.ts";
import { decodePng } from "./png.ts";

const bytes = (name: string) => new Uint8Array(readFileSync(join(OUT, name)));
const files = readdirSync(OUT).sort();

/** The mean of a channel over a box. */
function mean(px: Uint8Array, wide: number, box: [number, number, number, number], k: number) {
  const [x0, y0, x1, y1] = box;
  let sum = 0;
  for (let y = y0; y < y1; y++)
    for (let x = x0; x < x1; x++) sum += px[(y * wide + x) * 4 + k] ?? 0;
  return sum / ((x1 - x0) * (y1 - y0));
}

describe("the scenes", () => {
  test("are the files the tool built", () => {
    expect(files).toEqual(
      [
        ...SKIES.map((name) => `sky-${name}.blp`),
        ...LANDS.map((name) => `land-${name}.png`),
        ...["line.blp", "moon.png", "ring.blp"],
      ].sort(),
    );
    const now = Object.fromEntries(files.map((name) => [name, hash(bytes(name))]));
    expect(now).toEqual(JSON.parse(readFileSync(SHIPPED, "utf8")));
  });

  test("stay within their own budget of 0.8 MiB", () => {
    const all = files.reduce((sum, name) => sum + bytes(name).length, 0);
    expect(all).toBeLessThan(0.8 * 1024 * 1024);
  });

  test("have the sizes Scene.lua lays them out for", () => {
    for (const name of SKIES) {
      const { width, height } = decodeBlp(bytes(`sky-${name}.blp`));
      expect([width, height]).toEqual([512, 256]);
    }
    const ring = decodeBlp(bytes("ring.blp"));
    const line = decodeBlp(bytes("line.blp"));
    expect([ring.width, ring.height, line.width, line.height]).toEqual([512, 512, 1024, 64]);
  });

  test("a landscape is clear above, whole below, and has no pink left at its edge", () => {
    for (const name of LANDS) {
      const { width, height, rgba } = decodePng(bytes(`land-${name}.png`));
      expect([width, height]).toEqual([512, 128]);
      expect(mean(rgba, width, [0, 0, width, 1], 3)).toBe(0);
      expect(mean(rgba, width, [0, height - 8, width, height], 3)).toBe(255);
      let pink = 0;
      for (let i = 0; i < rgba.length; i += 4)
        if ((rgba[i + 3] ?? 0) > 20)
          pink = Math.max(pink, Math.min(rgba[i] ?? 0, rgba[i + 2] ?? 0) - (rgba[i + 1] ?? 0));
      expect({ name, ok: pink < 40 }).toEqual({ name, ok: true });
    }
  });

  test("the whole day runs from midnight over noon to midnight, without a seam", () => {
    const { rgba } = decodeBlp(bytes("line.blp"));
    const blue = (x: number) => mean(rgba, 1024, [x, 0, x + 16, 64], 2);
    expect(blue(504)).toBeGreaterThan(2 * blue(0));
    expect(Math.abs(blue(0) - blue(1008))).toBeLessThan(12);
    const red = (x: number) => mean(rgba, 1024, [x, 0, x + 16, 64], 0);
    expect(red(248)).toBeGreaterThan(red(504)); // dawn
    expect(red(760)).toBeGreaterThan(red(0) * 2); // dusk
    const ring = decodeBlp(bytes("ring.blp")).rgba;
    const at = (x: number, y: number, k: number) =>
      mean(ring, 512, [x - 8, y - 8, x + 8, y + 8], k);
    expect(at(256, 36, 2)).toBeGreaterThan(2 * at(256, 476, 2)); // noon at the top, midnight at the bottom
    expect(at(36, 256, 2)).toBeGreaterThan(at(476, 256, 2)); // dawn left, dusk right
  });
});

describe("the shapes", () => {
  test("the ring is cut where its sky was bent to", () => {
    expect(CUT).toEqual(RING);
  });

  test("a mask and its rim are clear at the edge of the file, or the game would smear them outward", () => {
    for (const p of ARC_PICTURES) {
      const px = p.pixels();
      let most = 0;
      for (let y = 0; y < p.height; y++)
        for (let x = 0; x < p.width; x++)
          if (x === 0 || y === 0 || x === p.width - 1 || y === p.height - 1)
            most = Math.max(most, px[(y * p.width + x) * 4 + 3] ?? 0);
      expect({ name: p.name, most }).toEqual({ name: p.name, most: 0 });
    }
  });

  test("the sun stays inside the arch and the low arc, and the sheet has the numbers of Scene.lua", () => {
    const lua = readFileSync(join(import.meta.dir, "../addons/Lustre/DayArc/Scene.lua"), "utf8");
    const sheet = readFileSync(join(import.meta.dir, "day-arc-sheet.ts"), "utf8");
    for (const name of ["arch", "low"]) {
      const row = lua.match(new RegExp(`id = "${name}".*`))?.[0] ?? "";
      const num = (key: string) => Number(row.match(new RegExp(`\\b${key} = ([\\d.]+)`))?.[1]);
      const drawn = sheet.match(new RegExp(`  ${name}: .*`))?.[0] ?? "";
      for (const key of ["rx", "ry", "base", "orb", "drop"])
        expect(drawn).toContain(`${key}: ${num(key)}`);
      const shape = ARC_SHAPES.find((s) => s.name === name);
      if (!shape) throw new Error(name);
      let far = Number.NEGATIVE_INFINITY;
      for (let way = 0; way <= 180; way += 2)
        for (let turn = 0; turn < 360; turn += 5) {
          const [a, b] = [(way * Math.PI) / 180, (turn * Math.PI) / 180];
          const x = 0.5 - num("rx") * Math.cos(a) + (num("orb") / 2) * Math.cos(b);
          const y = num("base") + num("ry") * Math.sin(a) + (num("orb") / 2) * Math.sin(b);
          far = Math.max(far, shape.d(x * shape.w, shape.h - y * shape.w));
        }
      // The rim's inner half is 4 texels.
      expect({ name, far, ok: far <= -3.9 }).toEqual({ name, far, ok: true });
    }
  });

  test("a mask is whole in its shape and clear outside", () => {
    for (const { name, w, h, d } of ARC_SHAPES) {
      const px = ARC_PICTURES.find((p) => p.name === `dayarc/${name}-mask`)?.pixels();
      let wrong = 0;
      for (let y = 0; y < h; y++)
        for (let x = 0; x < w; x++) {
          const [far, a] = [d(x + 0.5, y + 0.5), px?.[(y * w + x) * 4 + 3]];
          if ((far > 1 && a !== 0) || (far < -1 && a !== 255)) wrong++;
        }
      expect({ name, wrong }).toEqual({ name, wrong: 0 });
    }
  });
});
