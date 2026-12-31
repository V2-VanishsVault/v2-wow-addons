/**
 * The drawn parts of Lustre's Day and Night (ADR-0143): the disc and the hole that cut its sky to an arch, a low arc or
 * a ring, the sun, and the player's border styles for a border that is bent (DayArc/Rim.lua). The skies, landscapes and
 * the moon are pictures: tools/day-arc-art/.
 *
 * The bent borders are strips, 512 x 64, which the game lays along the curve in short pieces:
 *   dayarc/rim-<style>   a cell of 16 texels for each width of the border, 1 to WIDEST pixels, at 16 times the width.
 *                        Down a cell runs the way across the border, two texels for a pixel, from one pixel outside it
 *                        to one inside: so its edges are smooth at any slope, though the game smooths none itself.
 *                        Along a cell runs the way the border faces, from straight up over sideways to straight down.
 *   solid, line          its whole shape, and its two black lines; bezel, neon, double: the shading of the styles, by
 *                        border-textures.ts; glass: by glass-textures.ts; shine: the light that runs over it
 *   dayarc/rim-fall      a soft light or shadow beside the border, from nothing at the top to whole at the bottom
 */
import { BORDER_STYLES, type Drawn, PROFILES, renderRelief, SHINE } from "./border-textures.ts";
import { glass } from "./glass-textures.ts";
import { clamp01, gauss, mix, once, type Picture, smoothstep } from "./texture-kit.ts";

const SIZE = 512;
/** The radius of disc and hole in texels, as DISC in addons/Lustre/DayArc/Scene.lua. The rest stays clear. */
export const DISC = 254;

/** A white picture whose alpha comes from the distance to the middle. */
function round(alpha: (r: number) => number): Uint8Array {
  const out = new Uint8Array(SIZE * SIZE * 4).fill(255);
  for (let y = 0; y < SIZE; y++)
    for (let x = 0; x < SIZE; x++)
      out[(y * SIZE + x) * 4 + 3] = Math.round(
        255 * clamp01(alpha(Math.hypot(x + 0.5 - SIZE / 2, y + 0.5 - SIZE / 2))),
      );
  return out;
}

const SUN = 128;
/** A white disc with a soft edge and a little light round it; the game colors it by its height. */
function sun(): Uint8Array {
  const out = new Uint8Array(SUN * SUN * 4).fill(255);
  for (let y = 0; y < SUN; y++)
    for (let x = 0; x < SUN; x++) {
      const r = Math.hypot(x + 0.5 - SUN / 2, y + 0.5 - SUN / 2);
      const disc = 1 - smoothstep(36, 42, r);
      const halo = 0.55 * gauss(Math.max(0, r - 38), 9) * (1 - smoothstep(54, 63, r));
      out[(y * SUN + x) * 4 + 3] = Math.round(255 * Math.max(disc, halo));
    }
  return out;
}

const picture = (name: string, kind: Picture["kind"], alpha: (r: number) => number): Picture => ({
  name: `dayarc/${name}`,
  width: SIZE,
  height: SIZE,
  kind,
  pixels: once(() => round(alpha)),
});

/** The widest border with a cell of its own, in pixels. Rim.lua stretches it for a wider one. */
export const WIDEST = 28;
/** Texels for the way the border faces, and for a pixel across it; the size of the strip. */
export const CELL = 16;
const FINE = 2;
/** How many pixels an edge takes from clear to whole: more is blurred, less shows steps on a slope. */
const SOFT = 0.75;
const [LONG, TALL] = [512, 64];

/** One strip. value: at d pixels in from the outer edge of a border T wide; up: 1 where it faces up, -1 down. */
function rim(value: (d: number, T: number, up: number) => number): Uint8Array {
  return renderRelief(LONG, TALL, (x, y) => {
    const T = Math.floor(x / CELL);
    const d = y / FINE - 1;
    if (T < 1 || T > WIDEST) return 0;
    const edge = clamp01((Math.min(d, T - d) + 0.5) / SOFT);
    // The middle of the first and of the last texel are straight up and straight down.
    const up = 1 - (2 * Math.min(CELL - 1, Math.floor(x % CELL))) / (CELL - 1);
    return edge * value(Math.max(0.001, Math.min(T - 0.001, d)), T, up);
  });
}
/** Between the shading of a top or bottom edge and that of a side, as on the corners of a box. */
const faced = (up: number, at: (side: "t" | "b" | "s") => number): number =>
  mix(at("s"), at(up > 0 ? "t" : "b"), up * up);
/** A style's shading on the band between the two black lines. */
const shaded = (drawn: Drawn) => (d: number, T: number, up: number) => {
  const wide = T - 2;
  const at = (d - 1) / wide;
  // A band of one pixel has no room for shading. It runs on under the lines, whose inner edges are soft.
  if (wide < 2 || d < 0.5 || d > T - 0.5) return 0;
  const draw = wide < 3.5 ? drawn.thin : drawn.full;
  return faced(up, (side) => draw(clamp01(at), side));
};

/** Glass has lines of one pixel with hard edges, which break up into dashes on a slope: here they are softened. */
const clear = (d: number, T: number, up: number) => {
  let sum = 0;
  for (let i = -2; i <= 2; i++) {
    const at = Math.max(0.001, Math.min(T - 0.001, d + i * 0.3));
    sum += faced(up, (side) => glass(at, T - at, T, side)) / 5;
  }
  return sum;
};

const strip = (name: string, kind: Picture["kind"], value: Parameters<typeof rim>[0]): Picture => ({
  name: `dayarc/rim-${name}`,
  width: LONG,
  height: TALL,
  kind,
  pixels: once(() => rim(value)),
});

function fall(): Uint8Array {
  const [w, h] = [4, 64];
  const out = new Uint8Array(w * h * 4).fill(255);
  for (let i = 0; i < w * h; i++) {
    const t = Math.floor(i / w) / (h - 1);
    out[i * 4 + 3] = Math.round(255 * smoothstep(0, 1, t) ** 1.5);
  }
  return out;
}

export const RIM_PICTURES: readonly Picture[] = [
  strip("solid", "tinted", () => 1),
  strip("line", "tinted", (d, T) => (T < 3 ? 1 : clamp01((1.5 - Math.min(d, T - d)) / SOFT))),
  ...BORDER_STYLES.map((style) => strip(style, "relief", shaded(PROFILES[style]))),
  strip("glass", "relief", clear),
  strip("shine", "light", (d, T, up) => (T < 4 ? 0.85 : shaded(SHINE)(d, T, up))),
  { name: "dayarc/rim-fall", width: 4, height: 64, kind: "light", pixels: once(fall) },
];

export const ARC_PICTURES: readonly Picture[] = [
  ...RIM_PICTURES,
  picture("disc", "tinted", (r) => DISC - r + 0.5),
  picture("hole", "mask", (r) => r - DISC + 0.5),
  { name: "dayarc/sun", width: SUN, height: SUN, kind: "light", pixels: once(sun) },
];
