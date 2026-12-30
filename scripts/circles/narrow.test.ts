import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { HOLE, narrowSize, SIZES, SQUEEZE } from "./narrow";

// The game places the narrow pictures with numbers of its own: they must be the ones the pictures were drawn with.
const LUA = readFileSync(
  join(import.meta.dir, "..", "..", "addons", "Lustre", "CircleDesigns.lua"),
  "utf8",
);

describe("the narrow circles", () => {
  test("have the same hole and squeeze in the AddOn", () => {
    expect(LUA).toContain(`local HOLE, SQUEEZE = ${HOLE}, ${SQUEEZE}`);
  });

  test("are drawn from the size of each design", () => {
    const sizes = new Map<string, number>();
    let id = "";
    for (const line of LUA.split("\n")) {
      id = /^ {8}id = "([\w-]+)"/.exec(line)?.[1] ?? id;
      const size = /^ {8}size = ([\d.]+)/.exec(line)?.[1];
      if (size) sizes.set(id, Number(size));
    }
    expect(Object.fromEntries(sizes)).toEqual({ ...SIZES });
  });

  test("keep the hole and end closer", () => {
    expect(narrowSize(2 * HOLE)).toBeCloseTo(2 * HOLE);
    for (const size of Object.values(SIZES)) {
      expect(narrowSize(size)).toBeGreaterThan(2 * HOLE);
      expect(narrowSize(size)).toBeLessThan(0.8 * size);
    }
  });
});
