#!/usr/bin/env bun
/**
 * The art that Lustre's weather lays on frames, drawn by code and our own work.
 *
 *   bun scripts/frame-art-textures.ts build    write addons/Lustre/Textures/weather/
 *   bun scripts/frame-art-textures.ts check    fail when a file is missing, stale, too many, or the budget is broken
 *   bun scripts/frame-art-textures.ts sheet    draw every weather on frames into dist/sheets/weather.png
 *
 * They are not in Textures/Manifest.lua: addons/Lustre/Weather/Art.lua names them, and has the same numbers as LAYOUT
 * below. frame-art-textures.test.ts compares the two.
 *
 * Every piece has its own colors and is never tinted. Snow and sand are lit as a rounded body, from the upper left, and
 * carry a shadow onto the frame they lie on, so they stay in sight on snow and in the dark.
 */
import {
  existsSync,
  mkdirSync,
  readdirSync,
  readFileSync,
  unlinkSync,
  writeFileSync,
} from "node:fs";
import { join, resolve } from "node:path";
import { decodePng, packPng } from "./png.ts";
import { clamp01, gauss, mix, mod, once, sdSegment, smoothstep, TAU } from "./texture-kit.ts";

export const OUT = resolve(import.meta.dir, "../addons/Lustre/Textures/weather");
/** What all files together may take: 0.8 MiB. */
export const BUDGET = Math.floor(0.8 * 1024 * 1024);

/** The numbers Weather/Art.lua shares with the drawings. */
export const LAYOUT = {
  /** A cap's cell is 128 x 64, four by four in a file; this share of its height lies below the frame's edge. */
  capBelow: 20 / 64,
  /** In a round cap's cell (256 x 128): the circle's radius and its middle from the top, as shares of 256 and 128. */
  arcRadius: 92 / 256,
  arcMiddle: 124 / 128,
  /** In a picture of a whole ring (256 x 256): the circle's radius. */
  ringRadius: 100 / 256,
} as const;

export type Drawing = { name: string; w: number; h: number; pixels: () => Uint8Array };
type Rgb = readonly [number, number, number];
/** Color and alpha of a point, 0 to 1. */
type Tone = readonly [Rgb, number];
const NOTHING: Tone = [[0, 0, 0], 0];

/** steps: how many shades a picture may have. Fewer make a smaller file, and grain hides them. */
const draw = (
  name: string,
  w: number,
  h: number,
  at: (x: number, y: number) => Tone,
  steps = 85,
): Drawing => ({
  name,
  w,
  h,
  pixels: once(() => {
    const out = new Uint8Array(w * h * 4);
    const level = (v: number) => Math.round((255 * Math.round(steps * clamp01(v))) / steps);
    const spots = [0.25, 0.75];
    for (let y = 0; y < h; y++)
      for (let x = 0; x < w; x++) {
        let [r, g, b, a] = [0, 0, 0, 0];
        for (const dy of spots)
          for (const dx of spots) {
            const [c, alpha] = at(x + dx, y + dy);
            const share = clamp01(alpha) / 4;
            r += c[0] * share;
            g += c[1] * share;
            b += c[2] * share;
            a += share;
          }
        const shown = level(a);
        if (shown === 0) continue;
        out.set([level(r / a), level(g / a), level(b / a), shown], (y * w + x) * 4);
      }
    return out;
  }),
});

const blend = (a: Rgb, b: Rgb, t: number): Rgb => [
  mix(a[0], b[0], t),
  mix(a[1], b[1], t),
  mix(a[2], b[2], t),
];
const times = (c: Rgb, by: number): Rgb => [c[0] * by, c[1] * by, c[2] * by];
/** The upper tone laid over the lower one. */
const over = (top: Tone, low: Tone): Tone => {
  const a = top[1] + low[1] * (1 - top[1]);
  return a <= 0 ? NOTHING : [blend(low[0], top[0], top[1] / a), a];
};

const hash = (i: number, j: number): number => {
  let n = Math.imul(Math.round(i * 97), 374761393) + Math.imul(Math.round(j * 97), 668265263);
  n = Math.imul(n ^ (n >>> 13), 1274126177);
  return ((n ^ (n >>> 16)) >>> 0) / 4294967296;
};
/** Smooth noise, 0 to 1. wrap: it repeats after so many cells along x. */
const noise = (x: number, y: number, wrap = 0): number => {
  const [i, j] = [Math.floor(x), Math.floor(y)];
  const [u, v] = [smoothstep(0, 1, x - i), smoothstep(0, 1, y - j)];
  const [a, b] = wrap > 0 ? [mod(i, wrap), mod(i + 1, wrap)] : [i, i + 1];
  return mix(mix(hash(a, j), hash(b, j), u), mix(hash(a, j + 1), hash(b, j + 1), u), v);
};
const cloud = (x: number, y: number): number =>
  0.55 * noise(x, y) + 0.29 * noise(2.1 * x + 9, 2.1 * y + 4) + 0.16 * noise(4.3 * x, 4.3 * y + 7);

// ---------------------------------------------------------------------------------------------------------------
// Snow and sand that lie on an edge
// ---------------------------------------------------------------------------------------------------------------

