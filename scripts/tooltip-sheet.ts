#!/usr/bin/env bun
/**
 * The contact sheet of the nine class pictures for tooltips, to judge them before they go in (docs/plan/lustre-tooltips.md):
 *
 *   bun scripts/tooltip-sheet.ts     dist/sheets/tooltip-classes.png, and the contrast of the text in the terminal
 *
 * A row for each class. Small cards are at their real size, one pixel for each unit of the game: above at the
 * strength of 20 percent Lustre starts with, below at 30, the most. The large ones are twice that size, at 20. Each
 * is there in the class color and in the picture's own colors. At the right is the picture as its file would be. The card, its wash and its colors follow DaylightUI
 * 3.5.3 as read in its source; the words are in Source Sans, not in the player's font. It is a drawing, not the game.
 *
 * The pictures are cut and dimmed here as the build would do it once the owner has approved them. Needs magick.
 */
import { join, resolve } from "node:path";
import { cover } from "../tools/tooltip-art/build.ts";
import { Sheet, write } from "./info-bar-sheet.ts";
import { mix } from "./texture-kit.ts";

const ROOT = resolve(import.meta.dir, "..");
const ART = join(ROOT, "tools/tooltip-art/originals");
const [W, H] = [512, 256];
type Rgb = readonly [number, number, number];

const CLASSES: { name: string; label: string; color: Rgb }[] = [
  { name: "warrior", label: "Warrior", color: [0.78, 0.61, 0.43] },
  { name: "paladin", label: "Paladin", color: [0.96, 0.55, 0.73] },
  { name: "hunter", label: "Hunter", color: [0.67, 0.83, 0.45] },
  { name: "rogue", label: "Rogue", color: [1, 0.96, 0.41] },
  { name: "priest", label: "Priest", color: [1, 1, 1] },
  { name: "shaman", label: "Shaman", color: [0, 0.44, 0.87] },
  { name: "mage", label: "Mage", color: [0.25, 0.78, 0.92] },
  { name: "warlock", label: "Warlock", color: [0.53, 0.53, 0.93] },
  { name: "druid", label: "Druid", color: [1, 0.49, 0.04] },
];

/** The brightest spot of a picture in the file, and the share of its pixels that may be above it before it is dimmed. */
const LIGHT = 150;
const ABOVE = 0.005;

const gray = (r: number, g: number, b: number): number => r * 0.299 + g * 0.587 + b * 0.114;

/**
 * The picture as the game's file would hold it: 512 x 256, its light brought to LIGHT. Black at its left makes the
 * 2720 x 1530 of an original twice as wide as high. So nothing is cut off, and the subject comes further to the right,
 * where the mask lets it through.
 */
function picture(name: string): Uint8Array {
  const run = Bun.spawnSync([
    ...["magick", join(ART, `${name}.webp`), "-background", "black"],
    ...["-gravity", "east", "-extent", "3060x1530"],
    ...["-resize", `${W}x${H}!`, "-depth", "8", "rgb:-"],
  ]);
  if (run.exitCode !== 0) throw new Error(run.stderr.toString());
  const px = new Uint8Array(run.stdout);
  if (px.length !== W * H * 3) throw new Error(`tooltip-sheet: ${name} has a wrong size`);
  const light = Array.from({ length: W * H }, (_, i) =>
    gray(px[i * 3] ?? 0, px[i * 3 + 1] ?? 0, px[i * 3 + 2] ?? 0),
  ).sort((a, b) => a - b);
  const gain = LIGHT / Math.max(1, light[Math.floor(light.length * (1 - ABOVE))] ?? 1);
  // A spot that is still too bright is dimmed as a whole, so that it keeps its color.
  for (let i = 0; i < px.length; i += 3) {
    const most = Math.max(px[i] ?? 0, px[i + 1] ?? 0, px[i + 2] ?? 0) * gain;
    const share = most > LIGHT ? (gain * LIGHT) / most : gain;
    for (let k = 0; k < 3; k++) px[i + k] = (px[i + k] ?? 0) * share;
  }
  return px;
}

