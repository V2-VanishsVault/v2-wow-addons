/** The art of the flight window as it ships (tools/flight-art/build.ts, docs/plan/flights.md). Reads files only. */
import { describe, expect, test } from "bun:test";
import { readdirSync, readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import {
  BEAT,
  BUDGET,
  CELL,
  darkOf,
  FOOT,
  hash,
  LANDS,
  NIGHT,
  OUT,
  PACK_BUDGET,
  PACK_OUT,
  PACK_SHIPPED,
  PLACES,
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

  test("keeps to its budget", () => {
    expect(files.reduce((sum, n) => sum + bytes(n).length, 0)).toBeLessThanOrEqual(BUDGET);
  });

  test("has sides that the game can load", () => {
    for (const name of files) {
      const { width, height } = open(name);
      for (const side of [width, height]) expect(Number.isInteger(Math.log2(side))).toBe(true);
      if (name.endsWith(".blp")) expect([width, height]).toEqual([1024, 512]);
    }
  });

  test("has the dark of each landscape in Places.lua, and no other", () => {
    const given = [
      ...lua("Places.lua").matchAll(/\["flight\/([\w-]+)"\] = \{ ([\d.]+), ([\d.]+), ([\d.]+) \}/g),
    ];
    const names = LANDS.map((n) => `land-${n}`).sort();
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

describe("the pictures of Lustre Postcards", () => {
  const names = readdirSync(PACK_OUT)
    .filter((name) => !name.startsWith("."))
    .sort();
  const read = (name: string) => new Uint8Array(readFileSync(join(PACK_OUT, name)));
  const places = lua("Places.lua");

  test("are what the script made, one for each original and for each entry of the pack", () => {
    const list = JSON.parse(readFileSync(PACK_SHIPPED, "utf8")) as Record<string, string>;
    expect(names).toEqual(Object.keys(list).sort());
    expect(names).toEqual(PLACES.map((id) => `${id}.blp`).sort());
    for (const name of names) expect([name, hash(read(name))]).toEqual([name, list[name] ?? ""]);
    const designs = readFileSync(join(PACK_OUT, "..", "Designs.lua"), "utf8");
    const ids = [...designs.matchAll(/\{ id = "([\w-]+)" \}/g)].map((m) => m[1] ?? "");
    expect(ids).toEqual([...PLACES]);
  });

  test("keep to their budget", () => {
    expect(names.reduce((sum, n) => sum + read(n).length, 0)).toBeLessThanOrEqual(PACK_BUDGET);
  });

  test("are 1024 x 512, with their dark in Places.lua and no other", () => {
    const table = places.slice(
      places.indexOf("Places.DARK = {"),
      places.indexOf("Places.LIST = {"),
    );
    const given = new Map(
      [
        ...table.matchAll(/^ {4}(?:\["([\w-]+)"\]|(\w+)) = \{ ([\d.]+), ([\d.]+), ([\d.]+) \}/gm),
      ].map((m) => [m[1] ?? m[2] ?? "", [m[3], m[4], m[5]].map(Number)]),
    );
    expect([...given.keys()].sort()).toEqual([...PLACES]);
    for (const id of PLACES) {
      const { width, height, rgba } = decodeBlp(read(`${id}.blp`));
      expect([id, width, height]).toEqual([id, 1024, 512]);
      expect([id, given.get(id)]).toEqual([id, [...darkOf(rgba)]]);
    }
  });

  test("end in the haze they share: pale by day, darker at night", () => {
    for (const id of PLACES) {
      const { width, height, rgba } = decodeBlp(read(`${id}.blp`));
      const mean = (x: number) => {
        let sum = 0;
        for (let y = 0; y < height; y++)
          for (let k = 0; k < 3; k++) sum += rgba[(y * width + x) * 4 + k] ?? 0;
        return sum / height / 3;
      };
      const night = NIGHT.includes(id);
      for (const x of [0, width - 1]) {
        expect([id, x, mean(x) > (night ? 80 : 165)]).toEqual([id, x, true]);
        expect([id, x, mean(x) < (night ? 125 : 235)]).toEqual([id, x, true]);
      }
    }
  });

  test("have the night of the same places as Places.lua", () => {
    const night = [...places.matchAll(/id = "([\w-]+)",.*night = true/g)].map((m) => m[1] ?? "");
    expect(night.sort()).toEqual([...NIGHT].sort());
  });
});