type Stuff = {
  /** The shape of the body at a depth below its surface (a) and above its lower lip (b): how far it stands out. */
  bulge: (a: number, b: number) => number;
  /** What roughens it. */
  grain: (x: number, y: number) => number;
  dark: Rgb;
  light: Rgb;
  /** Its shadow on the frame. */
  shade: Rgb;
  /** The least light, in its own shadow. */
  ambient: number;
  glints: number;
};
const SNOW: Stuff = {
  bulge: (a, b) => 12 * (1 - Math.exp(-a / 6.5)) * (1 - 0.75 * Math.exp(-b / 3.6)),
  grain: (x, y) => 2.6 * cloud(x / 10, y / 7.5) + 0.7 * noise(x / 1.9, y / 1.9 + 60),
  dark: [0.42, 0.55, 0.78],
  light: [1, 1, 1],
  shade: [0.03, 0.07, 0.16],
  ambient: 0.2,
  glints: 0.985,
};
const SAND: Stuff = {
  bulge: (a, b) => 9 * (1 - Math.exp(-a / 6)) * (1 - 0.6 * Math.exp(-b / 2.2)),
  // Ripples the wind made, and grains.
  grain: (x, y) =>
    0.42 * Math.sin((x + 1.5 * y + 9 * noise(x / 17, y / 9)) / 1.9) * noise(x / 13 + 4, y / 8) +
    2.4 * cloud(x / 9, y / 6) +
    1.9 * noise(x / 1.25, y / 1.25 + 30),
  dark: [0.42, 0.27, 0.13],
  light: [0.99, 0.85, 0.58],
  shade: [0.1, 0.05, 0.01],
  ambient: 0.16,
  glints: 0.975,
};
const LIGHT = ((): Rgb => {
  const [x, y, z] = [-0.42, -0.74, 0.53];
  const n = Math.hypot(x, y, z);
  return [x / n, y / n, z / n];
})();

/** A heap's surface color where it stands out by height(x, y). */
function lit(s: Stuff, height: (x: number, y: number) => number, x: number, y: number): Rgb {
  const e = 0.6;
  const nx = height(x - e, y) - height(x + e, y);
  const ny = height(x, y - e) - height(x, y + e);
  const n = Math.hypot(nx, ny, 2 * e);
  const face = (nx * LIGHT[0] + ny * LIGHT[1] + 2 * e * LIGHT[2]) / n;
  const c = blend(
    s.dark,
    s.light,
    clamp01(s.ambient + (1 - s.ambient) * smoothstep(-0.25, 0.92, face)),
  );
  const [i, j] = [Math.floor(x * 1.02), Math.floor(y * 1.02)];
  const spark = hash(i + 7, j + 3);
  if (spark > s.glints) return blend(c, [1, 1, 1], 0.55);
  return spark < 1 - s.glints ? times(c, 0.9) : c;
}

/** Bumps from a list, each [middle, height, half width]: heaps of unlike size. */
const bumps = (x: number, seed: number, count: number, tall: number, wide: number): number => {
  let sum = 0;
  for (let i = 0; i < count; i++) {
    const at = 20 + (88 * (i + 0.2 + 0.6 * hash(seed, i))) / count;
    sum +=
      tall *
      (0.25 + 0.75 * hash(seed + 40, i)) *
      gauss(x - at, wide * (0.7 + 0.8 * hash(seed + 80, i)));
  }
  return sum;
};

type Cell = "mid" | "end" | "mound";
const cellKind = (i: number): Cell => (i < 8 ? "mid" : i < 12 ? "end" : "mound");
const EDGE = 44; // where the frame's edge runs in a cell

/** The outline of a cap: how high it is above the edge at x, and how far its lip hangs below it. Cells of the middle and
 * the inner side of an end meet at one height, so they fit in any order, also mirrored. */
function outline(sand: boolean, i: number): (x: number) => [number, number] {
  const kind = cellKind(i);
  const seed = i * 5 + (sand ? 211 : 11);
  const join = sand ? 9 : 14;
  return (x) => {
    const inner =
      kind === "mound"
        ? 1
        : smoothstep(0, 16, 128 - x) * (kind === "mid" ? smoothstep(0, 16, x) : 1);
    let high = join;
    let lip = sand ? 2.5 : 5;
    if (sand) {
      // Dunes: a long slope up with the wind, a short one down.
      const at = 46 + 36 * hash(seed, 1);
      const dune = x < at ? smoothstep(-6, at, x) : 1 - smoothstep(at, at + 30, x);
      high += inner * ((8 + 9 * hash(seed, 2)) * dune - 3 + 2.4 * noise(x / 9, seed));
      lip += inner * 3 * noise(x / 6, seed + 3);
    } else {
      high += inner * (bumps(x, seed, 3, 15, 13) - 2 + 3.4 * (noise(x / 11, seed) - 0.4));
      // Here and there it is about to slide off.
      const slide = 30 + 70 * hash(seed, 6);
      lip += inner * (4 * noise(x / 9, seed + 3) + 8 * hash(seed, 7) * gauss(x - slide, 7) - 1);
    }
    const from = 5 + 5 * hash(seed, 8);
    const side = (d: number) => {
      const t = clamp01((d - from) / (sand ? 58 : 40));
      return sand ? t * (1.5 - 0.5 * t) : Math.sqrt(1 - (1 - t) ** 2.3);
    };
    const taper = kind === "mid" ? 1 : kind === "end" ? side(x) : Math.min(side(x), side(128 - x));
    return [high * taper, lip * Math.min(1, taper * 1.3)];
  };
}

