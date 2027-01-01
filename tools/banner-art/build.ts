/**
 * Cuts the photoreal parts of three banner styles from AI-made pictures (ADR-0219): the war banner, the golden wings
 * and the crystals.
 *
 *   bun tools/banner-art/build.ts build   writes addons/Lustre/Textures/banner-art/ and shipped.json, the hashes the
 *                                         tests compare
 *   bun tools/banner-art/build.ts check   makes them again and compares them with the shipped files
 *
 * The originals lie on pure blue. What is not blue is the thing itself; where the blue shines through (the edges, and
 * the glass of the crystals) the file is as clear as the original is blue.
 *
 *   cloth.png     1024 x 512, the cloth, gray: the game colors it. It is dark and calm where the words stand
 *   pole.png      1024 x 64, the pole it hangs from, in its own colors
 *   plaque.png    1024 x 256, black stone in a golden frame, in its own colors
 *   wing.png      512 x 512, the right wing. The left one is the same, turned over
 *   crystals.png  1024 x 512, the crystals round the slab, gray, clear in their middle
 *   slab.png      1024 x 512, the slab alone, at the same place
 *
 * Banners/Styles.lua lays them. Needs ImageMagick, so it is not part of `bun run check`; the tests read the shipped
 * files instead. `bun scripts/banner-textures.ts sheet` draws every banner.
 */
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { decodePng, packPng } from "../../scripts/png.ts";
import { clamp01, gauss, mix, smoothstep } from "../../scripts/texture-kit.ts";

const HERE = import.meta.dir;
export const OUT = resolve(HERE, "..", "..", "addons", "Lustre", "Textures", "banner-art");
export const SHIPPED = join(HERE, "shipped.json");
/** All files together stay below this. */
export const BUDGET = 1.75 * 1024 * 1024;

/** Four numbers a pixel, 0 to 1, colors already times alpha. */
type Cut = { w: number; h: number; px: Float32Array };
type Pixel = [number, number, number, number];

/** A picture without its blue. */
function load(name: string, w: number, h: number): Cut {
  const run = Bun.spawnSync([
    "magick",
    join(HERE, "originals", `${name}.webp`),
    "-depth",
    "8",
    "rgb:-",
  ]);
  if (run.exitCode !== 0) throw new Error(run.stderr.toString());
  const rgb = new Uint8Array(run.stdout);
  const px = new Float32Array(w * h * 4);
  for (let i = 0; i < w * h; i++) {
    const [r, g, b] = [0, 1, 2].map((k) => (rgb[i * 3 + k] ?? 0) / 255) as [number, number, number];
    const blue = smoothstep(0.05, 0.97, b - Math.max(r, g));
    const a = 1 - blue;
    px.set([Math.min(r, a), Math.min(g, a), Math.min(Math.max(r, g), b, a), a], i * 4);
  }
  return { w, h, px };
}

/** A part of it, x, y, w and h in its pixels, made as large as the file: the mean of all that falls into a pixel. */
function fit(from: Cut, [x, y, w, h]: readonly number[], W: number, H: number, pad = 0): Cut {
  const [left = 0, top = 0, wide = 1, tall = 1] = [x, y, w, h];
  const px = new Float32Array(W * H * 4);
  const [sx, sy] = [wide / (W - 2 * pad), tall / (H - 2 * pad)];
  for (let j = 0; j < H; j++)
    for (let i = 0; i < W; i++) {
      const [x0, y0] = [Math.floor(left + (i - pad) * sx), Math.floor(top + (j - pad) * sy)];
      const [x1, y1] = [
        Math.max(x0 + 1, Math.floor(x0 + sx)),
        Math.max(y0 + 1, Math.floor(y0 + sy)),
      ];
      const sum = [0, 0, 0, 0];
      let n = 0;
      for (let v = y0; v < y1; v++)
        for (let u = x0; u < x1; u++) {
          n++;
          if (u < left || v < top || u >= left + wide || v >= top + tall) continue;
          const at = (v * from.w + u) * 4;
          for (let k = 0; k < 4; k++) sum[k] = (sum[k] ?? 0) + (from.px[at + k] ?? 0);
        }
      px.set(
        sum.map((value) => value / n),
        (j * W + i) * 4,
      );
    }
  return { w: W, h: H, px };
}

/** Each pixel again: its color without alpha and its alpha, and where it is, 0 to 1. */
function each(p: Cut, f: (c: Pixel, u: number, v: number) => Pixel): Cut {
  const px = new Float32Array(p.px.length);
  for (let y = 0; y < p.h; y++)
    for (let x = 0; x < p.w; x++) {
      const at = (y * p.w + x) * 4;
      const a = p.px[at + 3] ?? 0;
      const c = a > 0 ? [0, 1, 2].map((k) => (p.px[at + k] ?? 0) / a) : [0, 0, 0];
      const [r, g, b, alpha] = f([...c, a] as Pixel, (x + 0.5) / p.w, (y + 0.5) / p.h);
      px.set([clamp01(r) * alpha, clamp01(g) * alpha, clamp01(b) * alpha, alpha], at);
    }
  return { ...p, px };
}

