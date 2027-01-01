#!/usr/bin/env bun
/**
 * The textures Lustre ships, drawn by code (our own work, ADR-0021, ADR-0048, ADR-0051, ADR-0103).
 *
 *   bun run textures:build    write every texture into addons/Lustre/Textures/, plus Manifest.lua (the
 *                             list Lua reads)
 *   bun run check:textures    fail when a texture or the manifest is missing or stale, or when the files
 *                             exceed the budget
 *
 * The files have a budget (BUDGET_MIB). The planning check sums 18 + 4 x w x h over the TGA list and stops
 * before anything is drawn when the plan is over budget. How well a PNG packs is only known once it is
 * drawn, so outputs() counts the finished files as well.
 *
 * There are three kinds of file:
 *   - TGA textures, drawn in this file: the older bar textures and what the animations draw with.
 *   - Pictures, drawn by files of their own: border shading (border-textures.ts, glass-textures.ts,
 *     metal-textures.ts), portrait rings (ring-textures.ts, stud-textures.ts) and portrait images
 *     (ornament-textures.ts), the newer bar textures (bar-textures.ts, sharp-textures.ts, wisps.ts,
 *     futhark-runes.ts, arcane-circle.ts and moonscript-strip.ts, ADR-0110) and the light of the 3D looks
 *     (bar-lights.ts, ADR-0116), the icons and frame of the Info Bar (info-bar-icons.ts, info-bar-looks.ts,
 *     ADR-0139), and the shapes of Day and Night (day-arc-textures.ts, ADR-0143). Most hold more than one shape in alpha, so they make their own pixels, and
 *     they ship as PNG, a fifth of the TGA's size or less. DaylightUI, which Lustre needs, draws its own
 *     frames from PNG files on this client.
 *   - Pinned pictures are not drawn here: the file in Textures/ is the source, and pinned-textures.json
 *     holds its SHA-256. They are the realistic portrait images, the class circles, the arrows
 *     and the realistic bar textures (see
 *     pinned-textures.ts). A build never changes or removes one.
 *
 * Textures/metal/ holds colors of a V2 gradient pack, so it has its own license and NOTICE.md.
 *
 * The idea: most TGA textures are white shapes whose strength lives in the alpha channel. The game tints
 * them at run time with Texture:SetVertexColor, and stacks shading on top with a blend mode, so one small
 * set serves every color and gradient.
 *
 * WoW has no overlay blend: BLEND mixes by alpha, ADD can only lighten, MOD can only darken. One BLEND
 * picture can still do both, black where it darkens and white where it lightens (kind "relief").
 *
 * The one exception is kind "bar" (ADR-0048): an opaque gray strip (RGB = gray, alpha 255), because a bar
 * takes one LibSharedMedia statusbar texture with SetStatusBarTexture and tints it.
 *
 * TGA files are uncompressed 32-bit (BGRA, 8 alpha bits, bottom-left origin), every side a power
 * of two. Output is deterministic: the same script writes the same bytes on every machine. Edges
 * are anti-aliased by supersampling each pixel on a 4 by 4 grid unless a texture says otherwise.
 *
 * Every texture here is drawn from a description in research 20 with the building blocks below;
 * nothing is traced or sampled from another AddOn's art.
 */
import {
  existsSync,
  mkdirSync,
  readdirSync,
  readFileSync,
  statSync,
  unlinkSync,
  writeFileSync,
} from "node:fs";
import { dirname, join, resolve } from "node:path";
import { ARCANE_CIRCLE_PICTURE } from "./arcane-circle.ts";
import { LIGHT_PICTURES } from "./bar-lights.ts";
import { BAR_H, BAR_W, LIGHTS, STRIP_PICTURES } from "./bar-textures.ts";
import { BORDER_PICTURES } from "./border-textures.ts";
import { packProblems } from "./circles/pack.ts";
import { ARC_PICTURES } from "./day-arc-textures.ts";
import { RUNES_PICTURE } from "./futhark-runes.ts";
import { GLASS_PICTURES } from "./glass-textures.ts";
import { ICON_PICTURES } from "./info-bar-icons.ts";
import { LOOK_PICTURES } from "./info-bar-looks.ts";
import { METAL_PICTURES, metalTexts } from "./metal-textures.ts";
import { MOONSCRIPT_PICTURE } from "./moonscript-strip.ts";
import { ORNAMENT_PICTURES } from "./ornament-textures.ts";
import { isPinnedPath, PINNED, pinnedProblem } from "./pinned-textures.ts";
import { decodePng, packPng } from "./png.ts";
import { RING_PICTURES } from "./ring-textures.ts";
import { SHARP_PICTURES } from "./sharp-textures.ts";
import { STUD_PICTURES } from "./stud-textures.ts";
import {
  clamp01,
  gauss,
  mix,
  mod,
  type Picture,
  sdSegment,
  smoothstep,
  TAU,
} from "./texture-kit.ts";
import { WISPS_PICTURE } from "./wisps.ts";

/** Where the files go. */
export const OUT_DIR = resolve(import.meta.dir, "..", "addons", "Lustre", "Textures");
export const MANIFEST_FILE = "Manifest.lua";

/**
 * The budget in MiB: what the files take, and a little room. It was 1.125, then 2 with the first
 * borders, portrait rings and portrait images, then 5.7 with the circles of all nine classes, and 6.85 while
 * the 3D looks were 177 copies of the bar textures. Six pictures of light do that now (ADR-0116),
 * which made it 5.95 until the five soft bar textures came back (three of them are TGA files and take most of
 * the room): 5.98. The Info Bar's icons and its frame took it to 6.2 (ADR-0141); the shapes of
 * Day and Night fit in (ADR-0143), and the narrow circles took it to 7.07 (ADR-0148). The 14 realistic bar
 * textures take 0.74, which made it 7.73; the bent borders of Day and Night and the cut gems of the arrows made it
 * 7.82; the drake for the corner of a tooltip made it 7.84. The realistic looks of the Info Bar and the scenes of Day and Night have budgets of their own (info-bar-art.test.ts, day-arc.test.ts). The game loads a file only when it is shown.
 */
const BUDGET_MIB = 7.84;
/** The budget in bytes. */
export const BUDGET = Math.floor(BUDGET_MIB * 1024 * 1024);

/**
 * kind says how a texture is meant to be used: fill (BLEND, tinted), highlight (ADD, white) or bar (an
 * opaque gray strip, BLEND). lsm lists the LibSharedMedia types it suits; Lustre registers only the bars.
 */
export type Kind = "fill" | "highlight" | "bar";
export type LsmType = "background" | "statusbar";
/** A function of a point; x, y in texels from the top-left, at pixel centres. Returns 0..1. */
export type Shape = (x: number, y: number) => number;

