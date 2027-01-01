/**
 * Makes the art of Lustre's flight window and of the pack Lustre Postcards (docs/plan/flights.md, ADR-0199) from AI-made
 * pictures and by drawing.
 *
 *   bun tools/flight-art/build.ts build   writes addons/Lustre/Textures/flight/ and shipped.json, and
 *                                         addons/LustrePostcards/Textures/ and shipped-pack.json: the hashes the tests
 *                                         compare. It says the dark color of each picture, for Places.lua
 *   bun tools/flight-art/build.ts check   makes them again and compares them with the shipped files
 *
 * The pack: <place>.blp, 1024 x 512, one for each place of originals/. Its sides fade to a haze all of them share.
 *
 * The files in Lustre:
 *   land-<forest, mountains, desert>.blp   1024 x 512, for every point without a picture: a landscape of Day and Night
 *                                  before its day sky, larger, and with pale haze at both sides
 *   <gryphon, windrider>.png       1024 x 256, 8 x 2 cells of 128: nine of a wing beat in the order they are played,
 *                                  then the glide, and the last cell in white for the stamp of the postcard
 *   seam.png                       512 x 128, the mask of a picture: its left edge torn like a cloud
 *   mist.png, cloud.png            256 x 128, 512 x 128
 *   pool.png, foot.png             128 x 64, 16 x 64: the shades behind the words, white to be colored
 *   shadow.png, spot.png, dot.png  32 x 32, 64 x 64, 32 x 32: round the window, behind the creature, on the line
 *
 * Needs ImageMagick (`magick`), so it is not part of `bun run check`. The tests read the shipped files instead.
 */
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { decodeBlp, encodeBlp } from "../../scripts/blp.ts";
import { decodePng, packPng } from "../../scripts/png.ts";
import { clamp01, mix, smoothstep, TAU } from "../../scripts/texture-kit.ts";

const HERE = import.meta.dir;
const SOURCE = join(HERE, "originals");
const SCENES = resolve(HERE, "..", "day-arc-art", "originals");
const BANNERS = resolve(HERE, "..", "..", "addons", "Lustre", "Textures", "banners");
export const OUT = resolve(HERE, "..", "..", "addons", "Lustre", "Textures", "flight");
export const SHIPPED = join(HERE, "shipped.json");

export const PACK_OUT = resolve(HERE, "..", "..", "addons", "LustrePostcards", "Textures");
export const PACK_SHIPPED = join(HERE, "shipped-pack.json");

export const LANDS = ["forest", "mountains", "desert"] as const;
/** The plan gives Lustre itself 1.2 MiB, and the pack 15.5. */
export const BUDGET = 1.2 * 1024 * 1024;
export const PACK_BUDGET = 15.5 * 1024 * 1024;

const [W, H] = [1024, 512];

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

function draw(
  w: number,
  h: number,
  strength: (u: number, v: number) => number,
  color = 255,
): Uint8Array {
  const rgba = new Uint8Array(w * h * 4);
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) {
      const a = Math.round(255 * clamp01(strength((x + 0.5) / w, (y + 0.5) / h)));
      rgba.set([color, color, color, a], (y * w + x) * 4);
    }
  return packPng(w, h, rgba);
}

// ---------------------------------------------------------------------------------------------------------------
// Pictures
// ---------------------------------------------------------------------------------------------------------------

/** Every place that has an original: all of them but the two creatures. */
export const PLACES: readonly string[] = readdirSync(SOURCE)
  .filter((name) => name.endsWith(".webp"))
  .map((name) => name.slice(0, -5))
  .filter((name) => name !== "gryphon" && name !== "windrider")
  .sort();
/** Always dark there, as in Places.lua: a pale haze would shine like a lamp beside them. */
export const NIGHT: readonly string[] = ["undercity", "darkshire"];
/** Too dark to read in a small window: how much their shadows are lifted. */
const LIFT: Record<string, number> = {
  undercity: 1.5,
  bloodvenom: 1.1,
  brackenwall: 0.9,
  "morgans-vigil": 1.3,
};

const HAZE = [214, 218, 220] as const;
const NIGHT_HAZE = [92, 104, 120] as const;
/** The haze at both sides: how wide as a part of the picture, and how thick at the very edge. */
const SIDE = { wide: 0.15, thick: 0.8 };
/** The first row of the original's 1530 that is kept. Where the best part stands is said by row in Places.lua. */
const FROM = 85;

