/** Tests for the Cursor page's art (ADR-0155): the files, and the numbers the Lua shares with the drawings. */
import { describe, expect, test } from "bun:test";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { BUDGET, check, DRAWINGS, SHAPES } from "./cursor-textures.ts";

const LUA = resolve(import.meta.dir, "../addons/Lustre/Cursor");
const lua = readdirSync(LUA)
  .map((name) => readFileSync(join(LUA, name), "utf8"))
  .join("\n");

describe("the textures of the Cursor page", () => {
  test("are what the script draws, and stay in their budget", () => {
    const { problems, bytes } = check();
    expect(problems).toEqual([]);
    expect(bytes).toBeLessThanOrEqual(BUDGET);
  });

  test("have sides that are powers of two, and are clear at their edge", () => {
    for (const d of DRAWINGS) {
      for (const side of [d.w, d.h]) expect(Math.log2(side) % 1).toBe(0);
      if (d.name === "ribbon" || d.name === "beam") continue; // these repeat along the trail
      const px = d.pixels();
      let edge = 0;
      for (let x = 0; x < d.w; x++)
        for (const y of [0, d.h - 1]) edge = Math.max(edge, px[(y * d.w + x) * 4 + 3] ?? 0);
      for (let y = 0; y < d.h; y++)
        for (const x of [0, d.w - 1]) edge = Math.max(edge, px[(y * d.w + x) * 4 + 3] ?? 0);
      expect({ name: d.name, faint: edge < 40 }).toEqual({ name: d.name, faint: true });
    }
  });

  test("are all used by the Lua, and the Lua asks for no other", () => {
    for (const { name } of DRAWINGS) {
      const asked = name.startsWith("ring-") && /\d$/.test(name) ? "ring-" : name;
      expect(lua).toContain(`"${asked}`);
    }
    for (const [, name = ""] of lua.matchAll(/(?:body|under|light) = "([a-z-]+)"/g))
      expect(DRAWINGS.some((d) => d.name === name)).toBe(true);
  });

  test("agree with the numbers in the Lua", () => {
    const { long, short, lean } = SHAPES.orbit;
    expect(lua).toContain(`Around.ORBIT = { long = ${long}, short = ${short}, lean = ${lean} }`);
    expect(lua).toContain(`Around.WAVE = ${SHAPES.waveRadius}`);
    expect(lua).toContain(
      `Ring.RADIUS, Ring.GLOW = ${SHAPES.ringRadius}, ${(SHAPES.ringRadius * 0.8).toFixed(3)}`,
    );
    expect(lua).toContain(`Ring.THICKNESS = { ${SHAPES.thickness.join(", ")} }`);
  });

  test("keep their sources out of the AddOn folder", () => {
    expect(existsSync(join(LUA, "cursor-sheet.lua"))).toBe(false);
  });
});