const caps = (name: string, s: Stuff): Drawing => {
  const sand = s === SAND;
  const shapes = Array.from({ length: 16 }, (_, i) => outline(sand, i));
  return draw(
    name,
    512,
    256,
    (px, py) => {
      const [col, row] = [Math.floor(px / 128), Math.floor(py / 64)];
      const [x, y] = [px - col * 128, py - row * 64];
      const i = row * 4 + col;
      const shape = shapes[i];
      if (!shape) return NOTHING;
      const [high, lip] = shape(x);
      if (high < 0.4) return NOTHING;
      // The joints must match, so nothing there depends on the cell.
      const kind = cellKind(i);
      const own =
        kind === "mound"
          ? 1
          : smoothstep(0, 12, 128 - x) * (kind === "mid" ? smoothstep(0, 12, x) : 1);
      const rough = own * (sand ? 1.1 : 0.8) * (noise(x / 1.5, y / 1.5 + i * 31) - 0.5);
      const height = (hx: number, hy: number) => {
        const [h, l] = shape(hx);
        const steep = (shape(hx + 1)[0] - shape(hx - 1)[0]) / 2;
        const a = Math.max(0, hy - EDGE + h) / Math.hypot(1, steep);
        const b = Math.max(0, EDGE + l - hy);
        return s.bulge(a, b) + s.grain(hx, hy + i * 17) * own;
      };
      const top = y - (EDGE - high) + rough;
      const low = EDGE + lip - y + rough;
      const cover = smoothstep(-0.6, 0.7, Math.min(top, low));
      const fade = Math.min(1, high / 5) * smoothstep(64, 58, y);
      const below = Math.max(0, -low);
      const shadow = y > EDGE ? 0.5 * gauss(below, sand ? 2.4 : 3.6) * fade : 0;
      const body: Tone = [cover > 0 ? lit(s, height, x, y) : s.light, cover];
      let out = over(body, [s.shade, shadow]);
      // Loose grains on the frame under sand.
      if (sand && low < 0 && hash(Math.floor(x), Math.floor(y) + i * 9) > 0.86 + 0.02 * below)
        out = over([blend(s.dark, s.light, hash(Math.floor(y), Math.floor(x))), 0.7 * fade], out);
      return out;
    },
    sand ? 40 : 64,
  );
};

/** A cap on a circle at four stages, each lying wholly within the next, so a stage can fade in over the one before. */
const arcs = (name: string, s: Stuff): Drawing => {
  const sand = s === SAND;
  const [R, cy] = [LAYOUT.arcRadius * 256, LAYOUT.arcMiddle * 128];
  // How thick it lies at an angle from the top, clockwise, and how far it hangs over the ring.
  const profile = (turn: number, stage: number): [number, number] => {
    const wide = [0.8, 1, 1.18, 1.32][stage] ?? 1;
    const part = [0.28, 0.52, 0.78, 1][stage] ?? 1;
    const t = Math.abs(turn - (sand ? 0.1 : 0)) / wide;
    if (t >= 1) return [0, 0];
    const fall = (1 - t * t) ** (sand ? 1 : 0.75);
    const lump =
      0.72 +
      0.42 * noise(turn * 3.1 + 20, 3) +
      0.3 * noise(turn * 7 + 40, 8) -
      0.12 * Math.abs(turn);
    return [
      (sand ? 17 : 22) * part * fall * lump,
      (sand ? 3 : 7) *
        (0.5 + 0.5 * part) *
        Math.min(1, fall * 1.4) *
        (0.35 + noise(turn * 8 + 60, 5)),
    ];
  };
  return draw(
    name,
    512,
    256,
    (px, py) => {
      const [col, row] = [Math.floor(px / 256), Math.floor(py / 128)];
      const stage = row * 2 + col;
      const [x, y] = [px - col * 256 - 128, py - row * 128 - cy];
      const r = Math.hypot(x, y);
      const [thick, lip] = profile(Math.atan2(x, -y), stage);
      if (thick < 0.4) return NOTHING;
      const height = (hx: number, hy: number) => {
        const hr = Math.hypot(hx, hy);
        const [t, l] = profile(Math.atan2(hx, -hy), stage);
        return (
          s.bulge(Math.max(0, R + t - hr), Math.max(0, hr - R + l)) + s.grain(hx + 300, hy + 200)
        );
      };
      const rough = 0.9 * (noise(x / 1.5, y / 1.5 + 90) - 0.5);
      const low = r - R + lip + rough;
      const cover = smoothstep(-0.6, 0.7, Math.min(R + thick - r + rough, low));
      const shadow =
        r < R ? 0.5 * gauss(Math.max(0, -low), sand ? 2.4 : 3.6) * Math.min(1, thick / 4) : 0;
      return over([cover > 0 ? lit(s, height, x, y) : s.light, cover], [s.shade, shadow]);
    },
    sand ? 40 : 64,
  );
};

// ---------------------------------------------------------------------------------------------------------------
// Frost
// ---------------------------------------------------------------------------------------------------------------

type Stroke = readonly [ax: number, ay: number, bx: number, by: number, wide: number];

