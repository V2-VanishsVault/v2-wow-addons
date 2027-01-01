/** Tests for the art of Lustre's tooltips: the files are as they were drawn, and the mask has the edges it is for. */
import { describe, expect, test } from "bun:test";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { BUDGET, HEIGHT, hash, MARK, OUT, SHIPPED, WIDTH } from "../tools/tooltip-art/build.ts";
import { decodePng } from "./png.ts";

const bytes = (name: string) => new Uint8Array(readFileSync(join(OUT, name)));
const files = readdirSync(OUT).sort();

describe("the art of the tooltips", () => {
  test("is what the tool drew, within its budget of 0.6 MiB", () => {
    const now = Object.fromEntries(files.map((name) => [name, hash(bytes(name))]));
    expect(now).toEqual(JSON.parse(readFileSync(SHIPPED, "utf8")));
    expect(files.reduce((sum, name) => sum + bytes(name).length, 0)).toBeLessThan(BUDGET);
  });

  test("the mask is clear in the left third and at the bottom, and full at the upper right", () => {
    const { width, height, rgba } = decodePng(bytes("edge.png"));
    expect([width, height]).toEqual([WIDTH, HEIGHT]);
    const at = (x: number, y: number) => rgba[(y * width + x) * 4 + 3] ?? -1;
    for (let y = 0; y < height; y++) expect(at(Math.floor(width / 3) - 1, y)).toBe(0);
    for (let x = 0; x < width; x++) expect(at(x, height - 1)).toBe(0);
    expect(at(width - 1, 0)).toBe(255);
    expect(at(width - 1, height / 2 - 1)).toBe(255);
  });

  test("the gold ! is solid in its bar and its dot, and clear at every edge of the file", () => {
    const { width, height, rgba } = decodePng(bytes("quest.png"));
    expect([width, height]).toEqual([MARK, MARK]);
    const at = (x: number, y: number) =>
      rgba[(Math.floor(y * height) * width + Math.floor(x * width)) * 4 + 3] ?? -1;
    expect([at(0.5, 0.3), at(0.5, 0.815)]).toEqual([255, 255]);
    expect(at(0.5, 0.7)).toBeLessThan(200);
    for (let i = 0; i < 1; i += 0.01) {
      for (const [x, y] of [
        [i, 0],
        [i, 0.999],
        [0, i],
        [0.999, i],
      ] as const)
        expect(at(x, y)).toBeLessThan(4);
    }
  });

  test("has a text for each class, and says that it is a proposal", () => {
    const texts = JSON.parse(
      readFileSync(join(import.meta.dir, "../tools/tooltip-art/prompts.json"), "utf8"),
    );
    expect(Object.keys(texts).length).toBe(10);
    expect(texts.status).toContain("Proposal");
  });
});