async function picture(name: string): Promise<Uint8Array> {
  const rgba = await magick([
    ...[join(SOURCE, `${name}.webp`), "-crop", `2720x1360+0+${FROM}`, "+repage"],
    ...["-filter", "Lanczos", "-resize", `${W}x${H}!`, "-alpha", "off"],
    ...["-alpha", "on", "-depth", "8", "rgba:-"],
  ]);
  const lift = LIFT[name] ?? 0;
  const haze = NIGHT.includes(name) ? NIGHT_HAZE : HAZE;
  for (let y = 0; y < H; y++)
    for (let x = 0; x < W; x++) {
      const i = (y * W + x) * 4;
      const [r, g, b] = [rgba[i] ?? 0, rgba[i + 1] ?? 0, rgba[i + 2] ?? 0];
      // The shadows rise and the lights stay. All three colors by the same part, so nothing turns gray.
      const light = (0.3 * r + 0.55 * g + 0.15 * b) / 255;
      const up = 1 + lift * (1 - light) ** 3;
      const side = SIDE.thick * (1 - smoothstep(0, SIDE.wide, (Math.min(x, W - 1 - x) + 0.5) / W));
      for (let k = 0; k < 3; k++)
        rgba[i + k] = Math.round(mix(Math.min(255, (rgba[i + k] ?? 0) * up), haze[k] ?? 0, side));
    }
  return encodeBlp(W, H, rgba);
}

/** How much of the landscape's original shows: its lowest rows, made larger so that they fill two thirds. */
const LAND = { wide: 960, tall: 324 };
async function land(name: string): Promise<Uint8Array> {
  const high = Math.round((W / LAND.wide) * LAND.tall);
  const sky = await magick([
    ...[join(SCENES, "day.webp"), "-crop", "1344x672+0+84", "+repage"],
    ...["-filter", "Lanczos", "-resize", `${W}x${H}!`, "-depth", "8", "rgb:-"],
  ]);
  const rgb = await magick([
    ...[join(SCENES, `${name}.webp`), "-crop"],
    ...[`${LAND.wide}x${LAND.tall}+${(1344 - LAND.wide) / 2}+${756 - LAND.tall}`, "+repage"],
    ...["-filter", "Lanczos", "-resize", `${W}x${high}!`, "-depth", "8", "rgb:-"],
  ]);
  const out = new Uint8Array(W * H * 4).fill(255);
  for (let y = 0; y < H; y++)
    for (let x = 0; x < W; x++) {
      const i = y * W + x;
      const px = [0, 1, 2].map((k) => sky[i * 3 + k] ?? 0);
      const row = y - (H - high);
      // Pale air over the horizon, and at both sides, so that two pictures melt into each other.
      const air = 0.55 * smoothstep(40, 210, y);
      for (let k = 0; k < 3; k++) px[k] = mix(px[k] ?? 0, HAZE[k] ?? 0, air);
      if (row >= 0) {
        const at = (row * W + x) * 3;
        const [r, g, b] = [rgb[at] ?? 0, rgb[at + 1] ?? 0, rgb[at + 2] ?? 0];
        const magenta = Math.min(r, b) - g; // as in tools/day-arc-art/build.ts
        const a = 1 - smoothstep(24, 150, magenta);
        const spill = Math.max(0, magenta);
        const far = 0.3 * (1 - smoothstep(0, 170, row)); // what is far away is paler
        [r - spill, g, b - spill].forEach((v, k) => {
          px[k] = mix(px[k] ?? 0, mix(v, HAZE[k] ?? 0, far), a);
        });
      }
      const side = 0.6 * (1 - smoothstep(0, 0.15, Math.min(x, W - 1 - x) / W));
      out.set(
        px.map((v, k) => Math.round(mix(v, HAZE[k] ?? 0, side))),
        i * 4,
      );
    }
  return encodeBlp(W, H, out);
}

