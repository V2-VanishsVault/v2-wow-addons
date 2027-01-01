#!/usr/bin/env bun
/**
 * The example of the Presets page with several looks, into dist/sheets/presets-example.png:
 * `bun scripts/presets-example-sheet.ts`. Left in real size, right three times as large.
 * scripts/presets-example-sheet.lua runs the AddOn's own Lua and says where each texture lies; here they are only laid
 * down. Each pixel takes one spot of a texture and no edge is smoothed.
 *
 * Stand-ins: the 3D figure and the flat portrait, which only the game has. Not shown: what moves.
 */
import { spawnSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { Sheet, write } from "./info-bar-sheet.ts";
import { decodePng } from "./png.ts";
import { clamp01, mix } from "./texture-kit.ts";

const ROOT = resolve(import.meta.dir, "..");
const TEXTURES = join(ROOT, "addons", "Lustre", "Textures");
const ZOOM = 3;
const WHITE = /WHITE8X8$/; // the game's white picture
type Corner = { x: number; y: number; u: number; v: number };
type Quad = { file: string; corners: Corner[] };
type Tex = Quad & { add: boolean; tall: boolean; from: number[]; to: number[]; masks: Mask[] };
type Mask = Quad & { clear: boolean };
type Model = { box: number[]; cut: number[] };
type Cell = { name: string; W: number; H: number; parts: (Tex | Model)[] };

function quad(fields: string[]): Quad {
  const n = fields.slice(2, 18).map(Number);
  const corners = [0, 4, 8, 12].map((i) => {
    const [x = 0, y = 0, u = 0, v = 0] = n.slice(i, i + 4);
    return { x, y, u, v };
  });
  return { file: fields[0] ?? "", corners };
}

function cells(): Cell[] {
  const run = spawnSync("luajit", [join("scripts", "presets-example-sheet.lua")], {
    cwd: ROOT,
    encoding: "utf8",
    maxBuffer: 1 << 26,
  });
  if (run.status !== 0) throw new Error(run.stderr || "luajit did not run");
  const out: Cell[] = [];
  let last: Tex | undefined;
  for (const line of run.stdout.trim().split("\n")) {
    const [what, ...f] = line.split("\t");
    const now = out.at(-1);
    if (what === "cell")
      out.push({ name: f[0] ?? "", W: Number(f[1]), H: Number(f[2]), parts: [] });
    else if (what === "model")
      now?.parts.push({ box: f.slice(0, 4).map(Number), cut: f.slice(4).map(Number) });
    else if (what === "mask") last?.masks.push({ ...quad(f), clear: f[18] === "clear" });
    else {
      const colors = f.slice(19).map(Number);
      last = {
        ...quad(f),
        add: f[1] === "ADD",
        tall: f[18] === "VERTICAL",
        from: colors.slice(0, 4),
        to: colors.slice(4),
        masks: [],
      };
      now?.parts.push(last);
    }
  }
  return out;
}

type Image = { width: number; height: number; rgba: Uint8Array };
/** An uncompressed or run-length TGA of 32 bits, as our generators write them. */
function decodeTga(bytes: Uint8Array): Image {
  const width = (bytes[12] ?? 0) | ((bytes[13] ?? 0) << 8);
  const height = (bytes[14] ?? 0) | ((bytes[15] ?? 0) << 8);
  const size = (bytes[16] ?? 32) / 8;
  const down = ((bytes[17] ?? 0) & 0x20) !== 0;
  const rgba = new Uint8Array(width * height * 4);
  let at = 18 + (bytes[0] ?? 0);
  let left = 0;
  let same = false;
  for (let i = 0; i < width * height; i++) {
    if (bytes[2] === 10 && left === 0) {
      const head = bytes[at++] ?? 0;
      same = head > 127;
      left = (head & 127) + 1;
    }
    const row = Math.floor(i / width);
    const to = ((down ? row : height - 1 - row) * width + (i % width)) * 4;
    rgba.set(
      [
        bytes[at + 2] ?? 0,
        bytes[at + 1] ?? 0,
        bytes[at] ?? 0,
        size === 4 ? (bytes[at + 3] ?? 0) : 255,
      ],
      to,
    );
    left--;
    if (bytes[2] !== 10 || !same || left === 0) at += size;
  }
  return { width, height, rgba };
}

const images = new Map<string, Image | undefined>();
const missing = new Set<string>();
function image(file: string): Image | undefined {
  if (!images.has(file)) {
    const path = join(TEXTURES, file);
    const there = existsSync(path);
    if (!there && file !== "portrait" && file !== "solid" && !WHITE.test(file)) missing.add(file);
    const read = file.endsWith(".tga") ? decodeTga : decodePng;
    images.set(file, there ? read(new Uint8Array(readFileSync(path))) : undefined);
  }
  return images.get(file);
}
function texel({ width: w, height: h, rgba }: Image, u: number, v: number): number[] {
  const [x, y] = [clamp01(u) * w - 0.5, clamp01(v) * h - 0.5];
  const [x0, y0] = [Math.floor(x), Math.floor(y)];
  const at = (i: number, j: number, k: number) =>
    rgba[(Math.max(0, Math.min(h - 1, j)) * w + Math.max(0, Math.min(w - 1, i))) * 4 + k] ?? 0;
  return [0, 1, 2, 3].map((k) =>
    mix(
      mix(at(x0, y0, k), at(x0 + 1, y0, k), x - x0),
      mix(at(x0, y0 + 1, k), at(x0 + 1, y0 + 1, k), x - x0),
      y - y0,
    ),
  );
}

/** The game cuts a texture into two triangles. */
function hit({ corners }: Quad, x: number, y: number) {
  const [ul, ll, ur, lr] = corners as [Corner, Corner, Corner, Corner];
  for (const [a, b, c, far] of [
    [ul, ll, ur, false],
    [lr, ur, ll, true],
  ] as const) {
    const area = (b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y);
    if (Math.abs(area) < 1e-9) continue;
    const q = ((x - a.x) * (c.y - a.y) - (c.x - a.x) * (y - a.y)) / area;
    const r = ((b.x - a.x) * (y - a.y) - (x - a.x) * (b.y - a.y)) / area;
    if (q < 0 || r < 0 || q + r > 1 + 1e-9) continue;
    return {
      u: a.u + q * (b.u - a.u) + r * (c.u - a.u),
      v: a.v + q * (b.v - a.v) + r * (c.v - a.v),
      across: far ? 1 - r : r,
      up: far ? q : 1 - q,
    };
  }
}

/** Where a mask's picture is at a spot, also beyond its edge. */
function under({ corners, clear }: Mask, x: number, y: number) {
  const [a, b, c] = corners as [Corner, Corner, Corner];
  const area = (b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y);
  if (Math.abs(area) < 1e-9) return;
  const q = ((x - a.x) * (c.y - a.y) - (c.x - a.x) * (y - a.y)) / area;
  const r = ((b.x - a.x) * (y - a.y) - (x - a.x) * (b.y - a.y)) / area;
  if (clear && (q < 0 || r < 0 || q > 1 || r > 1)) return;
  return {
    u: a.u + q * (b.u - a.u) + r * (c.u - a.u),
    v: a.v + q * (b.v - a.v) + r * (c.v - a.v),
  };
}

/** A head with long ears and shoulders; x and y from the middle of the model's box, in shares of its half. */
function figure(x: number, y: number): readonly number[] | undefined {
  const light = 1.1 - 0.5 * x;
  const lit = (c: number[]) => c.map((one) => one * light);
  if (Math.hypot(x / 0.17, (y + 0.02) / 0.23) < 1) {
    if (Math.hypot((x - 0.06) / 0.02, (y + 0.03) / 0.015) < 1) return [235, 250, 255];
    return y < -0.12 + 0.3 * Math.abs(x) ? lit([176, 108, 66]) : lit([96, 146, 214]);
  }
  const ear = Math.abs(x) - 0.15;
  if (ear > 0 && ear < 0.16 && Math.abs(y + 0.1 + ear * 1.1) < 0.045 * (1 - ear / 0.17))
    return lit([82, 120, 190]);
  if (Math.hypot(x / 0.24, (y + 0.02) / 0.3) < 1) return lit([150, 88, 52]);
  if (Math.hypot(x / 0.42, (y - 0.5) / 0.3) < 1) return lit([150, 118, 40]);
  return undefined;
}

function pixel(
  part: Tex | Model,
  x: number,
  y: number,
): [ArrayLike<number>, number, boolean] | undefined {
  if ("box" in part) {
    const [l = 0, t = 0, r = 0, b = 0] = part.box;
    const [cl = 0, ct = 0, cr = 0, cb = 0] = part.cut;
    if (x < cl || x >= cr || y < ct || y >= cb) return;
    const color = figure((x - (l + r) / 2) / (r - l), (y - (t + b) / 2) / (b - t));
    return color && [color, 1, false];
  }
  const at = hit(part, x, y);
  if (!at) return;
  let alpha = 1;
  for (const mask of part.masks) {
    const spot = under(mask, x, y);
    const picture = image(mask.file);
    if (!spot || !picture) return;
    alpha *= (texel(picture, spot.u, spot.v)[3] ?? 0) / 255;
  }
  const picture = image(part.file);
  let c = picture ? texel(picture, at.u, at.v) : [255, 255, 255, 255];
  if (part.file === "portrait") {
    const face = figure((at.u - 0.5) * 0.9, (at.v - 0.5) * 0.9);
    c = [...(face ?? [52, 60, 78]), 255];
  } else if (!picture && part.file !== "solid" && !WHITE.test(part.file)) return;
  const tint = part.from.map((f, k) => mix(f, part.to[k] ?? f, part.tall ? at.up : at.across));
  return [
    [0, 1, 2].map((k) => (c[k] ?? 0) * (tint[k] ?? 1)),
    (alpha * (c[3] ?? 0) * (tint[3] ?? 1)) / 255,
    part.add,
  ];
}

function draw(s: Sheet, cell: Cell, left: number, top: number, zoom: number): void {
  const room = 14;
  for (let py = -room * zoom; py < (cell.H + room) * zoom; py++)
    for (let px = -room * zoom; px < (cell.W + room) * zoom; px++) {
      const [x, y] = [(px + 0.5) / zoom, (py + 0.5) / zoom];
      for (const part of cell.parts) {
        const one = pixel(part, x, y);
        if (!one) continue;
        const [color, alpha, add] = one;
        if (!add) {
          s.blend(left + px, top + py, color, alpha);
          continue;
        }
        const at = ((top + py) * s.width + left + px) * 4;
        const sum = [0, 1, 2].map((k) =>
          Math.min(255, (s.rgba[at + k] ?? 0) + alpha * (color[k] ?? 0)),
        );
        s.blend(left + px, top + py, sum, 1);
      }
    }
}

const all = cells();
const [W, H] = [all[0]?.W ?? 300, all[0]?.H ?? 120];
const high = (H + 30) * ZOOM + 40;
const wide = (W + 30) * (ZOOM + 1) + 40;
const sheet = new Sheet(wide * 2, high * Math.ceil(all.length / 2), [44, 52, 58]);
all.forEach((cell, i) => {
  const [x, y] = [(i % 2) * wide + 20, Math.floor(i / 2) * high];
  write(sheet, cell.name, x, y + 26, 22, [255, 214, 140]);
  draw(sheet, cell, x + 15, y + 60, 1);
  draw(sheet, cell, x + W + 60, y + 44 + 15 * ZOOM, ZOOM);
});
sheet.save("presets-example.png");
if (missing.size) console.log(`not drawn: ${[...missing].join(", ")}`);
