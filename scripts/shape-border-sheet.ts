#!/usr/bin/env bun
/**
 * Contact sheets of Lustre's own borders on the ends of the Shapes page: `bun scripts/shape-border-sheet.ts`.
 *   dist/sheets/shapes-lustre-borders.png        every style that follows them, a row for each end, twice as large as on
 *                                                the screen, on a frame as high as the player's
 *   dist/sheets/shapes-lustre-borders-large.png  the left half of two metals, Bezel and Neon tube, five times as large
 *   dist/sheets/shapes-lustre-borders-thin.png   borders of 4 and 5 pixels on a frame as high as a cast bar, and of 12
 * scripts/shape-border-sheet.lua runs the AddOn's own Lua and says where each texture lies; here they are only laid
 * down, over DaylightUI's border as scripts/shape-sheet.ts has it. Each pixel takes one spot of a texture and no edge is
 * smoothed, as in the game: a gap or a step shows. Glass is left out: it does not follow these ends.
 * Not shown: lights, the shine, and the client's own rounding of a rectangle to whole pixels.
 */
import { spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { Sheet, write } from "./info-bar-sheet.ts";
import { decodePng } from "./png.ts";
import { ends, layers } from "./shape-sheet.ts";
import { clamp01, mix } from "./texture-kit.ts";

const ROOT = resolve(import.meta.dir, "..");
const TEXTURES = join(ROOT, "addons", "Lustre", "Textures");
type Rgb = [number, number, number];
type Corner = { x: number; y: number; u: number; v: number };
type Quad = { file: string; add: boolean; corners: Corner[]; from: number[]; to: number[] };
type Drawn = { band: Rgb; quads: Quad[] };
type Size = { W: number; H: number; T: number };
type Style = { name: string; id: string; face?: string };

/** What the AddOn draws on a frame with each end, in its order. */
function drawn({ W, H, T }: Size, style: Style, shapes: string[]): Map<string, Drawn> {
  const args = [`${W},${H},${T},${style.id},${style.face ?? "none"}`, ...shapes];
  const run = spawnSync("luajit", [join("scripts", "shape-border-sheet.lua"), ...args], {
    cwd: ROOT,
    encoding: "utf8",
    maxBuffer: 1 << 26,
  });
  if (run.status !== 0) throw new Error(run.stderr || "luajit did not run");
  const out = new Map<string, Drawn>();
  let now: Drawn | undefined;
  for (const line of run.stdout.trim().split("\n")) {
    const [what, file = "", mode = "", ...rest] = line.split("\t");
    const n = rest.map(Number);
    if (what === "cell") {
      const color = [Number(mode), ...n].map((c) => c * 255) as Rgb;
      now = { band: color, quads: [] };
      out.set(file, now);
      continue;
    }
    const corners = [0, 4, 8, 12].map((i) => {
      const [x = 0, y = 0, u = 0, v = 0] = n.slice(i, i + 4);
      return { x, y, u, v };
    });
    now?.quads.push({
      file,
      add: mode === "ADD",
      corners,
      from: n.slice(16, 20),
      to: n.slice(20, 24),
    });
  }
  return out;
}

const images = new Map<string, ReturnType<typeof decodePng>>();
function texel(file: string, u: number, v: number): number[] {
  const image = images.get(file) ?? decodePng(readFileSync(join(TEXTURES, file)));
  images.set(file, image);
  const { width: w, height: h, rgba } = image;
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

/** The game cuts a texture with moved corners into two triangles. */
function within(a: Corner, b: Corner, c: Corner, x: number, y: number) {
  const area = (b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y);
  if (Math.abs(area) < 1e-9) return undefined;
  const q = ((x - a.x) * (c.y - a.y) - (c.x - a.x) * (y - a.y)) / area;
  const r = ((b.x - a.x) * (y - a.y) - (x - a.x) * (b.y - a.y)) / area;
  // (A spot on the line the two triangles share belongs to both, not to neither.)
  return q >= 0 && r >= 0 && q + r < 1 + 1e-9 ? { q, r } : undefined;
}

function hit({ corners }: Quad, x: number, y: number) {
  const [ul, ll, ur, lr] = corners as [Corner, Corner, Corner, Corner];
  for (const [a, b, c] of [
    [ul, ll, ur],
    [lr, ur, ll],
  ] as const) {
    const at = within(a, b, c, x, y);
    if (!at) continue;
    const u = a.u + at.q * (b.u - a.u) + at.r * (c.u - a.u);
    const v = a.v + at.q * (b.v - a.v) + at.r * (c.v - a.v);
    // How far across it is, for a gradient: 0 at its left corners, 1 at its right ones.
    const [pa, pb, pc] = a === ul ? [0, 0, 1] : [1, 1, 0];
    return { u, v, across: pa + at.q * (pb - pa) + at.r * (pc - pa) };
  }
}

const BAND: Rgb = [1, 2, 3]; // stands for the band in DaylightUI's layers; painted below
const LOOK = {
  dark: [10, 9, 12],
  band: BAND,
  halo: [0, 0, 0],
  strength: 0.6,
  filled: 0.7,
  power: 0.26,
} as const;

function paint(
  sheet: Sheet,
  x0: number,
  y0: number,
  zoom: number,
  size: Size,
  shape: string,
  one: Drawn,
  until = size.W,
): void {
  const { W, H, T } = size;
  const end = ends(H, T, 0).find((e) => e.id === shape);
  if (!end) throw new Error(`no end ${shape}`);
  const under = layers({ W, H, T, S: 0, left: end, right: end }, LOOK);
  // On metal DaylightUI's band wears the same picture (Metal.PaintSlant, Metal.PaintBand).
  const metal = one.quads.find((q) => q.file.startsWith("metal/"))?.file;
  for (let y = 0; y < H; y++)
    for (let x = 0; x < until; x++) {
      const [cx, cy] = [x + 0.5, y + 0.5];
      const put = (color: ArrayLike<number>, alpha: number) => {
        for (let k = 0; k < zoom * zoom; k++)
          sheet.blend(
            x0 + x * zoom + (k % zoom),
            y0 + y * zoom + Math.floor(k / zoom),
            color,
            alpha,
          );
      };
      for (const layer of under) {
        const color =
          layer.color === BAND ? (metal ? texel(metal, cx / W, cy / H) : one.band) : layer.color;
        put(color, (layer.alpha ?? 1) * layer.at(cx, cy));
      }
      for (const quad of one.quads) {
        const at = hit(quad, cx, cy);
        if (!at) continue;
        const c = texel(quad.file, at.u, at.v);
        const tint = quad.from.map((f, k) => mix(f, quad.to[k] ?? f, at.across));
        const alpha = ((c[3] ?? 0) / 255) * (tint[3] ?? 1);
        const color = [0, 1, 2].map((k) => (c[k] ?? 0) * (tint[k] ?? 1));
        if (!quad.add) put(color, alpha);
      }
    }
}

const STYLES: Style[] = [
  { name: "Brushed metal, polished silver", id: "metal", face: "radial-polished-silver" },
  { name: "Brushed metal, high polish gold", id: "metal", face: "radial-high-polish-gold" },
  { name: "Bezel", id: "bezel" },
  { name: "Neon tube", id: "neon" },
  { name: "Double line", id: "double" },
  { name: "Jeweled", id: "jewel" },
];

type Column = { style: Style; size: Size; name: string; until?: number };
function draw(file: string, columns: Column[], zoom: number): void {
  const list = ends(60, 8, 0).filter((e) => e.id !== "flat");
  const ids = list.map((e) => e.id);
  const [words, gap, head] = [250, 30, 50];
  const wide = (c: Column) => (c.until ?? c.size.W) * zoom;
  const tall = Math.max(...columns.map((c) => c.size.H)) * zoom + gap;
  const width = words + columns.reduce((sum, c) => sum + wide(c) + gap, 0);
  const sheet = new Sheet(width, head + tall * list.length, [58, 62, 72]);
  list.forEach((end, row) => {
    write(sheet, end.name, 14, head + row * tall + tall / 2, 26, [220, 224, 236]);
  });
  let x = words;
  for (const column of columns) {
    write(sheet, column.name, x, 32, 24, [255, 214, 140]);
    const made = drawn(column.size, column.style, ids);
    ids.forEach((id, row) => {
      const one = made.get(id);
      if (one) paint(sheet, x, head + row * tall, zoom, column.size, id, one, column.until);
    });
    x += wide(column) + gap;
  }
  sheet.save(file);
}

const size = { W: 220, H: 60, T: 8 };
draw(
  "shapes-lustre-borders.png",
  STYLES.map((style) => ({ style, size, name: style.name })),
  2,
);
draw(
  "shapes-lustre-borders-large.png",
  STYLES.slice(0, 4).map((style) => ({ style, size, name: style.name, until: 80 })),
  5,
);
const thin: Size[] = [
  { W: 160, H: 27, T: 4 },
  { W: 160, H: 31, T: 5 },
  { W: 200, H: 60, T: 12 },
];
draw(
  "shapes-lustre-borders-thin.png",
  thin.flatMap((one) =>
    STYLES.slice(1, 3).map((style) => ({
      style,
      size: one,
      name: `${style.id === "metal" ? "Gold" : style.name}, ${one.T} pixels`,
    })),
  ),
  2,
);
