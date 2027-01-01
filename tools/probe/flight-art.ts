/**
 * The test pictures of the probe's tab "8 Flight" (docs/plan/flights.md), cut from the drafts in tools/flight-art.
 *
 *   bun tools/probe/flight-art.ts build   writes tools/probe/LustreProbe/Flight/
 *   bun tools/probe/flight-art.ts check   makes them again and compares them with the files there
 *
 *   everlook.blp, talrendis.blp, ratchet.blp   1024 x 512, as the pictures of the pack are planned
 *   seam.png      512 x 128, a mask for a whole picture: its left edge is soft over the overlap of two pictures
 *   gryphon.png   1024 x 256, 8 x 2 cells: nine of a wing beat in the order they are played, one for the glide, the
 *                 rest clear
 *
 * They only ask the game how it moves and masks them. None of them is a picture that will ship. Needs ImageMagick.
 */
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { encodeBlp } from "../../scripts/blp.ts";
import { packPng } from "../../scripts/png.ts";
import { mix, smoothstep } from "../../scripts/texture-kit.ts";

const SOURCE = resolve(import.meta.dir, "..", "flight-art", "originals");
const OUT = join(import.meta.dir, "LustreProbe", "Flight");

function magick(args: string[], bytes: number): Uint8Array {
  const run = Bun.spawnSync(["magick", ...args], { stdout: "pipe", stderr: "pipe" });
  if (run.exitCode !== 0) throw new Error(`magick ${args.join(" ")}: ${run.stderr}`);
  const out = new Uint8Array(run.stdout);
  if (out.length !== bytes)
    throw new Error(`magick gave ${out.length} bytes, ${bytes} were expected`);
  return out;
}

/** A place, 2 to 1. from: the first row of the original that is kept. */
function place(name: string, from: number): Uint8Array {
  const crop = ["-crop", `2720x1360+0+${from}`, "+repage", "-resize", "1024x512!"];
  const file = join(SOURCE, `${name}.webp`);
  const rgba = magick([file, ...crop, "-alpha", "off", "-depth", "8", "rgba:-"], 1024 * 512 * 4);
  return encodeBlp(1024, 512, rgba);
}

const hash = (x: number, y: number): number => {
  const n = Math.sin(x * 127.1 + y * 311.7) * 43758.5453;
  return n - Math.floor(n);
};
function noise(x: number, y: number): number {
  const [ix, iy] = [Math.floor(x), Math.floor(y)];
  const [fx, fy] = [smoothstep(0, 1, x - ix), smoothstep(0, 1, y - iy)];
  const row = (j: number) => mix(hash(ix, iy + j), hash(ix + 1, iy + j), fx);
  return mix(row(0), row(1), fy);
}
const billow = (x: number, y: number): number =>
  (noise(x, y) * 4 + noise(x * 2 + 17, y * 2) * 2 + noise(x * 4 + 34, y * 4)) / 7;

/** The mask is 2 larger than the picture of 490 on all sides. The overlap is its first 80. */
function seam(): Uint8Array {
  const [w, h] = [512, 128];
  const rgba = new Uint8Array(w * h * 4).fill(255);
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) {
      const u = (((x + 0.5) / w) * 494 - 2) / 80;
      const rough = (billow(u * 3, ((y + 0.5) / h) * 7 + 20) - 0.5) * 2.2;
      const torn = u > 0 && u < 1 ? rough * 2 * u * (1 - u) : 0;
      rgba[(y * w + x) * 4 + 3] = Math.round(255 * smoothstep(0.12, 0.88, u + torn));
    }
  return packPng(w, h, rgba);
}

// The cells of the original from 0, cut and played as in scripts/flight-sheet.ts: nine of a beat, then the glide. The
// numbers are those of the original at half its size: a cell is 380, and it is 340 to the next one.
const PLAYED = [0, 1, 7, 3, 2, 5, 3, 7, 6, 1];
const [CELL, LEFT, TOP, ROW] = [380, -17, 23, 344];

function gryphon(): Uint8Array {
  const rgba = new Uint8Array(1024 * 256 * 4);
  PLAYED.forEach((cell, i) => {
    const [col, line] = [cell % 4, Math.floor(cell / 4)];
    const [x, y] = [LEFT + col * 340, TOP + line * ROW];
    // Only the cell's own ground is taken: the wings of its neighbors come close.
    const [from, to] = [col * 340 + 6, Math.min(x + CELL, col * 340 + 334)];
    const top = Math.max(y, line === 0 ? 0 : 400);
    const end = Math.min(y + CELL, line === 0 ? 400 : 765);
    const px = magick(
      [
        join(SOURCE, "gryphon.webp"),
        ...["-crop", `${(to - from) * 2}x${(end - top) * 2}+${from * 2}+${top * 2}`, "+repage"],
        ...["-background", "none", "-splice", `${(from - x) * 2}x${(top - y) * 2}`],
        ...["-extent", `${CELL * 2}x${CELL * 2}`, "-resize", "128x128!"],
        ...["-depth", "8", "rgba:-"],
      ],
      128 * 128 * 4,
    );
    const at = (Math.floor(i / 8) * 128 * 1024 + (i % 8) * 128) * 4;
    for (let j = 0; j < 128; j++) rgba.set(px.subarray(j * 512, (j + 1) * 512), at + j * 4096);
  });
  return packPng(1024, 256, rgba);
}

const FILES: Record<string, () => Uint8Array> = {
  "everlook.blp": () => place("everlook", 110),
  "talrendis.blp": () => place("talrendis", 150),
  "ratchet.blp": () => place("ratchet", 110),
  "seam.png": seam,
  "gryphon.png": gryphon,
};

const command = process.argv[2];
if (command !== "build" && command !== "check") {
  console.error("Say build or check.");
  process.exit(2);
}
let wrong = 0;
mkdirSync(OUT, { recursive: true });
for (const [name, make] of Object.entries(FILES)) {
  const [file, bytes] = [join(OUT, name), make()];
  if (command === "build") {
    writeFileSync(file, bytes);
    console.log(`${name}: ${bytes.length} bytes`);
  } else if (!existsSync(file) || !readFileSync(file).equals(Buffer.from(bytes))) {
    console.error(`${name} is not what this script makes`);
    wrong++;
  }
}
if (command === "check" && wrong === 0)
  console.log("The test pictures are as this script makes them.");
process.exit(wrong > 0 ? 1 : 0);
