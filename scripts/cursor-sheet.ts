/**
 * The contact sheet of the Cursor page, to judge it before it ships: `bun scripts/cursor-textures.ts sheet`.
 * Every look on snow, on grass and in a cave, into dist/sheets/cursor.png. scripts/cursor-sheet.lua runs the AddOn's
 * own Lua and says where each texture lies; here they are only laid down, as the game blends them.
 * Left to right, top to bottom, each at its default settings: the ten looks around the pointer, the same as
 * tiles of the page, the eight trails and
 * two of them at a low frame rate, the opacity slider at 10, 25, 50 and 100% for both, the ring in its five widths.
 * What circles in space has a sheet of its own as well: see orbits().
 */
import { spawnSync } from "node:child_process";
import { join, resolve } from "node:path";
import { DRAWINGS, type Drawing } from "./cursor-textures.ts";
import { Sheet } from "./info-bar-sheet.ts";
import { clamp01, mix, TAU } from "./texture-kit.ts";

const ROOT = resolve(import.meta.dir, "..");
const SCALE = 1.5; // pixels for each unit of the game, about what a large screen shows
const GROUNDS = [
  [232, 238, 246],
  [104, 116, 78],
  [20, 19, 25],
] as const;

type Quad = {
  file: Drawing;
  add: boolean;
  alpha: number;
  /** Upper left, lower left, upper right, lower right, in units with y up. */
  corners: [number, number][];
  /** Bottom, then top. */
  colors: number[];
  cut: number[];
  arc: [number, number];
};
export type Cell = { kind: string; id: string; w: number; h: number; quads: Quad[] };

/** What the AddOn would draw. Numbers of a line: see dump() in cursor-sheet.lua. */
export function cells(): Cell[] {
  const run = spawnSync("luajit", [join("scripts", "cursor-sheet.lua")], {
    cwd: ROOT,
    encoding: "utf8",
    maxBuffer: 1 << 26,
  });
  if (run.status !== 0) throw new Error(run.stderr || "luajit did not run");
  const out: Cell[] = [];
  for (const line of run.stdout.trim().split("\n")) {
    const [what, a = "", b = "", ...rest] = line.split("\t");
    const n = rest.map(Number);
    if (what === "cell") {
      out.push({ kind: a, id: b, w: n[0] ?? 0, h: n[1] ?? 0, quads: [] });
      continue;
    }
    const file = DRAWINGS.find((d) => `cursor/${d.name}` === a);
    if (!file) throw new Error(`${a} is not drawn by scripts/cursor-textures.ts`);
    const [alpha = 1, x = 0, y = 0, w = 0, h = 0, turn = 0, from = 0, to = 1] = n;
    const [c, s] = [Math.cos(turn), Math.sin(turn)];
    const off = n.slice(18, 26);
    const corners = [
      [-w / 2, h / 2],
      [-w / 2, -h / 2],
      [w / 2, h / 2],
      [w / 2, -h / 2],
    ].map(([u = 0, v = 0], i): [number, number] => [
      x + u * c - v * s + (off[2 * i] ?? 0),
      y + u * s + v * c + (off[2 * i + 1] ?? 0),
    ]);
    out.at(-1)?.quads.push({
      file,
      add: b === "ADD",
      alpha,
      corners,
      colors: n.slice(8, 14),
      cut: n.slice(14, 18),
      arc: [from, to],
    });
  }
  return out;
}

function texel(d: Drawing, u: number, v: number): [number, number] {
  const px = d.pixels();
  const [x, y] = [u * d.w - 0.5, v * d.h - 0.5];
  const [x0, y0] = [Math.floor(x), Math.floor(y)];
  let gray = 0;
  let alpha = 0;
  for (let j = 0; j < 2; j++)
    for (let i = 0; i < 2; i++) {
      const share = (1 - Math.abs(x - x0 - i)) * (1 - Math.abs(y - y0 - j));
      const col = Math.max(0, Math.min(d.w - 1, x0 + i));
      const row = Math.max(0, Math.min(d.h - 1, y0 + j));
      const at = (row * d.w + col) * 4;
      const a = (px[at + 3] ?? 0) / 255;
      gray += (share * a * (px[at] ?? 0)) / 255;
      alpha += share * a;
    }
  return [alpha > 0 ? gray / alpha : 0, alpha];
}

