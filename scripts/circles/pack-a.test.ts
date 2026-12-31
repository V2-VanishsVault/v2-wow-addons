import { describe, expect, test } from "bun:test";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { PACK_A, PACK_A_IDS, PACK_A_SIZE } from "./pack-a.ts";

const ROOT = join(import.meta.dir, "..", "..");
const LUA = readFileSync(join(ROOT, "addons", "LustreCircles", "Designs", "Martial.lua"), "utf8");

describe("the martial half of Lustre Circles", () => {
  test("has the same circles and the same size in the AddOn", () => {
    expect([...LUA.matchAll(/^ {4}id = "(\w+)"/gm)].map((m) => m[1])).toEqual(PACK_A_IDS);
    const sizes = [...LUA.matchAll(/^ {4}size = ([\d.]+)/gm)].map((m) => Number(m[1]));
    expect(sizes).toEqual(PACK_A_IDS.map(() => PACK_A_SIZE));
  });

  test("draws every picture it names, white in alpha with nothing at the edge", () => {
    // One circle, the quickest: drawing all ten takes minutes (bun scripts/circles/pack.ts draw does that).
    const names = Object.keys(PACK_A).filter((name) => name.startsWith("bulwark-"));
    expect(names).toContain("bulwark-narrow-shield-small");
    expect(names).not.toContain("bulwark-narrow-wedge");
    for (const name of names) {
      const layer = PACK_A[name]?.();
      if (!layer) throw new Error(name);
      const { size, alpha } = layer;
      expect(alpha.length).toBe(size * size);
      expect([32, 48, 56, 64, 128, 256, 512]).toContain(size);
      expect(Math.max(...alpha)).toBeGreaterThan(50);
      for (let i = 0; i < size; i++) {
        expect(alpha[i]).toBe(0);
        expect(alpha[(size - 1) * size + i]).toBe(0);
      }
    }
  }, 60_000);

  test("has a file for every picture", () => {
    for (const name of Object.keys(PACK_A))
      expect(
        existsSync(join(ROOT, "addons", "LustreCircles", "Textures", `${name}.png`)),
        name,
      ).toBe(true);
  });
});
