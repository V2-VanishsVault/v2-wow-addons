/** Tests for the art of Banners and Scenes (ADR-0142): the files, and the numbers the Lua shares with the drawings. */
import { describe, expect, test } from "bun:test";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { BUDGET, check, DRAWINGS, SHAPES } from "./banner-textures.ts";

const LUA = resolve(import.meta.dir, "../addons/Lustre/Banners");
const lua = readdirSync(LUA)
  .map((name) => readFileSync(join(LUA, name), "utf8"))
  .join("\n");
// These fill a bar, or are cut where the banner's two halves or its rolls meet.
const TO_THE_EDGE = ["bar-back", "bar-fill", "brush-mask", "half-mask", "paper", "sheen"];

describe("the textures of the banners and scenes", () => {
  test("are what the script draws, and stay in their budget", () => {
    const { problems, bytes } = check();
    expect(problems).toEqual([]);
    expect(bytes).toBeLessThanOrEqual(BUDGET);
  }, 30_000);

  test("have sides that are powers of two, and are clear at their edge", () => {
    for (const d of DRAWINGS) {
      for (const side of [d.w, d.h]) expect(Math.log2(side) % 1).toBe(0);
      if (TO_THE_EDGE.includes(d.name)) continue;
      const px = d.pixels();
      let edge = 0;
      for (let x = 0; x < d.w; x++)
        for (const y of [0, d.h - 1]) edge = Math.max(edge, px[(y * d.w + x) * 4 + 3] ?? 0);
      for (let y = 0; y < d.h; y++)
        for (const x of [0, d.w - 1]) edge = Math.max(edge, px[(y * d.w + x) * 4 + 3] ?? 0);
      expect({ name: d.name, faint: edge < 40 }).toEqual({ name: d.name, faint: true });
    }
  }, 30_000);

  test("are all used by the Lua", () => {
    for (const { name } of DRAWINGS) expect(lua).toContain(`"${name}"`);
  });

  test("agree with the numbers in the Lua", () => {
    expect(lua).toContain(`Styles.FRONT = ${SHAPES.brushFront}`);
    const at = lua.indexOf("Styles.STARS = {");
    const stars = [
      ...lua.slice(at, lua.indexOf("\n}", at)).matchAll(/\{ (-?[\d.]+), (-?[\d.]+) \}/g),
    ];
    expect(stars.map(([, x, y]) => [Number(x), Number(y)])).toEqual(
      SHAPES.stars.map((s) => [...s]),
    );
  });

  test("keep their sources out of the AddOn folder", () => {
    expect(existsSync(join(LUA, "banner-sheet.lua"))).toBe(false);
  });
});
