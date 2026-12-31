/** Tests for the art of the festive decorations: the files, and what the Lua shares with the drawings. */
import { describe, expect, test } from "bun:test";
import { readdirSync, readFileSync } from "node:fs";
import { dirname } from "node:path";
import { BUDGET, check, DRAWINGS, LOOKS, LUA } from "./festive-textures.ts";
import { cards } from "./frame-art-sheet.ts";

const art = readFileSync(LUA.replace("Layout.lua", "Art.lua"), "utf8");

describe("the textures of the festive decorations", () => {
  test("are what the script draws, with Layout.lua, and stay in their budget", () => {
    const { problems, bytes } = check();
    expect(problems).toEqual([]);
    expect(bytes).toBeLessThanOrEqual(BUDGET);
  }, 60_000);

  test("have sides that are powers of two", () => {
    for (const d of DRAWINGS) for (const side of [d.w, d.h]) expect(Math.log2(side) % 1).toBe(0);
  });

  test("are all used by the Lua, which knows the same holidays", () => {
    const shown = new Set(
      cards("festive", DRAWINGS)
        .flatMap((c) => c.quads.map((q) => q.file.name))
        .filter((name) => DRAWINGS.some((d) => d.name === name)),
    );
    expect([...shown].sort()).toEqual(DRAWINGS.map((d) => d.name).sort());
    const ids = [...art.matchAll(/\{ id = "(\w+)", label/g)].map((m) => m[1] ?? "");
    expect(ids.sort()).toEqual(LOOKS.map((look) => look.id).sort());
  });

  test("have strips that repeat without a seam", () => {
    for (const d of DRAWINGS.filter((one) => one.name.endsWith("-strip"))) {
      const px = d.pixels();
      const alpha = (x: number, y: number) => px[(y * d.w + x) * 4 + 3] ?? 0;
      const jump = (a: number, b: number) => {
        let sum = 0;
        for (let y = 0; y < d.h; y++) sum += Math.abs(alpha(a, y) - alpha(b, y));
        return sum;
      };
      // The step over the seam is no larger than the largest step inside the picture.
      const inside = Array.from({ length: d.w - 1 }, (_, x) => jump(x, x + 1));
      expect(jump(d.w - 1, 0)).toBeLessThanOrEqual(Math.max(...inside));
    }
  }, 60_000);

  test("have cells that nothing is cut off from", () => {
    for (const d of DRAWINGS.filter((one) => one.name.endsWith("-bits"))) {
      const px = d.pixels();
      let solid = 0;
      // The first row and the first column of the cluster; cords of the hanging pieces do start at an edge.
      for (let i = 0; i < 128; i++)
        for (const at of [i, i * d.w]) if ((px[at * 4 + 3] ?? 0) > 200) solid++;
      expect(solid).toBeLessThan(4);
    }
  }, 60_000);

  test("keep their sources out of the AddOn folder", () => {
    expect(readdirSync(dirname(LUA)).every((name) => name.endsWith(".lua"))).toBe(true);
  });
});
