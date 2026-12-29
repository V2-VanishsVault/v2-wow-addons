/**
 * The second sheet of info-bar-sheet.ts: every look on bars, laid as Looks.lua lays them, from the shipped files. A bar
 * across a screen of 1920, a thin one that shows a slice, and upright ones.
 */
import { readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { decodeBlp } from "./blp.ts";
import { LOOK_PICTURES } from "./info-bar-looks.ts";
import { icon, lay, Sheet, sample, write } from "./info-bar-sheet.ts";
import type { Picture } from "./texture-kit.ts";

type Rgb = readonly [number, number, number];
/** The color of each frame, as in Looks.lua (tests/Lustre/infobar_art_spec.lua compares them). */
export const TRIMS = {
  rock: 0x6e6a64,
  metal: 0x9aa4b2,
  wood: 0x8a5c34,
  glass: 0xb4c8dc,
  warrior: 0x8c8488,
  paladin: 0xe0b050,
  priest: 0xe4e0d4,
  shaman: 0x5c7890,
  druid: 0x7a6a3c,
  rogue: 0x70707c,
  mage: 0x7cb0ec,
  warlock: 0x7c54a4,
  hunter: 0xa87c48,
};
export type LookId = keyof typeof TRIMS;

const FOLDER = resolve(import.meta.dir, "..", "addons", "Lustre", "Textures", "infobar");
const picture = (name: string): Picture => {
  const p = LOOK_PICTURES.find((x) => x.name === `infobar/${name}`);
  if (!p) throw new Error(`no picture ${name}`);
  return p;
};
const half = (id: LookId, part: "a" | "b"): Picture => {
  const { width, height, rgba } = decodeBlp(readFileSync(join(FOLDER, `look-${id}-${part}.blp`)));
  return { name: `${id}-${part}`, width, height, kind: "art", pixels: () => rgba };
};

/** A bar the way Looks.lua lays it. start: where in the loop it begins, 0 to 1. */
function bar(
  s: Sheet,
  id: LookId,
  parts: readonly Picture[],
  [left, top, long, thick]: readonly [number, number, number, number],
  standing = false,
  start = 0,
) {
  const tint = [16, 8, 0].map((shift) => (TRIMS[id] >> shift) & 255);
  const trim = picture("trim");
  const EDGE = 3;
  const dense = Math.min(2, 64 / thick);
  for (let a = 0; a < long; a++)
    for (let b = 0; b < thick; b++) {
      const [x, y] = standing ? [left + b, top + a] : [left + a, top + b];
      const u = (start * 4096 + (a + 0.5) * dense) % 4096;
      const c = sample(
        parts[u < 2048 ? 0 : 1] as Picture,
        u % 2048,
        32 + (b + 0.5 - thick / 2) * dense,
      );
      s.blend(x, y, c, id === "glass" ? 0.88 : 1);
      const frame = (from: number, lit: boolean) => {
        if (from >= EDGE) return;
        const t = sample(trim, 4, ((from + 0.5) / EDGE) * 8);
        const color = tint.map((v, i) => (v * (lit ? 1 : 0.62) * (t[i] ?? 0)) / 255);
        s.blend(x, y, color, (t[3] ?? 0) / 255);
      };
      frame(Math.min(a, long - 1 - a), a < EDGE);
      frame(Math.min(b, thick - 1 - b), b < EDGE);
    }
}

const WHITE: Rgb = [255, 255, 255];
const GOLD: Rgb = [255, 209, 0];
const AROUND = [
  [-1, 0],
  [1, 0],
  [0, -1],
  [0, 1],
  [2, 2],
] as const;
/** Words with an outline and a shadow, as on every look but DaylightUI's. */
function words(s: Sheet, text: string, x: number, base: number, size: number, color = WHITE) {
  for (const [dx, dy] of AROUND) write(s, text, x + dx, base + dy, size, [0, 0, 0]);
  return Math.round(write(s, text, x, base, size, color));
}

export function looks(): void {
  const ids = Object.keys(TRIMS) as LookId[];
  const ROW = 66;
  const under = ids.length * ROW + 10;
  const s = new Sheet(1920, under + 330, [58, 74, 60]);
  // Something behind the glass.
  for (let y = 0; y < s.height; y++)
    for (let x = 0; x < s.width; x++)
      s.blend(x, y, [120, 104, 70], 0.4 + 0.4 * Math.sin(x / 37 + Math.sin(y / 23) * 2));
  ids.forEach((id, i) => {
    const parts = [half(id, "a"), half(id, "b")];
    const top = 6 + i * ROW;
    bar(s, id, parts, [0, top, 1920, 32]);
    bar(s, id, parts, [0, top + 36, 1920, 22], false, 0.62);
    let x = 14;
    for (const [name, color, text] of [
      ["bag", false, "42 / 96"],
      ["strength", true, "120"],
      ["signal", true, "38"],
      ["pin", false, "Elwynn Forest"],
    ] as const) {
      lay(s, icon(name, 32, color), x, top + 8, 16, 16);
      x = words(s, text, x + 20, top + 21, 14) + 18;
    }
    words(s, "Durability: 64%", 900, top + 21, 14, GOLD);
    words(s, id, 1840, top + 21, 14);
    words(s, "2g 14s 7c   21:47", 14, top + 52, 12);
    const left = 10 + i * 48;
    bar(s, id, parts, [left, under, 310, 32], true);
    lay(s, icon("clock", 32), left + 8, under + 14, 16, 16);
    words(s, "87%", left + 4, under + 50, 12);
  });
  const sky = picture("sky");
  lay(s, sky, 660, under + 10, 900, 18);
  lay(s, sky, 660, under + 40, 300, 12);
  lay(s, icon("moon", 32, true), 664, under + 11, 16, 16);
  lay(s, icon("sun", 32, true), 1102, under + 11, 16, 16);
  s.save("info-bar-looks.png");
}
