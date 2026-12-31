#!/usr/bin/env bun
/**
 * Cuts Lustre's realistic bar textures: gray strips of 1024 x 64 from the AI-made pictures in
 * tools/info-bar-art/originals/ (2816 x 352; their texts are in prompts.json there). No picture was made for them.
 *
 *   bun tools/bar-texture-art/build.ts build [name...]   writes addons/Lustre/Textures/bars/<name>.png and pins their
 *                                                        hashes in scripts/pinned-textures.json. Then run
 *                                                        `bun run textures:build`: it writes the manifest
 *   bun tools/bar-texture-art/build.ts check             cuts them again and compares them with the shipped files
 *   bun tools/bar-texture-art/build.ts <folder>          writes them into a folder, to look at
 *
 * Needs ImageMagick (`magick`) with WebP, so it is not part of `bun run check`. The sheet that shows them on bars:
 * scripts/bar-art-sheet.ts.
 *
 * How a strip is made:
 *   1. Pieces are cut from the originals. DaylightUI stretches one picture over the whole bar, and most bars are about
 *      ten times as wide as high, so a piece is cut for that shape and stands squeezed in the file (ASPECT). Pieces
 *      meet along the line where they differ least, so no straight join shows.
 *   2. The colors become one gray, with a mix that hides what the bar's own color would spoil: red paint, blue
 *      lightning, green smoke.
 *   3. The light is evened out, so a bar is not dark at one end when it is nearly empty.
 *   4. The grays get the same middle (MEAN) and floor (FLOOR) as our drawn strips, so the bar's color and the words on
 *      it stay clear, and the light of a 3D look has room above.
 */
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { decodePng, encodePng, packPng } from "../../scripts/png.ts";

const SOURCE = resolve(import.meta.dir, "..", "info-bar-art", "originals");
const ROOT = resolve(import.meta.dir, "..", "..");
export const OUT = join(ROOT, "addons", "Lustre", "Textures", "bars");

export const WIDE = 1024;
export const HIGH = 64;
/** The shape of bar a strip looks right on: its width by its height. */
export const ASPECT = 10;
/** The middle gray and the darkest one, 0 to 1. */
export const MEAN = 0.7;
export const FLOOR = 0.42;
/** How many texels two pieces share. */
const SHARED = 72;

/** One cut: the picture, its top left corner and its height in the original's pixels, and its share of the strip. */
type Piece = { picture: string; x: number; y: number; high: number; share?: number };
type Mix = readonly [red: number, green: number, blue: number] | "least";
export type Strip = {
  pieces: readonly Piece[];
  /** How the colors become gray; "least" takes the darkest of the three, which drops colored smoke and light. */
  mix?: Mix;
  /** How far the grays spread around the middle: 0.1 is calm, 0.13 strong. */
  spread?: number;
  /** How much of the picture's own broad light and shade goes, 0 to 1. */
  even?: number;
  /** The width of what counts as broad, in texels. */
  broad?: number;
  /** Extra sharpness; below 0 it softens. */
  crisp?: number;
};

const LIGHT: Mix = [0.3, 0.59, 0.11];

export const STRIPS: Record<string, Strip> = {
  walnut: { pieces: [{ picture: "wood2", x: 200, y: 30, high: 240 }] },
  granite: { pieces: [{ picture: "rock", x: 700, y: 60, high: 130 }] },
  "cracked-stone": { pieces: [{ picture: "rock3", x: 60, y: 100, high: 170 }] },
  slate: { pieces: [{ picture: "shaman3", x: 860, y: 60, high: 180 }], mix: [1, 0, 0] },
  "veined-marble": { pieces: [{ picture: "paladin3", x: 200, y: 70, high: 200 }], spread: 0.13 },
  gunmetal: { pieces: [{ picture: "metal3", x: 60, y: 10, high: 180 }], spread: 0.11, even: 0.95 },
  "battered-steel": {
    pieces: [{ picture: "warrior4", x: 900, y: 60, high: 170 }],
    mix: [0.75, 0.15, 0.1],
    spread: 0.13,
  },
  leather: {
    pieces: [
      { picture: "rogue4", x: 1650, y: 20, high: 105, share: 0.5 },
      { picture: "rogue4", x: 1690, y: 215, high: 105, share: 0.5 },
    ],
  },
  scales: {
    pieces: [
      { picture: "warlock", x: 1190, y: 110, high: 95, share: 0.36 },
      { picture: "warlock", x: 1190, y: 240, high: 95, share: 0.36 },
      { picture: "warlock", x: 10, y: 120, high: 95, share: 0.28 },
    ],
    mix: "least",
  },
  crocodile: {
    pieces: [
      { picture: "warlock3", x: 880, y: 8, high: 118, share: 0.5 },
      { picture: "warlock3", x: 940, y: 8, high: 118, share: 0.5 },
    ],
    mix: "least",
  },
  "wolf-fur": {
    pieces: [
      { picture: "hunter", x: 760, y: 70, high: 85, share: 0.36 },
      { picture: "hunter2", x: 1420, y: 70, high: 85, share: 0.36 },
      { picture: "hunter", x: 700, y: 200, high: 85, share: 0.28 },
    ],
  },
  silk: {
    pieces: [{ picture: "priest4", x: 300, y: 30, high: 230 }],
    mix: [0, 0.2, 0.8],
    spread: 0.15,
  },
  chiffon: {
    pieces: [{ picture: "priest2", x: 300, y: 40, high: 230 }],
    mix: [0, 0.2, 0.8],
    spread: 0.15,
  },
  // Softened: its many tiny bubbles would only be noise on a small bar.
  "blown-glass": {
    pieces: [{ picture: "glass3", x: 700, y: 20, high: 170 }],
    crisp: -0.9,
    even: 0.65,
    spread: 0.13,
  },
};

