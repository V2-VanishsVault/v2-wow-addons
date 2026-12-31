#!/usr/bin/env bun
/**
 * Contact sheets of Day and Night, to judge its art and its borders before they ship: `bun scripts/day-arc-sheet.ts`.
 *   dist/sheets/day-arc.png, -2.png  every border style on the arch, the low arc and the ring at their real size, on a
 *                                    dark cave, on snow and on grass
 *   dist/sheets/day-arc-tiles.png    the same as small as the tiles of the page
 *   dist/sheets/day-arc-large.png    some of them, three times as large, to see the joints
 * scripts/day-arc-sheet.lua runs the AddOn's own Lua and says where each texture lies; here they are only laid down, as
 * the game blends them.
 */
import { spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { decodeBlp } from "./blp.ts";
import { ARC_PICTURES } from "./day-arc-textures.ts";
import { Sheet } from "./info-bar-sheet.ts";
import { decodePng } from "./png.ts";
import { clamp01, mix } from "./texture-kit.ts";
import { render, TEXTURES, type Texture } from "./textures.ts";

const ROOT = resolve(import.meta.dir, "..");
const GROUNDS = [
  [24, 23, 29],
  [232, 238, 246],
  [92, 112, 58],
] as const;

type Pixels = { width: number; height: number; rgba: Uint8Array };
type Mask = { file: Pixels; white: boolean; box: number[] };
type Quad = {
  name: string;
  file: Pixels;
  add: boolean;
  alpha: number;
  /** Upper left, lower left, upper right, lower right, in units with y up; the places in the file; two colors. */
  corners: number[];
  cut: number[];
  colors: number[];
  masks: Mask[];
};
export type Cell = { shape: string; id: string; w: number; h: number; quads: Quad[] };

const files = new Map<string, Pixels>();
function read(name: string): Pixels {
  const at = name.replaceAll("\\", "/");
  if (at.endsWith("WHITE8X8")) return { width: 1, height: 1, rgba: new Uint8Array(4).fill(255) };
  const drawn = ARC_PICTURES.find((p) => p.name === at);
  if (drawn) return { width: drawn.width, height: drawn.height, rgba: drawn.pixels() };
  const own = TEXTURES.find((t) => t.name === at) as Texture | undefined;
  if (own) return { width: own.width, height: own.height, rgba: render(own) };
  const path = join(ROOT, "addons/Lustre/Textures", /\.\w+$/.test(at) ? at : `${at}.png`);
  const bytes = readFileSync(path);
  return at.endsWith(".blp") ? decodeBlp(bytes) : decodePng(bytes);
}
function file(name: string): Pixels {
  const found = files.get(name) ?? read(name);
  files.set(name, found);
  return found;
}

/** What the AddOn would draw. The lines: see dump() in day-arc-sheet.lua. */
export function cells(): Cell[] {
  const run = spawnSync("luajit", [join("scripts", "day-arc-sheet.lua")], {
    cwd: ROOT,
    encoding: "utf8",
    maxBuffer: 1 << 28,
  });
  if (run.status !== 0) throw new Error(run.stderr || "luajit did not run");
  const out: Cell[] = [];
  for (const line of run.stdout.trim().split("\n")) {
    const [what, a = "", b = "", ...rest] = line.split("\t");
    const n = rest.map(Number);
    const cell = out.at(-1);
    if (what === "cell") out.push({ shape: a, id: b, w: n[0] ?? 0, h: n[1] ?? 0, quads: [] });
    else if (what === "mask")
      cell?.quads.at(-1)?.masks.push({ file: file(a), white: b === "CLAMPTOWHITE", box: n });
    else
      cell?.quads.push({
        name: a,
        file: file(a),
        add: b === "ADD",
        alpha: n[0] ?? 1,
        corners: n.slice(1, 9),
        cut: n.slice(9, 17),
        colors: n.slice(17, 25),
        masks: [],
      });
  }
  return out;
}

/** The color at a place in a file, between its four nearest texels, as the game mixes them: straight, not by alpha. */
function texel(p: Pixels, u: number, v: number, out: number[]): void {
  const [x, y] = [u * p.width - 0.5, v * p.height - 0.5];
  const [x0, y0] = [Math.floor(x), Math.floor(y)];
  out[0] = out[1] = out[2] = out[3] = 0;
  for (let j = 0; j < 2; j++)
    for (let i = 0; i < 2; i++) {
      const share = (1 - Math.abs(x - x0 - i)) * (1 - Math.abs(y - y0 - j));
      const col = Math.max(0, Math.min(p.width - 1, x0 + i));
      const row = Math.max(0, Math.min(p.height - 1, y0 + j));
      const at = (row * p.width + col) * 4;
      for (let k = 0; k < 4; k++) out[k] = (out[k] ?? 0) + share * (p.rgba[at + k] ?? 0);
    }
}

const seen: number[] = [0, 0, 0, 0];
function through(masks: Mask[], x: number, y: number): number {
  let a = 1;
  for (const m of masks) {
    const [l = 0, b = 0, r = 0, t = 0] = m.box;
    const [u, v] = [(x - l) / (r - l), (t - y) / (t - b)];
    if (u < 0 || v < 0 || u > 1 || v > 1) {
      if (!m.white) return 0;
      continue;
    }
    texel(m.file, u, v, seen);
    a *= (seen[3] ?? 0) / 255;
  }
  return a;
}

/** Lays one quad down as two triangles. A pixel belongs to the triangle its middle is in, as on the screen. */
function lay(s: Sheet, q: Quad, left: number, top: number, high: number, scale: number): void {
  const px = (i: number) => left + (q.corners[2 * i] ?? 0) * scale;
  const py = (i: number) => top + (high - (q.corners[2 * i + 1] ?? 0)) * scale;
  const done = new Set<number>();
  const c: number[] = [0, 0, 0, 0];
  for (const [i, j, k] of [
    [0, 1, 2],
    [2, 1, 3],
  ] as const) {
    const [ax, ay, bx, by, cx, cy] = [px(i), py(i), px(j), py(j), px(k), py(k)];
    const area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay);
    if (Math.abs(area) < 1e-9) continue;
    const [x0, x1] = [Math.floor(Math.min(ax, bx, cx)), Math.ceil(Math.max(ax, bx, cx))];
    const [y0, y1] = [Math.floor(Math.min(ay, by, cy)), Math.ceil(Math.max(ay, by, cy))];
    for (let y = y0; y <= y1; y++)
      for (let x = x0; x <= x1; x++) {
        const [dx, dy] = [x + 0.5 - ax, y + 0.5 - ay];
        const m = (dx * (cy - ay) - (cx - ax) * dy) / area;
        const n = ((bx - ax) * dy - dx * (by - ay)) / area;
        if (m < 0 || n < 0 || m + n > 1 || done.has(y * s.width + x)) continue;
        done.add(y * s.width + x);
        const of = (list: number[], wide: number, at: number) => {
          const v = (one: number) => list[one * wide + at] ?? 0;
          return v(i) + m * (v(j) - v(i)) + n * (v(k) - v(i));
        };
        const cut = through(q.masks, (x + 0.5 - left) / scale, high - (y + 0.5 - top) / scale);
        if (cut <= 0) continue;
        texel(q.file, of(q.cut, 2, 0), of(q.cut, 2, 1), c);
        // Corners 1 and 2 have the first color, 3 and 4 the second.
        const along = (i > 1 ? 1 : 0) * (1 - m - n) + (k > 1 ? 1 : 0) * n;
        const tint = (at: number) => mix(q.colors[at] ?? 1, q.colors[at + 4] ?? 1, along);
        const a = clamp01(((c[3] ?? 0) / 255) * cut * q.alpha * tint(3));
        const color = [0, 1, 2].map((at) => (c[at] ?? 0) * tint(at));
        if (!q.add) s.blend(x, y, color, a);
        else if (x >= 0 && y >= 0 && x < s.width && y < s.height)
          for (let at = 0; at < 3; at++) {
            const to = (y * s.width + x) * 4 + at;
            s.rgba[to] = Math.min(255, (s.rgba[to] ?? 0) + (color[at] ?? 0) * a);
          }
      }
  }
}

