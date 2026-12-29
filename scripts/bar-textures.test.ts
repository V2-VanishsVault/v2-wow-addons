/**
 * Tests for scripts/bar-textures.ts: the strips and the finishes are the approved drawings, texel for texel,
 * and the strips are good bar textures. The light that ships instead of the finishes: bar-lights.test.ts.
 */
import { describe, expect, test } from "bun:test";
import { createHash } from "node:crypto";
import {
  FINISHES,
  finished,
  hash01,
  LIGHTS,
  ONE_WAY,
  PythonRandom,
  STRIP_GRAYS,
  STRIP_PICTURES,
  toPixels,
} from "./bar-textures.ts";
import type { Picture } from "./texture-kit.ts";
import { PICTURES, seamProblems, TEXTURES } from "./textures.ts";

const BARS = PICTURES.filter((p) => p.kind === "bar");
const OWN = TEXTURES.filter((t) => t.kind === "bar");

/** One gray per texel. */
const graysOf = (rgba: Uint8Array): Uint8Array => rgba.filter((_, i) => i % 4 === 0);
const find = (name: string): Picture => {
  const p = BARS.find((x) => x.name === name);
  if (!p) throw new Error(`no strip ${name}`);
  return p;
};
const meanOf = (values: ArrayLike<number>): number =>
  Array.from(values).reduce((sum, v) => sum + v, 0) / values.length;
// SHA-256 (the first 16 digits) of the grays of a strip and then of the strip with each finish drawn into
// it, in FINISHES' order. They were taken from the owner's own files, not from our drawing.
const APPROVED: Record<string, string> = {
  "brushed-steel": "911b6f750ae2db6b",
  "elven-script": "8cfbdad5df20d8e6",
  ember: "bcfbe81c4da93fd7",
  facet: "6599249c3dfd110f",
  hammered: "c09f4157aab2df41",
  hoarfrost: "63618dc1c18e12bc",
  ingot: "11239b116eac50f7",
  parchment: "70a34bded88432a2",
  pinstripe: "46633c9aad2d4f2a",
  satin: "c4dc2c4c8f8cb818",
  storm: "ec9f4cc3691cbacd",
  sunburst: "7a78b08ae95aebe8",
  tide: "deea10814d34e1f6",
  velvet: "64e4c72a02bc6a03",
};

describe("the drawings", () => {
  test("are 14 of the owner's strips and their 66 finished ones, texel for texel", () => {
    const drawn: Record<string, string> = {};
    let withFinish = 0;
    for (const flat of STRIP_PICTURES) {
      const hash = createHash("sha256").update(graysOf(flat.pixels()));
      // A strip that is a light itself had no finished ones.
      for (const finish of LIGHTS.includes(flat.name) ? [] : FINISHES) {
        const grays = (STRIP_GRAYS[flat.name] as () => Float64Array)();
        hash.update(graysOf(toPixels(finished(grays, finish))));
        withFinish++;
      }
      drawn[flat.name] = hash.digest("hex").slice(0, 16);
    }
    expect(drawn).toEqual(APPROVED);
    expect([STRIP_PICTURES.length, withFinish]).toEqual([14, 66]);
  });

  test("the random numbers are Python's", () => {
    // random.Random(7).random(), then uniform(2, 4); random.Random(131).randint(4, 7), five times.
    const seven = new PythonRandom(7);
    expect([seven.random(), seven.uniform(2, 4)]).toEqual([0.32383276483316237, 2.301698347849004]);
    const other = new PythonRandom(131);
    expect(Array.from({ length: 5 }, () => other.randint(4, 7))).toEqual([6, 6, 4, 7, 6]);
  });

  test("the lattice hash is the 64-bit one", () => {
    const M = (1n << 64n) - 1n;
    const wide = (x: number, y: number, seed: number): number => {
      let n = (BigInt(x) * 374761393n + BigInt(y) * 668265263n + BigInt(seed) * 2654435761n) & M;
      n = ((n ^ (n >> 13n)) * 1274126177n) & M;
      n ^= n >> 16n;
      return Number(n & 0xffffffn) / 0xffffff;
    };
    for (let i = 0; i < 2000; i++) {
      const [x, y, seed] = [i % 257, (i * 7) % 65, (i * 13) % 700];
      expect(hash01(x, y, seed)).toBe(wide(x, y, seed));
    }
  });

  test("the strips whose ends meet repeat without a seam, and the others are not said to", () => {
    const oneWay = BARS.filter((p) => !p.tile).map((p) => p.name);
    expect(oneWay).toEqual([...ONE_WAY, "arcane-circle", "moonscript"].sort());
    for (const p of BARS) if (p.tile) expect(seamProblems(p, p.pixels())).toEqual([]);
    for (const name of oneWay) {
      const p = find(name);
      const grays = graysOf(p.pixels());
      /** From one column to another: the step of gray in each row. */
      const steps = (a: number, b: number): number[] =>
        Array.from({ length: p.height }, (_, y) =>
          Math.abs((grays[y * p.width + a] as number) - (grays[y * p.width + b] as number)),
        );
      const ends = steps(p.width - 1, 0);
      // Moonscript's ground goes on across its ends; only the thin rim of its great circle stops there.
      if (name === "moonscript") {
        expect(Math.max(...ends)).toBeGreaterThan(80);
        continue;
      }
      // The others have the largest jump of the whole strip at their ends.
      const inner = Array.from({ length: p.width - 1 }, (_, x) => meanOf(steps(x, x + 1)));
      expect(meanOf(ends)).toBeGreaterThan(Math.max(...inner));
    }
  }, 120_000);
});

describe("the bar textures Lustre ships", () => {
  test("are 37, each once, and the six that are a light are among them", () => {
    const names = [...OWN, ...BARS].map((t) => t.name);
    expect([OWN.length, BARS.length, new Set(names).size]).toEqual([15, 22, 37]);
    for (const name of LIGHTS) expect(names).toContain(name);
  });

  test("are opaque grays, and none is too dark", () => {
    for (const p of BARS) {
      const px = p.pixels();
      expect(px.every((v, i) => (i % 4 === 3 ? v === 255 : v === px[i - (i % 4)]))).toBe(true);
      expect(meanOf(graysOf(px))).toBeGreaterThan(110);
    }
  });
});
