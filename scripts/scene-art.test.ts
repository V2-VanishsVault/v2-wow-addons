/**
 * Tests for the art of the photoreal scenes: the files are as they were built and within their budget, what is cut out
 * is clear at its edges, the water repeats without a seam, and SceneArt.lua lays out the same parts of the pictures.
 */
import { describe, expect, test } from "bun:test";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { BENCHES, BUDGET, GLOWS, hash, OUT, SHIPPED } from "../tools/scene-art/build.ts";
import { decodeBlp } from "./blp.ts";
import { decodePng } from "./png.ts";

const bytes = (name: string) => new Uint8Array(readFileSync(join(OUT, name)));
const files = readdirSync(OUT).sort();
const lua = readFileSync(join(import.meta.dir, "../addons/Lustre/Banners/SceneArt.lua"), "utf8");
const powerOfTwo = (n: number) => n > 0 && (n & (n - 1)) === 0;

describe("the photoreal scenes", () => {
  test("are the files the tool built", () => {
    const now = Object.fromEntries(files.map((name) => [name, hash(bytes(name))]));
    expect(now).toEqual(JSON.parse(readFileSync(SHIPPED, "utf8")));
  });

  test("stay within their budget of 4.25 MiB", () => {
    expect(BUDGET).toBe(4.25 * 1024 * 1024);
    expect(files.reduce((sum, name) => sum + bytes(name).length, 0)).toBeLessThan(BUDGET);
  });

  test("have sizes the game can load, and each is drawn by SceneArt.lua", () => {
    for (const name of files) {
      const { width, height } = name.endsWith(".blp")
        ? decodeBlp(bytes(name))
        : decodePng(bytes(name));
      expect({ name, ok: powerOfTwo(width) && powerOfTwo(height) }).toEqual({ name, ok: true });
      const id = name.replace(/\.\w+$/, "").replace(/-cut$/, "");
      const drawn = id in BENCHES ? lua.includes(`"${id}", w, h`) : lua.includes(`"${id}"`);
      expect({ name, drawn }).toEqual({ name, drawn: true });
    }
  });

  test("a shape is clear at both sides and above, and stands on the bottom", () => {
    for (const name of Object.keys(BENCHES)) {
      const { width, height, rgba } = decodePng(bytes(`${name}-cut.png`));
      const at = (x: number, y: number) => rgba[(y * width + x) * 4 + 3] ?? 0;
      for (let y = 0; y < height; y++) expect(at(0, y) + at(width - 1, y)).toBe(0);
      let above = 0;
      for (let x = 0; x < width; x++) above = Math.max(above, at(x, 0));
      expect({ name, above: above < 40 }).toEqual({ name, above: true });
      expect({ name, foot: at(width / 2, height - 1) }).toEqual({ name, foot: 255 });
    }
  });

  test("a shape has no straight end: it wanders, and it is narrower at the bottom than above", () => {
    for (const name of Object.keys(BENCHES)) {
      const { width, height, rgba } = decodePng(bytes(`${name}-cut.png`));
      const ends = [0, 1].map((right) =>
        Array.from({ length: height }, (_, y) => {
          let x = 0;
          while (x < width && (rgba[(y * width + (right ? width - 1 - x : x)) * 4 + 3] ?? 0) < 128)
            x++;
          return x;
        }),
      );
      for (const end of ends) {
        const low = end.slice(-Math.round(height / 4));
        expect({ name, wide: Math.max(...low) - Math.min(...low) > 60 }).toEqual({
          name,
          wide: true,
        });
        let same = 0;
        for (let y = 1, run = 0; y < low.length; y++) {
          run = Math.abs((low[y] ?? 0) - (low[y - 1] ?? 0)) < 1 ? run + 1 : 0;
          same = Math.max(same, run);
        }
        expect({ name, straight: same > 12 }).toEqual({ name, straight: false });
      }
    }
  });

  test("the lake's shapes and its foam are clear all round", () => {
    for (const name of ["pool-a.png", "pool-b.png", "foam.png"]) {
      const { width, height, rgba } = decodePng(bytes(name));
      let rim = 0;
      for (let i = 0; i < width * height; i++) {
        const [x, y] = [i % width, Math.floor(i / width)];
        if (x === 0 || y === 0 || x === width - 1 || y === height - 1)
          rim = Math.max(rim, rgba[i * 4 + 3] ?? 0);
      }
      expect({ name, rim }).toEqual({ name, rim: 0 });
    }
  });

  test("no green of the background is left on what was cut out", () => {
    for (const name of Object.keys(BENCHES).filter((id) => BENCHES[id]?.key === "green")) {
      const { width, height, rgba } = decodeBlp(bytes(`${name}.blp`));
      let green = 0;
      for (let i = 0; i < width * height * 4; i += 4)
        if ((rgba[i + 1] ?? 0) - Math.max(rgba[i] ?? 0, rgba[i + 2] ?? 0) > 60) green++;
      expect({ name, ok: green < 50 }).toEqual({ name, ok: true });
    }
  });

  test("the water repeats without a seam", () => {
    for (const name of ["water.blp", "glints.blp"]) {
      const { width, height, rgba } = decodeBlp(bytes(name));
      const step = (a: number, b: number) => {
        let sum = 0;
        for (let y = 0; y < height; y++)
          for (let k = 0; k < 3; k++)
            sum += Math.abs(
              (rgba[(y * width + a) * 4 + k] ?? 0) - (rgba[(y * width + b) * 4 + k] ?? 0),
            );
        return sum / height / 3;
      };
      let inside = 0;
      for (let x = 100; x < 200; x++) inside = Math.max(inside, step(x, x + 1));
      expect(step(width - 1, 0)).toBeLessThan(inside * 1.6);
    }
  });

  test("SceneArt.lua knows the rows and the boxes", () => {
    for (const [name, { top, bottom }] of Object.entries(BENCHES))
      expect(lua).toContain(`${name} = { top = ${top}, bottom = ${bottom},`);
    for (const [name, { box }] of Object.entries(GLOWS))
      expect(lua).toContain(`${name} = { ${box.join(", ")} }`);
  });
});
