/** Tests for the photoreal parts of the banners (ADR-0219). They read the shipped files, so they need no ImageMagick. */
import { expect, test } from "bun:test";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { BUDGET, hash, OUT, SHIPPED } from "../tools/banner-art/build.ts";
import { decodePng } from "./png.ts";

const pins: Record<string, string> = JSON.parse(readFileSync(SHIPPED, "utf8"));
const names = Object.keys(pins);
const read = (name: string) => new Uint8Array(readFileSync(join(OUT, name)));

test("the files are the ones build.ts made, and stay in their budget", () => {
  expect(readdirSync(OUT).sort()).toEqual([...names].sort());
  expect(Object.fromEntries(names.map((name) => [name, hash(read(name))]))).toEqual(pins);
  expect(names.reduce((sum, name) => sum + read(name).length, 0)).toBeLessThan(BUDGET);
});

test("they have sides that are powers of two, are clear at their edge, and keep no blue", () => {
  for (const name of names) {
    const { width, height, rgba } = decodePng(read(name));
    for (const side of [width, height]) expect(Math.log2(side) % 1).toBe(0);
    let [edge, blue] = [0, 0];
    for (let y = 0; y < height; y++)
      for (let x = 0; x < width; x++) {
        const at = (y * width + x) * 4;
        const [r = 0, g = 0, b = 0, a = 0] = rgba.subarray(at, at + 4);
        if (x === 0 || y === 0 || x === width - 1 || y === height - 1) edge = Math.max(edge, a);
        if (a > 60) blue = Math.max(blue, b - Math.max(r, g));
      }
    expect({ name, edge: edge < 30, blue: blue < 12 }).toEqual({ name, edge: true, blue: true });
  }
});

test("they are all used by the Lua", () => {
  const lua = readFileSync(join(OUT, "../../Banners/Styles.lua"), "utf8");
  for (const name of names) expect(lua).toContain(`"banner-art/${name.replace(".png", "")}"`);
});