/** DaylightUI's: its background, its inks, and how it softens a class color. */
const BACK: Rgb = [20, 20, 23];
const TEXT: Rgb = [242, 238, 230];
const LABEL: Rgb = [194, 181, 158];
const WARN: Rgb = [242, 184, 82];
const soften = (c: Rgb): Rgb => {
  const even = gray(...c);
  return [0, 1, 2].map((k) => mix(c[k] ?? 0, even, 0.15) * 0.95 * 255) as unknown as Rgb;
};

const [CARD_W, CARD_H, CUT] = [300, 206, 12];
const SNOW: Rgb = [236, 241, 248];

/** What lies under the words at a spot of the card, in units. */
function ground(
  px: Uint8Array,
  x: number,
  y: number,
  tint: Rgb | undefined,
  strength: number,
  wash: Rgb,
  world: Rgb,
): number[] {
  const out = BACK.map((v, k) => mix(world[k] ?? 0, v, 0.95));
  const high = CARD_W / 2;
  if (y < high) {
    const [u, v] = [(x / CARD_W) * W - 0.5, (y / high) * H - 0.5];
    const [x0, y0] = [Math.floor(u), Math.floor(v)];
    const c = [0, 0, 0];
    for (const [i, j] of [
      [0, 0],
      [1, 0],
      [0, 1],
      [1, 1],
    ] as const) {
      const share = (i ? u - x0 : 1 - u + x0) * (j ? v - y0 : 1 - v + y0);
      const col = Math.max(0, Math.min(W - 1, x0 + i));
      const at = (Math.max(0, Math.min(H - 1, y0 + j)) * W + col) * 3;
      for (let k = 0; k < 3; k++) c[k] = (c[k] ?? 0) + share * (px[at + k] ?? 0);
    }
    const even = gray(c[0] ?? 0, c[1] ?? 0, c[2] ?? 0);
    const a = strength * cover(x / CARD_W, y / high) * cover(x / CARD_W, y / CARD_H);
    for (let k = 0; k < 3; k++)
      out[k] = mix(out[k] ?? 0, tint ? (even * (tint[k] ?? 0)) / 255 : (c[k] ?? 0), a);
  }
  // The header's wash: strong at the left, faint at 60 percent, gone at the right.
  if (y < 64) {
    const t = x / CARD_W;
    const a = t < 0.6 ? mix(0.22, 0.0594, t / 0.6) : mix(0.0594, 0, (t - 0.6) / 0.4);
    for (let k = 0; k < 3; k++) out[k] = mix(out[k] ?? 0, wash[k] ?? 0, a);
  }
  return out;
}

const s = new Sheet(2490, 60 + CLASSES.length * 440, [52, 58, 50]);

function box(x: number, y: number, w: number, h: number, c: ArrayLike<number>, a = 1): void {
  for (let j = Math.round(y); j < Math.round(y + h); j++)
    for (let i = Math.round(x); i < Math.round(x + w); i++) s.blend(i, j, c, a);
}