/** A fern of ice from a point: a stem with twigs at 60 degrees, and twigs on those. */
function fern(
  x: number,
  y: number,
  turn: number,
  long: number,
  wide: number,
  seed: number,
): Stroke[] {
  const out: Stroke[] = [];
  const grow = (
    sx: number,
    sy: number,
    a: number,
    l: number,
    w: number,
    depth: number,
    s: number,
  ) => {
    const [ex, ey] = [sx + l * Math.cos(a), sy + l * Math.sin(a)];
    out.push([sx, sy, ex, ey, w]);
    if (depth === 0 || l < 3) return;
    const twigs = Math.max(2, Math.round(l / 3.6));
    for (let i = 1; i <= twigs; i++) {
      const t = i / (twigs + 0.6);
      const part = (0.52 - 0.36 * t) * (0.6 + 0.6 * hash(s, i));
      for (const side of [-1, 1])
        grow(
          mix(sx, ex, t),
          mix(sy, ey, t),
          a + side * (TAU / 6) * (0.9 + 0.2 * hash(s + 3, i)),
          l * part,
          w * 0.62,
          depth - 1,
          s * 1.7 + i + side * 5,
        );
    }
  };
  grow(x, y, turn, long, wide, 2, seed);
  return out;
}

/** Ice at a point: bright strokes with a darker foot, over a thin film. */
function ice(strokes: readonly Stroke[], x: number, y: number, film: number, wrap = 0): Tone {
  let cover = 0;
  let foot = 0;
  for (const [ax, ay, bx, by, wide] of strokes)
    for (const shift of wrap > 0 ? [-wrap, 0, wrap] : [0]) {
      const [lx, rx] = [Math.min(ax, bx) + shift - 4, Math.max(ax, bx) + shift + 4];
      if (x < lx || x > rx || y < Math.min(ay, by) - 4 || y > Math.max(ay, by) + 4) continue;
      const d = sdSegment(x, y, ax + shift, ay, bx + shift, by);
      cover = Math.max(
        cover,
        (1 - smoothstep(wide - 0.35, wide + 0.6, d)) * Math.min(1, 0.55 + wide),
      );
      foot = Math.max(foot, gauss(Math.max(0, d - wide), 0.9) * 0.3);
    }
  const grain = 0.55 + 0.9 * noise(x / 1.6, y / 1.6, wrap > 0 ? wrap / 1.6 : 0);
  const haze: Tone = [[0.8, 0.9, 1], clamp01(film * grain)];
  return over([[0.95, 0.985, 1], 0.92 * cover], over(haze, [[0.16, 0.3, 0.5], foot * 0.7]));
}

/** Top: eight corners of 64, ferns that grow from the upper left. Below: four strips of 32 that repeat along x. */
const frost = (() => {
  const corners = Array.from({ length: 8 }, (_, i) => {
    const list: Stroke[] = [];
    for (let k = 0; k < 16; k++) {
      const t = (k + 0.3 + 0.5 * hash(i, k)) / 16;
      const along = 50 * hash(i + 20, k) ** 1.2;
      const side = k % 2 === 0;
      const long = (26 - 0.34 * along) * (0.4 + 0.85 * hash(i + 40, k));
      const turn = side ? mix(0.5, 1.35, t) : mix(0.2, 1.05, t);
      list.push(...fern(side ? along : 0, side ? 0 : along, turn, long, 0.42, i * 13 + k));
    }
    return list;
  });
  const strips = Array.from({ length: 4 }, (_, i) => {
    const list: Stroke[] = [];
    for (let k = 0; k < 52; k++) {
      const x = (256 * (k + 0.9 * hash(i + 60, k))) / 52;
      const long = 3 + 16 * hash(i + 70, k) ** 2.4;
      list.push(
        ...fern(x, 0, TAU / 4 + 1.1 * (hash(i + 80, k) - 0.5), long, 0.38, i * 31 + k + 200),
      );
    }
    return list;
  });
  return draw(
    "frost",
    256,
    256,
    (px, py) => {
      if (py < 128) {
        const [col, row] = [Math.floor(px / 64), Math.floor(py / 64)];
        const [x, y] = [px - col * 64, py - row * 64];
        const near = Math.min(x, y) + 0.16 * Math.max(x, y);
        const reach = smoothstep(62, 38, Math.hypot(x, y));
        const film = 0.8 * Math.exp(-near / 6) * reach;
        const [c, a] = ice(corners[row * 4 + col] ?? [], x, y, film);
        return [c, a * smoothstep(63, 52, Math.max(x, y))];
      }
      const row = Math.floor((py - 128) / 32);
      const y = py - 128 - row * 32;
      const [c, a] = ice(strips[row] ?? [], px, y, 0.85 * Math.exp(-y / 3.6), 256);
      return [c, a * smoothstep(31, 24, y)];
    },
    48,
  );
})();

/** Frost on a ring: ferns from its outer edge inward and a rime on the band. */
const frostRing = (() => {
  const R = LAYOUT.ringRadius * 256;
  const list: Stroke[] = [];
  for (let k = 0; k < 92; k++) {
    const a = (TAU * (k + 0.7 * hash(5, k))) / 92;
    const low = 0.55 + 0.45 * noise(Math.cos(a) * 2 + 9, Math.sin(a) * 2 + 9) * 1.4;
    const long = (4 + 19 * hash(6, k) ** 2.4) * low;
    const turn = a + Math.PI + 1.1 * (hash(7, k) - 0.5);
    list.push(...fern(128 + R * Math.cos(a), 128 + R * Math.sin(a), turn, long, 0.42, k + 400));
  }
  return draw(
    "frost-ring",
    256,
    256,
    (px, py) => {
      const [x, y] = [px - 128, py - 128];
      const r = Math.hypot(x, y);
      if (r > R + 5 || r < R - 34) return NOTHING;
      const patch = smoothstep(0.25, 0.7, cloud(px / 24, py / 24));
      const film = r > R ? 0 : 0.8 * Math.exp(-(R - r) / 5) * (0.45 + 0.55 * patch);
      const [c, a] = ice(list, px, py, film);
      return [c, a * smoothstep(R + 2.5, R - 0.5, r)];
    },
    40,
  );
})();