/** A soft dark round it, so that it stays in sight on snow. */
function shaded(p: Cut, strength: number, soft = 5, down = 3): Cut {
  const reach = Math.ceil(soft * 2.2);
  const weights = Array.from({ length: 2 * reach + 1 }, (_, i) => gauss(i - reach, soft));
  const all = weights.reduce((a, b) => a + b, 0);
  const blur = (from: Float32Array, dx: number, dy: number) => {
    const to = new Float32Array(from.length);
    for (let y = 0; y < p.h; y++)
      for (let x = 0; x < p.w; x++) {
        let sum = 0;
        for (let i = -reach; i <= reach; i++) {
          const [u, v] = [x + i * dx, y + i * dy];
          if (u >= 0 && v >= 0 && u < p.w && v < p.h)
            sum += (weights[i + reach] ?? 0) * (from[v * p.w + u] ?? 0);
        }
        to[y * p.w + x] = sum / all;
      }
    return to;
  };
  const alpha = new Float32Array(p.w * p.h);
  for (let i = 0; i < alpha.length; i++) alpha[i] = p.px[i * 4 + 3] ?? 0;
  const dark = blur(blur(alpha, 1, 0), 0, 1);
  const px = new Float32Array(p.px);
  for (let y = 0; y < p.h; y++)
    for (let x = 0; x < p.w; x++) {
      const at = y * p.w + x;
      const edge = smoothstep(0, 10, Math.min(x, y, p.w - 1 - x, p.h - 1 - y));
      const a = alpha[at] ?? 0;
      const under = y >= down ? (dark[at - down * p.w] ?? 0) : 0;
      px[at * 4 + 3] = a + (1 - a) * strength * under * edge;
    }
  return { ...p, px };
}

/** steps: how many shades a grainy picture keeps. The grain hides it, and the file is much smaller. */
function pack(p: Cut, steps: number): Uint8Array {
  const out = new Uint8Array(p.w * p.h * 4);
  const level = (v: number) => Math.round((255 * Math.round(steps * clamp01(v))) / steps);
  for (let i = 0; i < p.w * p.h; i++) {
    const a = level(p.px[i * 4 + 3] ?? 0);
    if (a === 0) continue;
    const real = p.px[i * 4 + 3] ?? 1;
    out.set(
      [0, 1, 2].map((k) => level((p.px[i * 4 + k] ?? 0) / real)),
      i * 4,
    );
    out[i * 4 + 3] = a;
  }
  return packPng(p.w, p.h, out);
}

const luma = ([r, g, b]: Pixel): number => 0.3 * r + 0.59 * g + 0.11 * b;
const gray = (v: number, a: number): Pixel => [v, v, v, a];

/** The box of the whole banner with its pole and tassels in the original, and the row below which there is only cloth. */
const BANNER = [128, 196, 2805, 956] as const;
const POLE = { top: 196, low: 268 } as const;
/** The dark shaft between the golden ends, and a piece of it with no loop. */
const SHAFT = { from: 300, to: 2765, clean: 430, long: 125 } as const;

function banner(): { cloth: Cut; pole: Cut } {
  const all = load("standard", 3061, 1312);
  const [cloth, pole] = [new Float32Array(all.px), new Float32Array(all.px)];
  const at = (x: number, y: number) => (y * all.w + x) * 4;
  // At the height of the pole a column of the picture is a loop of the cloth, or the pole.
  const light = Array.from({ length: all.w }, (_, x) => {
    if (x < SHAFT.from || x > SHAFT.to) return 0;
    let sum = 0;
    for (let y = POLE.top + 20; y < POLE.low - 10; y++) sum += all.px[at(x, y) + 1] ?? 0;
    return sum / (POLE.low - POLE.top - 30);
  });
  for (let x = 0; x < all.w; x++) {
    const loop = smoothstep(0.3, 0.5, light[x] ?? 0);
    // Behind the loops the pole goes on: a clean piece of it, there and back again.
    const turn = (x - SHAFT.from) % (2 * SHAFT.long);
    const clean = SHAFT.clean + Math.min(turn, 2 * SHAFT.long - 1 - turn);
    const from = x < SHAFT.from || x > SHAFT.to ? x : clean;
    for (let y = 0; y < all.h; y++)
      for (let k = 0; k < 4; k++) {
        cloth[at(x, y) + k] = (all.px[at(x, y) + k] ?? 0) * (y > POLE.low ? 1 : loop);
        pole[at(x, y) + k] = y > POLE.low ? 0 : (all.px[at(from, y) + k] ?? 0);
      }
  }
  const quiet = (u: number, v: number) =>
    (1 - smoothstep(0.24, 0.43, Math.abs(u - 0.5))) * (1 - smoothstep(0.66, 0.86, v));
  return {
    cloth: shaded(
      each(fit({ ...all, px: cloth }, BANNER, 1024, 512, 12), (c, u, v) => {
        // Folds deeper than in the original, then calm and dark behind the words.
        const fold = clamp01((luma(c) - 0.28) / 0.62) ** 1.7;
        return gray(mix(0.1 + 0.78 * fold, 0.1 + 0.3 * fold, quiet(u, v)), c[3]);
      }),
      0.5,
    ),
    pole: shaded(
      each(fit({ ...all, px: pole }, [128, 186, 2805, 120], 1024, 64, 6), ([r, g, b, a]) => [
        1.35 * r,
        1.35 * g,
        1.35 * b,
        a,
      ]),
      0.5,
      3,
      2,
    ),
  };
}

