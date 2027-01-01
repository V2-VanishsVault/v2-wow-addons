/**
 * Contact sheets of the Ring and the Pill, to judge them before they ship: `bun scripts/arrow-layout-textures.ts sheet`.
 *   dist/sheets/arrow-layouts.png        both at their real size, on a dark cave, on snow and on grass
 *   dist/sheets/arrow-layouts-large.png  three times as large, to see the edges
 * arrow-layout-sheet.lua runs the AddOn's own Lua and says where each texture and each word lies. The box of the Pill is
 * DaylightUI's and does not run here: a plain dark one stands in for it. The words are in Source Sans.
 */
import { spawnSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { ARC_PICTURES } from "./day-arc-textures.ts";
import { Sheet, write } from "./info-bar-sheet.ts";
import { decodePng } from "./png.ts";
import { clamp01, mix, smoothstep } from "./texture-kit.ts";
import { render, TEXTURES } from "./textures.ts";

const ROOT = resolve(import.meta.dir, "..");
const GROUNDS = [
  [30, 29, 36],
  [226, 233, 242],
  [92, 112, 58],
] as const;

type Mip = { w: number; h: number; px: Float32Array };
type Row = { what: string; words: string[]; n: number[] };
type Cell = { kind: string; rows: Row[] };

/** A picture with its smaller copies, each half as large, as the game keeps them. Colors times alpha. */
const files = new Map<string, Mip[]>();
function mips(name: string): Mip[] {
  const had = files.get(name);
  if (had) return had;
  const drawn = ARC_PICTURES.find((p) => p.name === name);
  const own = TEXTURES.find((t) => t.name === name);
  const path = join(ROOT, "addons/Lustre/Textures", `${name}.png`);
  const p = name.endsWith("WHITE8X8")
    ? { width: 1, height: 1, rgba: new Uint8Array(4).fill(255) }
    : drawn
      ? { width: drawn.width, height: drawn.height, rgba: drawn.pixels() }
      : own && !existsSync(path)
        ? { width: own.width, height: own.height, rgba: render(own) }
        : decodePng(new Uint8Array(readFileSync(path)));
  let now: Mip = { w: p.width, h: p.height, px: new Float32Array(p.width * p.height * 4) };
  for (let i = 0; i < now.px.length; i += 4) {
    const a = (p.rgba[i + 3] ?? 0) / 255;
    for (let k = 0; k < 3; k++) now.px[i + k] = (p.rgba[i + k] ?? 0) * a;
    now.px[i + 3] = a;
  }
  const list = [now];
  while (now.w === now.h && now.w > 8) {
    const from = now;
    const [w, h] = [from.w / 2, from.h / 2];
    const px = new Float32Array(w * h * 4);
    for (let y = 0; y < h; y++)
      for (let x = 0; x < w; x++)
        for (let k = 0; k < 4; k++) {
          const at = (i: number, j: number) =>
            from.px[((2 * y + j) * from.w + 2 * x + i) * 4 + k] ?? 0;
          px[(y * w + x) * 4 + k] = (at(0, 0) + at(1, 0) + at(0, 1) + at(1, 1)) / 4;
        }
    now = { w, h, px };
    list.push(now);
  }
  files.set(name, list);
  return list;
}

function texel(m: Mip, u: number, v: number): number[] {
  const [x, y] = [u * m.w - 0.5, v * m.h - 0.5];
  const [x0, y0] = [Math.floor(x), Math.floor(y)];
  const out = [0, 0, 0, 0];
  for (const [i, j] of [
    [0, 0],
    [1, 0],
    [0, 1],
    [1, 1],
  ] as const) {
    const share = (1 - Math.abs(x - x0 - i)) * (1 - Math.abs(y - y0 - j));
    const col = Math.max(0, Math.min(m.w - 1, x0 + i));
    const row = Math.max(0, Math.min(m.h - 1, y0 + j));
    for (let k = 0; k < 4; k++)
      out[k] = (out[k] ?? 0) + share * (m.px[(row * m.w + col) * 4 + k] ?? 0);
  }
  return out;
}

function cells(): Cell[] {
  const run = spawnSync("luajit", [join("scripts", "arrow-layout-sheet.lua")], {
    cwd: ROOT,
    encoding: "utf8",
    maxBuffer: 1 << 28,
  });
  if (run.status !== 0) throw new Error(run.stderr || "luajit did not run");
  const out: Cell[] = [];
  for (const line of run.stdout.trim().split("\n")) {
    const [what = "", ...rest] = line.split("\t");
    if (what === "cell") out.push({ kind: rest[0] ?? "", rows: [] });
    else out.at(-1)?.rows.push({ what, words: rest, n: rest.map(Number) });
  }
  return out;
}

/** Two triangles, each corner with its own place in the file and its own color. */
function quad(s: Sheet, row: Row, midX: number, midY: number, scale: number): void {
  const n = row.n.slice(2);
  const px = (i: number) => midX + (n[2 * i] ?? 0) * scale;
  const py = (i: number) => midY - (n[2 * i + 1] ?? 0) * scale;
  const cut = n.slice(8, 16);
  const colors = n.slice(16, 24);
  const list = mips(row.words[0] ?? "");
  const wide = Math.hypot(px(2) - px(0), py(2) - py(0));
  const turns = Math.max(1e-4, Math.abs((cut[4] ?? 1) - (cut[0] ?? 0)));
  const m = list.findLast((one) => one.w * turns >= wide * 0.9) ?? (list[0] as Mip);
  const done = new Set<number>();
  for (const [i, j, k] of [
    [0, 1, 2],
    [2, 1, 3],
  ] as const) {
    const [ax, ay, bx, by, cx, cy] = [px(i), py(i), px(j), py(j), px(k), py(k)];
    const area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay);
    if (Math.abs(area) < 1e-9) continue;
    for (let y = Math.floor(Math.min(ay, by, cy)); y <= Math.max(ay, by, cy); y++)
      for (let x = Math.floor(Math.min(ax, bx, cx)); x <= Math.max(ax, bx, cx); x++) {
        const [dx, dy] = [x + 0.5 - ax, y + 0.5 - ay];
        const p = (dx * (cy - ay) - (cx - ax) * dy) / area;
        const q = ((bx - ax) * dy - dx * (by - ay)) / area;
        if (p < 0 || q < 0 || p + q > 1 || done.has(y * s.width + x)) continue;
        done.add(y * s.width + x);
        const of = (at: (c: number) => number) => at(i) * (1 - p - q) + at(j) * p + at(k) * q;
        const c = texel(
          m,
          of((v) => cut[2 * v] ?? 0),
          of((v) => cut[2 * v + 1] ?? 0),
        );
        const side = of((v) => (v > 1 ? 1 : 0));
        const tint = (at: number) => mix(colors[at] ?? 1, colors[at + 4] ?? 1, side);
        const a = clamp01((c[3] ?? 0) * tint(3));
        if (a <= 0 || x < 0 || y < 0 || x >= s.width || y >= s.height) continue;
        const color = [0, 1, 2].map((at) => ((c[at] ?? 0) / (c[3] || 1)) * tint(at));
        if (row.words[1] !== "ADD") s.blend(x, y, color, a);
        else
          for (let at = 0; at < 3; at++) {
            const to = (y * s.width + x) * 4 + at;
            s.rgba[to] = Math.min(255, (s.rgba[to] ?? 0) + (color[at] ?? 0) * a);
          }
      }
  }
}

