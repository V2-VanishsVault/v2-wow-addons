/** Tests for the art of the Ring and the Pill: the files, and the number the Lua shares with the drawings. */
import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { BUDGET, check, DRAWINGS, SHAPES } from "./arrow-layout-textures.ts";

const lua = readFileSync(resolve(import.meta.dir, "../addons/Lustre/ArrowLayout.lua"), "utf8");

describe("the textures of the arrow layouts", () => {
  test("are what the script draws, and stay in their budget", () => {
    const { problems, bytes } = check();
    expect(problems).toEqual([]);
    expect(bytes).toBeLessThanOrEqual(BUDGET);
  });

  test("have sides that are powers of two, and are clear at their edge", () => {
    for (const { name, side, pixels } of DRAWINGS) {
      expect(Math.log2(side) % 1).toBe(0);
      const px = pixels();
      let edge = 0;
      for (let i = 0; i < side; i++)
        for (const [x, y] of [
          [i, 0],
          [i, side - 1],
          [0, i],
          [side - 1, i],
        ] as const)
          edge = Math.max(edge, px[(y * side + x) * 4 + 3] ?? 0);
      expect({ name, clear: edge < 8 }).toEqual({ name, clear: true });
    }
  });

  test("are all used by the Lua, and the Lua asks for no other", () => {
    const asked = [...lua.matchAll(/piece\([\w.]+, "([a-z]+)"/g)].map(([, name]) => name);
    expect(asked.sort()).toEqual(DRAWINGS.map((d) => d.name).sort());
  });

  test("agree with the number in the Lua", () => {
    expect(lua).toContain(`local EDGE = ${SHAPES.edge} `);
  });
});
