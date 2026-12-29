/**
 * Tests for scripts/bar-lights.ts: the six pictures of light, laid over a flat strip as the game's BLEND does,
 * look like the finishes the owner approved drawn into it.
 */
import { describe, expect, test } from "bun:test";
import { LIGHT_DRAWINGS, LIGHT_H, LIGHT_PICTURES, LIGHT_W, WHITEST } from "./bar-lights.ts";
import { BAR_H, BAR_W, FINISHES, type Finish, finished, STRIP_GRAYS } from "./bar-textures.ts";
import { PICTURES } from "./textures.ts";

const pixelsOf = (finish: Finish): Uint8Array => {
  const p = LIGHT_PICTURES.find((x) => x.name === `light-${finish}`);
  if (!p) throw new Error(`no light ${finish}`);
  return p.pixels();
};
/** What the game shows where a texel of the light lies over a gray: result = under * (1 - alpha) + gray * alpha. */
const over = (px: Uint8Array, row: number, under: number): number => {
  const i = row * LIGHT_W * 4;
  const alpha = (px[i + 3] as number) / 255;
  return under * (1 - alpha) + ((px[i] as number) / 255) * alpha;
};
const meanOf = (values: number[]): number => values.reduce((sum, v) => sum + v, 0) / values.length;

/** The mean of each of the 32 rows of a strip, with the finish drawn into it and with the light over it. */
function rowsOf(grays: Float64Array, finish: Finish): { drawn: number[]; laid: number[] } {
  const px = pixelsOf(finish);
  const old = finished(grays, finish);
  const rows = Array.from({ length: BAR_H }, (_, y) => y);
  const row = (from: Float64Array, y: number) => [...from.slice(y * BAR_W, (y + 1) * BAR_W)];
  return {
    drawn: rows.map((y) => meanOf(row(old, y).map((v) => Math.min(1, v)))),
    laid: rows.map((y) =>
      meanOf(row(grays, y).map((v) => (over(px, 2 * y, v) + over(px, 2 * y + 1, v)) / 2)),
    ),
  };
}
const likeness = (a: number[], b: number[]): number => {
  const [ma, mb] = [meanOf(a), meanOf(b)];
  const dot = (x: number[], mx: number, y: number[], my: number): number =>
    x.reduce((sum, v, i) => sum + (v - mx) * ((y[i] as number) - my), 0);
  return dot(a, ma, b, mb) / Math.sqrt(dot(a, ma, a, ma) * dot(b, mb, b, mb));
};
const contrast = (rows: number[]): number => Math.max(...rows) / Math.min(...rows);

