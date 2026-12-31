import { describe, expect, test } from "bun:test";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { PACK_PINNED, PINNED } from "../pinned-textures.ts";
import { packProblems } from "./pack.ts";

const PACKS = readFileSync(
  join(import.meta.dir, "..", "..", "addons", "Lustre", "Packs.lua"),
  "utf8",
);

describe("the pictures of Lustre Circles", () => {
  test("are the approved files, within the budgets", () => {
    expect(packProblems()).toEqual([]);
  });

  test("belong to the circles that Lustre names, and to no list of Lustre's", () => {
    const named = [...PACKS.matchAll(/\{ id = "(\w+)"/g)].map((m) => m[1]);
    const drawn = new Set(PACK_PINNED.map((p) => p.name.split("-")[0]));
    expect([...drawn].sort()).toEqual([...named].sort());
    expect(PINNED.filter((p) => p.set === "pack-circles")).toEqual([]);
  });

  test("an unlisted file, a missing one and too many bytes are problems", () => {
    const dir = mkdtempSync(join(tmpdir(), "pack-circles-"));
    try {
      writeFileSync(join(dir, "pyre-new.png"), new Uint8Array(100));
      const pin = PACK_PINNED[0];
      if (!pin) throw new Error("nothing is pinned");
      const problems = packProblems(dir, [pin], 90, 80);
      expect(problems).toHaveLength(4);
      expect(problems[0]).toContain("is missing");
      expect(problems[1]).toContain("pyre-new.png is not in pinned-textures.json");
      expect(problems[2]).toContain("the circle pyre takes 100 bytes");
      expect(problems[3]).toContain("Lustre Circles takes 100 bytes");
    } finally {
      rmSync(dir, { recursive: true, force: true });
    }
  });
});
