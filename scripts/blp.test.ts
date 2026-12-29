/** Tests for blp.ts: the header the game expects, and how close the colors stay. */
import { describe, expect, test } from "bun:test";
import { decodeBlp, encodeBlp } from "./blp.ts";

const paint = (w: number, h: number, at: (x: number, y: number) => number[]): Uint8Array => {
  const out = new Uint8Array(w * h * 4);
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) out.set([...at(x, y), 255], (y * w + x) * 4);
  return out;
};
const worst = (a: Uint8Array, b: Uint8Array): number =>
  a.reduce((most, v, i) => Math.max(most, Math.abs(v - (b[i] ?? 0))), 0);

describe("blp", () => {
  test("writes the header of a DXT1 picture without smaller copies", () => {
    const file = encodeBlp(16, 8, new Uint8Array(16 * 8 * 4));
    const view = new DataView(file.buffer);
    expect(String.fromCharCode(...file.slice(0, 4))).toBe("BLP2");
    expect([view.getUint32(4, true), ...file.slice(8, 12)]).toEqual([1, 2, 0, 0, 0]);
    expect([view.getUint32(12, true), view.getUint32(16, true)]).toEqual([16, 8]);
    expect([view.getUint32(20, true), view.getUint32(84, true)]).toEqual([1172, 64]);
    expect(file.length).toBe(1172 + 64);
  });

  test("one color stays within the steps of 16 bits, and a run between two colors stays close", () => {
    for (const color of [
      [0, 0, 0],
      [255, 255, 255],
      [200, 30, 90],
      [17, 99, 180],
    ]) {
      const px = paint(8, 8, () => color);
      expect(worst(px, decodeBlp(encodeBlp(8, 8, px)).rgba)).toBeLessThanOrEqual(4);
    }
    const run = paint(64, 64, (x, y) => [x * 4, 128, y * 4]);
    expect(worst(run, decodeBlp(encodeBlp(64, 64, run)).rgba)).toBeLessThanOrEqual(20);
  });

  test("pixels keep their place", () => {
    const px = paint(8, 8, (x, y) => (x === 6 && y === 1 ? [255, 255, 255] : [0, 0, 0]));
    const { rgba } = decodeBlp(encodeBlp(8, 8, px));
    expect(worst(px, rgba)).toBe(0);
  });

  test("refuses what the game or this file cannot take", () => {
    expect(() => encodeBlp(12, 8, new Uint8Array(12 * 8 * 4))).toThrow("powers of two");
    expect(() => encodeBlp(8, 8, new Uint8Array(8))).toThrow("do not fit");
    expect(() => decodeBlp(new Uint8Array(2000))).toThrow("not a BLP2");
    expect(() => decodeBlp(encodeBlp(8, 8, new Uint8Array(256)).slice(0, -1))).toThrow("as long");
  });
});
