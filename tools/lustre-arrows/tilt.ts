#!/usr/bin/env bun
/**
 * Draws Lustre's arrows seen from the side, as the game draws them, to look at; nothing ships.
 *
 *   bun tools/lustre-arrows/tilt.ts <file.png> [modern|gilded|flat]
 *
 * tilt.lua runs the AddOn's own Lua and says where each texture lies; here they are only laid down. A row is one
 * arrow: from above, then in eight headings. Under it the same as large as in the game, 40 units, on dark, on
 * snow and on grass.
 */
import { spawnSync } from "node:child_process";
import { readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { decodePng, encodePng } from "../../scripts/png.ts";

const ROOT = resolve(import.meta.dir, "..", "..");
const ART = join(ROOT, "addons", "Lustre", "Textures");
type Point = [number, number];
type Quad = {
  file: string;
  add: boolean;
  color: number[];
  cut: number[];
  /** Upper left, lower left, upper right, lower right; y up, from the middle of the arrow. */
  corners: Point[];
};
type Arrow = { set: string; tall: number; quads: Quad[] };

function arrows(): Arrow[] {
  const run = spawnSync("luajit", [join("tools", "lustre-arrows", "tilt.lua")], {
    cwd: ROOT,
    encoding: "utf8",
    maxBuffer: 1 << 28,
  });
  if (run.status !== 0) throw new Error(run.stderr || "luajit did not run");
  const out: Arrow[] = [];
  for (const line of run.stdout.trim().split("\n")) {
    const [what, a = "", b = "", ...rest] = line.split("\t");
    if (what === "arrow") {
      out.push({ set: a, tall: Number(rest[1]), quads: [] });
      continue;
    }
    const n = rest.map(Number);
    const corners = [8, 10, 12, 14].map((i): Point => [n[i] ?? 0, n[i + 1] ?? 0]);
    out.at(-1)?.quads.push({
      file: a,
      add: b === "ADD",
      color: n.slice(0, 4),
      cut: n.slice(4, 8),
      corners,
    });
  }
  return out;
}

type Mips = { side: number; px: Float32Array }[];
const known = new Map<string, Mips>();
/** A picture made smaller by halves, as the game keeps it, so that one drawn small is not grainy. */
function mips(name: string): Mips {
  const had = known.get(name);
  if (had) return had;
  const p = decodePng(new Uint8Array(readFileSync(join(ART, `${name}.png`))));
  let px = new Float32Array(p.width * p.height * 4);
  for (let i = 0; i < px.length; i += 4) {
    const a = (p.rgba[i + 3] ?? 0) / 255;
    for (let k = 0; k < 3; k++) px[i + k] = ((p.rgba[i + k] ?? 0) / 255) * a;
    px[i + 3] = a;
  }
  let side = p.width;
  const list = [{ side, px }];
  while (side > 8) {
    const half = side / 2;
    const next = new Float32Array(half * half * 4);
    for (let y = 0; y < half; y++)
      for (let x = 0; x < half; x++)
        for (let k = 0; k < 4; k++) {
          const at = (a: number, b: number) => px[((y * 2 + b) * side + x * 2 + a) * 4 + k] ?? 0;
          next[(y * half + x) * 4 + k] = (at(0, 0) + at(1, 0) + at(0, 1) + at(1, 1)) / 4;
        }
    px = next;
    side = half;
    list.push({ side, px });
  }
  known.set(name, list);
  return list;
}

class Page {
  readonly px: Float32Array;
  constructor(
    readonly w: number,
    readonly h: number,
  ) {
    this.px = new Float32Array(w * h * 3);
  }

  ground(left: number, top: number, w: number, h: number, color: readonly number[]) {
    for (let y = top; y < top + h; y++)
      for (let x = left; x < left + w; x++) {
        const grain = 1 + 0.05 * Math.sin(x * 0.043 + 2 * Math.sin(y * 0.031));
        for (let k = 0; k < 3; k++)
          this.px[(y * this.w + x) * 3 + k] = Math.min(1, ((color[k] ?? 0) / 255) * grain);
      }
  }

  /** Every quad here is flat, so three of its corners say all. */
  lay(q: Quad, midX: number, midY: number, scale: number) {
    const at = (i: number): Point => {
      const [x, y] = q.corners[i] as Point;
      return [midX + x * scale, midY - y * scale];
    };
    const [ul, ll, ur] = [at(0), at(1), at(2)];
    const ex: Point = [ur[0] - ul[0], ur[1] - ul[1]];
    const ey: Point = [ll[0] - ul[0], ll[1] - ul[1]];
    const det = ex[0] * ey[1] - ex[1] * ey[0];
    if (Math.abs(det) < 1e-6) return;
    const [l = 0, r = 1, t = 0, b = 1] = q.cut;
    const list = mips(q.file);
    const size = Math.sqrt(Math.abs(det) / ((r - l) * (b - t)));
    const m = list.reduce((best, one) => (one.side >= size * 0.8 ? one : best));
    const xs = [ul[0], ur[0], ll[0], ur[0] + ey[0]];
    const ys = [ul[1], ur[1], ll[1], ur[1] + ey[1]];
    const [x0, x1] = [
      Math.max(0, Math.floor(Math.min(...xs))),
      Math.min(this.w - 1, Math.max(...xs)),
    ];
    const [y0, y1] = [
      Math.max(0, Math.floor(Math.min(...ys))),
      Math.min(this.h - 1, Math.max(...ys)),
    ];
    for (let y = y0; y <= y1; y++)
      for (let x = x0; x <= x1; x++) {
        const dx = x + 0.5 - ul[0];
        const dy = y + 0.5 - ul[1];
        const u = (dx * ey[1] - dy * ey[0]) / det;
        const v = (ex[0] * dy - ex[1] * dx) / det;
        if (u < 0 || v < 0 || u >= 1 || v >= 1) continue;
        const fx = (l + u * (r - l)) * m.side - 0.5;
        const fy = (t + v * (b - t)) * m.side - 0.5;
        const [cx, cy] = [Math.floor(fx), Math.floor(fy)];
        const c = [0, 0, 0, 0];
        for (let j = 0; j < 2; j++)
          for (let i = 0; i < 2; i++) {
            const share = (i ? fx - cx : 1 - fx + cx) * (j ? fy - cy : 1 - fy + cy);
            const sx = Math.min(m.side - 1, Math.max(0, cx + i));
            const sy = Math.min(m.side - 1, Math.max(0, cy + j));
            for (let k = 0; k < 4; k++)
              c[k] = (c[k] ?? 0) + share * (m.px[(sy * m.side + sx) * 4 + k] ?? 0);
          }
        const alpha = q.color[3] ?? 1;
        const o = (y * this.w + x) * 3;
        for (let k = 0; k < 3; k++) {
          const under = (this.px[o + k] ?? 0) * (q.add ? 1 : 1 - (c[3] ?? 0) * alpha);
          this.px[o + k] = Math.min(1, under + (c[k] ?? 0) * (q.color[k] ?? 1) * alpha);
        }
      }
  }

  save(path: string, by: number) {
    const [w, h] = [this.w / by, this.h / by];
    const small = new Uint8Array(w * h * 4).fill(255);
    for (let y = 0; y < h; y++)
      for (let x = 0; x < w; x++)
        for (let k = 0; k < 3; k++) {
          let sum = 0;
          for (let j = 0; j < by; j++)
            for (let i = 0; i < by; i++)
              sum += this.px[((y * by + j) * this.w + x * by + i) * 3 + k] ?? 0;
          small[(y * w + x) * 4 + k] = (255 * sum) / by / by;
        }
    writeFileSync(path, encodePng(w, h, small));
  }
}

const GROUNDS = [
  [30, 30, 38],
  [236, 241, 248],
  [96, 112, 66],
] as const;
const SS = 2; // points of the page for each of its pixels, along a side
const HEADINGS = 9;
const [CELL, SMALL] = [171, 57];

const [path, only] = process.argv.slice(2);
if (!path) {
  console.error("usage: bun tools/lustre-arrows/tilt.ts <file.png> [modern|gilded|flat]");
  process.exit(1);
}
const all = arrows().filter((a) => !only || a.set === only);
const rows = all.length / HEADINGS / 2;
const page = new Page(HEADINGS * CELL * SS, rows * (CELL + SMALL) * SS);
for (let row = 0; row < rows; row++) {
  const top = row * (CELL + SMALL) * SS;
  const color = GROUNDS[row % 3] as readonly number[];
  page.ground(0, top, page.w, CELL * SS, color);
  for (const [g, ground] of GROUNDS.entries())
    page.ground(
      g * HEADINGS * SMALL * SS,
      top + CELL * SS,
      HEADINGS * SMALL * SS,
      SMALL * SS,
      ground,
    );
  for (let i = 0; i < HEADINGS; i++) {
    const large = all[row * HEADINGS * 2 + i];
    const small = all[row * HEADINGS * 2 + HEADINGS + i];
    for (const q of large?.quads ?? [])
      page.lay(q, (i + 0.5) * CELL * SS, top + (CELL * SS) / 2, SS);
    for (let g = 0; g < 3; g++)
      for (const q of small?.quads ?? [])
        page.lay(q, (g * HEADINGS + i + 0.5) * SMALL * SS, top + (CELL + SMALL / 2) * SS, SS);
  }
}
page.save(path, SS);
