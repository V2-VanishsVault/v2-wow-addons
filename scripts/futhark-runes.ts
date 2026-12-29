/**
 * Futhark Runes, one of Lustre's bar textures, drawn soft: 16 runes worn into the bar. The owner found
 * an earlier drawing, with the same runes cut bright into it, too much in the face.
 *
 * A rune is only a little lighter than its ground. Its edges fade over about two texels, a faint glow lies
 * round it, and patches of it are worn thinner. The strip is 512 x 64, so slanted strokes have no steps, and
 * its two ends meet.
 */
import { type BarPicture, type Grays, hash01, toPixels } from "./bar-textures.ts";
import { clamp01, gauss, mix, mod, once, sdSegment, smoothstep } from "./texture-kit.ts";

const W = 512;
const H = 64;

type Point = readonly [number, number];
type Stroke = readonly Point[];

/**
 * The first 16 runes of the Elder Futhark, the oldest runic alphabet, in their usual order: strokes as
 * "x,y x,y ...", two strokes parted by "/". A rune is 1 high, top down, and up to 0.7 wide.
 */
const RUNES = [
  "0,0 0,1 / 0,.38 .6,.06 / 0,.66 .6,.34", // f
  "0,1 0,0 .6,.3 .6,1", // u
  "0,0 0,1 / 0,.25 .5,.5 0,.75", // th
  "0,0 0,1 / 0,.05 .5,.32 / 0,.35 .5,.62", // a
  "0,1 0,0 .5,.25 0,.5 .55,1", // r
  ".5,.2 0,.5 .5,.8", // k
  "0,0 .7,1 / .7,0 0,1", // g
  "0,1 0,0 .5,.25 0,.5", // w
  "0,0 0,1 / .6,0 .6,1 / 0,.32 .6,.62", // h
  ".3,0 .3,1 / 0,.34 .6,.64", // n
  ".2,0 .2,1", // i
  ".3,.05 0,.3 .3,.55 / .3,.45 .6,.7 .3,.95", // j
  ".3,0 .3,1 / .3,0 .6,.22 / .3,1 0,.78", // ei
  "0,0 0,1 / 0,.02 .5,.28 .5,.4 / 0,.98 .5,.72 .5,.6", // p
  ".35,0 .35,1 / 0,.05 .35,.42 .7,.05", // z
  ".55,0 0,.42 .55,.58 0,1", // s
].map((rune) =>
  rune
    .split(" / ")
    .map((stroke) => stroke.split(" ").map((p) => p.split(",").map(Number) as [number, number])),
);

/** Where the runes stand, in texels: the first row, their height, and the width of one unit. */
const TOP = 15;
const TALL = 34;
const WIDE = TALL * 0.62;
const PITCH = W / RUNES.length;

/** The strokes of each rune, in texels. */
const PLACED: readonly (readonly Stroke[])[] = RUNES.map((rune, i) => {
  const width = Math.max(...rune.flat().map(([x]) => x)) * WIDE;
  const left = i * PITCH + (PITCH - width) / 2;
  return rune.map((stroke) => stroke.map(([x, y]): Point => [left + x * WIDE, TOP + y * TALL]));
});

/** How far a point is from the rune of its own stretch of the bar. The next rune is never near enough. */
function distance(x: number, y: number): number {
  let best = Infinity;
  for (const stroke of PLACED[Math.floor(x / PITCH)] ?? [])
    for (const [k, [bx, by]] of stroke.entries()) {
      const a = stroke[k - 1];
      if (a) best = Math.min(best, sdSegment(x, y, a[0], a[1], bx, by));
    }
  return best;
}

/** Smooth noise, 0 to 1, with a step of `cell` texels, which wraps after the whole bar. */
function noise(x: number, y: number, cell: number, seed: number): number {
  const n = W / cell;
  const [gx, gy] = [x / cell, y / cell];
  const [x0, y0] = [Math.floor(gx), Math.floor(gy)];
  const sx = smoothstep(0, 1, gx - x0);
  const row = (j: number): number =>
    mix(hash01(mod(x0, n), j, seed), hash01(mod(x0 + 1, n), j, seed), sx);
  return mix(row(y0), row(y0 + 1), smoothstep(0, 1, gy - y0));
}

function draw(): Grays {
  return Float64Array.from({ length: W * H }, (_, i) => {
    const x = (i % W) + 0.5;
    const y = Math.floor(i / W) + 0.5;
    const t = y / H;
    // Weathered ground: broad, quiet patches.
    let v = 0.655 + 0.05 * (noise(x, y, 64, 93) - 0.5) + 0.04 * (noise(x, y, 16, 194) - 0.5);
    v += 0.03 * gauss(t - 0.2, 0.15) - 0.05 * smoothstep(0.7, 1, t);
    // A thin worn line above and below the runes.
    v += 0.06 * (gauss(y - 6.5, 1.2) + gauss(y - (H - 6.5), 1.2));
    const d = distance(x, y);
    const rune = 1 - smoothstep(1.4, 3.1, d);
    const worn = 0.8 + 0.4 * noise(x, y, 16, 57);
    v += 0.045 * Math.exp(-d / 5);
    // The upper side of a worn groove lies in a little shade.
    v -= 0.035 * (1 - smoothstep(1.3, 3.8, distance(x, y + 2))) * (1 - rune);
    return clamp01(v + 0.17 * rune * worn);
  });
}

export const RUNES_PICTURE: BarPicture = {
  name: "futhark-runes",
  width: W,
  height: H,
  kind: "bar",
  tile: "x",
  pixels: once(() => toPixels(draw())),
};
