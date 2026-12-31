/** Tests for the art of the weather: the files, and the numbers the Lua shares with the drawings. */
import { describe, expect, test } from "bun:test";
import { readdirSync, readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { cards } from "./frame-art-sheet.ts";
import { BUDGET, check, DRAWINGS, LAYOUT } from "./frame-art-textures.ts";

const LUA = resolve(import.meta.dir, "../addons/Lustre/Weather");
const lua = readFileSync(join(LUA, "Art.lua"), "utf8");

describe("the textures of the weather", () => {
  test("are what the script draws, and stay in their budget", () => {
    const { problems, bytes } = check();
    expect(problems).toEqual([]);
    expect(bytes).toBeLessThanOrEqual(BUDGET);
  }, 60_000);

  test("have sides that are powers of two", () => {
    for (const d of DRAWINGS) for (const side of [d.w, d.h]) expect(Math.log2(side) % 1).toBe(0);
  });

  test("are all used by the Lua, which names no other", () => {
    const shown = new Set(cards().flatMap((c) => c.quads.map((q) => q.file.name)));
    expect([...shown].sort()).toEqual(DRAWINGS.map((d) => d.name).sort());
  });

  test("agree with the numbers in the Lua", () => {
    expect(LAYOUT.capBelow).toBe(20 / 64);
    expect(lua).toContain("= 128, 64, 20 / 64");
    expect(LAYOUT.arcRadius).toBe(92 / 256);
    expect(LAYOUT.arcMiddle).toBe(124 / 128);
    expect(lua).toContain("= 92 / 256, 124 / 128");
    expect(LAYOUT.ringRadius).toBe(100 / 256);
    expect(lua).toContain("RING_R = 100 / 256");
  });

  test("have caps that meet at one height, in any order and mirrored", () => {
    for (const name of ["snow-cap", "sand-cap"]) {
      const px = DRAWINGS.find((d) => d.name === name)?.pixels() ?? new Uint8Array();
      const top = (cell: number, x: number) => {
        const [col, row] = [cell % 4, Math.floor(cell / 4)];
        for (let y = 0; y < 64; y++)
          if ((px[((row * 64 + y) * 512 + col * 128 + x) * 4 + 3] ?? 0) > 128) return y;
        return -1;
      };
      const joints = Array.from({ length: 8 }, (_, i) => [top(i, 0), top(i, 127)]).flat();
      for (let i = 8; i < 12; i++) joints.push(top(i, 127));
      expect(Math.max(...joints) - Math.min(...joints)).toBeLessThanOrEqual(1);
    }
  });

  test("keep their sources out of the AddOn folder", () => {
    expect(readdirSync(LUA).every((name) => name.endsWith(".lua"))).toBe(true);
  });
});
