#!/usr/bin/env bun
/**
 * A creature's tooltip with what Lustre adds to it, to judge the dragon at the corner before the game does:
 *
 *   bun scripts/tooltip-card-sheet.ts     dist/sheets/tooltip-card.png
 *
 * A card of 260 units, the width of a creature's, with a long name, a level and a health bar. A row for each size of
 * the dragon: 0.6, 1 and 1.5. At the left the image of the portraits, whose tail crosses the words; then the one made
 * for the corner, in the colors of the three ranks; at the right the same in real size, over snow. The soft portrait behind the text is at 50
 * percent, the corners are round.
 *
 * It is a drawing, not the game: the card follows what DaylightUI's source says about sizes, the words are in Source
 * Sans, and the face is a cut of one of our class pictures. BEND and SIZE are also in Tooltips/Portraits.lua, the
 * mask and the place of the picture in Tooltips/Tooltips.lua. Needs magick.
 */
import { readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { cover } from "../tools/tooltip-art/build.ts";
import { Sheet, sample, write } from "./info-bar-sheet.ts";
import { decodePng } from "./png.ts";
import { clamp01, mix, type Picture } from "./texture-kit.ts";

const ROOT = resolve(import.meta.dir, "..");
type Rgb = readonly [number, number, number];

/** Where the bend of the body is in the picture, and the picture's size in units. */
const BEND = [0.747, 0.25] as const;
const SIZE = 96;
const [W, H, ROUND, EDGE] = [260, 176, 12, 3];
const ICON = 36 * 1.2;
const STRENGTH = 0.5;
const SNOW: Rgb = [226, 232, 241];
const GROUND: Rgb = [52, 58, 50];
const RANKS: readonly (readonly [string, Rgb])[] = [
  ["Elite", [1, 0.867, 0.098]],
  ["Rare", [0.8, 0.84, 0.9]],
  ["Boss", [0.93, 0.25, 0.22]],
];

function art(name: string): Picture {
  const file = join(ROOT, "addons/Lustre/Textures", `${name}.png`);
  const { width, height, rgba } = decodePng(new Uint8Array(readFileSync(file)));
  return { name, width, height, kind: "tinted", pixels: () => rgba };
}
const LOOKS = {
  old: [art("ornament-drake-square"), art("ornament-drake-square-shine")],
  corner: [art("ornament-drake-corner"), art("ornament-drake-corner-shine")],
} as const;

/** Stands in for the game's portrait: a square with something in every corner of it. */
function portrait(): Picture {
  const run = Bun.spawnSync([
    ...["magick", join(ROOT, "tools/tooltip-art/originals/warrior.webp")],
    ...["-gravity", "east", "-crop", "1100x1100+300+0", "+repage", "-resize", "128x128!"],
    ...["-modulate", "150", "-alpha", "set", "-depth", "8", "rgba:-"],
  ]);
  if (run.exitCode !== 0) throw new Error(run.stderr.toString());
  const rgba = new Uint8Array(run.stdout);
  return { name: "face", width: 128, height: 128, kind: "art", pixels: () => rgba };
}
const FACE = portrait();

const at = (p: Picture, u: number, v: number) => sample(p, u * p.width, v * p.height);

/** How far a spot is inside the round card, in units; below 0 it is outside. */
function inside(x: number, y: number): number {
  const dx = Math.abs(x - W / 2) - (W / 2 - ROUND);
  const dy = Math.abs(y - H / 2) - (H / 2 - ROUND);
  return ROUND - (Math.min(Math.max(dx, dy), 0) + Math.hypot(Math.max(dx, 0), Math.max(dy, 0)));
}

const s = new Sheet(2660, 1400, GROUND);

function card(
  left: number,
  top: number,
  scale: number,
  size: number,
  look: keyof typeof LOOKS,
  rank: (typeof RANKS)[number],
): void {
  const high = W / 2;
  for (let j = 0; j < H * scale; j++)
    for (let i = 0; i < W * scale; i++) {
      const [x, y] = [(i + 0.5) / scale, (j + 0.5) / scale];
      const depth = inside(x, y);
      if (depth <= 0) continue;
      let c: number[] = [20, 20, 23];
      // The picture is square, at the right; its mask is clear up to its left end.
      const [u, v] = [(x - (W - EDGE - high)) / high, (y - EDGE) / high];
      if (u > 0 && u < 1 && v > 0 && v < 1) {
        const p = at(FACE, u, v);
        const soft = cover(1 - (1 - u) * (2 / 3), v) * cover(x / W, y / H);
        c = c.map((one, k) => mix(one, p[k] ?? 0, STRENGTH * soft));
      }
      if (depth < EDGE) c = depth > 1 && depth < 2 ? [122, 108, 84] : [10, 10, 11];
      s.blend(left + i, top + j, c, clamp01(depth * scale));
    }
  const box = (x: number, y: number, w: number, h: number, c: Rgb) => {
    for (let j = 0; j < h * scale; j++)
      for (let i = 0; i < w * scale; i++)
        s.blend(Math.round(left + x * scale) + i, Math.round(top + y * scale) + j, c, 1);
  };
  const wide = (words: string, px: number) =>
    write(new Sheet(1, 1), words, 0, 0, px * scale) / scale;
  const say = (words: string, x: number, y: number, px: number, c: Rgb) =>
    write(s, words, left + x * scale, top + y * scale, px * scale, c);
  const right = (words: string, y: number, px: number, c: Rgb) =>
    say(words, W - 16 - wide(words, px), y, px, c);
  for (let j = 0; j < ICON * scale; j++)
    for (let i = 0; i < ICON * scale; i++) {
      const c = at(FACE, (i + 0.5) / (ICON * scale), (j + 0.5) / (ICON * scale));
      s.blend(Math.round(left + 16 * scale) + i, Math.round(top + 16 * scale) + j, c, 1);
    }
  const TITLE: Rgb = [250, 246, 238];
  say("Forgemaster Ingvar", 16 + ICON + 10, 30, 15, TITLE);
  say("of the Cinderforge", 16 + ICON + 10, 48, 15, TITLE);
  right("61", 31, 18, [242, 184, 82]);
  say(rank[0], 16 + ICON + 10, 67, 12, rank[1].map((v) => v * 255) as unknown as Rgb);
  box(16, 86, W - 32, 10, [38, 38, 44]);
  box(17, 87, (W - 34) * 0.78, 8, [196, 62, 48]);
  for (const [i, [a, b]] of [
    ["Targeting", "Wren Ashdown"],
    ["Zone", "Burning Steppes"],
  ].entries()) {
    say(a ?? "", 16, 122 + i * 22, 13, [194, 181, 158]);
    right(b ?? "", 122 + i * 22, 13, [242, 238, 230]);
  }
  const side = SIZE * size;
  const [x0, y0] = [W - BEND[0] * side, -BEND[1] * side];
  for (let j = 0; j < side * scale; j++)
    for (let i = 0; i < side * scale; i++) {
      const [u, v] = [(i + 0.5) / (side * scale), (j + 0.5) / (side * scale)];
      const [px, py] = [Math.round(left + x0 * scale) + i, Math.round(top + y0 * scale) + j];
      const base = at(LOOKS[look][0], u, v);
      s.blend(
        px,
        py,
        rank[1].map((v2, k) => v2 * (base[k] ?? 0)),
        (base[3] ?? 0) / 255,
      );
      const shine = at(LOOKS[look][1], u, v)[3] ?? 0;
      s.blend(
        px,
        py,
        rank[1].map((v2) => mix(v2, 1, 0.7) * 255),
        shine / 255,
      );
    }
}

for (let j = 0; j < s.height; j++) for (let i = 2230; i < s.width; i++) s.blend(i, j, SNOW, 1);
const ELITE = RANKS[0] as (typeof RANKS)[number];
for (const [row, size] of [0.6, 1, 1.5].entries()) {
  const top = 110 + row * 440;
  write(s, `Dragon ${size}x`, 20, top - 60, 22);
  card(20, top, 2, size, "old", ELITE);
  for (const [i, rank] of RANKS.entries()) {
    if (i < 2) card(620 + i * 600, top, 2, size, "corner", rank);
    else card(1830, top + 60, 1, size, "corner", rank);
  }
  card(2290, top + 60, 1, size, "corner", ELITE);
}
for (const [x, words] of [
  [200, "The image of the portraits"],
  [620, "The corner version"],
  [1830, "Real size"],
] as const)
  write(s, words, x, 24, 18);
s.save("tooltip-card.png");
