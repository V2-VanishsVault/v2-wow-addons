/**
 * The Glass border's pictures, our own work (ADR-0051), drawn by code. scripts/textures.ts writes the files.
 *
 * Kind "relief" is white where glass shines and black where it is dark, with the strength in alpha: laid
 * with BLEND over the world, never tinted. Kind "tinted" is a plain white shape for the player's color.
 *
 *   glass-strip      128 x 32, relief: one texel column per border size and side, one texel row per
 *                    screen pixel, so every line is exactly a pixel at 2 to 16 px. Row 0 is clear (smooth
 *                    rims on angled ends). Columns 45 to 59 are the plain shape, for the color. Angled ends
 *                    have a light of their own: wide, soft lines that stay even on a slope.
 *   glass-corner     256 x 256, relief: 20-texel cells, columns by curve (0 to 18 px), rows by border
 *                    size, top then bottom.
 *   glass-body       256 x 128, tinted: the same cells' plain shape (top; the bottom is flipped).
 *   glass-ring       512 x 128, relief: a portrait's ring in four cells, with its dark middle.
 *   glass-ringbody   256 x 128, tinted: its plain shape, left halves.
 *   glass-hole-1..4  masks: clear inside a rounded square (4: a disc), white outside. They cut
 *                    DaylightUI's shadow and glow, which are solid under a frame's corners.
 *   glass-sheen      64 x 16, highlight: a window's reflection, two slanted bars.
 *   glass-glint      32 x 32, highlight: a sparkle (ADD).
 *
 * The Lua that lays Glass out holds the same sizes, cells and ratios.
 */
import { mix, once, type Picture, type PictureKind, smoothstep } from "./texture-kit.ts";

const clamp = (v: number, a = 0, b = 1): number => Math.max(a, Math.min(b, v));

type Side = "t" | "b" | "s"; // top, bottom, either side
/** Border sizes in pixels with corners of their own. */
export const GLASS_SIZES = [3, 4, 6, 8, 12, 16] as const;
/** The corner cells: their size in texels, and how many curves (0, 2, 4 ... 18 px). */
export const GLASS_STRIDE = 20;
export const GLASS_CURVES = 10;
/** The ring cells: radius over border, and the border in pixels. */
export const GLASS_RINGS = [
  [3.4, 10],
  [4.75, 8],
  [6.5, 6],
  [9.5, 4],
] as const;
/** The ring's edge, as a share of its image's half-size. */
export const GLASS_RING_PAD = 0.86;
/** The masks' curve, as a share of their half-size. */
export const GLASS_HOLES = [0, 0.4, 0.75, 1] as const;

const EDGE = { t: 0.5, s: 0.5, b: 0.62 };
const SPEC = { t: 0.96, s: 0.6, b: 0.34 };
const SOFT = { t: 0.42, s: 0.16, b: 0.1 };

/** d: pixels in from the outer edge, e: pixels out from the inner edge, T: the border. Dark to light. */
export function glass(d: number, e: number, T: number, side: Side): number {
  const w = Math.max(1, Math.round(T / 9)); // the highlight's thickness
  if (d < 0 || e < 0) return 0;
  if (d < 1) return -EDGE[side];
  if (e < 1) return T >= 3 ? -0.5 : 0;
  if (d < 1 + w) return SPEC[side];
  // Refraction: light runs round the inside, brightest below.
  if (T >= 6 && e >= 1 && e < 2) return side === "b" ? 0.62 : side === "s" ? 0.36 : 0.3;
  if (T >= 5) {
    const f = (d - 1 - w) / (T * 0.34);
    if (f < 1) return SOFT[side] * (1 - f) ** 1.4;
  }
  if (T >= 8 && side === "b") {
    const f = (e - 2) / (T * 0.3);
    if (f < 1) return 0.22 * (1 - f);
  }
  return 0;
}

