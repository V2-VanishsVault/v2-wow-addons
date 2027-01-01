/**
 * Cuts the Info Bar's realistic looks from AI-made pictures into long strips (ADR-0141).
 *
 * originals/ keeps the pictures at 2816 x 352, half of what the tool gave. Half the height of one makes a piece 1024
 * pixels long and 64 high. Four pieces, each blended into the next and the last into the first, make one loop of
 * 4096 x 64. It ships as two files of 2048 x 64, a and b, which Looks.lua lays one after the other.
 *
 *   bun tools/info-bar-art/build.ts build [look...]   writes addons/Lustre/Textures/infobar/look-<name>-a.blp, -b.blp
 *                                                     and shipped.json, the hashes the tests compare
 *   bun tools/info-bar-art/build.ts check             cuts them again and compares them with the shipped files
 *
 * Needs ImageMagick (`magick`), so it is not part of `bun run check`. The tests read the shipped files instead.
 */
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { decodeBlp, encodeBlp } from "../../scripts/blp.ts";

const HERE = import.meta.dir;
const SOURCE = join(HERE, "originals");
export const OUT = resolve(HERE, "..", "..", "addons", "Lustre", "Textures", "infobar");
export const SHIPPED = join(HERE, "shipped.json");
const PIECE = 1024;
const BLEND = 64;
const WIDE = PIECE + BLEND;
const HIGH = 64;

/** A piece: the picture, and where its half begins, from 0 (top half) to 1 (bottom half). */
type Piece = readonly [picture: string, from: number];
type Look = {
  pieces: readonly [Piece, Piece, Piece, Piece];
  gain?: number;
  color?: number;
  most?: number;
};

// The two pictures of a look are alike in their layout, so the halves that match lie half a loop apart.
const halves = (a: string, b: string): Look["pieces"] => [
  [a, 0],
  [a, 1],
  [b, 0],
  [b, 1],
];

/** gain = brightness, color = strength of the colors, most = how light the middle may get, behind the words. */
export const LOOKS: Record<string, Look> = {
  rock: { pieces: halves("rock", "rock3"), gain: 0.8 },
  metal: { pieces: halves("metal", "metal3") },
  wood: { pieces: halves("wood", "wood2") },
  glass: { pieces: halves("glass", "glass3"), gain: 1.25 },
  warrior: { pieces: halves("warrior2", "warrior4"), gain: 0.8, color: 1.2 },
  paladin: { pieces: halves("paladin", "paladin3"), gain: 1.3, color: 1.2 },
  priest: { pieces: halves("priest2", "priest4"), gain: 0.6, color: 0.95, most: 0.15 },
  shaman: { pieces: halves("shaman", "shaman3") },
  druid: { pieces: halves("druid", "druid2") },
  rogue: { pieces: halves("rogue2", "rogue4"), gain: 1.15 },
  mage: { pieces: halves("mage2", "mage3"), gain: 1.55 },
  warlock: { pieces: halves("warlock", "warlock3") },
  hunter: { pieces: halves("hunter", "hunter2"), gain: 0.75 },
};

async function magick(args: string[], input?: Uint8Array): Promise<Uint8Array> {
  const run = Bun.spawn(["magick", ...args], {
    stdin: input ?? "ignore",
    stdout: "pipe",
    stderr: "pipe",
  });
  const [out, err, code] = await Promise.all([
    new Response(run.stdout).bytes(),
    new Response(run.stderr).text(),
    run.exited,
  ]);
  if (code !== 0) throw new Error(`magick ${args.join(" ")}: ${err}`);
  return out;
}

/** Half of a picture as one piece, with a bit more to blend. */
async function piece([picture, from]: Piece): Promise<Uint8Array> {
  const file = [".webp", ".png"].map((e) => join(SOURCE, picture + e)).find(existsSync);
  if (!file) throw new Error(`No picture "${picture}" in ${SOURCE}`);
  // The picture's own rim is often darker: leave 4 pixels out.
  const tall = Math.round((2816 * HIGH) / WIDE);
  const top = Math.round(4 + from * (352 - 8 - tall));
  return magick([
    file,
    ...["-crop", `2816x${tall}+0+${top}`, "+repage", "-colorspace", "RGB", "-filter", "Lanczos"],
    ...["-resize", `${WIDE}x${HIGH}!`, "-colorspace", "sRGB", "-unsharp", "0x0.6+0.5+0.01"],
    ...["-depth", "8", "rgb:-"],
  ]);
}

const linear = (v: number): number => (v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4);
const encoded = (v: number): number =>
  v <= 0.0031308 ? v * 12.92 : 1.055 * v ** (1 / 2.4) - 0.055;

