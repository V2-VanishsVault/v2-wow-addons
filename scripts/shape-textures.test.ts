/** Tests for the shapes of the unit frames: the pictures, against the AddOn's own Profiles.lua, and the border they make. */
import { describe, expect, test } from "bun:test";
import { existsSync } from "node:fs";
import { resolve } from "node:path";
import { alphaAt, type End, ends, layers, lua } from "./shape-sheet.ts";
import { DRAWINGS, END, REACHES, RIM, SHAPES, SIZES, type Side } from "./shape-textures.ts";

const drawing = (name: string) => {
  const d = DRAWINGS.find((one) => one.name === name);
  if (!d) throw new Error(`no ${name}`);
  return d;
};
const alphas = (name: string) => {
  const d = drawing(name);
  const px = d.pixels();
  return Array.from({ length: d.h }, (_, y) =>
    Array.from({ length: d.w }, (_, x) => px[(y * d.w + x) * 4 + 3] ?? 0),
  );
};

describe("the pictures of the shapes", () => {
  test("have the drawings, depths and outlines of Profiles.lua", () => {
    const rows = lua().filter((r) => r[0] === "drawing");
    expect(rows.map((r) => r[1])).toEqual(SHAPES.map((s) => s.id));
    rows.forEach(([, , depth, ...at], i) => {
      expect(Number(depth)).toBe(SHAPES[i]?.depth ?? -1);
      expect(at.length).toBe(65);
      for (const [n, v] of at.entries())
        expect(Number(v)).toBeCloseTo(SHAPES[i]?.at(n / 64) ?? -1, 5);
    });
  });

  test("are there for every end but the straight one, on both sides", () => {
    const choices = lua().filter((r) => r[0] === "choice");
    expect(choices.map((r) => r[1])).toEqual([
      "flat",
      "rise",
      "fall",
      "spear",
      "round",
      "cut",
      "notch",
      "saber",
      "saberup",
    ]);
    for (const [, id, , ...drawn] of choices)
      for (const one of drawn) expect(SHAPES.some((s) => s.id === one)).toBe(id !== "flat");
  });

  test("are one of each, white, with sides that are powers of two", () => {
    expect(DRAWINGS.length).toBe(SHAPES.length * (4 * SIZES.length + REACHES.length));
    expect(DRAWINGS.length).toBe(176);
    expect(new Set(DRAWINGS.map((d) => d.name)).size).toBe(DRAWINGS.length);
    for (const d of DRAWINGS) {
      for (const side of [d.w, d.h]) expect(Math.log2(side) % 1).toBe(0);
      expect(d.pixels().every((v, i) => i % 4 === 3 || v === 255)).toBe(true);
    }
  }, 60_000);

  test("are all there that Profiles.lua can name", () => {
    for (const reach of [1, 5, 8, 12, 18, 40])
      for (const depth of [0.15, 0.6])
        for (const end of ends(60, 8, reach, depth))
          for (const box of end.boxes.values()) drawing(box.picture);
  });

  test("follow the outline within a pixel, with a clear rim beside it", () => {
    for (const shape of SHAPES)
      for (const size of SIZES)
        for (const stop of [false, true]) {
          const rows = alphas(`${shape.id}-${stop ? "stop" : "keep"}-l-${size}`);
          rows.forEach((row, y) => {
            const solid = row.reduce((sum, a) => sum + a, 0) / 255;
            const clear = size - solid;
            const at = shape.at((y + 0.5) / size);
            expect(Math.abs(clear - size * (RIM + END * (stop ? 1 - at : at)))).toBeLessThan(1);
            // The rim is on the side past the line: left for what keeps at a left end, right for what stops there.
            expect(row[stop ? size - 1 : 0]).toBe(0);
            expect(row[stop ? 0 : size - 1]).toBe(255);
          });
        }
  });

  test("are turned round for the other end", () => {
    for (const shape of SHAPES)
      for (const kind of ["keep", "stop"])
        expect(alphas(`${shape.id}-${kind}-r-64`)).toEqual(
          alphas(`${shape.id}-${kind}-l-64`).map((row) => row.toReversed()),
        );
  });

  test("have shadows that fade to nothing and leave the inside clear", () => {
    for (const shape of SHAPES)
      REACHES.forEach((_, i) => {
        const rows = alphas(`${shape.id}-shadow-${i + 1}`);
        // Above, below and beside the frame.
        for (const edge of [rows[0], rows.at(-1), rows.map((r) => r.at(-1) ?? 0)])
          expect(Math.max(...(edge ?? [255]))).toBeLessThan(30);
        // The inner side of the picture; the outline of a notch touches it there.
        if (shape.id !== "notch") expect(rows[64]?.[0]).toBe(0);
        expect(Math.max(...rows.flat())).toBeGreaterThan(225);
      });
  }, 60_000);
});