/** A picture's own dark, for the shades on it: the mean of its darkest third, made as dark as a shade has to be. */
export function darkOf(rgba: Uint8Array): [number, number, number] {
  const found: [number, number][] = [];
  const light = (i: number) =>
    0.3 * (rgba[i] ?? 0) + 0.55 * (rgba[i + 1] ?? 0) + 0.15 * (rgba[i + 2] ?? 0);
  for (let i = 0; i < rgba.length; i += 4 * 97) found.push([light(i), i]);
  found.sort((a, b) => a[0] - b[0]);
  const third = found.slice(0, Math.floor(found.length / 3));
  const mean = (k: number) => third.reduce((sum, [, i]) => sum + (rgba[i + k] ?? 0), 0);
  const c = [mean(0), mean(1), mean(2)] as const;
  const scale = 20 / (0.3 * c[0] + 0.55 * c[1] + 0.15 * c[2]) / 255;
  const round = (v: number) => Math.round(v * scale * 1000) / 1000;
  return [round(c[0]), round(c[1]), round(c[2])];
}

// ---------------------------------------------------------------------------------------------------------------
// The creatures
// ---------------------------------------------------------------------------------------------------------------

/** Where the square of the first cell lies in the original at half its size, from row to row, and the glide. */
const FLYERS = {
  gryphon: { x: -17, y: 23, row: 344, glide: 1 },
  windrider: { x: -22, y: 7, row: 378, glide: 7 },
} as const;
type Flyer = keyof typeof FLYERS;
const SQUARE = 380;
/** The cells of the originals, from 0, in the order that makes a wing go down and come up again. */
export const BEAT = [0, 1, 7, 3, 2, 5, 3, 7, 6] as const;
export const CELL = 128;

async function cell(kind: Flyer, n: number): Promise<Uint8Array> {
  const { x, y, row } = FLYERS[kind];
  const [col, line] = [n % 4, Math.floor(n / 4)];
  const [left, top] = [x + col * 340, y + line * row];
  // Only the cell's own ground is taken: the wings of the row above and below come close.
  const [x0, x1] = [Math.max(0, left, col * 340 + 6), Math.min(left + SQUARE, col * 340 + 334)];
  const y0 = Math.max(top, line === 0 ? 0 : 400);
  const y1 = Math.min(top + SQUARE, line === 0 ? 400 : 765);
  return magick([
    ...[join(SOURCE, `${kind}.webp`), "-crop"],
    ...[`${(x1 - x0) * 2}x${(y1 - y0) * 2}+${x0 * 2}+${y0 * 2}`, "+repage", "-background", "none"],
    ...[
      "-splice",
      `${(x0 - left) * 2}x${(y0 - top) * 2}`,
      "-extent",
      `${SQUARE * 2}x${SQUARE * 2}`,
    ],
    ...["-resize", `${CELL}x${CELL}!`, "-depth", "8", "rgba:-"],
  ]);
}

/** A soft dark shadow of about two units round the creature, as large as it is in the Standard window. */
function shadowed(px: Uint8Array): Uint8Array {
  const out = new Uint8Array(px.length);
  const alpha = (x: number, y: number) =>
    x < 0 || y < 0 || x >= CELL || y >= CELL ? 0 : (px[(y * CELL + x) * 4 + 3] ?? 0) / 255;
  const unit = CELL / 50;
  for (let y = 0; y < CELL; y++)
    for (let x = 0; x < CELL; x++) {
      let clear = 1;
      for (const far of [1, 2])
        for (let i = 0; i < 8; i++) {
          const turn = ((i + far / 2) / 8) * TAU;
          const at = [Math.cos(turn) * far * unit, Math.sin(turn) * far * unit].map(Math.round);
          clear *= 1 - (0.13 / far) * alpha(x + (at[0] ?? 0), y + (at[1] ?? 0));
        }
      const i = (y * CELL + x) * 4;
      // Nothing may touch the edge of its cell, or the next cell would shine in.
      const rim = smoothstep(0, 4, Math.min(x, y, CELL - 1 - x, CELL - 1 - y));
      const a = alpha(x, y) * rim;
      const all = a + (1 - a) * (1 - clear) * rim;
      if (all <= 0) continue;
      for (let k = 0; k < 3; k++) out[i + k] = Math.round(((px[i + k] ?? 0) * a) / all);
      out[i + 3] = Math.round(all * 255);
    }
  return out;
}