/** Lays one quad down as two triangles. */
function lay(
  s: Sheet,
  q: Quad,
  left: number,
  top: number,
  high: number,
  clip: number[],
  scale = SCALE,
) {
  const [l = 0, r = 1, t = 0, b = 1] = q.cut;
  const at = q.corners.map(([x, y]) => [left + x * scale, top + (high - y) * scale] as const);
  const uv = [
    [0, 0],
    [0, 1],
    [1, 0],
    [1, 1],
  ] as const;
  const done = new Set<number>();
  for (const [i, j, k] of [
    [0, 1, 2],
    [2, 1, 3],
  ] as const) {
    const [p, q1, q2] = [at[i], at[j], at[k]];
    const [e, f, g] = [uv[i], uv[j], uv[k]];
    if (!(p && q1 && q2 && e && f && g)) continue;
    const area = (q1[0] - p[0]) * (q2[1] - p[1]) - (q2[0] - p[0]) * (q1[1] - p[1]);
    if (Math.abs(area) < 1e-6) continue;
    const x0 = Math.max(clip[0] ?? 0, Math.floor(Math.min(p[0], q1[0], q2[0])));
    const x1 = Math.min((clip[1] ?? 0) - 1, Math.ceil(Math.max(p[0], q1[0], q2[0])));
    const y0 = Math.max(clip[2] ?? 0, Math.floor(Math.min(p[1], q1[1], q2[1])));
    const y1 = Math.min((clip[3] ?? 0) - 1, Math.ceil(Math.max(p[1], q1[1], q2[1])));
    for (let y = y0; y <= y1; y++)
      for (let x = x0; x <= x1; x++) {
        const [dx, dy] = [x + 0.5 - p[0], y + 0.5 - p[1]];
        const m = (dx * (q2[1] - p[1]) - (q2[0] - p[0]) * dy) / area;
        const n = ((q1[0] - p[0]) * dy - dx * (q1[1] - p[1])) / area;
        if (m < 0 || n < 0 || m + n > 1 || done.has(y * s.width + x)) continue;
        done.add(y * s.width + x);
        const u = e[0] + m * (f[0] - e[0]) + n * (g[0] - e[0]);
        const v = e[1] + m * (f[1] - e[1]) + n * (g[1] - e[1]);
        // The part of the round a swipe shows, from the top, clockwise.
        const round = (Math.atan2(u - 0.5, 0.5 - v) / TAU + 1) % 1;
        if (round < q.arc[0] || round > q.arc[1]) continue;
        const [gray, a] = texel(q.file, mix(l, r, u), mix(t, b, v));
        const color = [0, 1, 2].map(
          (c) => 255 * gray * mix(q.colors[c + 3] ?? 1, q.colors[c] ?? 1, v),
        );
        if (!q.add) {
          s.blend(x, y, color, clamp01(a * q.alpha));
          continue;
        }
        const o = (y * s.width + x) * 4;
        for (let c = 0; c < 3; c++)
          s.rgba[o + c] = Math.min(255, (s.rgba[o + c] ?? 0) + (color[c] ?? 0) * a * q.alpha);
      }
  }
}

function paint(s: Sheet, ground: readonly number[], x: number, y: number, w: number, h: number) {
  for (let py = 0; py < h; py++)
    for (let px = 0; px < w; px++) {
      const grain = 1 + 0.04 * Math.sin(px * 0.05 + Math.sin(py * 0.04));
      s.blend(
        x + px,
        y + py,
        ground.map((v) => Math.min(255, v * grain)),
        1,
      );
    }
}

/**
 * dist/sheets/cursor-orbits.png: what circles in space at eight moments, 0.3 seconds apart, a row for each ground. First
 * the four looks three times as large as a small screen shows them, then all of it, with more pieces too, at that size.
 */
function orbits(all: readonly Cell[]): void {
  const each = 8;
  const shown = all.filter((c) => c.kind === "moment");
  const runs = Array.from({ length: shown.length / each }, (_, i) =>
    shown.slice(i * each, (i + 1) * each),
  );
  const parts = [
    { scale: 3, list: runs.slice(0, 4) },
    { scale: 1, list: runs },
  ];
  const side = 84;
  const wide = each * side * 3;
  const height = parts.reduce((n, p) => n + p.list.length * 3 * side * p.scale, 0);
  const s = new Sheet(wide, height, [60, 60, 66]);
  let top = 0;
  for (const { scale, list } of parts)
    for (const run of list)
      for (const ground of GROUNDS) {
        const px = side * scale;
        for (const [i, cell] of run.entries()) {
          paint(s, ground, i * px, top, px, px);
          for (const q of cell.quads)
            lay(s, q, i * px, top, cell.h, [i * px, (i + 1) * px, top, top + px], scale);
        }
        top += px;
      }
  s.save("cursor-orbits.png");
}

export function sheet(): void {
  const all = cells();
  orbits(all);
  const kinds = ["around", "tile", "trail", "opacity", "opacity of the trail", "ring"].map((kind) =>
    all.filter((c) => c.kind === kind),
  );
  const gap = 10;
  const wide = (c: Cell) => Math.round(c.w * SCALE);
  const tall = (c: Cell) => Math.round(c.h * SCALE);
  const rows = kinds.map((list) => Math.ceil(list.length / 2));
  const width = Math.max(...kinds.map((k) => (k[0] ? 2 * (3 * wide(k[0]) + gap) : 0)));
  const height = kinds.reduce((n, k, i) => n + (rows[i] ?? 0) * ((k[0] ? tall(k[0]) : 0) + gap), 0);
  const s = new Sheet(width, height, [60, 60, 66]);
  let top = 0;
  for (const list of kinds) {
    for (const [i, cell] of list.entries()) {
      const [w, h] = [wide(cell), tall(cell)];
      const x = (i % 2) * (3 * w + gap);
      const y = top + Math.floor(i / 2) * (h + gap);
      for (const [g, ground] of GROUNDS.entries()) {
        const left = x + g * w;
        paint(s, ground, left, y, w, h);
        for (const q of cell.quads) lay(s, q, left, y, cell.h, [left, left + w, y, y + h]);
      }
    }
    const first = list[0];
    if (first) top += Math.ceil(list.length / 2) * (tall(first) + gap);
  }
  s.save("cursor.png");
}
