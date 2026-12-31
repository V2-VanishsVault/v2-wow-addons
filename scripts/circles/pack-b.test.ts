import { describe, expect, test } from "bun:test";
import { join, resolve } from "node:path";
import { PACK_B } from "./pack-b";
import { SIZE } from "./tree-kit";

// The circles of the pack's Designs/Wild.lua ask for pictures by name; pack-b.ts draws them.
const LUA = `
  local pack, ns = { designs = {} }, {}
  assert(loadfile("addons/LustreCircles/Designs/Wild.lua"))("LustreCircles", pack)
  assert(loadfile("addons/Lustre/CircleDesigns.lua"))("Lustre", ns)
  for _, full in ipairs(pack.designs) do
    print("size " .. full.id .. " " .. full.size)
    for _, d in ipairs({ full, ns.NarrowCircle(full) }) do
      for _, layer in ipairs(d.layers) do
        for _, art in ipairs(layer[1]) do print("art " .. d.id .. "-" .. art) end
        if type(layer.veil) == "table" then print("art " .. full.id .. "-" .. layer.veil[1]) end
      end
    end
    for _, one in ipairs({ full.wedge, full.spark, full.veil or full.wedge }) do
      print("art " .. full.id .. "-" .. one[1])
    end
  end`;
const run = Bun.spawnSync(["luajit", "-e", LUA], {
  cwd: resolve(join(import.meta.dir, "..", "..")),
});
const lines = run.stdout.toString().trim().split("\n");
const after = (word: string) =>
  lines.filter((l) => l.startsWith(word)).map((l) => l.slice(word.length));

describe("the second half of the pack", () => {
  test("its list loads", () => {
    expect(run.stderr.toString()).toBe("");
    expect(after("size ")).toHaveLength(7);
  });

  test("draws every picture the list asks for, and no other", () => {
    expect(Object.keys(PACK_B).sort()).toEqual([...new Set(after("art "))].sort());
  });

  test("is drawn on the canvas the list names", () => {
    for (const line of after("size ")) expect(Number(line.split(" ")[1])).toBe(SIZE);
  });
});