/** Where the slab is in the picture of the crystals. */
const SLAB = [655, 446, 1755, 452] as const;
const CRYSTAL = [100, 138, 2860, 1040] as const;

function crystal(): { crystals: Cut; slab: Cut } {
  const all = load("crystal", 3061, 1312);
  const [x0, y0, w, h] = SLAB;
  const part = (inside: boolean): Cut => {
    const px = new Float32Array(all.px);
    for (let y = 0; y < all.h; y++)
      for (let x = 0; x < all.w; x++) {
        const d = Math.min(x - x0, y - y0, x0 + w - x, y0 + h - y);
        const share = inside ? smoothstep(-2, 2, d) : 1 - smoothstep(6, 20, d);
        for (let k = 0; k < 4; k++)
          px[(y * all.w + x) * 4 + k] = (all.px[(y * all.w + x) * 4 + k] ?? 0) * share;
      }
    return { ...all, px };
  };
  return {
    crystals: shaded(
      // The glass keeps a little body, or snow would shine through it.
      each(fit(part(false), CRYSTAL, 1024, 512, 10), (c) =>
        gray(
          clamp01((luma(c) - 0.3) / 0.62) ** 1.5 * 0.84 + 0.16,
          mix(c[3], 1, c[3] > 0.25 ? 0.5 : 0),
        ),
      ),
      0.45,
    ),
    slab: each(fit(part(true), CRYSTAL, 1024, 512, 10), (c, _u, v) =>
      gray(0.07 + 0.34 * luma(c) + 0.05 * (0.5 - v), c[3]),
    ),
  };
}

export const make = (): [string, Uint8Array][] => {
  const [b, c] = [banner(), crystal()];
  const bright =
    (by: number) =>
    ([red, green, blue, a]: Pixel): Pixel => [by * red, by * green, by * blue, a];
  const plaque = fit(load("plaque", 3061, 1312), [205, 310, 2660, 690], 1024, 256, 8);
  const wing = fit(load("wing", 2496, 1664), [420, 195, 1735, 1285], 512, 512, 10);
  return [
    ["cloth.png", pack(b.cloth, 64)],
    ["pole.png", pack(b.pole, 64)],
    ["plaque.png", pack(shaded(each(plaque, bright(1.25)), 0.55), 52)],
    ["wing.png", pack(shaded(each(wing, bright(1.25)), 0.5), 44)],
    ["crystals.png", pack(c.crystals, 48)],
    ["slab.png", pack(c.slab, 64)],
  ];
};

/** Pixels count, not bytes: zlib versions differ. */
export function hash(file: Uint8Array): string {
  const { width, height, rgba } = decodePng(file);
  return new Bun.CryptoHasher("sha256").update(`${width}x${height}:`).update(rgba).digest("hex");
}

if (import.meta.main) {
  const command = process.argv[2];
  if (command !== "build" && command !== "check") {
    console.error("usage: bun tools/banner-art/build.ts build | check");
    process.exit(1);
  }
  const made = make();
  if (command === "build") {
    mkdirSync(OUT, { recursive: true });
    for (const [name, file] of made) writeFileSync(join(OUT, name), file);
    const pins = Object.fromEntries(made.map(([name, file]) => [name, hash(file)]));
    writeFileSync(SHIPPED, `${JSON.stringify(pins, null, 2)}\n`);
    console.log(
      `banner-art: ${made.length} files, ${made.reduce((n, [, f]) => n + f.length, 0)} bytes`,
    );
  } else {
    const stale = made.filter(([name, file]) => {
      const path = join(OUT, name);
      return !existsSync(path) || hash(new Uint8Array(readFileSync(path))) !== hash(file);
    });
    const extra = readdirSync(OUT).filter((name) => !made.some(([own]) => own === name));
    for (const name of [...stale.map(([own]) => own), ...extra])
      console.error(`banner-art: ${name} is stale`);
    if (stale.length + extra.length > 0) process.exit(1);
    console.log("banner-art check: OK");
  }
}