// ---------------------------------------------------------------------------------------------------------------
// Icicles
// ---------------------------------------------------------------------------------------------------------------

type Spike = readonly [x: number, long: number, half: number, seed: number];

/** An icicle hangs from y = 2: glass, dark at its sides, with a bright line and rings where it froze again. */
function spike([mid, long, half, seed]: Spike, x: number, y: number): Tone {
  const t = (y - 2) / long;
  if (t < -0.03 || t > 1.04) return NOTHING;
  const lean = 1.6 * Math.sin(t * 2.4 + seed) * t;
  const ripple =
    1 + 0.07 * Math.sin(t * long * 0.42 + seed * 3) + 0.05 * Math.sin(t * long * 0.9 + seed);
  const width = Math.max(0.55, half * ((1 - clamp01(t)) ** 0.82 + 0.5 * gauss(t, 0.07)) * ripple);
  const u = (x - mid - lean) / width;
  const cover =
    (1 - smoothstep(1 - 0.55 / width, 1 + 0.55 / width, Math.abs(u))) * smoothstep(1.035, 0.985, t);
  if (cover <= 0) return NOTHING;
  const side = Math.abs(u) ** 2.4;
  const inner = noise(u * 2.2 + seed * 7, y / 9 + seed);
  let c = blend(
    [0.72, 0.86, 0.97],
    [0.24, 0.42, 0.64],
    clamp01(0.95 * side + 0.38 * smoothstep(0, 1, u) + 0.3 * (inner - 0.5)),
  );
  c = blend(c, [1, 1, 1], 0.95 * gauss(u + 0.36, 0.17) * (0.5 + 0.5 * noise(y / 6, seed)));
  c = blend(c, [0.92, 0.98, 1], 0.5 * gauss(u - 0.52, 0.12) + 0.6 * smoothstep(0.16, 0, t));
  return [c, cover * mix(0.72, 0.96, Math.max(side, smoothstep(0.25, 0, t)))];
}

/** Top: eight groups in cells of 64 x 128. Below: sixteen alone, in cells of 32 x 128. */
const icicles = (() => {
  const groups = Array.from({ length: 8 }, (_, i): Spike[] => {
    const count = 3 + Math.floor(3 * hash(i, 90));
    return Array.from({ length: count }, (_, k): Spike => {
      const main = k === Math.floor(count * hash(i, 91));
      const long = main ? 78 + 40 * hash(i, 92) : 18 + 46 * hash(i + 9, k);
      return [
        9 + (46 * (k + 0.25 + 0.5 * hash(i + 5, k))) / count,
        long,
        2.6 + long * 0.05,
        i * 7 + k,
      ];
    });
  });
  const lone = Array.from({ length: 16 }, (_, i): Spike => {
    const long = 48 + 70 * hash(i, 95);
    return [16, long, 3.4 + long * 0.05, i + 80];
  });
  return draw(
    "icicles",
    512,
    256,
    (px, py) => {
      const top = py < 128;
      const wide = top ? 64 : 32;
      const i = Math.floor(px / wide);
      const [x, y] = [px - i * wide, top ? py : py - 128];
      let out = NOTHING;
      for (const s of top ? (groups[i] ?? []) : [lone[i] as Spike]) out = over(spike(s, x, y), out);
      // The ice they hang from.
      if (y < 9) {
        const half = top ? 27 : 9;
        const low =
          3 + 4 * noise(x / 5, i + 50) * smoothstep(half, half - 12, Math.abs(x - wide / 2));
        const cover =
          smoothstep(low + 0.8, low - 0.8, y) * smoothstep(half, half - 6, Math.abs(x - wide / 2));
        out = over([blend([1, 1, 1], [0.62, 0.78, 0.94], y / 7), 0.9 * cover], out);
      }
      return out;
    },
    56,
  );
})();

// ---------------------------------------------------------------------------------------------------------------
// What falls: flakes, rain, grains
// ---------------------------------------------------------------------------------------------------------------

/** Four flakes of 32: two soft and round, a ragged one, a star. Each has a thin dark rim for bright ground. */
const flakes = draw("flakes", 128, 32, (px, py) => {
  const i = Math.floor(px / 32);
  const [x, y] = [px - i * 32 - 16, py - 16];
  const r = Math.hypot(x, y);
  let d = r - 7;
  if (i === 1) d = r - 6 - 2.4 * noise(Math.atan2(y, x) * 1.4 + 5, 2);
  if (i === 2)
    d = Math.min(
      Math.hypot(x + 2, y + 1) - 5,
      Math.hypot(x - 3.4, y - 2) - 4,
      Math.hypot(x - 1, y + 4) - 3.4,
    );
  if (i === 3) {
    const a = mod(Math.atan2(y, x), TAU / 6) - TAU / 12;
    const [u, v] = [r * Math.cos(a), Math.abs(r * Math.sin(a))];
    d = Math.min(sdSegment(u, v, 0, 0, 11, 0) - 1.1, sdSegment(u, v, 6, 0, 9, 3.4) - 0.8);
  }
  const soft = i === 3 ? 0.8 : 2.4;
  const cover = 1 - smoothstep(-soft, soft * 0.7, d);
  const rim = 0.38 * gauss(Math.max(0, d), 1.9);
  const c = blend([1, 1, 1], [0.78, 0.87, 0.98], clamp01(0.5 + (x + y) / 18));
  return over([c, cover], [[0.2, 0.32, 0.5], rim * smoothstep(16, 12, r)]);
});

