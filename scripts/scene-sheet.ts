#!/usr/bin/env bun
/**
 * The contact sheets of the photoreal scenes, to judge them before they ship:
 *
 *   bun scripts/scene-sheet.ts [scene...]     dist/sheets/scene-<name>.png: the lower part of a screen at five moments,
 *                                             over snow, grass and at night
 *
 * scripts/scene-sheet.lua runs the AddOn's own Lua and says where each texture lies; here they are only laid down, as
 * the game blends them. The bobber is a plain stand-in for DaylightUI's.
 */
import { spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { decodeBlp } from "./blp.ts";
import { Sheet } from "./info-bar-sheet.ts";
import { decodePng } from "./png.ts";
import { clamp01, mix } from "./texture-kit.ts";

const ROOT = resolve(import.meta.dir, "..");
/** A screen of 16 to 9 and the part of it, from below, that the sheet shows. */
const [W, H, SHOWN] = [1280, 720, 330];
const SCENES = ["water", "forge", "brew", "workshop", "sewing", "campfire"];
type Rgb = readonly [number, number, number];
/** Top and bottom of what lies behind: a plain stand-in for the world. */
const GROUNDS: readonly [Rgb, Rgb][] = [
  [
    [196, 212, 232],
    [236, 241, 248],
  ],
  [
    [142, 158, 128],
    [88, 104, 58],
  ],
  [
    [14, 17, 30],
    [24, 26, 30],
  ],
];

type Picture = { w: number; h: number; px: Uint8Array };
const pictures = new Map<string, Picture>();
function tga(bytes: Uint8Array): Picture {
  const [w, h] = [
    (bytes[12] ?? 0) + (bytes[13] ?? 0) * 256,
    (bytes[14] ?? 0) + (bytes[15] ?? 0) * 256,
  ];
  if (bytes[2] !== 2 || bytes[16] !== 32) throw new Error("only plain 32 bit TGA files");
  const [px, down] = [new Uint8Array(w * h * 4), ((bytes[17] ?? 0) & 0x20) !== 0];
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) {
      const from = 18 + (bytes[0] ?? 0) + ((down ? y : h - 1 - y) * w + x) * 4;
      const c = bytes.subarray(from, from + 4);
      px.set([c[2] ?? 0, c[1] ?? 0, c[0] ?? 0, c[3] ?? 0], (y * w + x) * 4);
    }
  return { w, h, px };
}
/** Our own plain drawing of a bobber, in the place of DaylightUI's: a round float, half red, with a thin mast. */
function bobber(): Picture {
  const n = 128;
  const px = new Uint8Array(n * n * 4);
  for (let i = 0; i < n * n; i++) {
    const [x, y] = [((i % n) + 0.5) / n - 0.5, 0.5 - (Math.floor(i / n) + 0.5) / n];
    const far = Math.hypot(x, y + 0.12) / 0.3;
    const light = 0.62 + 0.45 * clamp01(0.5 + (y + 0.12 - x) / 0.6) - 0.25 * Math.min(1, far) ** 4;
    const ball = clamp01((1 - far) * 20);
    const mast = clamp01((0.035 - Math.abs(x)) * 90) * (y > 0.1 && y < 0.46 ? 1 : 0);
    const color = ball > 0.5 ? (y > -0.12 ? [205, 48, 36] : [238, 232, 220]) : [96, 70, 48];
    px.set([...color.map((v) => Math.min(255, v * light)), 255 * Math.max(ball, mast)], i * 4);
  }
  return { w: n, h: n, px };
}
function open(name: string): Picture {
  const known = pictures.get(name);
  if (known) return known;
  let made: Picture = { w: 1, h: 1, px: new Uint8Array([255, 255, 255, 255]) };
  if (name === "bobber") made = bobber();
  else if (name !== "white") {
    const bytes = new Uint8Array(readFileSync(join(ROOT, "addons/Lustre/Textures", name)));
    if (name.endsWith(".tga")) made = tga(bytes);
    else {
      const it = name.endsWith(".blp") ? decodeBlp(bytes) : decodePng(bytes);
      made = { w: it.width, h: it.height, px: it.rgba };
    }
  }
  pictures.set(name, made);
  return made;
}

const texel = new Float64Array(4);
/** The color and alpha at a spot into texel, 2 by 2 as the game reads them. border: nothing outside. */
function look(p: Picture, u: number, v: number, repeat: boolean, border: boolean): Float64Array {
  texel.fill(0);
  if (border && (u < 0 || v < 0 || u > 1 || v > 1)) return texel;
  const [x, y] = [u * p.w - 0.5, v * p.h - 0.5];
  const [x0, y0] = [Math.floor(x), Math.floor(y)];
  for (let j = 0; j < 2; j++)
    for (let i = 0; i < 2; i++) {
      const share = (i ? x - x0 : 1 - x + x0) * (j ? y - y0 : 1 - y + y0);
      const col = repeat ? (((x0 + i) % p.w) + p.w) % p.w : Math.max(0, Math.min(p.w - 1, x0 + i));
      const at = (Math.max(0, Math.min(p.h - 1, y0 + j)) * p.w + col) * 4;
      for (let k = 0; k < 4; k++) texel[k] = (texel[k] ?? 0) + (share * (p.px[at + k] ?? 0)) / 255;
    }
  return texel;
}