/** Light parts are pressed together under a ceiling, which is lower in the middle, behind the words. */
function tone(rgb: number[], y: number, look: Look): number[] {
  let c = rgb.map((v) => linear(v / 255) * (look.gain ?? 1));
  const light = 0.2126 * (c[0] ?? 0) + 0.7152 * (c[1] ?? 0) + 0.0722 * (c[2] ?? 0);
  const k = look.color ?? 1.1;
  c = c.map((v) => Math.max(0, light + (v - light) * k));
  const middle = 1 - Math.min(1, Math.abs((y + 0.5) / HIGH - 0.5) / 0.5) ** 3;
  const most = 0.42 + ((look.most ?? 0.2) - 0.42) * middle;
  const knee = most * 0.45;
  const pressed =
    light <= knee ? light : knee + (most - knee) * (1 - Math.exp(-(light - knee) / (most - knee)));
  const f = light > 0 ? pressed / light : 1;
  return c.map((v) => Math.round(encoded(Math.min(1, v * f)) * 255));
}

export async function loop(look: Look): Promise<Uint8Array> {
  const pieces = await Promise.all(look.pieces.map(piece));
  const width = PIECE * pieces.length;
  const out = new Uint8Array(width * HIGH * 3);
  const at = (p: Uint8Array, x: number, y: number) => {
    const i = (y * WIDE + x) * 3;
    return [p[i] ?? 0, p[i + 1] ?? 0, p[i + 2] ?? 0];
  };
  for (let n = 0; n < pieces.length; n++)
    for (let y = 0; y < HIGH; y++)
      for (let x = 0; x < PIECE; x++) {
        let rgb = at(pieces[n] as Uint8Array, x, y);
        if (x < BLEND) {
          const before = at(
            pieces[(n + pieces.length - 1) % pieces.length] as Uint8Array,
            PIECE + x,
            y,
          );
          const t = (x + 0.5) / BLEND;
          const s = t * t * (3 - 2 * t);
          rgb = rgb.map((v, i) => v * s + (before[i] ?? 0) * (1 - s));
        }
        out.set(tone(rgb, y, look), (y * width + n * PIECE + x) * 3);
      }
  return out;
}

/** The two halves of a loop, as the game's files. */
async function files(name: string): Promise<[string, Uint8Array][]> {
  const look = LOOKS[name];
  if (!look) throw new Error(`No look "${name}"`);
  const px = await loop(look);
  const wide = PIECE * 4;
  return (["a", "b"] as const).map((part, half) => {
    const rgba = new Uint8Array(PIECE * 2 * HIGH * 4).fill(255);
    for (let y = 0; y < HIGH; y++)
      for (let x = 0; x < PIECE * 2; x++) {
        const from = (y * wide + half * PIECE * 2 + x) * 3;
        rgba.set(px.subarray(from, from + 3), (y * PIECE * 2 + x) * 4);
      }
    return [`look-${name}-${part}.blp`, encodeBlp(PIECE * 2, HIGH, rgba)];
  });
}
export const hash = (bytes: Uint8Array): string =>
  new Bun.CryptoHasher("sha256").update(bytes).digest("hex");

/** The mean difference of two pictures' colors, 0 to 255. Another ImageMagick may round differently. */
function apart(a: Uint8Array, b: Uint8Array): number {
  const [p, q] = [decodeBlp(a).rgba, decodeBlp(b).rgba];
  if (p.length !== q.length) return 255;
  return p.reduce((sum, v, i) => sum + Math.abs(v - (q[i] ?? 0)), 0) / p.length;
}

if (import.meta.main) {
  const [task, ...only] = process.argv.slice(2);
  if (task !== "build" && task !== "check")
    throw new Error("Usage: bun tools/info-bar-art/build.ts build [look...] | check");
  const names = only.length ? only : Object.keys(LOOKS);
  const made = (await Promise.all(names.map(files))).flat();
  if (task === "build") {
    const list: Record<string, string> =
      only.length && existsSync(SHIPPED) ? JSON.parse(readFileSync(SHIPPED, "utf8")) : {};
    for (const [name, bytes] of made) {
      writeFileSync(join(OUT, name), bytes);
      list[name] = hash(bytes);
    }
    const sorted = Object.fromEntries(Object.entries(list).sort(([a], [b]) => (a < b ? -1 : 1)));
    writeFileSync(SHIPPED, `${JSON.stringify(sorted, null, 2)}\n`);
    console.log(`info-bar-art build: ${made.length} files`);
  } else {
    const wrong = made.filter(([name, bytes]) => {
      const file = join(OUT, name);
      return !existsSync(file) || apart(bytes, readFileSync(file)) > 0.5;
    });
    for (const [name] of wrong) console.error(`info-bar-art: ${name} is not what the sources give`);
    if (wrong.length) process.exit(1);
    console.log("info-bar-art check: OK");
  }
}