async function creature(kind: Flyer): Promise<Uint8Array> {
  const sheet = new Uint8Array(8 * CELL * 2 * CELL * 4);
  const put = (n: number, px: Uint8Array) => {
    const [left, top] = [(n % 8) * CELL, Math.floor(n / 8) * CELL];
    for (let y = 0; y < CELL; y++)
      sheet.set(px.subarray(y * CELL * 4, (y + 1) * CELL * 4), ((top + y) * 8 * CELL + left) * 4);
  };
  const cells = await Promise.all([...BEAT, FLYERS[kind].glide].map((n) => cell(kind, n)));
  for (const [i, px] of cells.entries()) put(i, shadowed(px));
  const stamp = (cells.at(-1) as Uint8Array).slice();
  for (let i = 0; i < stamp.length; i += 4) stamp.fill(stamp[i + 3] ? 255 : 0, i, i + 3);
  put(15, stamp);
  return packPng(8 * CELL, 2 * CELL, sheet);
}

// ---------------------------------------------------------------------------------------------------------------
// What is drawn. The numbers are those of scripts/flight-sheet.ts
// ---------------------------------------------------------------------------------------------------------------

const scatter = (x: number, y: number): number => {
  const n = Math.sin(x * 127.1 + y * 311.7) * 43758.5453;
  return n - Math.floor(n);
};
function noise(x: number, y: number): number {
  const [ix, iy] = [Math.floor(x), Math.floor(y)];
  const [fx, fy] = [smoothstep(0, 1, x - ix), smoothstep(0, 1, y - iy)];
  const upper = mix(scatter(ix, iy), scatter(ix + 1, iy), fx);
  return mix(upper, mix(scatter(ix, iy + 1), scatter(ix + 1, iy + 1), fx), fy);
}
/** Clouds of five sizes, 0 to 1. */
function billow(x: number, y: number): number {
  let [sum, all] = [0, 0];
  for (let i = 0; i < 5; i++) {
    const size = 2 ** i;
    sum += noise((x + 17 * i) * size, (y - 9 * i) * size) / size;
    all += 1 / size;
  }
  return sum / all;
}

/** How wide the torn edge is, as a part of a picture. Less than the overlap in every size of the window. */
export const SEAM = 0.16;
function seam(u: number, v: number): number {
  const along = clamp01((u - 0.008) / (SEAM - 0.008));
  const rough = (billow(along * 3, v * 7 + 20) - 0.5) * 2.2;
  return smoothstep(0.12, 0.88, along + rough * 2 * along * (1 - along));
}
function cloud(u: number, v: number): number {
  const edge = 1 - Math.min(1, Math.hypot((u - 0.5) / 0.5, (v - 0.5) / 0.5)) ** 1.6;
  return smoothstep(0.3, 0.85, billow(u * 7 + 3, v * 4) * edge + edge * 0.25);
}
function mist(u: number, v: number): number {
  const side = 1 - Math.abs(2 * u - 1);
  const rough = (billow(u * 3 + 40, v * 4) - 0.5) * 0.7;
  return smoothstep(0, 0.75, side + rough * side * 1.6);
}

/** The shade of a corner: full to POOL of its width and height, then soft. Window.lua has the same two numbers. */
export const POOL = { wide: 0.75, high: 0.5 };
/** The shade of the foot: soft over this part of its height, then full. */
export const FOOT = 0.64;
/** The window's shadow in a file of 32: the part outside the window, in texels. */
const FAR = 10;

const DRAWN: [string, Uint8Array][] = [
  ["seam.png", draw(512, 128, seam)],
  ["cloud.png", draw(512, 128, cloud)],
  ["mist.png", draw(256, 128, mist)],
  [
    "pool.png",
    draw(128, 64, (u, v) => {
      const x = Math.max(0, u - POOL.wide) / (1 - POOL.wide);
      const y = Math.max(0, v - POOL.high) / (1 - POOL.high);
      return 1 - smoothstep(0, 1, Math.hypot(x, y) * 1.02); // clear before its edge
    }),
  ],
  ["foot.png", draw(16, 64, (_, v) => smoothstep(0, FOOT, v))],
  [
    "shadow.png",
    draw(
      32,
      32,
      (u, v) => {
        const out = (t: number) => Math.max(FAR - t * 32, 0, t * 32 - (32 - FAR));
        const d = Math.hypot(out(u), out(v));
        return d <= 0 ? 0 : 0.5 * (1 - clamp01(d / FAR)) ** 2;
      },
      0,
    ),
  ],
  [
    "spot.png",
    draw(64, 64, (u, v) => 1 - smoothstep(0.35, 0.97, Math.hypot(2 * u - 1, 2 * v - 1)), 0),
  ],
  ["dot.png", draw(32, 32, (u, v) => clamp01(15.5 - 32 * Math.hypot(u - 0.5, v - 0.5)))],
];