/** A streak of rain: bright at its lower end, with a dark side, so that it also shows on snow. */
const streak = draw("streak", 16, 128, (px, py) => {
  const t = py / 128;
  const half = 0.9 + 1.9 * t;
  const d = Math.abs(px - 8) - half;
  const run = smoothstep(0.02, 0.75, t) * smoothstep(1, 0.95, t);
  const c = blend([0.62, 0.76, 0.92], [1, 1, 1], gauss(px - 7.4, 0.9 + t));
  return over(
    [blend(c, [0.3, 0.46, 0.66], smoothstep(8.6, 10.6, px)), run * (1 - smoothstep(-0.7, 0.6, d))],
    [[0.08, 0.17, 0.32], 0.55 * run * gauss(Math.max(0, d), 1.5)],
  );
});

/** Water at a point of a drop: n = its normal, 0 at the middle to 1 at the rim; it is dark above and bright below. */
const water = (nx: number, ny: number): Tone => {
  const r = Math.min(1, Math.hypot(nx, ny));
  const deep = blend([0.42, 0.56, 0.7], [0.92, 0.98, 1], smoothstep(-0.8, 0.7, ny + 0.35 * nx));
  let c = blend(deep, [0.14, 0.25, 0.38], 0.6 * smoothstep(0.76, 1, r));
  c = blend(c, [1, 1, 1], gauss(Math.hypot(nx + 0.34, ny + 0.36), 0.17));
  return [
    blend(c, [1, 1, 1], 0.5 * gauss(Math.hypot(nx - 0.32, ny - 0.5), 0.2)),
    mix(0.42, 0.88, r ** 2),
  ];
};

/** Four drops of 32 x 64 that hang from the top of their cell, from a small bead to one about to let go. */
const drops = draw("drops", 128, 64, (px, py) => {
  const i = Math.floor(px / 32);
  const [x, y] = [px - i * 32 - 16, py];
  const long = [17, 26, 38, 50][i] ?? 26;
  const fat = [7.5, 8, 8.4, 8.8][i] ?? 8;
  const at = long - fat;
  const neck = [6.5, 5, 3.4, 2.2][i] ?? 4;
  const half =
    y > at
      ? Math.sqrt(Math.max(0, fat * fat - (y - at) ** 2))
      : mix(neck, fat, smoothstep(0, at, y) ** 1.6) + 2.5 * gauss(y, 2.5);
  if (y > long + 4) return NOTHING;
  const out = y > at ? Math.hypot(x, y - at) - fat : Math.abs(x) - half;
  const cover = 1 - smoothstep(-0.6, 0.6, out);
  const tone = water(
    x / Math.max(half, 1),
    y > at ? (y - at) / fat : mix(-0.55, 0, y / Math.max(at, 1)),
  );
  return over([tone[0], tone[1] * cover], [[0.05, 0.1, 0.2], 0.28 * gauss(Math.max(0, out), 1.6)]);
});

/** Two splashes of 64: small crowns whose foot is at the lower edge. */
const splash = draw("splash", 128, 64, (px, py) => {
  const i = Math.floor(px / 64);
  const [x, y] = [px - i * 64 - 32, 60 - py];
  let out: Tone = [[0.9, 0.96, 1], 0.7 * gauss(y - 1.5, 1.6) * smoothstep(22, 10, Math.abs(x))];
  for (let k = 0; k < 7; k++) {
    const u = (k - 3) / 3;
    const far = (15 + 7 * hash(i, k)) * u;
    const up = (15 + 17 * hash(i + 2, k)) * (1 - 0.45 * u * u);
    // The path of a bead thrown up and out.
    const t = clamp01(y / up);
    const d = Math.abs(x - far * t ** 1.5);
    out = over(
      [
        [0.86, 0.94, 1],
        0.6 * (1 - t) ** 0.7 * gauss(d, 1.3) * smoothstep(0, 1, y) * smoothstep(up, up - 4, y),
      ],
      out,
    );
    const r = 1.7 + 1.3 * hash(i + 4, k);
    const [bx, by] = [(x - far) / r, (up - y) / r];
    const b = Math.hypot(bx, by);
    if (b < 1.6) {
      const tone = water(bx, by);
      out = over([tone[0], tone[1] * (1 - smoothstep(0.75, 1.3, b))], out);
    }
  }
  return out;
});

/** A drop that runs down a face, with the trace it leaves above it. */
const trickle = draw("trickle", 16, 64, (px, py) => {
  const [x, y] = [px - 8 - 0.9 * Math.sin(py / 9), py];
  const d = Math.hypot(x / 3.6, (y - 54) / 5.4);
  const bead = water(x / 3.6, (y - 54) / 5.4);
  const run = smoothstep(0, 46, y) * smoothstep(58, 52, y);
  const trace: Tone = [
    blend([1, 1, 1], [0.35, 0.5, 0.68], smoothstep(-1, 1.6, x)),
    0.62 * run * (1 - smoothstep(1.2, 2.4, Math.abs(x))),
  ];
  return over([bead[0], bead[1] * (1 - smoothstep(0.86, 1.12, d))], trace);
});