/** The ground of a column: a color with a little life in it, so that a glow and a shadow can be judged. */
function ground(s: Sheet, from: number, to: number, color: readonly number[]): void {
  for (let y = 0; y < s.height; y++)
    for (let x = from; x < to; x++) {
      const n =
        Math.sin(x * 0.11) * Math.sin(y * 0.09 + x * 0.03) + 0.4 * Math.sin(x * 1.7 + y * 2.3);
      s.blend(
        x,
        y,
        color.map((c) => c + 6 * n),
        1,
      );
    }
}

/** Rows of cells, each row once on every ground. */
function sheet(
  name: string,
  all: Cell[],
  columns: number,
  scale: number,
  pad: number,
  only?: number,
) {
  const grounds = only === undefined ? GROUNDS : [GROUNDS[only] as (typeof GROUNDS)[number]];
  const rows: Cell[][] = [];
  for (let i = 0; i < all.length; i += columns) rows.push(all.slice(i, i + columns));
  const wide = Array.from({ length: columns }, (_, i) =>
    Math.max(...rows.map((row) => (row[i]?.w ?? 0) * scale + 2 * pad)),
  );
  const part = wide.reduce((a, b) => a + b, 0);
  const highs = rows.map((row) => Math.max(...row.map((c) => c.h * scale)) + 2 * pad);
  const s = new Sheet(
    part * grounds.length,
    highs.reduce((a, b) => a + b, 0),
  );
  for (const [g, color] of grounds.entries()) {
    ground(s, g * part, (g + 1) * part, color);
    let top = 0;
    for (const [i, row] of rows.entries()) {
      let left = g * part;
      for (const [k, cell] of row.entries()) {
        const tall = cell.h * scale;
        const y = Math.round(top + ((highs[i] ?? 0) - tall) / 2);
        for (const q of cell.quads) lay(s, q, left + pad, y, cell.h, scale);
        left += wide[k] ?? 0;
      }
      top += highs[i] ?? 0;
    }
  }
  s.save(name);
}

if (import.meta.main) {
  const all = cells();
  const real = all.filter((c) => !c.shape.endsWith("tile"));
  const [half, rest] = [real.slice(0, 21), real.slice(21)];
  sheet("day-arc.png", half, 3, 1, 16);
  sheet("day-arc-2.png", rest, 3, 1, 16);
  sheet(
    "day-arc-tiles.png",
    all.filter((c) => c.shape.endsWith("tile")),
    9,
    1,
    8,
  );
  const close = ["daylight", "bezel gradient", "jewel", "glass soft", "metal"];
  const near = real.filter((c) => close.includes(c.id) && c.shape !== "arch");
  sheet("day-arc-large.png", near, 2, 3, 40, 0);
}