/** The same on a slope: a line one pixel wide breaks up into dashes there, so these have soft shoulders. */
const bell = (x: number, at: number, w: number) => Math.exp(-(((x - at) / w) ** 2));
const slanted = (d: number, e: number, T: number) =>
  d < 0 || e < 0
    ? 0
    : 0.6 * bell(d, 1.9, 1.05) +
      (T >= 6 ? 0.3 * bell(e, 2.1, 0.95) : 0) -
      0.34 * bell(d, 0.2, 0.75) -
      0.32 * bell(e, 0.2, 0.75);
const body = (d: number, e: number) => (d < 0 || e < 0 ? 0 : d < 2 || e < 1 ? 1 : 0.92);

type Shape = (x: number, y: number) => number;

const strip: Shape = (x, y) => {
  const k = Math.floor(x);
  const T = 2 + (k % 15);
  const group = Math.floor(k / 15);
  const d = y - 1;
  const e = 1 + T - y;
  if (group > 4 || y < 1 || y > T + 1) return 0;
  if (group === 4) return slanted(d, e, T);
  return group === 3 ? body(d, e) : glass(d, e, T, (["t", "b", "s"] as const)[group] ?? "s");
};

const corner =
  (plain: boolean): Shape =>
  (px, py) => {
    const c = Math.floor(px / GLASS_STRIDE);
    const row = Math.floor(py / GLASS_STRIDE);
    const T = GLASS_SIZES[plain ? row : row >> 1];
    if (c >= GLASS_CURVES || !T) return 0;
    const bottom = !plain && row % 2 === 1;
    const R = c * 2;
    const C = Math.max(T, R);
    const x = (px % GLASS_STRIDE) - 1;
    const y0 = (py % GLASS_STRIDE) - 1;
    const y = bottom ? C - y0 : y0;
    // A texel more than the cell on its two inner sides, so nothing fades where it meets the edges.
    if (x < 0 || (y0 < 0 && !bottom) || x > C + 1 || y > C + 1 || y < 0) return 0;
    let d = Math.min(x, y);
    let e = Math.max(T - x, T - y);
    let w = y < x ? 1 : y > x ? 0 : 0.5;
    if (x < R && y < R) {
      const h = Math.hypot(R - x, R - y);
      d = R - h;
      w = h ? ((R - y) / h) ** 2 : 0.5;
      if (R > T) e = T - d; // a curve wider than the border is round inside too
    }
    if (plain) return body(d, e);
    return mix(glass(d, e, T, "s"), glass(d, e, T, bottom ? "b" : "t"), w);
  };

const ring =
  (plain: boolean): Shape =>
  (px, py) => {
    const cell = plain ? 64 : 128;
    const [q, T] = GLASS_RINGS[Math.min(3, Math.floor(px / cell))] ?? GLASS_RINGS[3];
    const r = q * T;
    const k = r / GLASS_RING_PAD / 63;
    const x = (64 - (px % cell)) * k;
    const y = (64 - py) * k;
    const h = Math.hypot(x, y);
    const d = r - h;
    const e = T - d;
    if (plain) return body(d, e);
    if (d < 0) return 0;
    if (e < 0) return -0.97; // the dark behind the picture
    const s = mix(glass(d, e, T, "s"), glass(d, e, T, y > 0 ? "t" : "b"), (y / h) ** 2);
    // A window's reflection bent round the ring, upper left, and its echo across from it.
    const turn = (((Math.atan2(-x, y) * 180) / Math.PI + 540) % 360) - 180;
    const lower = Math.abs(turn) > 90;
    const a = lower ? (turn > 0 ? turn - 180 : turn + 180) : turn;
    // The long bar fades in, so neither one has an end at the ring's sides: a seam shows there, and it
    // crosses the health bar.
    const lean = a + (d / T - 0.3) * 9;
    const bar = (from: number, to: number, soft = 2) =>
      smoothstep(from, from + soft, lean) * (1 - smoothstep(to - 2, to, lean));
    const m =
      d < 1 || d > 1 + T * 0.62 || T < 6
        ? 0
        : Math.max(bar(-66, -28, 28), bar(-23, -15), bar(-10, -5)) *
          (lower ? 0.4 : 0.6) *
          mix(1, 0.45, d / (T * 0.62));
    return s + m * (1 - Math.max(0, s));
  };

