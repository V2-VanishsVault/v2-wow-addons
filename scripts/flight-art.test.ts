/** The art of the flight window as it ships (tools/flight-art/build.ts, docs/plan/flights.md). Reads files only. */
import { describe, expect, test } from "bun:test";
import { readdirSync, readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import {
  BEAT,
  BUDGET,
  CELL,
  DRAFT_BUDGET,
  DRAFTS,
  darkOf,
  FOOT,
  hash,
  LANDS,
  OUT,
  POOL,
  SEAM,
  SHIPPED,
} from "../tools/flight-art/build.ts";
import { decodeBlp } from "./blp.ts";
import { decodePng } from "./png.ts";

const LUA = resolve(import.meta.dir, "..", "addons", "Lustre", "Flights");
const lua = (name: string) => readFileSync(join(LUA, name), "utf8");
const bytes = (name: string) => new Uint8Array(readFileSync(join(OUT, name)));
const open = (name: string) =>
  name.endsWith(".blp") ? decodeBlp(bytes(name)) : decodePng(bytes(name));
const files = readdirSync(OUT)
  .filter((name) => !name.startsWith("."))
  .sort();

describe("the art of the flight window", () => {
  test("is what the script made", () => {
    const list = JSON.parse(readFileSync(SHIPPED, "utf8")) as Record<string, string>;
    expect(files).toEqual(Object.keys(list).sort());
    for (const name of files) expect([name, hash(bytes(name))]).toEqual([name, list[name] ?? ""]);
  });

  test("keeps to its budget, and the drafts to theirs", () => {
    const isDraft = (name: string) => Object.keys(DRAFTS).some((one) => name === `${one}.blp`);
    const size = (want: boolean) =>
      files.filter((n) => isDraft(n) === want).reduce((sum, n) => sum + bytes(n).length, 0);
    expect(size(false)).toBeLessThanOrEqual(BUDGET);
    expect(size(true)).toBeLessThanOrEqual(DRAFT_BUDGET);
  });

  test("has sides that the game can load", () => {
    for (const name of files) {
      const { width, height } = open(name);
      for (const side of [width, height]) expect(Number.isInteger(Math.log2(side))).toBe(true);
      if (name.endsWith(".blp")) expect([width, height]).toEqual([1024, 512]);
    }
  });

  test("has the dark of each picture in Places.lua, and no other", () => {
    const given = [
      ...lua("Places.lua").matchAll(/\["flight\/([\w-]+)"\] = \{ ([\d.]+), ([\d.]+), ([\d.]+) \}/g),
    ];
    const names = [...Object.keys(DRAFTS), ...LANDS.map((n) => `land-${n}`)].sort();
    expect(given.map((m) => m[1] ?? "").sort()).toEqual(names);
    for (const [, name = "", ...color] of given)
      expect([name, ...color.map(Number)]).toEqual([name, ...darkOf(open(`${name}.blp`).rgba)]);
  });

  test("has a creature in each cell, clear at its edge, and a white one for the stamp", () => {
    for (const name of ["gryphon.png", "windrider.png"]) {
      const p = open(name);
      expect([p.width, p.height]).toEqual([8 * CELL, 2 * CELL]);
      const alpha = (x: number, y: number) => p.rgba[(y * p.width + x) * 4 + 3] ?? 0;
      for (let n = 0; n < 16; n++) {
        const [left, top] = [(n % 8) * CELL, Math.floor(n / 8) * CELL];
        let [inside, edge] = [0, 0];
        for (let y = 0; y < CELL; y++)
          for (let x = 0; x < CELL; x++) {
            const a = alpha(left + x, top + y);
            if (a > 200) inside++;
            if (Math.min(x, y, CELL - 1 - x, CELL - 1 - y) === 0) edge = Math.max(edge, a);
          }
        const drawn = n <= BEAT.length || n === 15;
        expect([name, n, inside > 1000]).toEqual([name, n, drawn]);
        if (n < 15) expect([name, n, edge]).toEqual([name, n, 0]);
      }
      const at = (CELL + 70) * p.width + 7 * CELL + 64;
      expect([...p.rgba.subarray(at * 4, at * 4 + 3)]).toEqual([255, 255, 255]);
    }
  });

  test("tears the left edge of a picture within the overlap of every size, and leaves the rest whole", () => {
    const p = open("seam.png");
    const window = lua("Window.lua");
    const wide = [...window.matchAll(/pw = (\d+),/g)].map((m) => Number(m[1]));
    const step = [...window.matchAll(/step = (\d+),/g)].map((m) => Number(m[1]));
    expect(wide.length).toBe(3);
    wide.forEach((pw, i) => {
      expect(SEAM).toBeLessThanOrEqual((pw - (step[i] ?? pw)) / pw);
    });
    for (let y = 0; y < p.height; y++) {
      const a = (x: number) => p.rgba[(y * p.width + x) * 4 + 3] ?? 0;
      expect(a(0)).toBe(0);
      for (let x = Math.ceil(SEAM * p.width); x < p.width; x++) expect(a(x)).toBe(255);
    }
  });

  test("has shades that are full behind the words, as Window.lua counts on", () => {
    const window = lua("Window.lua");
    expect(window).toContain(`local POOL_WIDE, POOL_HIGH = ${POOL.wide}, ${POOL.high}`);
    const pool = open("pool.png");
    const a = (p: typeof pool, x: number, y: number) => p.rgba[(y * p.width + x) * 4 + 3] ?? 0;
    for (let y = 0; y < POOL.high * pool.height; y++)
      for (let x = 0; x < POOL.wide * pool.width; x++) expect(a(pool, x, y)).toBe(255);
    for (let x = 0; x < pool.width; x++) expect(a(pool, x, pool.height - 1)).toBeLessThan(4);
    const foot = open("foot.png");
    expect(a(foot, 3, 0)).toBeLessThan(4);
    for (let y = Math.ceil(FOOT * foot.height); y < foot.height; y++)
      expect(a(foot, 3, y)).toBe(255);
    // The small line begins where the foot is full: 22 above the line it starts, at 107 and 141 are the words.
    for (const [line, high, words] of [
      [101, 124, 107],
      [133, 160, 141],
    ] as const)
      expect((words - (line - 22)) / (high - line + 22)).toBeGreaterThan(FOOT - 0.05);
  });
});