type Gray = { width: number; data: Float64Array };

async function magick(args: string[]): Promise<Uint8Array> {
  const run = Bun.spawn(["magick", ...args], { stdout: "pipe", stderr: "pipe" });
  const [out, err, code] = await Promise.all([
    new Response(run.stdout).bytes(),
    new Response(run.stderr).text(),
    run.exited,
  ]);
  if (code !== 0) throw new Error(`magick ${args.join(" ")}: ${err}`);
  return out;
}

/** A piece, `width` texels wide, as grays from 0 to 1. */
async function cut(piece: Piece, width: number, mix: Mix): Promise<Gray> {
  const wide = Math.round((width / WIDE) * ASPECT * piece.high);
  if (piece.x + wide > 2816 || piece.y + piece.high > 352)
    throw new Error(`${piece.picture}: the cut ends outside the picture, at ${piece.x + wide}`);
  const rgb = await magick([
    join(SOURCE, `${piece.picture}.webp`),
    ...["-crop", `${wide}x${piece.high}+${piece.x}+${piece.y}`, "+repage"],
    ...["-filter", "Lanczos", "-resize", `${width}x${HIGH}!`, "-depth", "8", "rgb:-"],
  ]);
  const data = new Float64Array(width * HIGH);
  for (let i = 0; i < data.length; i++) {
    const c = [rgb[i * 3] ?? 0, rgb[i * 3 + 1] ?? 0, rgb[i * 3 + 2] ?? 0] as const;
    const v = mix === "least" ? Math.min(...c) : c[0] * mix[0] + c[1] * mix[1] + c[2] * mix[2];
    data[i] = v / 255;
  }
  return { width, data };
}

/** Lays b after a. They share SHARED texels, and meet where they differ least from row to row. */
function join2(a: Gray, b: Gray): Gray {
  const start = a.width - SHARED;
  const pa = (x: number, y: number) => a.data[y * a.width + start + x] as number;
  const pb = (x: number, y: number) => b.data[y * b.width + x] as number;
  const cost: number[][] = [];
  for (let y = 0; y < HIGH; y++)
    cost.push(
      Array.from({ length: SHARED }, (_, x) => {
        const own = (pa(x, y) - pb(x, y)) ** 2;
        const above = cost[y - 1];
        if (!above) return own;
        return own + Math.min(...[-1, 0, 1].map((d) => above[x + d] ?? Number.POSITIVE_INFINITY));
      }),
    );
  const line = new Array<number>(HIGH);
  const last = cost[HIGH - 1] as number[];
  let at = last.indexOf(Math.min(...last.slice(4, -4)));
  for (let y = HIGH - 1; y >= 0; y--) {
    const row = cost[y] as number[];
    if (y < HIGH - 1)
      at = [at, at - 1, at + 1].reduce((best, x) =>
        (row[x] ?? Number.POSITIVE_INFINITY) < (row[best] ?? Number.POSITIVE_INFINITY) ? x : best,
      );
    line[y] = at;
  }
  const width = a.width + b.width - SHARED;
  const data = new Float64Array(width * HIGH);
  for (let y = 0; y < HIGH; y++)
    for (let x = 0; x < width; x++) {
      const inShared = x - start;
      let v: number;
      if (inShared < 0) v = a.data[y * a.width + x] as number;
      else if (inShared >= SHARED) v = pb(inShared, y);
      else {
        const t = Math.max(0, Math.min(1, (inShared - (line[y] as number)) / 5 + 0.5));
        v = pa(inShared, y) * (1 - t) + pb(inShared, y) * t;
      }
      data[y * width + x] = v;
    }
  return { width, data };
}