/** In place of DaylightUI's shell: dark, round corners, a soft shadow and a thin line. */
function box(s: Sheet, row: Row, midX: number, midY: number, scale: number): void {
  const [l = 0, b = 0, r = 0, t = 0] = row.n;
  const [cx, cy] = [midX + ((l + r) / 2) * scale, midY - ((b + t) / 2) * scale];
  const [hw, hh, round] = [((r - l) / 2) * scale, ((t - b) / 2) * scale, 8 * scale];
  for (let y = Math.floor(cy - hh - 8); y < cy + hh + 8; y++)
    for (let x = Math.floor(cx - hw - 8); x < cx + hw + 8; x++) {
      const [qx, qy] = [Math.abs(x + 0.5 - cx) - hw + round, Math.abs(y + 0.5 - cy) - hh + round];
      const d =
        Math.hypot(Math.max(qx, 0), Math.max(qy, 0)) + Math.min(Math.max(qx, qy), 0) - round;
      s.blend(x, y, [0, 0, 0], 0.35 * (1 - smoothstep(0, 6 * scale, d)));
      s.blend(x, y, [17, 17, 21], 0.9 * clamp01(0.5 - d));
      s.blend(x, y, [52, 52, 60], clamp01(0.5 - d) * clamp01(d + 0.5 + scale));
    }
}