function card(
  left: number,
  top: number,
  scale: number,
  what: (typeof CLASSES)[number],
  px: Uint8Array,
  own: boolean,
  strength: number,
): void {
  const color = soften(what.color);
  const [w, h] = [CARD_W * scale, CARD_H * scale];
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) {
      const [ux, uy] = [(x + 0.5) / scale, (y + 0.5) / scale];
      const edge = CARD_W - ux + (CARD_H - uy) - CUT;
      if (edge < 0) continue;
      const rim = ux < 1 || uy < 1 || ux > CARD_W - 1 || uy > CARD_H - 1 || edge < 1.4;
      const line = uy < 2 ? color : [70, 68, 66];
      const c = ground(px, ux, uy, own ? undefined : color, strength, color, [52, 58, 50]);
      s.blend(left + x, top + y, rim || uy < 2 ? line : c, 1);
    }
  const at = (v: number, from: number) => from + v * scale;
  box(at(16, left), at(14, top), 38 * scale, 38 * scale, color, 0.55);
  box(at(18, left), at(16, top), 34 * scale, 34 * scale, [30, 30, 34]);
  const say = (words: string, x: number, y: number, size: number, c: Rgb) =>
    write(s, words, at(x, left), at(y, top), size * scale, c as [number, number, number]);
  const right = (words: string, x: number, y: number, size: number, c: Rgb) => {
    const probe = new Sheet(1, 1);
    const wide = write(probe, words, 0, 0, size * scale) / scale;
    say(words, x - wide, y, size, c);
  };
  say("Aelric", 62, 29, 16, [255, 255, 255]);
  right("60", 284, 31, 18, [255, 255, 255]);
  say(`${what.label}   Human`, 62, 48, 12, color);
  const rows: [string, string, Rgb][] = [
    ["Guild", "Dawn Patrol", TEXT],
    ["Zone", "Elwynn Forest", TEXT],
    ["Item level", "64", TEXT],
    ["Targeting", "You", WARN],
  ];
  rows.forEach(([a, b, c], i) => {
    say(a, 16, 82 + i * 21, 13, LABEL);
    right(b, 284, 82 + i * 21, 13, c);
  });
  box(at(16, left), at(164, top), 268 * scale, 7 * scale, [44, 44, 50]);
  box(at(16, left), at(164, top), 220 * scale, 7 * scale, color);
  box(at(16, left), at(177, top), 268 * scale, 4 * scale, [44, 44, 50]);
  box(at(16, left), at(177, top), 160 * scale, 4 * scale, [56, 107, 219]);
}

const shine = (c: ArrayLike<number>): number => {
  const [r, g, b] = [0, 1, 2].map((k) => {
    const v = (c[k] ?? 0) / 255;
    return v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4;
  }) as [number, number, number];
  return r * 0.2126 + g * 0.7152 + b * 0.0722;
};
/** The least contrast of an ink where the picture shows, over snow. */
function least(
  px: Uint8Array,
  what: (typeof CLASSES)[number],
  own: boolean,
  ink: Rgb,
  strength: number,
): number {
  const color = soften(what.color);
  let most = 0;
  for (let y = 4; y < CARD_H; y += 1)
    for (let x = CARD_W / 3; x < CARD_W; x += 1)
      most = Math.max(
        most,
        shine(ground(px, x, y, own ? undefined : color, strength, color, SNOW)),
      );
  return (shine(ink) + 0.05) / (most + 0.05);
}

const HEADS: [number, string][] = [
  [100, "Class color, real size"],
  [420, "Own colors, real size"],
  [740, "Class color, double size, 20 percent"],
  [1350, "Own colors, double size, 20 percent"],
  [1966, "The picture itself"],
];
for (const [x, words] of HEADS) write(s, words, x, 36, 20, [255, 255, 255]);
CLASSES.forEach((what, i) => {
  const px = picture(what.name);
  const top = 60 + i * 440;
  write(s, what.label, 10, top + 24, 20, [255, 255, 255]);
  for (const [j, strength] of [0.2, 0.3].entries()) {
    write(s, `${strength * 100} percent`, 10, top + 48 + j * 212, 14, [220, 220, 220]);
    card(100, top + j * 212, 1, what, px, false, strength);
    card(420, top + j * 212, 1, what, px, true, strength);
  }
  card(740, top, 2, what, px, false, 0.2);
  card(1350, top, 2, what, px, true, 0.2);
  for (let j = 0; j < H; j++)
    for (let k = 0; k < W; k++)
      s.blend(1966 + k, top + j, px.subarray((j * W + k) * 3, (j * W + k) * 3 + 3), 1);
  const [tint, own, plain] = [
    least(px, what, false, LABEL, 0.3),
    least(px, what, true, LABEL, 0.3),
    least(px, what, true, LABEL, 0),
  ].map((v) => v.toFixed(1));
  console.log(
    `${what.label}: tan text at 30 percent over snow: ${tint} in the class color, ${own} in its own, ${plain} without`,
  );
});
s.save("tooltip-classes.png");