const hole =
  (share: number, n: number): Shape =>
  (px, py) => {
    const x = Math.abs((px / n) * 2 - 1) - (1 - share);
    const y = Math.abs((py / n) * 2 - 1) - (1 - share);
    return Math.hypot(Math.max(0, x), Math.max(0, y)) > share || Math.max(x, y) > share ? 1 : 0;
  };

const sheen: Shape = (px, py) => {
  const y = py / 16;
  const x = (px - 1) / 62 + (y - 0.5) * 0.09; // leans like light through a window
  const bar = (a: number, b: number) =>
    smoothstep(a, a + 0.02, x) * (1 - smoothstep(b - 0.02, b, x));
  return (
    Math.max(bar(0.06, 0.62) * mix(1, 0.72, x), bar(0.69, 0.79) * 0.72, bar(0.84, 0.88) * 0.5) *
    mix(1, 0.38, y)
  );
};

const glint: Shape = (px, py) => {
  const x = (px - 16) / 16;
  const y = (py - 16) / 16;
  const r = Math.hypot(x, y);
  const a = Math.abs(x);
  const b = Math.abs(y);
  const ray = (l: number, s: number) => Math.exp(-((s / 0.055) ** 2)) * clamp(1 - l) ** 2.2;
  return (
    clamp(
      Math.exp(-((r / 0.15) ** 2)) * 1.2 +
        ray(a / 0.95, b) * 0.9 +
        ray(b / 0.75, a) * 0.8 +
        0.3 * Math.exp(-((r / 0.36) ** 2)),
    ) * (r > 0.96 ? 0 : 1)
  );
};

/** Straight RGBA: light and dark are averaged by weight, never mixed to gray haze. */
function render(width: number, height: number, shape: Shape, samples: number): Uint8Array {
  const out = new Uint8Array(width * height * 4);
  const n = samples;
  for (let py = 0; py < height; py++)
    for (let px = 0; px < width; px++) {
      let light = 0;
      let dark = 0;
      for (let k = 0; k < n * n; k++) {
        const s = clamp(shape(px + ((k % n) + 0.5) / n, py + (Math.floor(k / n) + 0.5) / n), -1, 1);
        if (s > 0) light += s;
        else dark -= s;
      }
      const a = (light + dark) / (n * n);
      const i = (py * width + px) * 4;
      out.fill(a > 0 ? Math.round((255 * light) / (light + dark)) : 255, i, i + 3);
      out[i + 3] = Math.round(255 * a);
    }
  return out;
}

const picture = (
  part: string,
  kind: PictureKind,
  width: number,
  height: number,
  shape: Shape,
  samples = 5,
): Picture => ({
  name: `glass-${part}`,
  width,
  height,
  kind,
  pixels: once(() => render(width, height, shape, samples)),
});

export const GLASS_PICTURES: readonly Picture[] = [
  picture("strip", "relief", 128, 32, strip, 1),
  picture("corner", "relief", 256, 256, corner(false)),
  picture("body", "tinted", 256, 128, corner(true)),
  picture("ring", "relief", 512, 128, ring(false)),
  picture("ringbody", "tinted", 256, 128, ring(true)),
  ...GLASS_HOLES.map((share, i) => {
    const n = share === 1 ? 128 : 32;
    return picture(`hole-${i + 1}`, "mask", n, n, hole(share, n));
  }),
  picture("sheen", "highlight", 64, 16, sheen),
  picture("glint", "highlight", 32, 32, glint),
];
