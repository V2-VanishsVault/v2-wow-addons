/**
 * Draws what the pictures on Lustre's tooltips need (docs/plan/lustre-tooltips.md).
 *
 *   bun tools/tooltip-art/build.ts build   writes addons/Lustre/Textures/tooltip/ and shipped.json, the hashes the
 *                                          tests compare
 *   bun tools/tooltip-art/build.ts check   draws it again and compares it with the shipped files
 *
 * The one file so far is the mask, edge.png, 256 x 128: clear in the left third, full at the right, and fading out
 * toward the bottom. Tooltips/Tooltips.lua lays it twice, over the picture and over the whole card. The nine class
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

export const make = (): [string, Uint8Array][] => [["edge.png", edge()]];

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
    console.log(`tooltip-art: ${made.length} file written`);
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