describe("the light pictures", () => {
  test("are six small ones, one for each finish, and Lustre ships them", () => {
    expect(LIGHT_PICTURES.map((p) => p.name)).toEqual(FINISHES.map((f) => `light-${f}`));
    for (const p of LIGHT_PICTURES) {
      expect([p.width, p.height, p.kind]).toEqual([LIGHT_W, LIGHT_H, "relief"]);
      expect(PICTURES).toContain(p);
    }
  });

  test("are gray, and alike in every column, so a bar of any length stretches them unseen", () => {
    for (const finish of FINISHES) {
      const px = pixelsOf(finish);
      for (let i = 0; i < px.length; i += 4) {
        const first = i - (i % (LIGHT_W * 4));
        expect([px[i], px[i + 1], px[i + 2]]).toEqual([px[i], px[i], px[i]] as number[]);
        expect([px[i], px[i + 3]]).toEqual([px[first], px[first + 3]] as number[]);
      }
    }
  });

  test("darken and lighten the same bar, each of them, in one normal blend", () => {
    for (const finish of FINISHES) {
      const rows = Array.from({ length: LIGHT_H }, (_, y) => y);
      // On a middling and on a dark bar: the darker the bar, the more the bright line stands out.
      for (const [under, up] of [
        [0.6, 1],
        [0.3, 1.05],
      ] as const) {
        const shown = rows.map((y) => over(pixelsOf(finish), y, under));
        expect({ finish, darker: Math.min(...shown) < 0.8 * under }).toEqual({
          finish,
          darker: true,
        });
        expect({ finish, lighter: Math.max(...shown) > up * under }).toEqual({
          finish,
          lighter: true,
        });
      }
    }
  });

  test("keep the color of a dark, strong bar: no chalk", () => {
    const saturation = (c: number[]): number => (Math.max(...c) - Math.min(...c)) / Math.max(...c);
    for (const finish of FINISHES)
      for (const color of [
        [0.12, 0.45, 0.15],
        [0.55, 0.1, 0.2],
      ]) {
        const px = pixelsOf(finish);
        const kept = Array.from({ length: LIGHT_H }, (_, y) =>
          saturation(color.map((v) => over(px, y, v))),
        ).map((s) => s / saturation(color));
        expect({ finish, color, kept: Math.min(...kept) > 0.85 }).toEqual({
          finish,
          color,
          kept: true,
        });
      }
  });

  test("still show their lit part on a light bar, where white can hardly help", () => {
    // Where each has its lit part, and the plain face to tell it from (rows of 64).
    const parts = {
      tube: [19, 34],
      glass: [2, 36],
      bevel: [1, 30],
      ingot: [1, 30],
      satin: [18, 36],
      velvet: [31, 8],
    } as const satisfies Record<Finish, readonly [number, number]>;
    for (const finish of FINISHES) {
      const [lit, face] = parts[finish].map((y) => over(pixelsOf(finish), y, 0.72)) as [
        number,
        number,
      ];
      expect({ finish, stands: lit / face > 1.15, notDarker: lit >= 0.72 }).toEqual({
        finish,
        stands: true,
        notDarker: true,
      });
    }
  });

  test("put little white on a bar", () => {
    for (const light of Object.values(LIGHT_DRAWINGS))
      for (let y = 0; y < LIGHT_H; y++)
        expect(light((y + 0.5) / LIGHT_H).shine).toBeLessThanOrEqual(WHITEST);
  });

  test("never hide the bar's own color: at most six tenths of a texel is light or shade", () => {
    for (const finish of FINISHES) {
      const alphas = pixelsOf(finish).filter((_, i) => i % 4 === 3);
      expect(Math.max(...alphas)).toBeLessThan(0.6 * 255);
    }
  });

  test("keep a bar bright: at least 88% of its light on average", () => {
    for (const finish of FINISHES) {
      const rows = Array.from({ length: LIGHT_H }, (_, y) => over(pixelsOf(finish), y, 0.6));
      expect({ finish, bright: meanOf(rows) >= 0.88 * 0.6 }).toEqual({ finish, bright: true });
    }
  });

  // The two below hold a light to the finish it follows. Tube's old light was dull all over, so the bright one
  // is less like it: a clear lower face, and dark only near the edges.
  const LIKE = { tube: 0.7 } as Partial<Record<Finish, number>>;

  test("light the same rows as the finish drawn into an even strip", () => {
    const even = new Float64Array(BAR_W * BAR_H).fill(0.6);
    for (const finish of FINISHES) {
      const { drawn, laid } = rowsOf(even, finish);
      // The least is 0.72, tube; then 0.94.
      expect({ finish, like: likeness(drawn, laid) > (LIKE[finish] ?? 0.92) }).toEqual({
        finish,
        like: true,
      });
      // Softer than drawn in: the least is 0.65 of its contrast, bevel.
      const kept = contrast(laid) / contrast(drawn);
      expect({ finish, kept: kept > 0.62 && kept < 1.05 }).toEqual({ finish, kept: true });
    }
  });

  test("and as those drawn into the owner's strips", () => {
    for (const name of ["ember", "hammered", "tide", "hoarfrost"])
      for (const finish of FINISHES) {
        const { drawn, laid } = rowsOf((STRIP_GRAYS[name] as () => Float64Array)(), finish);
        const like = likeness(drawn, laid) > (LIKE[finish] ?? 0.9);
        expect({ name, finish, like }).toEqual({ name, finish, like: true });
      }
  });
});