// ---------------------------------------------------------------------------------------------------------------
// The postcard (Flights/Card.lua). Its paper and its ring come from the art of our banners
// ---------------------------------------------------------------------------------------------------------------

/** The card in units. Card.lua has the same two numbers. */
export const CARD = { w: 384, h: 262 };
/** The parchment of the scroll banner without its burnt ends, with a slightly worn edge of its own. */
function paper(): Uint8Array {
  const from = decodePng(new Uint8Array(readFileSync(join(BANNERS, "paper.png"))));
  const cut = { x: 41, y: 38, w: 430, h: 176 };
  const [w, h] = [512, 256];
  const rgba = new Uint8Array(w * h * 4);
  const at = (x: number, y: number, k: number) => from.rgba[(y * from.width + x) * 4 + k] ?? 0;
  const between = (u: number, v: number, k: number) => {
    const [x, y] = [cut.x + u * (cut.w - 1), cut.y + v * (cut.h - 1)];
    const [x0, y0] = [Math.floor(x), Math.floor(y)];
    const row = (n: number) => mix(at(x0, n, k), at(x0 + 1, n, k), x - x0);
    return mix(row(y0), row(y0 + 1), y - y0);
  };
  for (let j = 0; j < h; j++)
    for (let i = 0; i < w; i++) {
      const [u, v] = [(i + 0.5) / w, (j + 0.5) / h];
      const [x, y] = [u * CARD.w, v * CARD.h];
      const edge = Math.min(x, CARD.w - x, y, CARD.h - y);
      const far = edge - 2.6 * billow(x / 5, y / 5);
      const worn = 1 - 0.34 * Math.exp(-Math.max(0, far) / 3.5);
      const light = (k: number, less: number) =>
        Math.min(255, 2 * Math.round(((between(u, v, k) * 1.06 + 8) * worn ** less) / 2));
      const a = Math.round(255 * smoothstep(-0.4, 0.8, far) * smoothstep(0, 0.6, edge));
      rgba.set([light(0, 1), light(1, 1.25), light(2, 1.7), a], (j * w + i) * 4);
    }
  return packPng(w, h, rgba);
}

/** The ring of the rune banner pressed thinner, so that the picture in it has more room. In units of 286. */
export const RING = { across: 286, inner: 110, was: 101 };
function ring(): Uint8Array {
  const from = decodePng(new Uint8Array(readFileSync(join(BANNERS, "circle.png"))));
  const [inner, was] = [RING.inner / RING.across, RING.was / RING.across];
  const alpha = (x: number, y: number) => {
    const [px, py] = [(x + 0.5) * from.width - 0.5, (y + 0.5) * from.height - 0.5];
    const [x0, y0] = [Math.floor(px), Math.floor(py)];
    const a = (i: number, j: number) =>
      i < 0 || j < 0 || i >= from.width || j >= from.height
        ? 0
        : (from.rgba[(j * from.width + i) * 4 + 3] ?? 0);
    const row = (j: number) => mix(a(x0, j), a(x0 + 1, j), px - x0);
    return mix(row(y0), row(y0 + 1), py - y0) / 255;
  };
  return draw(512, 512, (u, v) => {
    const [x, y] = [u - 0.5, v - 0.5];
    const r = Math.hypot(x, y);
    if (r > 0.498 || r === 0) return 0;
    const part = (r - inner) / (0.5 - inner);
    const scale = (part < 0 ? r + was - inner : mix(was, 0.5, part)) / r;
    // In steps of 16: nobody sees them, and the file is a third smaller.
    return scale <= 0 ? 0 : Math.round(alpha(x * scale, y * scale) * 16) / 16;
  });
}