type Bead = readonly [x: number, y: number, r: number];
const beads = (tones: readonly Bead[], x: number, y: number, wrap: number): Tone => {
  let out = NOTHING;
  for (const [bx, by, r] of tones) {
    const dx = wrap > 0 ? mod(x - bx + wrap / 2, wrap) - wrap / 2 : x - bx;
    const [u, v] = [dx / r, (y - by) / (r * 0.92)];
    const d = Math.hypot(u, v);
    if (d > 1.7) continue;
    const tone = water(u, v);
    const shadow: Tone = [
      [0.03, 0.06, 0.12],
      0.4 * gauss(Math.max(0, Math.hypot(u, v - 0.3) - 0.9), 0.25),
    ];
    out = over(
      over([tone[0], tone[1] * (1 - smoothstep(1 - 0.6 / r, 1 + 0.6 / r, d))], shadow),
      out,
    );
  }
  return out;
};

/** Two strips of 32 that repeat along x: the wet upper edge with its sheen, and beads for the lower one. */
const wet = (() => {
  const rows = [0, 1].map((row) =>
    Array.from({ length: 46 }, (_, k): Bead => {
      const r = 1.1 + 3 * hash(row + 30, k) ** 3;
      const far = 2 + 17 * hash(row + 31, k) ** 2;
      return [256 * hash(row + 32, k), row === 0 ? far : 31 - far, r];
    }),
  );
  return draw("wet", 256, 64, (px, py) => {
    const row = Math.floor(py / 32);
    const y = py - row * 32;
    const far = row === 0 ? y : 32 - y;
    const wave = 4 * noise(px / 32, row * 5 + 2, 8) + 2 * noise(px / 12.8, row * 5 + 4, 20);
    // A film of water that lights up along the edge and ends in a thin bright line.
    const shine =
      0.62 * gauss(far - 1.6, 1.3) +
      0.3 * smoothstep(5 + wave, 1, far) +
      0.26 * gauss(far - 6 - wave, 1.1);
    const film: Tone = [
      blend([0.72, 0.85, 0.97], [1, 1, 1], gauss(far - 1.6, 2)),
      shine * (row === 0 ? 1 : 0.55),
    ];
    const dark: Tone = [[0.05, 0.1, 0.18], 0.22 * smoothstep(14 + wave, 2, far)];
    return over(beads(rows[row] ?? [], px, y, 256), over(film, dark));
  });
})();

const wetRing = (() => {
  const R = LAYOUT.ringRadius * 256;
  const list = Array.from({ length: 52 }, (_, k): Bead => {
    const a = TAU * hash(1, k + 300);
    const r = R - 2 - 20 * hash(2, k + 300) ** 1.5;
    return [128 + r * Math.cos(a), 128 + r * Math.sin(a), 1.3 + 3.2 * hash(3, k + 300) ** 3];
  });
  return draw("wet-ring", 256, 256, (px, py) => {
    const [x, y] = [px - 128, py - 128];
    const r = Math.hypot(x, y);
    if (r > R + 3 || r < R - 34) return NOTHING;
    const far = R - r;
    const up = Math.cos(Math.atan2(x, -y) + 0.55);
    const shine =
      (0.8 * gauss(far - 4, 1.7) + 0.4 * gauss(far - 9, 2.6)) * smoothstep(0.05, 0.95, up) +
      0.35 * gauss(far - 3, 1.4) * smoothstep(-0.6, -1, up);
    const film: Tone = [[0.95, 0.985, 1], shine * smoothstep(-1, 1, far)];
    return over(beads(list, px, py, 0), film);
  });
})();

/** Blown sand: a few grains drawn long by their speed, each with a dark lower side. */
const grain = draw("grain", 64, 16, (px, py) => {
  let out = NOTHING;
  for (let k = 0; k < 6; k++) {
    const [y, end, long] = [2.5 + 10 * hash(k, 1), 28 + 32 * hash(k, 2), 14 + 20 * hash(k, 3)];
    const t = clamp01((px - end + long) / long);
    const run = px <= end ? t ** 1.1 : gauss(px - end, 1.1);
    const thick = 0.7 + 0.9 * hash(k, 5) * t;
    out = over([[0.3, 0.17, 0.05], 0.5 * run * gauss(py - y - 1.1, 1.2)], out);
    out = over(
      [
        blend([0.74, 0.5, 0.24], [1, 0.9, 0.66], hash(k, 4) * t),
        run * (1 - smoothstep(thick - 0.4, thick + 0.7, Math.abs(py - y))),
      ],
      out,
    );
  }
  return out;
});

/** Sand that trickles off an edge: a thin stream of grains that thins out. */
const stream = draw(
  "stream",
  32,
  128,
  (px, py) => {
    const t = py / 128;
    const mid = 16 + 1.4 * Math.sin(py / 15);
    const half = 1.6 + 4.2 * t;
    const dense = (1 - t) ** 0.8 * gauss((px - mid) / half, 0.62);
    const speck = hash(Math.floor(px * 1.1), Math.floor(py / 1.7));
    const c = blend(
      SAND.dark,
      SAND.light,
      0.3 + 0.7 * hash(Math.floor(py / 1.7), Math.floor(px * 1.1)),
    );
    return [c, speck < dense * 1.15 ? 0.95 : 0.35 * dense];
  },
  40,
);

