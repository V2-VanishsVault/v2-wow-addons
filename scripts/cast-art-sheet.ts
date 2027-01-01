#!/usr/bin/env bun
/**
 * The contact sheets of the cast bar's decorations, to judge them before they ship:
 * `bun scripts/cast-art-sheet.ts [school...]`, into dist/sheets/.
 *   cast-schools.png         every school early, at half and late in a cast, in real size between two frames, over a
 *                            dark cave, snow and grass
 *   cast-schools-large.png   the same over the cave, three times as large
 *   cast-schools-<ground>.png  one moment of each over snow and over grass, three times as large
 *   cast-schools-film.png    six moments in a row, a tenth of a second apart, of each school
 *   cast-schools-sizes.png   other sizes, slopes and strengths, an icon, a fill from the right, standing still, fel fire
 * scripts/cast-art-sheet.lua runs the AddOn's own Lua and says where each texture lies; here they are only laid down,
 * as the game blends them. The bar and the frames are plain stand-ins for DaylightUI's. The same pieces are measured
 * against the budget of ADR-0195 by measure(), for cast-art.test.ts.
 */
import { spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { decodeBlp } from "./blp.ts";
import { Sheet, write } from "./info-bar-sheet.ts";
import { decodePng } from "./png.ts";
import { clamp01, mix, mod } from "./texture-kit.ts";

const ROOT = resolve(import.meta.dir, "..");
type Rgb = readonly [number, number, number];
const CAVE: Rgb = [24, 23, 29];
const SNOW: Rgb = [226, 232, 241];
const GRASS: Rgb = [92, 112, 58];
/** The fill of each school's bar, left to right, and its spell. */
const BARS: Record<string, readonly [Rgb, Rgb, string]> = {
  fire: [[212, 48, 15], [255, 138, 31], "Fireball"],
  fel: [[10, 107, 26], [92, 230, 41], "Soul Fire"],
  frost: [[31, 95, 200], [124, 200, 255], "Frostbolt"],
  arcane: [[74, 43, 208], [167, 92, 255], "Arcane Missiles"],
  shadow: [[42, 15, 74], [122, 53, 200], "Shadow Bolt"],
  holy: [[217, 138, 20], [255, 207, 82], "Holy Light"],
  nature: [[18, 128, 106], [79, 184, 58], "Wrath"],
  lightning: [[38, 84, 210], [112, 196, 255], "Lightning Bolt"],
  physical: [[92, 100, 112], [160, 169, 182], "Slam"],
};

type Pixels = { width: number; height: number; rgba: Uint8Array };
type Depth = "back" | "inside" | "front" | "rim";
export type Piece = {
  file: Pixels;
  name: string;
  add: boolean;
  depth: Depth;
  /** Sparks, motes and flakes, which may fly further. */
  loose: boolean;
  /** Upper left, lower left, upper right, lower right, in units with y up. */
  corners: number[];
  cut: number[];
  /** Color and strength at the left and at the right. */
  from: number[];
  to: number[];
  clip: number[];
};
export type Cell = { school: string; share: number; pieces: Piece[] };
export type Look = {
  wide: number;
  tall: number;
  left: number;
  right: number;
  /** How far the fill stays from the end where it starts: a spell icon. */
  past: number;
  back: boolean;
  amount: number;
  seconds: number;
  moments: string;
  schools?: string[];
};
export const USUAL: Look = {
  ...{ wide: 250, tall: 27, left: 0, right: 0, past: 0, back: false },
  ...{ amount: 1, seconds: 2.5, moments: "0.18,0.55,0.93" },
};

const files = new Map<string, Pixels>();
function open(name: string): Pixels {
  const found = files.get(name);
  if (found) return found;
  const bytes = new Uint8Array(readFileSync(join(ROOT, "addons/Lustre/Textures", name)));
  const made = name.endsWith(".blp") ? decodeBlp(bytes) : decodePng(bytes);
  files.set(name, made);
  return made;
}

export function cells(l: Look): Cell[] {
  const run = spawnSync(
    "luajit",
    [
      "scripts/cast-art-sheet.lua",
      ...[l.wide, l.tall, l.left, l.right, l.past, l.back ? 1 : 0, l.amount, l.seconds].map(String),
      ...[l.moments, ...(l.schools ?? [])],
    ],
    { cwd: ROOT, encoding: "utf8", maxBuffer: 1 << 29 },
  );
  if (run.status !== 0) throw new Error(run.stderr || "luajit did not run");
  const out: Cell[] = [];
  for (const line of run.stdout.trim().split("\n")) {
    const [what, a = "", ...rest] = line.split("\t");
    if (what === "cell") {
      out.push({ school: a, share: Number(rest[0]), pieces: [] });
      continue;
    }
    const n = rest.slice(3).map(Number);
    if (n.length !== 24 || n.some((v) => !Number.isFinite(v)))
      throw new Error(`not a piece: ${line}`);
    out.at(-1)?.pieces.push({
      ...{ file: open(a), name: a, add: rest[0] === "ADD", depth: rest[1] as Depth },
      ...{ loose: rest[2] === "1", corners: n.slice(0, 8), cut: n.slice(8, 12) },
      ...{ from: n.slice(12, 16), to: n.slice(16, 20), clip: n.slice(20, 24) },
    });
  }
  return out;
}

const texelOut = [0, 0, 0, 0];
/** The color at a place in a file, between its four nearest texels, as the game mixes them. u repeats. */
function texel(p: Pixels, u: number, v: number): number[] {
  const [x, y] = [u * p.width - 0.5, v * p.height - 0.5];
  const [x0, y0] = [Math.floor(x), Math.floor(y)];
  texelOut.fill(0);
  for (let j = 0; j < 2; j++)
    for (let i = 0; i < 2; i++) {
      const share = (1 - Math.abs(x - x0 - i)) * (1 - Math.abs(y - y0 - j));
      const row = Math.max(0, Math.min(p.height - 1, y0 + j));
      const at = (row * p.width + mod(x0 + i, p.width)) * 4;
      for (let k = 0; k < 4; k++) texelOut[k] = (texelOut[k] ?? 0) + share * (p.rgba[at + k] ?? 0);
    }
  return texelOut;
}

type Hit = (x: number, y: number, color: number[], alpha: number, add: boolean) => void;
/**
 * Every pixel of a piece, as the game's two triangles cut it. left and foot: where the bar's lower left corner is. The
 * shared side of two triangles and of two neighbors belongs to one of them only.
 */
function lay(q: Piece, left: number, foot: number, scale: number, hit: Hit): void {
  const c = q.corners as [number, number, number, number, number, number, number, number];
  const P = [0, 1, 2, 3].map((i) => [
    left + (c[i * 2] ?? 0) * scale,
    foot - (c[i * 2 + 1] ?? 0) * scale,
  ]) as [number, number][];
  const S = [
    [0, 0],
    [0, 1],
    [1, 0],
    [1, 1],
  ] as const; // where each corner is in the picture
  const clip = q.clip as [number, number, number, number];
  const [cx0, cx1] = [Math.round(left + clip[0] * scale), Math.round(left + clip[2] * scale)];
  const [cy0, cy1] = [Math.round(foot - clip[3] * scale), Math.round(foot - clip[1] * scale)];
  const [u0 = 0, u1 = 1, v0 = 0, v1 = 1] = q.cut;
  for (const three of [
    [0, 1, 2],
    [2, 1, 3],
  ] as const) {
    const [a, b, d] = three.map((i) => P[i]) as [
      [number, number],
      [number, number],
      [number, number],
    ];
    const area = (b[0] - a[0]) * (d[1] - a[1]) - (b[1] - a[1]) * (d[0] - a[0]);
    if (Math.abs(area) < 1e-9) continue;
    const inEdge = (p: [number, number], r: [number, number], x: number, y: number): number => {
      const e = ((r[0] - p[0]) * (y - p[1]) - (r[1] - p[1]) * (x - p[0])) / area;
      if (Math.abs(e) > 1e-9) return e;
      // Exactly on the side: to the one whose side goes up, or left when it is flat.
      const s = Math.sign(area);
      const [dx, dy] = [(r[0] - p[0]) * s, (r[1] - p[1]) * s];
      return dy > 0 || (dy === 0 && dx < 0) ? 1e-12 : -1;
    };
    const [x0, x1] = [Math.min(a[0], b[0], d[0]), Math.max(a[0], b[0], d[0])];
    const [y0, y1] = [Math.min(a[1], b[1], d[1]), Math.max(a[1], b[1], d[1])];
    for (let y = Math.max(cy0, Math.floor(y0)); y < Math.min(cy1, y1 + 1); y++)
      for (let x = Math.max(cx0, Math.floor(x0)); x < Math.min(cx1, x1 + 1); x++) {
        const [px, py] = [x + 0.5, y + 0.5];
        const wd = inEdge(a, b, px, py);
        const wa = inEdge(b, d, px, py);
        const wb = inEdge(d, a, px, py);
        if (wa < 0 || wb < 0 || wd < 0) continue;
        const w = [wa, wb, wd];
        let [m, n] = [0, 0];
        for (let i = 0; i < 3; i++) {
          const s = S[three[i] ?? 0];
          m += (w[i] ?? 0) * s[0];
          n += (w[i] ?? 0) * s[1];
        }
        const t = texel(q.file, mix(u0, u1, m), mix(v0, v1, n));
        const alpha = clamp01(((t[3] ?? 0) / 255) * mix(q.from[3] ?? 0, q.to[3] ?? 0, m));
        if (alpha <= 0) continue;
        hit(
          x,
          y,
          [0, 1, 2].map((k) => (t[k] ?? 0) * mix(q.from[k] ?? 0, q.to[k] ?? 0, m)),
          alpha,
          q.add,
        );
      }
  }
}

function onSheet(s: Sheet): Hit {
  return (x, y, color, alpha, add) => {
    if (x < 0 || y < 0 || x >= s.width || y >= s.height) return;
    if (!add) s.blend(x, y, color, alpha);
    else
      for (let k = 0; k < 3; k++) {
        const at = (y * s.width + x) * 4 + k;
        s.rgba[at] = Math.min(255, (s.rgba[at] ?? 0) + (color[k] ?? 0) * alpha);
      }
  };
}

/** What a school takes at one moment, in heights of the bar and in parts. */
export type Measure = {
  /** How far it reaches past the edges, and its sparks. */
  reach: number;
  loose: number;
  /** The covered part of the upper and of the lower edge, and of the front. */
  top: number;
  foot: number;
  front: number;
};
/** Weaker than this no eye finds it: the last of a glow. Above the second it covers what is below. */
const SEEN = 0.16;
const COVERS = 0.3;
/** Measures the real pieces with the opaque parts of their pictures, at two pixels for each unit. */
export function measure(c: Cell, l: Look): Measure {
  const scale = 2;
  const pad = Math.ceil(l.tall * 1.2);
  const [w, h] = [(l.wide + 2 * pad) * scale, (l.tall + 2 * pad) * scale];
  const draw = (want: (p: Piece) => boolean): Float32Array => {
    const out = new Float32Array(w * h);
    for (const q of c.pieces)
      if (want(q))
        lay(q, pad * scale, (pad + l.tall) * scale, scale, (x, y, color, alpha, add) => {
          // Light that is added covers as much as it is bright.
          const a = add ? (alpha * Math.max(...color)) / 255 : alpha;
          if (x >= 0 && y >= 0 && x < w && y < h)
            out[y * w + x] = 1 - (1 - (out[y * w + x] ?? 0)) * (1 - a);
        });
    return out;
  };
  const far = (px: Float32Array): number => {
    let most = 0;
    for (let i = 0; i < px.length; i++) {
      if ((px[i] ?? 0) < SEEN) continue;
      const y = (Math.floor(i / w) + 0.5) / scale - pad;
      const x = ((i % w) + 0.5) / scale - pad;
      most = Math.max(most, -y, y - l.tall, -x, x - l.wide);
    }
    return most / l.tall;
  };
  const solid = draw((p) => !p.loose && p.depth !== "inside" && p.depth !== "front");
  const edge = (from: number, to: number): number => {
    let n = 0;
    for (let x = pad * scale; x < (pad + l.wide) * scale; x++) {
      let on = false;
      for (let y = Math.round((pad + from) * scale); y < (pad + to) * scale; y++)
        on ||= (solid[y * w + x] ?? 0) >= COVERS;
      if (on) n++;
    }
    return n / (l.wide * scale);
  };
  const front = draw((p) => p.depth === "front");
  return {
    reach: far(solid),
    loose: far(draw((p) => p.loose && p.depth !== "front")),
    // From a little outside the line, so that what only touches the border is none.
    top: edge(-l.tall * 0.5, -0.5),
    foot: edge(l.tall + 0.5, l.tall * 1.5),
    front: front.reduce((n, v) => n + (v >= COVERS ? 1 : 0), 0) / (l.wide * l.tall * scale ** 2),
  };
}

/**
 * How far into the bar, in units, a strand is still to be seen where it goes from before the bar to behind it. There it
 * ends, so more than the border's line would be a cut that one sees.
 */
export function seam(c: Cell, l: Look): number {
  let most = 0;
  const side = (q: Piece, right: boolean) => q.corners.slice(right ? 4 : 0, right ? 8 : 4);
  const same = (a: number[], b: number[]) => a.every((v, i) => Math.abs(v - (b[i] ?? 0)) < 0.01);
  const before = c.pieces.filter((q) => q.depth === "rim" || q.depth === "front");
  for (const back of c.pieces.filter((q) => q.depth === "back"))
    for (const q of before)
      for (const right of [true, false]) {
        const at = side(q, right);
        if (q.name !== back.name || !same(at, side(back, !right))) continue;
        const [, y0 = 0, , y1 = 0] = at;
        const [u0 = 0, u1 = 1, v0 = 0, v1 = 1] = q.cut;
        const ink = right ? q.to : q.from;
        for (let i = 0; i <= 64; i++) {
          const y = mix(y0, y1, i / 64);
          const t = texel(q.file, right ? u1 : u0, mix(v0, v1, i / 64));
          const seen = ((t[3] ?? 0) / 255) * (ink[3] ?? 0);
          if (seen >= COVERS) most = Math.max(most, Math.min(y, l.tall - y));
        }
      }
  return most;
}

/** A piece of DaylightUI's look: a dark line round a bar in two colors, or round its dark ground. */
function plate(
  s: Sheet,
  box: [number, number, number, number],
  l: Pick<Look, "left" | "right">,
  scale: number,
  colorAt: (t: number) => Rgb | null,
): void {
  const [left, top, wide, tall] = box;
  for (let y = 0; y < tall * scale; y++)
    for (let x = 0; x < wide * scale; x++) {
      const [px, py] = [(x + 0.5) / scale, (y + 0.5) / scale];
      const up = 1 - py / tall;
      const a = (Math.max(0, l.left) * up + Math.max(0, -l.left) * (1 - up)) * tall;
      const b = (Math.max(0, l.right) * up + Math.max(0, -l.right) * (1 - up)) * tall;
      const edge = Math.min(px - a, wide - b - px, py, tall - py);
      if (edge < 0) continue;
      const lit = edge < 1.25 ? null : colorAt(px / wide);
      const shade = 1.06 - 0.3 * (py / tall);
      const color = lit
        ? lit.map((v) => Math.min(255, v * shade))
        : edge < 1.25
          ? [7, 7, 9]
          : [20, 20, 25];
      s.blend(Math.round(left) + x, Math.round(top) + y, color, lit || edge < 1.25 ? 1 : 0.88);
    }
}

/** One cast bar with its decoration, each depth in its turn. */
function bar(s: Sheet, c: Cell, l: Look, left: number, foot: number, scale: number): void {
  const [from, to, name] = BARS[c.school] as readonly [Rgb, Rgb, string];
  const hit = onSheet(s);
  const depth = (want: Depth) => {
    for (const q of c.pieces)
      if (q.depth === want) lay(q, left, foot, scale, want === "inside" ? within : hit);
  };
  // The bar's own mask cuts its slanted ends, and what lies within it.
  const within: Hit = (x, y, ...rest) => {
    const [px, up] = [(x + 0.5 - left) / scale, (foot - y - 0.5) / scale / l.tall];
    const a = (Math.max(0, l.left) * up + Math.max(0, -l.left) * (1 - up)) * l.tall;
    const b = (Math.max(0, l.right) * up + Math.max(0, -l.right) * (1 - up)) * l.tall;
    if (px > a + 1 && px < l.wide - b - 1) hit(x, y, ...rest);
  };
  const top = foot - l.tall * scale;
  depth("back");
  const [first, run] = [l.past / l.wide, 1 - l.past / l.wide];
  plate(s, [left, top, l.wide, l.tall], l, scale, (t) => {
    const at = ((l.back ? 1 - t : t) - first) / run;
    return at >= 0 && at < c.share
      ? ([0, 1, 2].map((k) => mix(from[k] ?? 0, to[k] ?? 0, at)) as unknown as Rgb)
      : null;
  });
  depth("inside");
  depth("front");
  if (l.past > 0) {
    const x = l.back ? left + (l.wide - l.past) * scale : left;
    plate(s, [x, top, l.past, l.tall], { left: 0, right: 0 }, scale, (t) => mixed(from, to, t));
  }
  const size = Math.round(Math.min(12, l.tall * 0.5) * scale);
  const line = Math.round(foot - (l.tall * scale) / 2 + size * 0.36);
  const start = l.back ? 9 : 9 + l.past;
  write(s, name, Math.round(left + start * scale), line, size);
  const time = ((1 - c.share) * l.seconds).toFixed(1);
  write(s, time, Math.round(left + (l.wide - (l.back ? l.past : 0) - 26) * scale), line, size);
  depth("rim");
}
const mixed = (a: Rgb, b: Rgb, t: number): Rgb =>
  [0, 1, 2].map((k) => mix(a[k] ?? 0, b[k] ?? 0, t)) as unknown as Rgb;

/** The ground: a color with a little life in it, so that a glow and a shadow can be judged. */
function ground(s: Sheet, x0: number, y0: number, w: number, h: number, color: Rgb): void {
  for (let y = y0; y < y0 + h; y++)
    for (let x = x0; x < x0 + w; x++) {
      const n =
        Math.sin(x * 0.11) * Math.sin(y * 0.09 + x * 0.03) + 0.4 * Math.sin(x * 1.7 + y * 2.3);
      s.blend(
        x,
        y,
        color.map((c) => c + 5 * n),
        1,
      );
    }
}

/** The end of a unit frame, as it stands beside the bar. */
function frame(s: Sheet, left: number, foot: number, scale: number, wide: number): void {
  const straight = { left: 0, right: 0 };
  plate(s, [left, foot - 40 * scale, wide, 28], straight, scale, () => [54, 120, 66]);
  plate(s, [left, foot - 11 * scale, wide, 11], straight, scale, () => [48, 84, 168]);
}

/** Rows of looks: one school a row, its moments side by side, once on every ground. */
function sheet(
  name: string,
  looks: Look[],
  grounds: readonly Rgb[],
  scale: number,
  beside = 0,
): void {
  const rows = looks.flatMap((l) => {
    const all = cells(l);
    const names = [...new Set(all.map((c) => c.school))];
    return names.map((school) => ({ l, cells: all.filter((c) => c.school === school) }));
  });
  const side = beside + 14;
  const columns = Math.max(...rows.map((r) => r.cells.length));
  const wide = (Math.max(...looks.map((l) => l.wide)) + 2 * side) * scale;
  const high = rows.map((r) => (r.l.tall + 2 * Math.round(Math.max(14, r.l.tall * 0.6))) * scale);
  const s = new Sheet(
    wide * columns * grounds.length,
    high.reduce((a, b) => a + b, 0),
  );
  let top = 0;
  for (const [i, row] of rows.entries()) {
    const tall = high[i] ?? 0;
    for (const [g, color] of grounds.entries()) {
      ground(s, g * columns * wide, top, columns * wide, tall, color);
      for (const [k, cell] of row.cells.entries()) {
        const left = (g * columns + k) * wide + side * scale;
        const foot = Math.round(top + tall / 2 + (row.l.tall * scale) / 2);
        if (beside > 0) {
          frame(s, left - (beside + 6) * scale, foot, scale, beside);
          frame(s, left + (row.l.wide + 6) * scale, foot, scale, beside);
        }
        bar(s, cell, row.l, left, foot, scale);
      }
    }
    top += tall;
  }
  s.save(name);
}

if (import.meta.main) {
  const only = process.argv.slice(2);
  const usual: Look = { ...USUAL, schools: only.length > 0 ? only : undefined };
  sheet("cast-schools.png", [usual], [CAVE, SNOW, GRASS], 1, 60);
  sheet("cast-schools-large.png", [{ ...usual, moments: "0.3,0.8" }], [CAVE], 3);
  sheet("cast-schools-snow.png", [{ ...usual, moments: "0.66" }], [SNOW, GRASS], 3);
  sheet("cast-schools-film.png", [{ ...usual, moments: "0.6,0.64,0.68,0.72,0.76,0.8" }], [CAVE], 2);
  const two = { ...usual, moments: "0.35,0.8" };
  sheet(
    "cast-schools-sizes.png",
    [
      { ...two, past: 27, schools: usual.schools },
      { ...two, left: -0.3, right: 0.3 },
      { ...two, wide: 200, tall: 12 },
      { ...two, wide: 360, tall: 40, left: 0.3, right: 0.3 },
      { ...two, past: 27, back: true },
      { ...two, amount: 0.4 },
      { ...two, schools: ["fel"] },
      { ...usual, moments: "rest" },
    ],
    [CAVE, SNOW],
    1,
  );
}