const nowhere = new Sheet(1, 1);
function text(s: Sheet, row: Row, midX: number, midY: number, scale: number): void {
  const [, size = 12, , l = 0, , r = 0, t = 0, room = 0, ...color] = row.n;
  const words = row.words[0] ?? "";
  const px = size * scale;
  const long = (one: string) => write(nowhere, one, 0, -999, px);
  const lines = [""];
  for (const word of words.split(" ")) {
    const now = lines.at(-1) ?? "";
    const next = now ? `${now} ${word}` : word;
    if (now && room > 0 && long(next) > room * scale) lines.push(word);
    else lines[lines.length - 1] = next;
  }
  const ink = color.map((c) => c * 255) as unknown as readonly [number, number, number];
  for (const [i, one] of lines.entries()) {
    const from = (row.words[2] ?? "").includes("LEFT")
      ? midX + l * scale
      : midX + ((l + r) / 2) * scale - long(one) / 2;
    write(s, one, Math.round(from), Math.round(midY - t * scale + px * (0.95 + 1.2 * i)), px, ink);
  }
}

function put(s: Sheet, cell: Cell, x: number, y: number, scale: number): void {
  for (const row of cell.rows)
    (row.what === "quad" ? quad : row.what === "box" ? box : text)(s, row, x, y, scale);
}

/** The ground has a little life in it, so that a shadow and a soft edge can be judged. */
function ground(s: Sheet, top: number, high: number, color: readonly number[]): void {
  for (let y = top; y < top + high; y++)
    for (let x = 0; x < s.width; x++) {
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

export function sheet(): void {
  const all = cells();
  const rings = all.filter((c) => c.kind === "ring");
  const pills = all.filter((c) => c.kind === "pill");
  const [WIDE, RING, PILL, COLUMNS] = [200, 212, 112, 5];
  const part = (RING + PILL) * Math.ceil(rings.length / COLUMNS);
  const s = new Sheet(COLUMNS * WIDE, part * GROUNDS.length);
  for (const [g, color] of GROUNDS.entries()) {
    ground(s, g * part, part, color);
    for (const [i, ring] of rings.entries()) {
      const x = (i % COLUMNS) * WIDE + WIDE / 2;
      const y = g * part + Math.floor(i / COLUMNS) * (RING + PILL);
      put(s, ring, x, y + 76, 1);
      const pill = pills[i];
      if (pill) put(s, pill, x, y + RING + 40, 1);
    }
  }
  s.save("arrow-layouts.png");
  const near = [0, 2, 5];
  const large = new Sheet(near.length * 560, 860);
  ground(large, 0, large.height, GROUNDS[0]);
  for (const [i, at] of near.entries()) {
    put(large, rings[at] as Cell, i * 560 + 280, 190, 3);
    put(large, pills[at] as Cell, i * 560 + 280, 680, 3);
  }
  large.save("arrow-layouts-large.png");
}