describe("a frame with shaped ends", () => {
  const look = {
    dark: [0, 0, 0],
    band: [255, 255, 255],
    halo: [0, 0, 0],
    strength: 1,
    filled: 1,
    power: 0,
  } as const;
  const W = 200;
  const drawn = new Map(
    lua()
      .filter((r) => r[0] === "choice")
      .map((r) => [r[1] ?? "", { left: r[3] ?? "", right: r[4] ?? "" }]),
  );
  /** How far in the outline of an end lies at a height from 0 to 1. */
  const inAt = (end: End, side: Side, t: number) =>
    end.cut * (SHAPES.find((s) => s.id === drawn.get(end.id)?.[side])?.at(t) ?? 0);

  test("leans the way its name says on both sides", () => {
    const [rise, fall] = ["rise", "fall"].map((id) => ends(60, 8, 0).find((e) => e.id === id));
    if (!rise || !fall) throw new Error("no angled ends");
    // "/" has its top further right than its foot, at the left end and at the right one.
    expect([inAt(rise, "left", 0), inAt(rise, "left", 1)]).toEqual([30, 0]);
    expect([inAt(rise, "right", 0), inAt(rise, "right", 1)]).toEqual([0, 30]);
    expect([inAt(fall, "left", 0), inAt(fall, "left", 1)]).toEqual([0, 30]);
    expect([inAt(fall, "right", 0), inAt(fall, "right", 1)]).toEqual([30, 0]);
  });

  test("has no gap in its border, and nothing outside the outline, with any end beside any other", () => {
    const sizes = [
      [60, 8],
      [60, 2],
      [31, 8],
      [28, 4],
    ] as const;
    sizes.forEach(([H, T], n) => {
      const lefts = ends(H, T, 0);
      // Another depth at the right, and another partner at each size.
      const rights = ends(H, T, 0, [0, 0.2, 0.6, 0.35][n]);
      lefts.forEach((left, i) => {
        const right = rights[(i + 2 * n) % rights.length];
        if (!right) throw new Error("no right end");
        const all = layers({ W, H, T, S: 0, left, right }, look);
        const wrong: string[] = [];
        for (let y = 0.5; y < H; y++) {
          const near = [-1.5, -1, -0.5, 0, 0.5, 1, 1.5].map((dy) => {
            const t = Math.max(0, Math.min(1, (y + dy) / H));
            return [inAt(left, "left", t), inAt(right, "right", t)] as const;
          });
          for (let x = 0.5; x < W; x++) {
            const through = all.reduce((rest, l) => rest * (1 - (l.alpha ?? 1) * l.at(x, y)), 1);
            // How far in the point is from the outline, along the row and its neighbors.
            const rows = near.map(([a, b]) => Math.min(x - a, W - x - b));
            const where = `${left.id} + ${right.id} ${H}/${T} at ${x}, ${y}: ${through}`;
            if (Math.min(...rows) > 1.5 && through >= 0.12) wrong.push(`gap: ${where}`);
            if (Math.max(...rows) < -1.5 && through <= 0.98) wrong.push(`outside: ${where}`);
          }
        }
        expect(wrong).toEqual([]);
      });
    });
  }, 60_000);

  test("has a shadow without a step where its pieces meet, on both sides", () => {
    const [H, T, S] = [60, 8, 12];
    const [lefts, rights] = [ends(H, T, S), ends(H, T, S, 0.25)];
    for (const left of lefts)
      for (const right of rights) {
        // Two straight ends are DaylightUI's own.
        if (left.cut === 0 && right.cut === 0) continue;
        const shade = layers({ W, H, T, S, left, right }, look).slice(0, 3);
        const dark = (x: number, y: number) =>
          1 - shade.reduce((rest, l) => rest * (1 - l.at(x, y)), 1);
        for (const y of [-9.5, -6.5, -3.5, -0.5, H + 0.5, H + 3.5, H + 6.5, H + 9.5])
          for (const x of [left.cut || T, W - (right.cut || T)]) {
            const step = Math.abs(dark(x - 1, y) - dark(x + 1, y));
            expect([left.id, right.id, x, y, step < 0.15]).toEqual([left.id, right.id, x, y, true]);
          }
      }
  }, 60_000);

  test("has its dark outline all the way round, the flat part of Cut corners too", () => {
    const end = ends(60, 8, 0).find((e) => e.id === "cut");
    const box = end?.boxes.get("keep-band-right");
    if (!box) throw new Error("no box");
    // The band begins a pixel in. Without the clear rim the picture's last column would go on over the outline.
    expect(alphaAt(box, "right", W - 0.5, 30, W, 60)).toBeLessThan(0.2);
    expect(alphaAt(box, "right", W - 1.5, 30, W, 60)).toBeGreaterThan(0.8);
  });

  test("does not ship before the owner has tried the masks in the game", () => {
    // When they ship: OUT in shape-textures.ts becomes this folder, and this test runs check().
    expect(existsSync(resolve(import.meta.dir, "../addons/Lustre/Textures/shapes"))).toBe(false);
  });
});