/** A blur with a bell curve, `sx` texels wide and `sy` high. The rim is held. */
function blur(data: Float64Array, width: number, sx: number, sy: number): Float64Array {
  const pass = (from: Float64Array, s: number, across: boolean): Float64Array => {
    const reach = Math.ceil(s * 3);
    const bell = Array.from({ length: 2 * reach + 1 }, (_, i) =>
      Math.exp(-((i - reach) ** 2) / (2 * s * s)),
    );
    const total = bell.reduce((sum, v) => sum + v, 0);
    const out = new Float64Array(from.length);
    const long = across ? width : HIGH;
    for (let y = 0; y < HIGH; y++)
      for (let x = 0; x < width; x++) {
        let sum = 0;
        for (let k = -reach; k <= reach; k++) {
          const n = Math.max(0, Math.min(long - 1, (across ? x : y) + k));
          sum +=
            (from[across ? y * width + n : n * width + x] as number) * (bell[k + reach] as number);
        }
        out[y * width + x] = sum / total;
      }
    return out;
  };
  return pass(pass(data, sx, true), sy, false);
}

const meanOf = (data: ArrayLike<number>): number =>
  (Array.prototype.reduce.call(data, (sum, v) => (sum as number) + (v as number), 0) as number) /
  data.length;

/** Evens the light, sharpens, and brings the grays to their middle, spread, floor and ceiling. */
function finish(data: Float64Array, strip: Strip): Float64Array {
  // In logarithms: light and shade multiply, so taking them away is a difference, and dark pictures keep their relief.
  const log = data.map((v) => Math.log(v + 0.02));
  const broad = strip.broad ?? 60;
  const light = blur(log, WIDE, broad, broad / 2);
  const even = strip.even ?? 0.8;
  let v = log.map((one, i) => one - even * (light[i] as number));
  const soft = blur(v, WIDE, 1.4, 1);
  const crisp = strip.crisp ?? 0.4;
  v = v.map((one, i) => one + crisp * (one - (soft[i] as number)));
  const middle = meanOf(v);
  const wide = Math.sqrt(meanOf(v.map((one) => (one - middle) ** 2)));
  const spread = strip.spread ?? 0.14;
  const shaped = (shift: number) =>
    v.map((one) => {
      const d = ((one - middle) / wide) * spread;
      const room = d < 0 ? MEAN - FLOOR : 1 - MEAN;
      // Bends toward the floor and the ceiling instead of being cut off there.
      return MEAN + room * Math.tanh((d + shift) / room);
    });
  let shift = 0;
  for (let n = 0; n < 12; n++) shift += MEAN - meanOf(shaped(shift));
  return shaped(shift).map((one) => Math.max(FLOOR, Math.min(1, one)));
}

/** A strip's pixels, opaque gray. */
export async function draw(name: string): Promise<Uint8Array> {
  const strip = STRIPS[name];
  if (!strip) throw new Error(`No strip "${name}"`);
  const { pieces } = strip;
  const free = WIDE + SHARED * (pieces.length - 1);
  let left = free;
  const cuts = await Promise.all(
    pieces.map((piece, i) => {
      const width = i === pieces.length - 1 ? left : Math.round(free * (piece.share ?? 1));
      left -= width;
      return cut(piece, width, strip.mix ?? LIGHT);
    }),
  );
  const whole = cuts.slice(1).reduce(join2, cuts[0] as Gray);
  const rgba = new Uint8Array(WIDE * HIGH * 4).fill(255);
  // Even grays only: nobody sees the difference, and the file is an eighth smaller.
  finish(whole.data, strip).forEach((v, i) => {
    rgba.fill(Math.min(254, 2 * Math.round(v * 127.5)), i * 4, i * 4 + 3);
  });
  return rgba;
}

/** The mean difference of two pictures, 0 to 255. Another ImageMagick may round differently. */
const apart = (a: Uint8Array, b: Uint8Array): number =>
  a.length !== b.length ? 255 : meanOf(a.map((v, i) => Math.abs(v - (b[i] ?? 0))));

if (import.meta.main) {
  const [task, ...only] = process.argv.slice(2);
  if (!task)
    throw new Error("usage: bun tools/bar-texture-art/build.ts build [name...] | check | <folder>");
  const names = only.length ? only : Object.keys(STRIPS);
  if (task === "check") {
    let wrong = 0;
    for (const name of names) {
      const file = join(OUT, `${name}.png`);
      if (existsSync(file) && apart(await draw(name), decodePng(readFileSync(file)).rgba) <= 0.5)
        continue;
      console.error(`bar-texture-art: ${name}.png is not what the originals give`);
      wrong++;
    }
    if (wrong) process.exit(1);
    console.log("bar-texture-art check: OK");
  } else {
    const dir = task === "build" ? OUT : resolve(task);
    mkdirSync(dir, { recursive: true });
    const files: string[] = [];
    for (const name of names) {
      const rgba = await draw(name);
      const file = join(dir, `${name}.png`);
      writeFileSync(
        file,
        task === "build" ? packPng(WIDE, HIGH, rgba) : encodePng(WIDE, HIGH, rgba),
      );
      files.push(file);
    }
    if (task === "build") {
      const pin = Bun.spawnSync([
        "bun",
        join(ROOT, "scripts", "pinned-textures.ts"),
        "add",
        "bars",
        ...files,
      ]);
      if (pin.exitCode !== 0) throw new Error(pin.stderr.toString());
    }
    console.log(`bar-texture-art: ${files.length} strips in ${dir}`);
  }
}
