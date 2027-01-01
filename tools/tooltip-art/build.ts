/**
 * Draws what the pictures on Lustre's tooltips need (docs/plan/lustre-tooltips.md).
 *
 *   bun tools/tooltip-art/build.ts build   writes addons/Lustre/Textures/tooltip/ and shipped.json, the hashes the
 *                                          tests compare
 *   bun tools/tooltip-art/build.ts check   draws it again and compares it with the shipped files
 *
 * edge.png is the mask, 256 x 128: clear in the left third, full at the right, and fading out toward the bottom.
 * Tooltips/Tooltips.lua lays it twice, over the picture and over the whole card. quest.png is the gold ! behind quests,
 * 256 x 256, with a soft glow. The nine class
 * pictures in originals/ are drafts: until the owner approves them, scripts/tooltip-sheet.ts alone reads them, and
 * Lustre's circles stand in for them.
 */
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { packPng } from "../../scripts/png.ts";

const HERE = import.meta.dir;
export const OUT = join(HERE, "../../addons/Lustre/Textures/tooltip");
export const SHIPPED = join(HERE, "shipped.json");
/** For the mask and the nine pictures together. */
export const BUDGET = 0.6 * 1024 * 1024;
export const WIDTH = 256;
export const HEIGHT = 128;

/** Shares of the width and the height: clear before FROM, full from TO on; full above LOW, clear at the bottom. */
const FROM = 1 / 3;
const TO = 0.8;
const LOW = 0.5;

const smooth = (t: number): number => {
  const x = Math.min(1, Math.max(0, t));
  return x * x * (3 - 2 * x);
};

/** How much of the picture shows at a spot, 0 to 1, both from the top left. */
export const cover = (x: number, y: number): number =>
  smooth((x - FROM) / (TO - FROM)) * (1 - smooth((y - LOW) / (1 - LOW)));

function edge(): Uint8Array {
  const px = new Uint8Array(WIDTH * HEIGHT * 4).fill(255);
  for (let y = 0; y < HEIGHT; y++) {
    for (let x = 0; x < WIDTH; x++) {
      const share = cover((x + 0.5) / WIDTH, y / (HEIGHT - 1));
      px[(y * WIDTH + x) * 4 + 3] = Math.round(share * 255);
    }
  }
  return packPng(WIDTH, HEIGHT, px);
}

/** The side of the gold !, in pixels. */
export const MARK = 256;

/** How far a spot is from the edge of the !, inside below 0. All in shares of the side, from the top left. */
function mark(x: number, y: number): number {
  const px = x - 0.5;
  // The bar: a cone with round ends, wide above.
  const [top, low, wide, thin] = [0.19, 0.6, 0.105, 0.052];
  const t = Math.min(1, Math.max(0, (y - top) / (low - top)));
  const bar = Math.hypot(px, y - (top + t * (low - top))) - (wide + (thin - wide) * t);
  const dot = Math.hypot(px, y - 0.815) - 0.083;
  return Math.min(bar, dot);
}

function quest(): Uint8Array {
  const px = new Uint8Array(MARK * MARK * 4);
  const SLOPE = 0.05; // how far the rounding goes in from the edge
  const RIM = 0.014;
  const height = (x: number, y: number) => {
    const t = Math.min(1, Math.max(0, -mark(x, y) / SLOPE));
    return Math.sqrt(1 - (1 - t) * (1 - t)) * SLOPE;
  };
  for (let y = 0; y < MARK; y++) {
    for (let x = 0; x < MARK; x++) {
      const [u, v] = [(x + 0.5) / MARK, (y + 0.5) / MARK];
      const d = mark(u, v);
      const e = 1 / MARK;
      const nx = (height(u - e, v) - height(u + e, v)) / (2 * e);
      const ny = (height(u, v - e) - height(u, v + e)) / (2 * e);
      const long = Math.hypot(nx, ny, 1);
      const light = Math.max(0, (-0.5 * nx - 0.65 * ny + 0.57) / long);
      const gleam = light ** 14 * 0.75;
      const gold = [0.62 + 0.5 * light, 0.36 + 0.52 * light, 0.05 + 0.2 * light];
      const inside = 1 - smooth(d / (1.5 * e) + 0.5);
      const rim = 1 - smooth((d - RIM) / (1.5 * e) + 0.5);
      const glow =
        0.5 *
        Math.exp(-Math.max(0, d) / 0.045) *
        (1 - smooth((Math.hypot(u - 0.5, v - 0.5) - 0.36) / 0.13));
      const alpha = rim + (1 - rim) * glow;
      const at = (y * MARK + x) * 4;
      for (let i = 0; i < 3; i++) {
        const body = Math.min(1, (gold[i] ?? 0) + gleam);
        const dark = [0.2, 0.1, 0.01][i] ?? 0;
        const around = [1, 0.72, 0.2][i] ?? 0;
        const solid = dark + (body - dark) * inside;
        px[at + i] = Math.round(255 * (around + (solid - around) * rim));
      }
      px[at + 3] = Math.round(255 * alpha);
    }
  }
  return packPng(MARK, MARK, px);
}

export const make = (): [string, Uint8Array][] => [
  ["edge.png", edge()],
  ["quest.png", quest()],
];

export const hash = (bytes: Uint8Array): string =>
  new Bun.CryptoHasher("sha256").update(bytes).digest("hex");

if (import.meta.main) {
  const task = process.argv[2];
  const made = make();
  if (task === "build") {
    mkdirSync(OUT, { recursive: true });
    for (const [name, bytes] of made) writeFileSync(join(OUT, name), bytes);
    const list = Object.fromEntries(made.map(([name, bytes]) => [name, hash(bytes)]));
    writeFileSync(SHIPPED, `${JSON.stringify(list, null, 2)}\n`);
    console.log(`tooltip-art: ${made.length} files written`);
  } else if (task === "check") {
    const wrong = made.filter(([name, bytes]) => {
      const path = join(OUT, name);
      return !existsSync(path) || hash(new Uint8Array(readFileSync(path))) !== hash(bytes);
    });
    for (const [name] of wrong) console.error(`tooltip-art: ${name} is not what build.ts draws`);
    if (wrong.length > 0) process.exit(1);
    console.log("tooltip-art: the shipped files are as drawn");
  } else {
    console.error("usage: bun tools/tooltip-art/build.ts build|check");
    process.exit(1);
  }
}