type TextureBase = {
  name: string;
  width: number;
  height: number;
  /**
   * The texture repeats seamlessly: true along both axes, "x" or "y" along one. The manifest says
   * tile = true for all three; the seam test checks the axes named here.
   */
  tile?: boolean | "x" | "y";
  lsm: readonly LsmType[];
  /** When true, the shape is sampled once at the pixel centre instead of supersampled (noise). */
  point?: boolean;
  /** Supersampling grid per side (default 4); ignored when point is set. */
  samples?: number;
  /** A flipbook sheet: its cell size in texels and its frame count, written to the manifest. */
  sheet?: { cell: number; frames: number };
};
/** Every kind but bar: white RGB, the shape in alpha. */
type AlphaTexture = TextureBase & { kind: Exclude<Kind, "bar">; alpha: Shape };
/** Kind bar: the shape is the gray level; alpha is always 255. */
type BarTexture = TextureBase & { kind: "bar"; gray: Shape };
export type Texture = AlphaTexture | BarTexture;

const fract = (v: number): number => v - Math.floor(v);

/** mulberry32: a tiny seeded PRNG, so the noise is the same every run. */
export function mulberry32(seed: number): () => number {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

/** The smallest power of two that is at least n. */
export function pow2(n: number): number {
  let p = 1;
  while (p < n) p *= 2;
  return p;
}

// =================================================================================================
// Building blocks (ADR-0048), all our own and deterministic. A Field takes u, v in texture space
// (0..1 across the texture) and returns 0..1. The noise fields are periodic in u and v with period
// 1, because their lattices wrap, so anything built only from them tiles.
// =================================================================================================

export type Field = (u: number, v: number) => number;

/** An integer hash of a lattice point and a seed, as 0..1. */
export function hash2(x: number, y: number, seed: number): number {
  let h =
    Math.imul(x | 0, 0x27d4eb2d) ^ Math.imul(y | 0, 0x165667b1) ^ Math.imul(seed | 0, 0x9e3779b1);
  h = Math.imul(h ^ (h >>> 15), 0x85ebca6b);
  h = Math.imul(h ^ (h >>> 13), 0xc2b2ae35);
  h ^= h >>> 16;
  return (h >>> 0) / 4294967296;
}

const quintic = (t: number): number => t * t * t * (t * (t * 6 - 15) + 10);

/**
 * Value noise on a lattice of px by py cells that wraps, so it tiles: smooth (quintic)
 * interpolation of one hashed value per lattice point.
 */
export function valueNoise(px: number, py: number, seed: number): Field {
  return (u, v) => {
    const x = u * px;
    const y = v * py;
    const x0 = Math.floor(x);
    const y0 = Math.floor(y);
    const fx = quintic(x - x0);
    const fy = quintic(y - y0);
    const ix0 = mod(x0, px);
    const ix1 = mod(x0 + 1, px);
    const iy0 = mod(y0, py);
    const iy1 = mod(y0 + 1, py);
    const a = hash2(ix0, iy0, seed);
    const b = hash2(ix1, iy0, seed);
    const c = hash2(ix0, iy1, seed);
    const d = hash2(ix1, iy1, seed);
    return a + (b - a) * fx + (c - a) * fy + (a - b - c + d) * fx * fy;
  };
}

/** Fractal noise: `octaves` value-noise layers, each with twice the cells and `gain` the weight. */
export function fbm(octaves: number, px: number, py: number, seed: number, gain = 0.5): Field {
  const layers: Field[] = [];
  let norm = 0;
  let amp = 1;
  for (let i = 0; i < octaves; i++) {
    layers.push(valueNoise(px * 2 ** i, py * 2 ** i, seed + i * 101));
    norm += amp;
    amp *= gain;
  }
  return (u, v) => {
    let sum = 0;
    let a = 1;
    for (const layer of layers) {
      sum += a * layer(u, v);
      a *= gain;
    }
    return sum / norm;
  };
}

/** Ridged fractal noise: each octave folded to 1 - |2n - 1| and squared, so ridges are sharp. */
export function ridged(octaves: number, px: number, py: number, seed: number, gain = 0.5): Field {
  const layers: Field[] = [];
  let norm = 0;
  let amp = 1;
  for (let i = 0; i < octaves; i++) {
    layers.push(valueNoise(px * 2 ** i, py * 2 ** i, seed + i * 131));
    norm += amp;
    amp *= gain;
  }
  return (u, v) => {
    let sum = 0;
    let a = 1;
    for (const layer of layers) {
      const r = 1 - Math.abs(2 * layer(u, v) - 1);
      sum += a * r * r;
      a *= gain;
    }
    return sum / norm;
  };
}

/**
 * Periodic Voronoi on cx by cy cells: one jittered point per cell, the neighbouring cells' points
 * copied across the edges, so the pattern tiles. Returns the distances to the nearest point (f1)
 * and the second nearest (f2), in cell units; f2 - f1 is near 0 on cell edges.
 */
export function voronoi(
  cx: number,
  cy: number,
  seed: number,
  jitter = 0.85,
): (u: number, v: number) => { f1: number; f2: number } {
  return (u, v) => {
    const x = u * cx;
    const y = v * cy;
    const ix = Math.floor(x);
    const iy = Math.floor(y);
    let f1 = 9;
    let f2 = 9;
    for (let dy = -1; dy <= 1; dy++) {
      for (let dx = -1; dx <= 1; dx++) {
        const nx = ix + dx;
        const ny = iy + dy;
        const wx = mod(nx, cx);
        const wy = mod(ny, cy);
        const px = nx + 0.5 + jitter * (hash2(wx, wy, seed) - 0.5);
        const py = ny + 0.5 + jitter * (hash2(wx, wy, seed + 7) - 0.5);
        const d = Math.hypot(px - x, py - y);
        if (d < f1) {
          f2 = f1;
          f1 = d;
        } else if (d < f2) f2 = d;
      }
    }
    return { f1, f2 };
  };
}

/** Domain warp: samples `fn` at a point moved by the fields wx and wy (each 0..1, centred). */
export function warp(fn: Field, amount: number, wx: Field, wy: Field): Field {
  return (u, v) => fn(u + amount * (wx(u, v) - 0.5), v + amount * (wy(u, v) - 0.5));
}

/** Coverage of a shape from its distance: 1 inside, 0 outside, a 1-texel soft edge. */
const cover = (d: number, soft = 1): number => clamp01(0.5 - d / soft);

/** A Shape on a w by h texture from a Field: x, y in texels become u, v. */
function uv(w: number, h: number, f: Field): Shape {
  return (x, y) => f(x / w, y / h);
}

type Segment = readonly [number, number, number, number];

/** The distance from a point to the nearest of a list of segments. */
function nearest(segments: readonly Segment[], x: number, y: number): number {
  let best = Number.POSITIVE_INFINITY;
  for (const [ax, ay, bx, by] of segments) {
    const d = sdSegment(x, y, ax, ay, bx, by);
    if (d < best) best = d;
  }
  return best;
}

/** Midpoint displacement from a to b: `levels` halvings, each moving the midpoints sideways. */
function lightning(
  random: () => number,
  ax: number,
  ay: number,
  bx: number,
  by: number,
  amplitude: number,
  levels: number,
): Segment[] {
  let points: [number, number][] = [
    [ax, ay],
    [bx, by],
  ];
  let amp = amplitude;
  for (let l = 0; l < levels; l++) {
    const next: [number, number][] = [];
    for (let i = 0; i < points.length - 1; i++) {
      const [px, py] = points[i] as [number, number];
      const [qx, qy] = points[i + 1] as [number, number];
      const len = Math.hypot(qx - px, qy - py) || 1;
      const off = (random() - 0.5) * 2 * amp;
      next.push(
        [px, py],
        [(px + qx) / 2 + (-(qy - py) / len) * off, (py + qy) / 2 + ((qx - px) / len) * off],
      );
    }
    next.push(points[points.length - 1] as [number, number]);
    points = next;
    amp *= 0.55;
  }
  const segments: Segment[] = [];
  for (let i = 0; i < points.length - 1; i++) {
    const [px, py] = points[i] as [number, number];
    const [qx, qy] = points[i + 1] as [number, number];
    segments.push([px, py, qx, qy]);
  }
  return segments;
}

/** A hexagonal lattice as Voronoi: nx by ny tiling rectangles (3 by sqrt 3 hex units each). */
function hexEdges(nx: number, ny: number): Field {
  const W = 3 * nx;
  const H = Math.sqrt(3) * ny;
  const centres: [number, number][] = [];
  for (let j = 0; j < ny; j++) {
    for (let i = 0; i < nx; i++) {
      centres.push([3 * i, Math.sqrt(3) * j], [3 * i + 1.5, Math.sqrt(3) * (j + 0.5)]);
    }
  }
  // Returns the distance to the nearest cell edge, in hex units (an edge is at 0).
  return (u, v) => {
    const x = u * W;
    const y = v * H;
    let f1 = 99;
    let f2 = 99;
    for (const [cx, cy] of centres) {
      for (const oy of [-H, 0, H]) {
        for (const ox of [-W, 0, W]) {
          const d = Math.hypot(cx + ox - x, cy + oy - y);
          if (d < f1) {
            f2 = f1;
            f1 = d;
          } else if (d < f2) f2 = d;
        }
      }
    }
    return (f2 - f1) / 2;
  };
}

/** A flipbook: frame i is drawn by fn(local x, local y, t = i / frames) in its cell, row by row. */
function flipbook(
  width: number,
  cell: number,
  frames: number,
  fn: (x: number, y: number, t: number) => number,
): Shape {
  const cols = width / cell;
  return (x, y) => {
    const i = Math.floor(y / cell) * cols + Math.floor(x / cell);
    if (i >= frames) return 0;
    return fn(x - Math.floor(x / cell) * cell, y - Math.floor(y / cell) * cell, i / frames);
  };
}

// -------------------------------------------------------------------------------------------------
// Bar textures, kind "bar" (15): opaque gray, tinted by multiply, registered as statusbar.
// -------------------------------------------------------------------------------------------------

/** A smooth strip: gray from a function of the height alone (v is 0 at the top). */
function smoothBar(name: string, g: (v: number) => number): BarTexture {
  return {
    name,
    width: 8,
    height: 64,
    kind: "bar",
    tile: "x",
    lsm: ["statusbar"],
    gray: (_x, y) => g(y / 64),
  };
}

/** A 256 by 32 strip that tiles along x, drawn from a Field. */
function stripBar(name: string, field: Field, point = true): BarTexture {
  return {
    name,
    width: BAR_W,
    height: BAR_H,
    kind: "bar",
    tile: "x",
    point,
    lsm: ["statusbar"],
    gray: uv(BAR_W, BAR_H, field),
  };
}

/**
 * A small tile, width by height texels, as whole repeats on a strip of 256 by 32. DaylightUI stretches a
 * texture over the bar and never repeats it, so a tile alone would be smeared.
 */
function tiledBar(name: string, width: number, height: number, gray: Shape): BarTexture {
  return {
    name,
    width: BAR_W,
    height: BAR_H,
    kind: "bar",
    tile: true,
    lsm: ["statusbar"],
    gray: (x, y) => gray(x % width, y % height),
  };
}

const BARS: readonly Texture[] = [
  smoothBar("flat", () => 1),
  smoothBar("soft", (v) => mix(1, 0.8, smoothstep(0, 1, v))),
  smoothBar("gloss", (v) => {
    const top = v < 0.5 ? mix(1, 0.9, smoothstep(0, 0.48, v)) : 0.76;
    return clamp01(top + 0.08 * smoothstep(0.6, 1, v) - 0.02 * gauss(v - 0.5, 0.02));
  }),
  smoothBar(
    "matte",
    (v) => 0.86 + 0.06 * Math.cos(Math.PI * (v - 0.35)) - 0.06 * smoothstep(0.7, 1, v),
  ),
  // Carbon weave: a 4-texel checker of half-sine ramps, alternating direction.
  tiledBar("carbon", 16, 16, (x, y) => {
    const i = Math.floor(x / 4);
    const j = Math.floor(y / 4);
    const t = (i + j) % 2 === 0 ? (x % 4) / 4 : (y % 4) / 4;
    return 0.55 + 0.4 * Math.sin(Math.PI * t);
  }),
  // Soft 45-degree stripes, period 16.
  tiledBar(
    "stripes",
    32,
    32,
    (x, y) => 0.78 + 0.22 * smoothstep(0.35, 0.65, 0.5 + 0.5 * Math.sin((TAU * (x + y)) / 16)),
  ),
  // Hexagon cells with dark edges.
  tiledBar(
    "honeycomb",
    64,
    32,
    uv(
      64,
      32,
      (() => {
        const edges = hexEdges(4, 2);
        return (u, v) => {
          const e = edges(u, v);
          return 0.62 + 0.3 * smoothstep(0.04, 0.12, e) + 0.06 * smoothstep(0.12, 0.6, e);
        };
      })(),
    ),
  ),
  // Liquid: domain-warped fbm in horizontal bands.
  stripBar(
    "liquid",
    (() => {
      const wx = fbm(3, 4, 1, 0x11a1);
      const wy = fbm(3, 4, 1, 0x11a2);
      const base = warp(fbm(4, 4, 1, 0x11a3), 0.35, wx, wy);
      return (u, v) => {
        const band = 0.5 + 0.5 * Math.sin(TAU * (v * 2.2 + 0.9 * base(u, v)));
        return clamp01(0.66 + 0.3 * band * band + 0.06 * (1 - v));
      };
    })(),
  ),
  // Marble: veins from a sine through warped fbm.
  stripBar(
    "marble",
    (() => {
      const n = fbm(5, 4, 1, 0x3a7b);
      return (u, v) => {
        const s = Math.sin(TAU * (u * 2 + v * 0.6) + 7 * n(u, v));
        const vein = (1 - Math.abs(s)) ** 6;
        return clamp01(0.96 - 0.38 * vein + 0.04 * n(u * 2, v));
      };
    })(),
  ),
  // Wood: rings bent by fbm, with fine grain along x.
  stripBar(
    "wood",
    (() => {
      const bend = fbm(3, 2, 1, 0x00d1);
      const grain = fbm(3, 2, 8, 0x00d2);
      return (u, v) => {
        const ring = fract(v * 3 + 1.4 * bend(u, v));
        return clamp01(
          0.62 +
            0.22 * smoothstep(0, 0.85, ring) -
            0.12 * smoothstep(0.85, 1, ring) +
            0.12 * (grain(u, v) - 0.5),
        );
      };
    })(),
  ),
  // Riveted plate: brushed panels 64 texels wide with seams and domed rivets.
  stripBar(
    "plate",
    (() => {
      const brush = fbm(3, 4, 16, 0x9a7e);
      return (u, v) => {
        const x = u * BAR_W;
        const y = v * BAR_H;
        let g = 0.78 + 0.08 * brush(u, v);
        const px = mod(x, 64);
        if (px < 1) g = 0.5;
        else if (px < 2) g = 0.94;
        for (const [rx, ry] of [
          [7, 6],
          [57, 6],
          [7, 26],
          [57, 26],
        ] as const) {
          const dx = px - rx;
          const dy = y - ry;
          const r = Math.hypot(dx, dy);
          if (r < 2.6) g = 0.72 + 0.28 * clamp01(0.6 - (dx + dy) / 4);
          else if (r < 3.6) g = Math.min(g, 0.6 + 0.2 * (r - 2.6));
        }
        return clamp01(g);
      };
    })(),
    false,
  ),
  // Fire: warped fbm tongues rising from a bright base.
  stripBar(
    "fire",
    (() => {
      const wx = fbm(3, 8, 1, 0xf1a1);
      const n = warp(fbm(4, 8, 1, 0xf1a2), 0.25, wx, wx);
      return (u, v) => {
        const flame = smoothstep(0.25, 0.85, n(u, v) * 0.9 + v * 0.75 - 0.15);
        return clamp01(0.34 + 0.66 * flame);
      };
    })(),
  ),
  // Arcane: nebula clouds with star points.
  stripBar(
    "arcane",
    (() => {
      const wx = fbm(3, 4, 1, 0xa2c1);
      const cloud = warp(fbm(5, 4, 1, 0xa2c2), 0.5, wx, wx);
      return (u, v) => {
        const x = u * BAR_W;
        const y = v * BAR_H;
        const cx = Math.floor(x / 8);
        const cy = Math.floor(y / 8);
        let star = 0;
        if (hash2(mod(cx, 32), cy, 0xa2c3) > 0.8) {
          const sx = cx * 8 + 1 + 6 * hash2(mod(cx, 32), cy, 0xa2c4);
          const sy = cy * 8 + 1 + 6 * hash2(mod(cx, 32), cy, 0xa2c5);
          star = gauss(Math.hypot(x - sx, y - sy), 0.7);
        }
        return clamp01(0.5 + 0.42 * smoothstep(0.3, 0.75, cloud(u, v)) + 0.5 * star);
      };
    })(),
  ),
  // Shadow: void smoke, twice domain-warped fbm, dark.
  stripBar(
    "shadow",
    (() => {
      const a = fbm(4, 4, 1, 0x5ad1);
      const b = fbm(4, 4, 1, 0x5ad2);
      const inner = warp(fbm(5, 4, 1, 0x5ad3), 0.6, a, b);
      const outer = warp(inner, 0.4, b, a);
      return (u, v) => clamp01(0.3 + 0.55 * smoothstep(0.3, 0.75, outer(u, v)));
    })(),
  ),
  // Holy: light rays falling from the top edge.
  stripBar(
    "holy",
    (() => {
      const random = mulberry32(0x401f);
      const waves = [3, 5, 7, 11, 13, 17].map((k) => ({
        k,
        phase: random() * TAU,
        amp: 0.5 + random() * 0.5,
      }));
      const total = waves.reduce((s, w) => s + w.amp, 0);
      return (u, v) => {
        let rays = 0;
        for (const w of waves)
          rays += w.amp * (0.5 + 0.5 * Math.cos(TAU * w.k * (u + 0.12 * v) + w.phase));
        const r = (rays / total) ** 3;
        return clamp01(0.72 + 0.28 * r * (1 - v) ** 1.2 + 0.06 * (1 - v) ** 3);
      };
    })(),
  ),
];

// -------------------------------------------------------------------------------------------------
// What the animations draw with (19).
// -------------------------------------------------------------------------------------------------

/** A white texture whose alpha is a Field. */
function sprite(
  name: string,
  width: number,
  height: number,
  kind: AlphaTexture["kind"],
  field: Field,
  extra: Partial<TextureBase> = {},
): Texture {
  return {
    name,
    width,
    height,
    kind,
    lsm: [],
    point: true,
    alpha: uv(width, height, field),
    ...extra,
  };
}

/** A centred radial sprite: fn(distance from centre in texels, angle), sampled once per texel. */
function radial(name: string, size: number, fn: (r: number, a: number) => number): Texture {
  const c = size / 2;
  return {
    name,
    width: size,
    height: size,
    kind: "highlight",
    lsm: [],
    samples: 1,
    alpha: (x, y) => fn(Math.hypot(x - c, y - c), Math.atan2(y - c, x - c)),
  };
}

const BG: readonly LsmType[] = ["background"];

/** The flipbook sheet's cell size in texels, and its middle. */
const CELL = 32;
const C = CELL / 2;

const EFFECTS: readonly Texture[] = [
  // A hot core over a wide skirt: soft-radial has no hot centre.
  {
    name: "glow-core",
    width: 32,
    height: 32,
    kind: "highlight",
    lsm: [],
    alpha: (x, y) => {
      const r = Math.hypot(x - 16, y - 16);
      return clamp01(0.75 * Math.exp(-r / 1.6) + 0.45 * gauss(r, 6)) * smoothstep(16, 13, r);
    },
  },
  // A soft vertical band, bright in the middle, for sweeps moved by a Translation animation.
  {
    name: "sheen-band",
    width: 64,
    height: 8,
    kind: "highlight",
    lsm: [],
    alpha: (x) => gauss(x - 32, 9) * smoothstep(32, 26, Math.abs(x - 32)),
  },
  // A soft wavy front line (two sine periods tall) that tiles vertically, for a moving edge.
  {
    name: "wave-edge",
    width: 8,
    height: 64,
    kind: "highlight",
    tile: "y",
    lsm: [],
    alpha: (x, y) => {
      const front = 4 + 1.6 * Math.sin((TAU * 2 * y) / 64) + 0.6 * Math.sin((TAU * 4 * y) / 64 + 1);
      return gauss(x - front, 1.1);
    },
  },
  // Streaky noise, long along x, for scrolling flows; tiles both ways.
  {
    name: "flow-noise",
    width: 128,
    height: 16,
    kind: "fill",
    tile: true,
    point: true,
    lsm: [],
    alpha: uv(
      128,
      16,
      (() => {
        const n = fbm(4, 4, 2, 0xf10e);
        return (u, v) => smoothstep(0.25, 0.8, n(u, v));
      })(),
    ),
  },
  // A four-point sparkle: a small core and two thin rays.
  {
    name: "twinkle",
    width: 16,
    height: 16,
    kind: "highlight",
    lsm: [],
    alpha: (x, y) => {
      const dx = Math.abs(x - 8);
      const dy = Math.abs(y - 8);
      const ray = (along: number, across: number) =>
        gauss(across, 0.55) * clamp01(1 - along / 7.5) ** 1.5;
      return clamp01(gauss(Math.hypot(dx, dy), 1.3) + ray(dx, dy) + ray(dy, dx));
    },
  },
  // White centre to clear edge, smooth: radial gradients, glows, the blobs of a mesh gradient.
  {
    name: "soft-radial",
    width: 128,
    height: 128,
    kind: "fill",
    lsm: ["background"],
    alpha: (x, y) => {
      const dx = (x - 64) / 64;
      const dy = (y - 64) / 64;
      const d2 = dx * dx + dy * dy;
      return d2 >= 1 ? 0 : (1 - d2) * (1 - d2);
    },
  },
  sprite(
    "flow-noise-wide",
    256,
    32,
    "fill",
    (() => {
      const n = fbm(5, 4, 2, 0xf10f);
      return (u, v) => smoothstep(0.25, 0.8, n(u, v));
    })(),
    { tile: true, lsm: BG },
  ),
  sprite(
    "light-net",
    128,
    128,
    "highlight",
    (() => {
      const wx = fbm(2, 4, 4, 0x1e71);
      const wy = fbm(2, 4, 4, 0x1e72);
      const cells = voronoi(6, 6, 0x1e73);
      const net: Field = (u, v) => {
        const { f1, f2 } = cells(u, v);
        return Math.exp(-(f2 - f1) * 14);
      };
      return warp(net, 0.08, wx, wy);
    })(),
    { tile: true, lsm: BG },
  ),
  sprite(
    "rime",
    256,
    32,
    "highlight",
    (() => {
      const random = mulberry32(0x41e3);
      const segments: Segment[] = [];
      for (let k = 0; k < 26; k++) {
        const x0 = (k + random() * 0.8) * (256 / 26);
        const angle = Math.PI / 2 + (random() - 0.5) * 0.7;
        const length = 8 + random() * 16;
        const x1 = x0 + Math.cos(angle) * length;
        const y1 = Math.sin(angle) * length;
        segments.push([x0, 0, x1, y1]);
        const branches = 2 + Math.floor(random() * 3);
        for (let b = 0; b < branches; b++) {
          const t = 0.25 + random() * 0.6;
          const bx = x0 + (x1 - x0) * t;
          const by = y1 * t;
          const side = random() < 0.5 ? -1 : 1;
          const ba = angle + side * (0.9 + random() * 0.3);
          const bl = (1 - t) * length * (0.4 + random() * 0.3);
          segments.push([bx, by, bx + Math.cos(ba) * bl, by + Math.sin(ba) * bl]);
        }
      }
      const haze = fbm(3, 8, 1, 0x41e4);
      return (u, v) => {
        const x = u * 256;
        const y = v * 32;
        let d = Number.POSITIVE_INFINITY;
        for (const ox of [0, -256, 256]) d = Math.min(d, nearest(segments, x + ox, y));
        return clamp01(cover(d - 0.6, 0.8) * (1 - 0.6 * v) + 0.35 * haze(u, v) * (1 - v) ** 2);
      };
    })(),
    { tile: "x", lsm: BG },
  ),
  sprite(
    "spark-field",
    256,
    64,
    "highlight",
    (() => {
      const random = mulberry32(0x5a2c);
      const sparks = Array.from({ length: 70 }, () => ({
        x: random() * 256,
        y: random() * 64,
        s: 0.6 + random() * 1.1,
        a: 0.5 + random() * 0.5,
      }));
      const haze = fbm(4, 8, 2, 0x5a2d);
      return (u, v) => {
        const x = u * 256;
        const y = v * 64;
        let spark = 0;
        for (const s of sparks) {
          for (const oy of [0, -64, 64]) {
            for (const ox of [0, -256, 256]) {
              const dx = x - s.x - ox;
              const dy = y - s.y - oy;
              if (Math.abs(dx) < 6 && Math.abs(dy) < 6)
                spark = Math.max(spark, s.a * gauss(Math.hypot(dx, dy), s.s));
            }
          }
        }
        return clamp01(spark + 0.3 * smoothstep(0.35, 0.8, haze(u, v)) * v);
      };
    })(),
    { tile: "x", lsm: BG },
  ),
  sprite(
    "ice-veins",
    256,
    64,
    "highlight",
    (() => {
      const cells = voronoi(16, 4, 0x1ce5);
      const n = fbm(3, 8, 2, 0x1ce6);
      return (u, v) => {
        const { f1, f2 } = cells(u, v);
        return clamp01(Math.exp(-(f2 - f1) * 22) + 0.15 * n(u, v));
      };
    })(),
    { tile: true, lsm: BG },
  ),
  sprite(
    "smoke",
    256,
    64,
    "fill",
    (() => {
      const a = fbm(4, 8, 2, 0x5301);
      const b = fbm(4, 8, 2, 0x5302);
      const inner = warp(fbm(5, 8, 2, 0x5303), 0.5, a, b);
      const outer = warp(inner, 0.35, b, a);
      return (u, v) => smoothstep(0.3, 0.78, outer(u, v));
    })(),
    { tile: true, lsm: BG },
  ),
  sprite(
    "forked-arc",
    256,
    64,
    "highlight",
    (() => {
      const random = mulberry32(0xa2c0);
      const main = lightning(random, 4, 32, 252, 32, 16, 6);
      const branches: Segment[] = [];
      for (let b = 0; b < 3; b++) {
        const from = main[Math.floor((0.2 + random() * 0.6) * main.length)] ?? main[0];
        if (!from) continue;
        const [sx, sy] = from;
        const ex = sx + 40 + random() * 40;
        const ey = sy + (random() < 0.5 ? -1 : 1) * (10 + random() * 14);
        branches.push(...lightning(random, sx, sy, ex, ey, 6, 4));
      }
      return (u, v) => {
        const x = u * 256;
        const y = v * 64;
        const dm = nearest(main, x, y);
        const db = nearest(branches, x, y);
        return clamp01(
          cover(dm - 0.7, 0.8) +
            0.45 * Math.exp(-dm / 3) +
            0.7 * cover(db - 0.4, 0.8) +
            0.25 * Math.exp(-db / 2.5),
        );
      };
    })(),
    { lsm: BG },
  ),
  sprite(
    "stripes-wide",
    64,
    64,
    "fill",
    (u, v) => smoothstep(0.4, 0.6, 0.5 + 0.5 * Math.sin((TAU * (u * 64 + v * 64)) / 32)),
    {
      tile: true,
      lsm: BG,
    },
  ),
  sprite(
    "ridged-noise",
    128,
    128,
    "fill",
    (() => {
      const r = ridged(5, 4, 4, 0x41d6);
      return (u, v) => smoothstep(0.2, 0.9, r(u, v));
    })(),
    { tile: true, lsm: BG },
  ),
  radial(
    "starburst",
    128,
    (() => {
      const random = mulberry32(0x57a2);
      const rays = Array.from({ length: 11 }, (_, i) => ({
        angle: (i / 11) * TAU + (random() - 0.5) * 0.35,
        length: 26 + random() * 34,
        width: 1 + random() * 1.4,
      }));
      return (r: number, a: number) => {
        let best = gauss(r, 6);
        for (const ray of rays) {
          const da = Math.abs(mod(a - ray.angle + Math.PI, TAU) - Math.PI);
          if (da < Math.PI / 2) {
            const across = r * Math.sin(da);
            best = Math.max(best, gauss(across, ray.width) * clamp01(1 - r / ray.length) ** 1.2);
          }
        }
        return clamp01(best) * smoothstep(64, 61, r);
      };
    })(),
  ),
  radial(
    "halo",
    64,
    (r) => clamp01(gauss(r - 20, 6) * 0.9 + 0.15 * smoothstep(24, 10, r)) * smoothstep(32, 29, r),
  ),
  {
    name: "streak",
    width: 64,
    height: 16,
    kind: "highlight",
    lsm: [],
    alpha: (x, y) => {
      // A bright head on the right, a tail fading to the left.
      const along = clamp01((x - 2) / 56);
      const head = gauss(Math.hypot(x - 54, y - 8), 2.2);
      const tail = gauss(y - 8, 0.6 + 1.4 * along) * along ** 1.6 * smoothstep(64, 58, x);
      return clamp01(head + tail);
    },
  },
  // A bloom being born: a core flares and fades while a ring and six petals open out.
  {
    name: "fx-bloom-sheet",
    width: 256,
    height: 128,
    kind: "highlight",
    lsm: [],
    samples: 2,
    sheet: { cell: CELL, frames: 24 },
    alpha: flipbook(256, CELL, 24, (x, y, t) => {
      const dx = x - C;
      const dy = y - C;
      const r = Math.hypot(dx, dy);
      const a = Math.atan2(dy, dx);
      const grow = 1 - (1 - t) ** 3;
      const core = gauss(r, 1.5 + 4 * grow) * (t < 0.25 ? t / 0.25 : 1 - 0.7 * ((t - 0.25) / 0.75));
      const ring = gauss(r - (2 + 12 * grow), 0.9) * (1 - t) ** 1.5;
      const petalR = (3 + 9 * grow) * (0.55 + 0.45 * Math.cos(6 * a + t));
      const petals = 0.6 * cover(r - petalR, 1.2) * (1 - t) ** 0.8 * smoothstep(0, 0.15, t);
      return clamp01(core + ring + petals) * smoothstep(C, C - 2, r);
    }),
  },
];

const byName = (a: { name: string }, b: { name: string }): number =>
  a.name < b.name ? -1 : a.name > b.name ? 1 : 0;

/** Every texture this file draws, in file-name order. */
export const TEXTURES: readonly Texture[] = [...BARS, ...EFFECTS].sort(byName);

/** Every picture the other files draw, in file-name order. */
export const PICTURES: readonly Picture[] = [
  ...BORDER_PICTURES,
  ...GLASS_PICTURES,
  ...METAL_PICTURES,
  ...RING_PICTURES,
  ...STUD_PICTURES,
  ...ORNAMENT_PICTURES,
  ...STRIP_PICTURES,
  ...SHARP_PICTURES,
  ARCANE_CIRCLE_PICTURE,
  MOONSCRIPT_PICTURE,
  RUNES_PICTURE,
  WISPS_PICTURE,
  ...LIGHT_PICTURES,
  ...ICON_PICTURES,
  ...LOOK_PICTURES,
  ...ARC_PICTURES,
].sort(byName);

/** The TGA size of a texture before drawing: 18 + 4 x w x h. */
export function plannedBytes(texture: Pick<Texture, "width" | "height">): number {
  return 18 + 4 * texture.width * texture.height;
}

/**
 * The planning check, which draws nothing: the sum of the TGA sizes (the PNG pictures are counted by
 * outputs, once drawn). Returns a problem when it exceeds the budget, and one when two files would share
 * a name, a texture's or a picture's.
 */
export function plan(textures: readonly Texture[] = TEXTURES): {
  bytes: number;
  problems: string[];
} {
  const bytes = textures.reduce((sum, t) => sum + plannedBytes(t), 0);
  const problems: string[] = [];
  if (bytes > BUDGET)
    problems.push(
      `textures: the plan is ${bytes} bytes, over the budget of ${BUDGET}; nothing was drawn`,
    );
  const all = [...textures, ...PICTURES, ...PINNED].sort(byName);
  const twice = all.filter((t, i) => t.name === all[i - 1]?.name).map((t) => t.name);
  if (twice.length > 0) problems.push(`textures: two textures named ${twice.join(", ")}`);
  return { bytes, problems };
}

const SAMPLES = 4;

/** The texture's pixels as straight (not premultiplied) RGBA bytes, top row first. */
export function render(texture: Texture): Uint8Array {
  const { width, height } = texture;
  const shape = texture.kind === "bar" ? texture.gray : texture.alpha;
  const samples = texture.samples ?? SAMPLES;
  const out = new Uint8Array(width * height * 4);
  for (let py = 0; py < height; py++) {
    for (let px = 0; px < width; px++) {
      let a = 0;
      if (texture.point || samples === 1)
        a = texture.point ? shape(px, py) : shape(px + 0.5, py + 0.5);
      else {
        for (let sy = 0; sy < samples; sy++) {
          for (let sx = 0; sx < samples; sx++) {
            a += shape(px + (sx + 0.5) / samples, py + (sy + 0.5) / samples);
          }
        }
        a /= samples * samples;
      }
      a = clamp01(a);
      const i = (py * width + px) * 4;
      if (texture.kind === "bar") {
        const g = Math.round(a * 255);
        out[i] = g;
        out[i + 1] = g;
        out[i + 2] = g;
        out[i + 3] = 255;
        continue;
      }
      out.fill(255, i, i + 3);
      out[i + 3] = Math.round(a * 255);
    }
  }
  return out;
}

/** An uncompressed 32-bit TGA (image type 2), bottom-left origin, 8 alpha bits. */
export function encodeTga(width: number, height: number, rgba: Uint8Array): Uint8Array {
  if (pow2(width) !== width || pow2(height) !== height) {
    throw new Error(`${width}x${height} is not a power of two on both sides`);
  }
  const out = new Uint8Array(18 + width * height * 4);
  out[2] = 2; // uncompressed true-colour
  out[12] = width & 0xff;
  out[13] = width >> 8;
  out[14] = height & 0xff;
  out[15] = height >> 8;
  out[16] = 32; // bits per pixel
  out[17] = 8; // 8 alpha bits; origin bottom-left (bit 5 clear)
  let o = 18;
  for (let y = height - 1; y >= 0; y--) {
    for (let x = 0; x < width; x++) {
      const i = (y * width + x) * 4;
      out[o++] = rgba[i + 2] ?? 0; // B
      out[o++] = rgba[i + 1] ?? 0; // G
      out[o++] = rgba[i] ?? 0; // R
      out[o++] = rgba[i + 3] ?? 0; // A
    }
  }
  return out;
}

/** Reads back a TGA this script wrote: width, height and RGBA bytes top row first. */
export function decodeTga(bytes: Uint8Array): { width: number; height: number; rgba: Uint8Array } {
  if (bytes[2] !== 2 || bytes[16] !== 32) throw new Error("not an uncompressed 32-bit TGA");
  const width = (bytes[12] ?? 0) | ((bytes[13] ?? 0) << 8);
  const height = (bytes[14] ?? 0) | ((bytes[15] ?? 0) << 8);
  const topLeft = ((bytes[17] ?? 0) & 0x20) !== 0;
  const rgba = new Uint8Array(width * height * 4);
  let o = 18 + (bytes[0] ?? 0);
  for (let row = 0; row < height; row++) {
    const y = topLeft ? row : height - 1 - row;
    for (let x = 0; x < width; x++) {
      const i = (y * width + x) * 4;
      rgba[i + 2] = bytes[o++] ?? 0;
      rgba[i + 1] = bytes[o++] ?? 0;
      rgba[i] = bytes[o++] ?? 0;
      rgba[i + 3] = bytes[o++] ?? 0;
    }
  }
  return { width, height, rgba };
}

// -------------------------------------------------------------------------------------------------
// Seams: a tiling texture's edge columns (and rows) must differ no more than neighbouring columns.
// -------------------------------------------------------------------------------------------------

/** How much larger than the inner differences the difference at an edge may be. */
const SEAM_SLACK = 1.5;

/** What the seam check reads of a texture, or of a picture. */
type Seamed = Pick<TextureBase, "name" | "width" | "height" | "tile"> & { kind: string };

/** The value the seam check compares: gray for kind bar, alpha for the others. */
function channel(texture: Seamed): number {
  return texture.kind === "bar" ? 0 : 3;
}

function columnDiff(rgba: Uint8Array, w: number, h: number, c: number, a: number, b: number) {
  let sum = 0;
  for (let y = 0; y < h; y++)
    sum += Math.abs((rgba[(y * w + a) * 4 + c] ?? 0) - (rgba[(y * w + b) * 4 + c] ?? 0));
  return sum / h;
}

function rowDiff(rgba: Uint8Array, w: number, c: number, a: number, b: number) {
  let sum = 0;
  for (let x = 0; x < w; x++)
    sum += Math.abs((rgba[(a * w + x) * 4 + c] ?? 0) - (rgba[(b * w + x) * 4 + c] ?? 0));
  return sum / w;
}

/**
 * Every seam a tiling texture shows: for each axis it tiles along, the mean difference between
 * its last and first column (or row) must be no larger than the differences between neighbouring
 * columns (rows) inside it: at most SEAM_SLACK times the largest of them, plus one level. The
 * slack lets the wrap pair be the largest by chance (a cell edge can fall there); a real seam in
 * smooth noise is 5 to 25 times larger than the inner differences (research 20).
 */
export function seamProblems(texture: Texture): string[];
export function seamProblems(texture: Seamed, rgba: Uint8Array): string[];
export function seamProblems(texture: Seamed, drawn?: Uint8Array): string[] {
  if (!texture.tile) return [];
  const rgba = drawn ?? render(texture as Texture);
  const { width: w, height: h } = texture;
  const c = channel(texture);
  const problems: string[] = [];
  const axes = texture.tile === true ? ["x", "y"] : [texture.tile];
  if (axes.includes("x") && w > 1) {
    let inner = 0;
    for (let x = 0; x < w - 1; x++) inner = Math.max(inner, columnDiff(rgba, w, h, c, x, x + 1));
    const edge = columnDiff(rgba, w, h, c, w - 1, 0);
    if (edge > SEAM_SLACK * inner + 1)
      problems.push(`${texture.name}: seam along x (${edge.toFixed(2)} > ${inner.toFixed(2)})`);
  }
  if (axes.includes("y") && h > 1) {
    let inner = 0;
    for (let y = 0; y < h - 1; y++) inner = Math.max(inner, rowDiff(rgba, w, c, y, y + 1));
    const edge = rowDiff(rgba, w, c, h - 1, 0);
    if (edge > SEAM_SLACK * inner + 1)
      problems.push(`${texture.name}: seam along y (${edge.toFixed(2)} > ${inner.toFixed(2)})`);
  }
  return problems;
}

export function fileName(texture: Texture): string {
  return `${texture.name}.tga`;
}

const MANIFEST_HEAD: readonly string[] = [
  "-- Lustre's textures (Textures/*.tga and *.png), as data. Media.lua registers the bar textures.",
  "-- Generated by `bun run textures:build` from scripts/textures.ts. Do not edit: change the script and rebuild.",
  "-- width and height in texels; kind = fill, highlight, shade, mask or bar; slice = nine-slice margin in texels;",
  "-- kind = relief: black and white shading, laid untinted over any color; tinted: a gray picture, to be tinted;",
  "-- kind = art: its own colors, never tinted; light: white, laid down in the player's colors; mask: for a mask;",
  '-- a name with a "/" is in a folder of that name; those in metal/ have a license of their own, see metal/NOTICE.md;',
  "-- tile = repeats seamlessly; lsm = the LibSharedMedia types it suits (only bar textures are registered);",
  "-- lit = a bar texture that is light and shade itself, so a 3D look on top gives it two lights;",
  "-- ext = the file extension, tga or png; cell and frames = a flipbook sheet's cell size in texels and frame count.",
  "local _, ns = ...",
  "",
  "ns.TextureManifest = {",
];

/** One manifest line (or block, when the line would pass StyLua's 120 columns). */
function entryLines(name: string, fields: readonly string[]): string[] {
  const line = `    ["${name}"] = { ${fields.join(", ")} },`;
  if (line.length <= 120) return [line];
  return [`    ["${name}"] = {`, ...fields.map((f) => `        ${f},`), "    },"];
}

/** The bar textures that are a light themselves. */
const isLit = (t: { name: string; kind: string }): boolean =>
  t.kind === "bar" && LIGHTS.includes(t.name);

function pictureEntry(p: Pick<Picture, "name" | "width" | "height" | "kind" | "tile">): string[] {
  const fields = [`width = ${p.width}`, `height = ${p.height}`, `kind = "${p.kind}"`];
  if (p.tile) fields.push("tile = true");
  if (p.kind === "bar") fields.push('lsm = { "statusbar" }');
  if (isLit(p)) fields.push("lit = true");
  return entryLines(p.name, [...fields, 'ext = "png"']);
}

function manifestEntry(t: Texture): string[] {
  const fields = [`width = ${t.width}`, `height = ${t.height}`, `kind = "${t.kind}"`];
  if (t.tile) fields.push("tile = true");
  if (t.lsm.length > 0) fields.push(`lsm = { ${t.lsm.map((x) => `"${x}"`).join(", ")} }`);
  if (isLit(t)) fields.push("lit = true");
  if (t.sheet) fields.push(`cell = ${t.sheet.cell}`, `frames = ${t.sheet.frames}`);
  fields.push('ext = "tga"');
  return entryLines(t.name, fields);
}

/** Manifest.lua: one entry per texture, formatted the way StyLua formats it. */
export function manifest(): string {
  const entries = [
    ...TEXTURES.map((t) => ({ name: t.name, lines: manifestEntry(t) })),
    ...[...PICTURES, ...PINNED].map((p) => ({ name: p.name, lines: pictureEntry(p) })),
  ].sort(byName);
  return [...MANIFEST_HEAD, ...entries.flatMap((e) => e.lines), "}", ""].join("\n");
}

/** A picture's packed file. Packing tries many settings, so it runs once per picture. */
const packed = new Map<Picture, Uint8Array>();
function packedFile(p: Picture): Uint8Array {
  let file = packed.get(p);
  if (!file) {
    file = packPng(p.width, p.height, p.pixels());
    packed.set(p, file);
  }
  return file;
}

const overBudget = (bytes: number, budget: number): string =>
  `textures: the files are ${bytes} bytes, over the budget of ${budget}`;

/** The text files: the manifest, and those of the metal folder. Not in the budget. */
const texts = (): Map<string, string> => new Map([[MANIFEST_FILE, manifest()], ...metalTexts()]);

/**
 * Every output file and its bytes, pinned ones included. Throws when a pinned file is not the approved
 * one, and when the files are over budget: before drawing when the TGA plan alone is, else once the
 * pictures are packed.
 */
export function outputs(textures: readonly Texture[] = TEXTURES): Map<string, Uint8Array> {
  const { problems } = plan(textures);
  if (problems.length > 0) throw new Error(problems.join("\n"));
  const out = new Map<string, Uint8Array>();
  for (const p of PINNED) {
    const problem = pinnedProblem(p, OUT_DIR);
    if (problem) throw new Error(problem);
    const name = `${p.name}.png`;
    out.set(name, new Uint8Array(readFileSync(join(OUT_DIR, name))));
  }
  for (const t of textures) out.set(fileName(t), encodeTga(t.width, t.height, render(t)));
  for (const p of PICTURES) out.set(`${p.name}.png`, packedFile(p));
  const bytes = [...out.values()].reduce((sum, file) => sum + file.length, 0);
  if (bytes > BUDGET) throw new Error(overBudget(bytes, BUDGET));
  for (const [name, text] of texts()) out.set(name, new TextEncoder().encode(text));
  return out;
}

/**
 * The files no longer generated: a texture dropped from the list leaves its old file behind otherwise. Only
 * textures (.tga, .png) are ours to judge, in the folder itself and in the folders the names use.
 */
function leftovers(outDir: string, names: ReadonlySet<string>): string[] {
  const folders = new Set([...names].map((name) => dirname(name)));
  return [...folders]
    .filter((folder) => existsSync(join(outDir, folder)))
    .flatMap((folder) => readdirSync(join(outDir, folder)).map((name) => join(folder, name)))
    .filter((name) => /\.(tga|png)$/i.test(name) && !names.has(name))
    .sort();
}

/**
 * Writes every texture and the manifest, and removes texture files no longer generated. A file where
 * pinned pictures live is never removed, because it may be the only copy: check reports it. Returns the
 * paths written, the total bytes and the paths removed.
 */
export function build(
  outDir: string = OUT_DIR,
  data: ReadonlyMap<string, Uint8Array> = outputs(),
): { files: string[]; bytes: number; removed: string[] } {
  const files: string[] = [];
  let bytes = 0;
  for (const [name, content] of data) {
    const path = join(outDir, name);
    mkdirSync(dirname(path), { recursive: true });
    writeFileSync(path, content);
    files.push(path);
    bytes += content.length;
  }
  const removed = leftovers(outDir, new Set(data.keys()))
    .filter((name) => !isPinnedPath(name))
    .map((name) => join(outDir, name));
  for (const path of removed) unlinkSync(path);
  return { files, bytes, removed };
}

function sameBytes(a: Uint8Array, b: Uint8Array): boolean {
  if (a.length !== b.length) return false;
  for (let i = 0; i < a.length; i++) if (a[i] !== b[i]) return false;
  return true;
}

/** True when the PNG on disk decodes to these pixels (deflate output may differ between zlibs). */
function samePixels(onDisk: Uint8Array, width: number, height: number, rgba: Uint8Array): boolean {
  try {
    const png = decodePng(onDisk);
    return png.width === width && png.height === height && sameBytes(png.rgba, rgba);
  } catch {
    return false;
  }
}

/**
 * Every way the files in a folder differ from what build would write; empty when current. The budget is
 * counted over the files as they are on disk, so nothing is packed here.
 */
export function check(outDir: string = OUT_DIR, budget: number = BUDGET): string[] {
  const { problems } = plan();
  if (problems.length > 0) return problems;
  const out: string[] = [];
  const names = new Set<string>();
  let bytes = 0;
  const compare = (name: string, same: (onDisk: Uint8Array) => boolean, counts = true) => {
    names.add(name);
    const path = join(outDir, name);
    if (!existsSync(path)) out.push(`textures: ${path} is missing; run bun run textures:build`);
    else {
      const onDisk = new Uint8Array(readFileSync(path));
      if (counts) bytes += onDisk.length;
      if (!same(onDisk)) out.push(`textures: ${path} is stale; run bun run textures:build`);
    }
  };
  for (const p of PINNED) {
    const name = `${p.name}.png`;
    names.add(name);
    const problem = pinnedProblem(p, outDir);
    if (problem) out.push(problem);
    else bytes += statSync(join(outDir, name)).size;
  }
  for (const t of TEXTURES)
    compare(fileName(t), (file) => sameBytes(file, encodeTga(t.width, t.height, render(t))));
  for (const p of PICTURES)
    compare(`${p.name}.png`, (file) => samePixels(file, p.width, p.height, p.pixels()));
  if (bytes > budget) out.push(overBudget(bytes, budget));
  for (const [name, text] of texts())
    compare(name, (file) => sameBytes(file, new TextEncoder().encode(text)), false);
  for (const name of leftovers(outDir, names))
    out.push(
      isPinnedPath(name)
        ? `textures: ${join(outDir, name)} is not in scripts/pinned-textures.json; add it with bun scripts/pinned-textures.ts add, or delete it`
        : `textures: ${join(outDir, name)} is no longer generated; run bun run textures:build`,
    );
  return out;
}

if (import.meta.main) {
  const [command] = process.argv.slice(2);
  switch (command) {
    case "build": {
      const { files, bytes, removed } = build();
      for (const file of files) console.log(`textures: wrote ${file}`);
      for (const file of removed) console.log(`textures: removed ${file}`);
      console.log(`textures: ${files.length} files, ${bytes} bytes`);
      break;
    }
    case "check": {
      const problems = [...check(), ...packProblems()];
      for (const problem of problems) console.error(problem);
      if (problems.length > 0) process.exit(1);
      console.log("textures check: OK");
      break;
    }
    default:
      console.error("usage: bun scripts/textures.ts build | check");
      process.exit(1);
  }
}