type Mask = { p: Picture; x: number; y: number; w: number; h: number };
type Quad = {
  p: Picture;
  repeat: boolean;
  add: boolean;
  alpha: number;
  xy: number[];
  uv: number[];
  low: number[];
  high: number[];
  masks: Mask[];
};
type Cell = { scene: string; label: string; quads: Quad[] };

function cells(scene: string): Cell[] {
  const run = spawnSync("luajit", ["scripts/scene-sheet.lua", `${W}`, `${H}`, scene], {
    cwd: ROOT,
    encoding: "utf8",
    maxBuffer: 1 << 27,
  });
  if (run.status !== 0) throw new Error(run.stderr || "luajit did not run");
  const out: Cell[] = [];
  for (const line of run.stdout.trim().split("\n")) {
    const [what, a = "", b = "", ...rest] = line.split("\t");
    if (what === "count")
      console.log(`${a}: ${b} textures, ${rest[0]} seen at once, ${rest[1]} moved a frame`);
    else if (what === "cell") out.push({ scene: a, label: b, quads: [] });
    else {
      const n = rest.map(Number);
      const masks: Mask[] = [];
      for (let i = 27; i < rest.length; i += 5) {
        const [x = 0, y = 0, w = 1, h = 1] = n.slice(i + 1, i + 5);
        masks.push({ p: open(rest[i] ?? ""), x, y, w, h });
      }
      out.at(-1)?.quads.push({
        p: open(a),
        repeat: b === "REPEAT",
        add: n[0] === 1,
        alpha: n[1] ?? 1,
        xy: n.slice(3, 11),
        uv: n.slice(11, 19),
        low: n.slice(19, 23),
        high: n.slice(23, 27),
        masks,
      });
    }
  }
  return out;
}

/** One texture as two triangles, on a part of the sheet whose lower left corner is at left, bottom. */
function lay(s: Sheet, q: Quad, left: number, bottom: number): void {
  const point = (i: number) =>
    [
      q.xy[i * 2] ?? 0,
      q.xy[i * 2 + 1] ?? 0,
      q.uv[i * 2] ?? 0,
      q.uv[i * 2 + 1] ?? 0,
      i % 2 === 0 ? 1 : 0,
    ] as const;
  for (const [a, b, c] of [
    [point(0), point(1), point(2)],
    [point(2), point(1), point(3)],
  ] as const) {
    const area = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1]);
    if (Math.abs(area) < 1e-6) continue;
    const y0 = Math.max(0, Math.floor(Math.min(a[1], b[1], c[1])));
    const y1 = Math.min(SHOWN, Math.ceil(Math.max(a[1], b[1], c[1])));
    const x0 = Math.max(0, Math.floor(Math.min(a[0], b[0], c[0])));
    const x1 = Math.min(W, Math.ceil(Math.max(a[0], b[0], c[0])));
    for (let y = y0; y < y1; y++)
      for (let x = x0; x < x1; x++) {
        const [px, py] = [x + 0.5, y + 0.5];
        const wb = ((px - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (py - a[1])) / area;
        const wc = ((b[0] - a[0]) * (py - a[1]) - (px - a[0]) * (b[1] - a[1])) / area;
        const wa = 1 - wb - wc;
        // The shared edge of two triangles belongs to one of them only.
        if (wa < 0 || wb < 0 || wc <= 0) if (wa < 0 || wb < 0 || wc < 0 || area < 0) continue;
        const at = (k: 2 | 3 | 4) => a[k] * wa + b[k] * wb + c[k] * wc;
        const up = at(4);
        let alpha = q.alpha * mix(q.low[3] ?? 1, q.high[3] ?? 1, up);
        for (const m of q.masks) {
          if (alpha <= 0.002) break;
          alpha *= look(m.p, (px - m.x) / m.w + 0.5, 0.5 - (py - m.y) / m.h, false, true)[3] ?? 0;
        }
        if (alpha <= 0.002) continue;
        const t = look(q.p, at(2), at(3), q.repeat, false);
        const solid = clamp01(alpha * (t[3] ?? 0));
        if (solid <= 0) continue;
        const o = ((bottom - 1 - y) * s.width + left + x) * 4;
        for (let k = 0; k < 3; k++) {
          const color = 255 * (t[k] ?? 0) * mix(q.low[k] ?? 1, q.high[k] ?? 1, up);
          const under = s.rgba[o + k] ?? 0;
          s.rgba[o + k] = Math.min(255, q.add ? under + color * solid : mix(under, color, solid));
        }
      }
  }
}

function sheet(scene: string): void {
  const all = cells(scene);
  const out = new Sheet(GROUNDS.length * (W + 6), all.length * (SHOWN + 6), [0, 0, 0]);
  all.forEach((cell, row) => {
    GROUNDS.forEach(([top, low], col) => {
      const [left, bottom] = [col * (W + 6), row * (SHOWN + 6) + SHOWN];
      for (let y = 0; y < SHOWN; y++)
        for (let x = 0; x < W; x++) {
          const k = y / SHOWN;
          const grain = 0.94 + 0.06 * Math.sin(x * 0.7 + Math.sin(y * 0.9) * 3) * Math.sin(y * 1.3);
          const color = top.map((v, i) => mix(low[i] ?? 0, v, k) * grain);
          out.blend(left + x, bottom - 1 - y, color, 1);
        }
      for (const q of cell.quads) lay(out, q, left, bottom);
    });
  });
  out.save(`scene-${scene}.png`);
}

if (import.meta.main) {
  const wanted = process.argv.slice(2);
  for (const scene of wanted.length ? wanted : SCENES) sheet(scene);
}