/** The stamp's paper with its bites and a small shadow, in a box of 50 x 58 round its 44 x 52. */
export const STAMP = { w: 44, h: 52, rim: 3 };
function stamp(): Uint8Array {
  const [w, h] = [128, 128];
  const { w: wide, h: high, rim } = STAMP;
  const hole = high / 10;
  const cover = (x: number, y: number, soft: number) => {
    const from = (at: number) => (at / hole - Math.floor(at / hole) - 0.5) * hole;
    const [side, end] = [Math.min(x, wide - x), Math.min(y, high - y)];
    const d = Math.min(Math.hypot(side, from(y)), Math.hypot(end, from(x)));
    return clamp01((d - hole * 0.27) / soft + 0.5) * clamp01(Math.min(side, end) / soft + 0.5);
  };
  const rgba = new Uint8Array(w * h * 4);
  for (let j = 0; j < h; j++)
    for (let i = 0; i < w; i++) {
      const x = ((i + 0.5) / w) * (wide + 2 * rim) - rim;
      const y = ((j + 0.5) / h) * (high + 2 * rim) - rim;
      const a = cover(x, y, 0.5);
      const shade = 0.35 * cover(x - 1, y - 1.5, 1.4) * (1 - a);
      const all = a + shade;
      if (all <= 0) continue;
      const color = [250, 244, 228].map((v) => Math.round((v * a) / all));
      rgba.set([...color, Math.round(all * 255)], (j * w + i) * 4);
    }
  return packPng(w, h, rgba);
}

/** How much of its file the round mask fills. Card.lua has the same number. */
export const ROUND = 0.97;
const POSTCARD: [string, Uint8Array][] = [
  ["card.png", paper()],
  ["ring.png", ring()],
  ["stamp.png", stamp()],
  // As wide as its file but for a clear rim: the mask of the round picture.
  [
    "round.png",
    draw(256, 256, (u, v) => clamp01(256 * (ROUND / 2 - Math.hypot(u - 0.5, v - 0.5)) + 0.5)),
  ],
  ["gem.png", draw(32, 32, (u, v) => clamp01(14.5 - 32 * (Math.abs(u - 0.5) + Math.abs(v - 0.5))))],
];

const one = async (name: string, made: Promise<Uint8Array>): Promise<[string, Uint8Array]> => [
  name,
  await made,
];

async function files(): Promise<[string, Uint8Array][]> {
  return [
    ...(await Promise.all([
      ...LANDS.map((name) => one(`land-${name}.blp`, land(name))),
      ...(Object.keys(FLYERS) as Flyer[]).map((kind) => one(`${kind}.png`, creature(kind))),
    ])),
    ...DRAWN,
    ...POSTCARD,
  ];
}

export const hash = (bytes: Uint8Array): string =>
  new Bun.CryptoHasher("sha256").update(bytes).digest("hex");

/** The mean difference of two pictures, 0 to 255. Another ImageMagick may round differently. */
function apart(name: string, a: Uint8Array, b: Uint8Array): number {
  const read = name.endsWith(".blp") ? decodeBlp : decodePng;
  const [p, q] = [read(a).rgba, read(b).rgba];
  if (p.length !== q.length) return 255;
  return p.reduce((sum, v, i) => sum + Math.abs(v - (q[i] ?? 0)), 0) / p.length;
}

if (import.meta.main) {
  const task = process.argv[2];
  if (task !== "build" && task !== "check")
    throw new Error("Usage: bun tools/flight-art/build.ts build | check");
  const pack: [string, Uint8Array][] = [];
  for (const name of PLACES) pack.push(await one(`${name}.blp`, picture(name)));
  let wrong = 0;
  for (const [what, made, out, shipped] of [
    ["Lustre", await files(), OUT, SHIPPED],
    ["Lustre Postcards", pack, PACK_OUT, PACK_SHIPPED],
  ] as const) {
    made.sort(([a], [b]) => (a < b ? -1 : 1));
    if (task === "build") {
      mkdirSync(out, { recursive: true });
      for (const [name, bytes] of made) writeFileSync(join(out, name), bytes);
      const list = Object.fromEntries(made.map(([name, bytes]) => [name, hash(bytes)]));
      writeFileSync(shipped, `${JSON.stringify(list, null, 2)}\n`);
      for (const [name, bytes] of made)
        if (name.endsWith(".blp"))
          console.log(`${name}: dark = { ${darkOf(decodeBlp(bytes).rgba).join(", ")} }`);
      const size = made.reduce((sum, [, bytes]) => sum + bytes.length, 0);
      console.log(`${what}: ${made.length} files, ${(size / 1024 / 1024).toFixed(2)} MiB`);
    } else
      for (const [name, bytes] of made) {
        const file = join(out, name);
        if (existsSync(file) && apart(name, bytes, readFileSync(file)) <= 0.5) continue;
        console.error(`flight-art: ${what}: ${name} is not what the sources give`);
        wrong++;
      }
  }
  if (wrong) process.exit(1);
  if (task === "check") console.log("flight-art check: OK");
}
