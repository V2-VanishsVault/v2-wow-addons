/**
 * The icons of the Info Bar (ADR-0139), from the shapes in info-bar-shapes.ts:
 *   infobar/<name>-64, -32          white, the shape in alpha: the game colors them
 *   infobar/<name>-color-64, -32    small painted versions, for what the game has no picture of that we know of
 * Lightning Bug's own rendered bug is the color version of firefly (firefly.ts).
 *
 * Two sizes, because the game reads 2 by 2 texels for each pixel: 64 shrunk to 14 pixels skips three of four texels
 * and looks torn. Icons.lua takes the 32 unless more than 32 pixels are to be filled.
 */
import { firefly } from "./firefly.ts";
import { GLYPHS, type Glyph, lerp3, type Part, type Sdf } from "./info-bar-shapes.ts";
import { clamp01, once, type Picture } from "./texture-kit.ts";

export const ICON_SIZES = [32, 64] as const;
const GRID = 24;
/** How much of its picture a drawing fills. The painted ones leave room for their dark outline. */
const FILLS = { solid: 0.96, color: 0.91 } as const;
/** From a pixel to a point of the grid. */
const onGrid = (at: number, size: number, fills: number): number =>
  ((at / size - 0.5) / fills + 0.5) * GRID;

/** How much of each pixel the shape covers. */
function coverage(d: Sdf, size: number): Uint8Array {
  const SS = 8;
  const out = new Uint8Array(size * size * 4).fill(255);
  for (let y = 0; y < size; y++)
    for (let x = 0; x < size; x++) {
      let n = 0;
      for (let j = 0; j < SS; j++)
        for (let i = 0; i < SS; i++) {
          const gx = onGrid(x + (i + 0.5) / SS, size, FILLS.solid);
          const gy = onGrid(y + (j + 0.5) / SS, size, FILLS.solid);
          if (d(gx, gy) <= 0) n++;
        }
      out[(y * size + x) * 4 + 3] = Math.round((n / SS ** 2) * 255);
    }
  return out;
}

const rgb = (c: number): number[] => [(c >> 16) & 255, (c >> 8) & 255, c & 255].map((v) => v / 255);
const OUTLINE = [0.05, 0.05, 0.08];
/** How far the dark line reaches round every part, in grid units: it keeps an icon clear on a light bar. */
const LINE = 0.65;

/** The color of a part at a point inside it. The light comes from the top left. */
function shade(part: Part, x: number, y: number): number[] {
  const base = rgb(part.c);
  const d = part.d(x, y);
  const round = part.round ?? 1;
  if (part.glow) return lerp3(base, [1, 1, 1], 0.45 * clamp01(-d / 2.4));
  const E = 0.05;
  const gx = (part.d(x + E, y) - part.d(x - E, y)) / (2 * E);
  const gy = (part.d(x, y + E) - part.d(x, y - E)) / (2 * E);
  const slope = 1 - clamp01(-d / round);
  // Out along the slope means facing that way: lit when it faces the top left.
  const facing = (-(gx + gy) / Math.SQRT2) * slope;
  const height = 1.12 - 0.3 * (y / GRID);
  const lit = base.map((v) => v * height * (1 + 0.42 * facing));
  const shine = (part.shine ?? 0) * clamp01(facing * 1.5 - 0.35);
  return lerp3(lit, [1, 1, 1], shine).map(clamp01);
}

/** The parts one over another, with a dark line round each. */
function painted(parts: readonly Part[], size: number): Uint8Array {
  const SS = 6;
  const out = new Uint8Array(size * size * 4);
  for (let y = 0; y < size; y++)
    for (let x = 0; x < size; x++) {
      const sum = [0, 0, 0, 0];
      for (let j = 0; j < SS; j++)
        for (let i = 0; i < SS; i++) {
          const gx = onGrid(x + (i + 0.5) / SS, size, FILLS.color);
          const gy = onGrid(y + (j + 0.5) / SS, size, FILLS.color);
          let color: number[] | undefined;
          for (const part of parts) {
            const d = part.d(gx, gy);
            if (d <= 0) color = shade(part, gx, gy);
            else if (d < LINE) color = part.glow && color ? lerp3(color, OUTLINE, 0.5) : OUTLINE;
          }
          if (color) for (let k = 0; k < 4; k++) sum[k] = (sum[k] ?? 0) + (color[k] ?? 1);
        }
      const n = sum[3] as number;
      if (n === 0) continue;
      const at = (y * size + x) * 4;
      for (let k = 0; k < 3; k++) out[at + k] = Math.round(((sum[k] as number) / n) * 255);
      out[at + 3] = Math.round((n / SS ** 2) * 255);
    }
  return bleed(out, size);
}

/** Gives the clear pixels the color of a neighbor, so that filtering draws no black line round the icon. */
function bleed(px: Uint8Array, size: number): Uint8Array {
  const out = px.slice();
  for (let y = 0; y < size; y++)
    for (let x = 0; x < size; x++) {
      const at = (y * size + x) * 4;
      if ((px[at + 3] ?? 0) === 0)
        for (let k = 0; k < 3; k++) out[at + k] = Math.round((OUTLINE[k] ?? 0) * 255);
    }
  return out;
}

/** What a glyph looks like in color, or nothing when we have no such picture. */
const inColor = (glyph: Glyph, size: number): (() => Uint8Array) | undefined => {
  const parts = glyph.color;
  if (glyph.name === "firefly") return () => firefly(size);
  return parts && (() => painted(parts, size));
};

const picture = (
  name: string,
  size: number,
  color: boolean,
  pixels: () => Uint8Array,
): Picture => ({
  name: `infobar/${name}${color ? "-color" : ""}-${size}`,
  width: size,
  height: size,
  kind: color ? "art" : "light",
  pixels: once(pixels),
});

export const ICON_PICTURES: readonly Picture[] = GLYPHS.flatMap((glyph) =>
  ICON_SIZES.flatMap((size) => {
    const color = inColor(glyph, size);
    return [
      picture(glyph.name, size, false, () => coverage(glyph.solid, size)),
      ...(color ? [picture(glyph.name, size, true, color)] : []),
    ];
  }),
);
