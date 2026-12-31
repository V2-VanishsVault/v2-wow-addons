#!/usr/bin/env bun
/**
 * The contact sheet of the realistic bar textures (tools/bar-texture-art/), to judge them before they ship:
 *
 *   bun scripts/bar-art-sheet.ts [folder]   from Lustre's Textures/bars/, or from a folder build.ts wrote them into
 *
 * Writes dist/sheets/bar-textures-realistic.png. Two rows for each: the realistic strip, and below it the drawn
 * texture of today that is nearest to it. Left to right on snow, grass and dark ground: bars 40, 24, 16, 12 and 8
 * pixels high in health green, a V2 gradient, mana blue and the class colors. Textures are read as the game reads
 * them: 2 by 2 texels for each pixel, no smaller copies.
 */
import { existsSync, readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { OUT, STRIPS } from "../tools/bar-texture-art/build.ts";
import { Sheet, write } from "./info-bar-sheet.ts";
import { decodePng } from "./png.ts";
import { clamp01, mix } from "./texture-kit.ts";
import { decodeTga, OUT_DIR } from "./textures.ts";

type Rgb = readonly [number, number, number];
type Image = { width: number; height: number; rgba: Uint8Array };

/** The drawn texture nearest to each. */
export const NEAREST: Record<string, string> = {
  walnut: "wood",
  granite: "beaten-metal",
  "cracked-stone": "hammered",
  slate: "storm",
  "veined-marble": "marble",
  gunmetal: "brushed-steel",
  "battered-steel": "beaten-metal",
  leather: "torn-parchment",
  scales: "honeycomb",
  crocodile: "honeycomb",
  "wolf-fur": "velvet",
  silk: "satin",
  chiffon: "liquid",
  "blown-glass": "liquid",
};

const GREEN: readonly Rgb[] = [[60, 190, 70]];
const MANA: readonly Rgb[] = [[50, 115, 245]];
const CLASSES: readonly Rgb[] = [
  [199, 156, 110],
  [245, 140, 186],
  [171, 212, 115],
  [255, 245, 105],
  [255, 255, 255],
  [0, 112, 222],
  [105, 204, 240],
  [148, 130, 201],
  [255, 125, 10],
];
/** "Penthouse View" of the V2 Synthwave pack. */
const GRADIENT: readonly Rgb[] = [
  [248, 201, 60],
  [251, 133, 48],
  [243, 36, 37],
  [215, 57, 142],
  [190, 37, 217],
];
const ZONES: readonly {
  ground: Rgb;
  bars: readonly { high: number; colors: readonly Rgb[] | "class" }[];
}[] = [
  {
    ground: [232, 238, 246],
    bars: [
      { high: 40, colors: GREEN },
      { high: 16, colors: "class" },
    ],
  },
  {
    ground: [104, 116, 78],
    bars: [
      { high: 40, colors: GRADIENT },
      { high: 24, colors: "class" },
      { high: 12, colors: GREEN },
    ],
  },
  {
    ground: [20, 19, 25],
    bars: [
      { high: 40, colors: "class" },
      { high: 24, colors: MANA },
      { high: 8, colors: "class" },
    ],
  },
];

/** A gray of a texture at u, v (0 to 1): 0 to 1. */
function gray({ width, height, rgba }: Image, u: number, v: number): number {
  const [x, y] = [u * width - 0.5, v * height - 0.5];
  const [x0, y0] = [Math.floor(x), Math.floor(y)];
  const at = (i: number, j: number) =>
    (rgba[
      (Math.max(0, Math.min(height - 1, j)) * width + Math.max(0, Math.min(width - 1, i))) * 4
    ] ?? 0) / 255;
  const row = (j: number) => mix(at(x0, j), at(x0 + 1, j), x - x0);
  return mix(row(y0), row(y0 + 1), y - y0);
}

function open(name: string, folder?: string): Image {
  const file = [join(folder ?? OUT_DIR, `${name}.png`), join(OUT_DIR, `${name}.tga`)].find(
    existsSync,
  );
  if (!file) throw new Error(`no texture ${name}`);
  const bytes = new Uint8Array(readFileSync(file));
  return file.endsWith(".tga") ? decodeTga(bytes) : decodePng(bytes);
}

function bar(
  s: Sheet,
  image: Image,
  left: number,
  top: number,
  high: number,
  colors: readonly Rgb[],
) {
  const wide = high * 10;
  for (let y = -1; y <= high; y++)
    for (let x = -1; x <= wide; x++) {
      if (y < 0 || x < 0 || y === high || x === wide) {
        s.blend(left + x, top + y, [0, 0, 0], 1);
        continue;
      }
      const at = clamp01(x / (wide - 1)) * (colors.length - 1);
      const [from, to] = [colors[Math.floor(at)], colors[Math.ceil(at)]] as [Rgb, Rgb];
      const g = gray(image, (x + 0.5) / wide, (y + 0.5) / high);
      s.blend(
        left + x,
        top + y,
        from.map((c, k) => mix(c, to[k] ?? 0, at % 1) * g),
        1,
      );
    }
  if (high >= 16)
    write(
      s,
      "Player 12,345",
      left + 8,
      top + high / 2 + high * 0.13 + 2,
      Math.max(11, high * 0.36),
    );
}

if (import.meta.main) {
  const folder = process.argv[2] ? resolve(process.argv[2]) : OUT;
  const [GAP, ROW, HEAD] = [12, 52, 130];
  const widths = ZONES.map((z) => z.bars.reduce((sum, b) => sum + b.high * 10 + GAP, GAP));
  const names = Object.keys(STRIPS);
  const sheet = new Sheet(HEAD + widths.reduce((a, b) => a + b, 0), names.length * (2 * ROW + 6));
  names.forEach((name, i) => {
    [name, NEAREST[name] as string].forEach((texture, k) => {
      const top = i * (2 * ROW + 6) + k * ROW;
      const image = open(texture, k === 0 ? folder : undefined);
      write(sheet, texture, 8, top + 30, 15, k === 0 ? [255, 255, 255] : [140, 145, 160]);
      let left = HEAD;
      ZONES.forEach(({ ground, bars }, z) => {
        const wide = widths[z] as number;
        for (let y = 0; y < ROW; y++)
          for (let x = 0; x < wide; x++) sheet.blend(left + x, top + y, ground, 1);
        let x = left + GAP;
        bars.forEach(({ high, colors }, n) => {
          const own = CLASSES[(i + z * 3 + n) % CLASSES.length] as Rgb;
          bar(
            sheet,
            image,
            x,
            top + Math.round((ROW - high) / 2),
            high,
            colors === "class" ? [own] : colors,
          );
          x += high * 10 + GAP;
        });
        left += wide;
      });
    });
  });
  sheet.save("bar-textures-realistic.png");
}