/** Dust, laid like frost: eight corners of 64 with a small heap, then four strips of 32 that repeat along x. */
const dust = draw(
  "dust",
  256,
  256,
  (px, py) => {
    const tone = (x: number, y: number, thick: number): Tone => {
      const g = hash(Math.floor(x), Math.floor(y) + 77);
      const c = blend(SAND.dark, SAND.light, 0.42 + 0.42 * cloud(x / 7, y / 5) + 0.3 * (g - 0.5));
      return [c, g < thick * 1.5 ? clamp01(0.35 + thick) : 0.72 * thick];
    };
    if (py < 128) {
      const [col, row] = [Math.floor(px / 64), Math.floor(py / 64)];
      const [x, y] = [px - col * 64, py - row * 64];
      const i = row * 4 + col;
      const slope = 1 - (x / 58 + y / 40 + 0.45 * (noise(x / 9, y / 9 + i * 8) - 0.5));
      const film = 0.5 * Math.exp(-Math.min(x, y) / 5) * smoothstep(62, 25, Math.max(x, y));
      return tone(px, py, clamp01(Math.max(0.92 * smoothstep(-0.05, 0.42, slope), film)));
    }
    const row = Math.floor((py - 128) / 32);
    const y = py - 128 - row * 32;
    const reach = 3 + 10 * noise(px / 32, row * 7 + 3, 8) * noise(px / 12.8, row * 7 + 5, 20) * 2;
    return tone(px, py, 0.72 * smoothstep(reach + 5, 0, y));
  },
  32,
);

const dustRing = draw(
  "dust-ring",
  256,
  256,
  (px, py) => {
    const R = LAYOUT.ringRadius * 256;
    const [x, y] = [px - 128, py - 128];
    const far = R - Math.hypot(x, y);
    if (far < -3 || far > 30) return NOTHING;
    // It gathers in the lower bend.
    const low = smoothstep(0.2, 1, Math.cos(Math.atan2(x, y) + 0.2));
    const reach = 5 + 10 * low + 9 * cloud(px / 15, py / 15);
    const thick = (0.45 + 0.45 * low) * smoothstep(reach, 0, far) * smoothstep(-1.5, 1, far);
    const g = hash(Math.floor(px), Math.floor(py) + 77);
    const c = blend(SAND.dark, SAND.light, 0.4 + 0.42 * cloud(px / 7, py / 5) + 0.3 * (g - 0.5));
    return [c, g < thick * 1.5 ? clamp01(0.35 + thick) : 0.72 * thick];
  },
  32,
);

export const DRAWINGS: readonly Drawing[] = [
  caps("snow-cap", SNOW),
  arcs("snow-arc", SNOW),
  frost,
  frostRing,
  icicles,
  flakes,
  streak,
  drops,
  splash,
  trickle,
  wet,
  wetRing,
  caps("sand-cap", SAND),
  arcs("sand-arc", SAND),
  dust,
  dustRing,
  grain,
  stream,
];

const fileOf = (d: Drawing) => `${d.name}.png`;

export function build(): number {
  mkdirSync(OUT, { recursive: true });
  let bytes = 0;
  for (const d of DRAWINGS) {
    const file = packPng(d.w, d.h, d.pixels());
    writeFileSync(join(OUT, fileOf(d)), file);
    bytes += file.length;
  }
  for (const name of readdirSync(OUT))
    if (/\.(png|tga|blp)$/.test(name) && !DRAWINGS.some((d) => fileOf(d) === name))
      unlinkSync(join(OUT, name));
  return bytes;
}

/** What is wrong with the files, and how many bytes they take. Pixels count, not bytes: zlib versions differ. */
export function check(): { problems: string[]; bytes: number } {
  const problems: string[] = [];
  let bytes = 0;
  for (const d of DRAWINGS) {
    const path = join(OUT, fileOf(d));
    if (!existsSync(path)) {
      problems.push(`${path} is missing`);
      continue;
    }
    const file = new Uint8Array(readFileSync(path));
    bytes += file.length;
    const { width, height, rgba } = decodePng(file);
    const want = d.pixels();
    if (width !== d.w || height !== d.h || !rgba.every((v, i) => v === want[i]))
      problems.push(`${path} is stale`);
  }
  for (const name of existsSync(OUT) ? readdirSync(OUT) : [])
    if (!name.startsWith(".") && !DRAWINGS.some((d) => fileOf(d) === name))
      problems.push(`${join(OUT, name)} is not drawn by this script`);
  if (bytes > BUDGET) problems.push(`the files take ${bytes} bytes, more than ${BUDGET}`);
  return { problems, bytes };
}

if (import.meta.main) {
  const command = process.argv[2];
  if (command === "build") console.log(`weather: ${DRAWINGS.length} files, ${build()} bytes`);
  else if (command === "check") {
    const { problems, bytes } = check();
    for (const problem of problems)
      console.error(`weather: ${problem}; run bun scripts/frame-art-textures.ts build`);
    if (problems.length > 0) process.exit(1);
    console.log(`weather check: OK (${bytes} bytes)`);
  } else if (command === "sheet") (await import("./frame-art-sheet.ts")).sheet();
  else {
    console.error("usage: bun scripts/frame-art-textures.ts build | check | sheet");
    process.exit(1);
  }
}
