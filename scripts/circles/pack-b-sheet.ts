#!/usr/bin/env bun
/**
 * Draws the pack's circles of pack-b.ts about as the game shows them, to look at before they ship.
 *
 *   bun scripts/circles/pack-b-sheet.ts [--art <folder>] [--at <pixels>] [design...]
 *
 * One row a circle: 200, 80 and 40 pixels wide, in color and in gray, on snow, grass and dark ground; then the narrow
 * version and the simple form. The small sizes stand again four times as large, so that single pixels can be judged.
 * --art: a folder with the layers as PNG files (default: they are drawn, which takes a while).
 * --at: one large circle of that width for each design, on dark ground and on snow, instead.
 * Writes dist/sheets/circles-pack-b.png, or circles-pack-b-large.png (gitignored). The data comes from
 * addons/LustreCircles/Designs/Wild.lua, and the narrow version from Lustre's CircleDesigns.lua, through LuaJIT.
 */
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { decodePng, encodePng } from "../png.ts";
import type { Drawn, Layer } from "./light.ts";
import { DESIGNS_B } from "./pack-b.ts";

const ROOT = resolve(import.meta.dir, "..", "..");
type C3 = [number, number, number];
type Spec = {
  art: string[];
  turn: number;
  kind: string;
  alpha: number;
  small: number;
  over: boolean;
  veil: [string, number, number] | "";
};
type Design = {
  id: string;
  size: number;
  layers: Spec[];
  shimmer: [number, string, number][];
  wedge: [string, number, number];
  stops: C3[];
  lines: C3[];
  spark: string;
  places: [number, number][];
};

/** Every circle of the group, full and narrow. */
function designs(): [Design, Design][] {
  const lua = `
    local pack, ns = { designs = {} }, {}
    assert(loadfile("addons/LustreCircles/Designs/Wild.lua"))("LustreCircles", pack)
    assert(loadfile("addons/Lustre/CircleDesigns.lua"))("Lustre", ns)
    local function json(v)
      if type(v) == "string" then return string.format("%q", v) end
      if type(v) ~= "table" then return tostring(v) end
      local out = {}
      if #v > 0 or next(v) == nil then
        for i, x in ipairs(v) do out[i] = json(x) end
        return "[" .. table.concat(out, ",") .. "]"
      end
      for k, x in pairs(v) do out[#out + 1] = string.format("%q:", k) .. json(x) end
      return "{" .. table.concat(out, ",") .. "}"
    end
    local function plain(one)
      local layers, places = {}, {}
      for i, l in ipairs(one.layers) do
        local veil = l.veil == true and one.veil or l.veil or ""
        layers[i] = { art = l[1], turn = one.turn[l[2]] or 0, kind = l[3], alpha = l[4], small = l.small or l[4],
          over = l.over == true, veil = veil }
      end
      for i, p in ipairs(one.places) do places[i] = { p[2], p[3] } end
      return { id = one.id, size = one.size, layers = layers, places = places, shimmer = one.shimmer,
        wedge = one.wedge, stops = one.gradient.stops, lines = one.gradient.line, spark = one.spark[1] }
    end
    local out = {}
    for i, d in ipairs(pack.designs) do out[i] = { plain(d), plain(ns.NarrowCircle(d)) } end
    print(json(out))`;
  const run = Bun.spawnSync(["luajit", "-e", lua], { cwd: ROOT });
  if (run.exitCode !== 0) throw new Error(run.stderr.toString());
  return JSON.parse(run.stdout.toString());
}

const mix = (a: C3, b: C3, t: number): C3 =>
  [0, 1, 2].map((k) => a[k]! + (b[k]! - a[k]!) * t) as C3;
const ONE: C3 = [1, 1, 1];
/** The same rules as KINDS in Circles.lua. */
function colorOf(kind: string, line: C3, glow: C3): C3 {
  if (kind === "glow") return glow;
  if (kind === "orbit") return mix(line, glow, 0.35);
  if (kind === "bloom") return mix(glow, line, 0.15);
  if (kind === "warm") return mix(glow, line, 0.6);
  if (kind === "hot") return mix(line, ONE, 0.5);
  return line;
}

/** A layer at a place between 0 and 1: the four texels round it, and no smaller copies, as in the game. */
const at = ({ size: n, alpha }: Layer, u: number, v: number) => {
  const x = u * n - 0.5;
  const y = v * n - 0.5;
  const i = Math.floor(x);
  const j = Math.floor(y);
  const get = (a: number, b: number) =>
    a < 0 || b < 0 || a >= n || b >= n ? 0 : (alpha[b * n + a] as number) / 255;
  return (
    (get(i, j) * (1 - x + i) + get(i + 1, j) * (x - i)) * (1 - y + j) +
    (get(i, j + 1) * (1 - x + i) + get(i + 1, j + 1) * (x - i)) * (y - j)
  );
};
/** A layer turned clockwise by some degrees, `wide` times as wide as the canvas. */
const turned = (layer: Layer, deg: number, wide = 1) => {
  const c = Math.cos((deg * Math.PI) / 180);
  const s = Math.sin((deg * Math.PI) / 180);
  return (u: number, v: number) => {
    const x = (u - 0.5) / wide;
    const y = (v - 0.5) / wide;
    return at(layer, x * c + y * s + 0.5, -x * s + y * c + 0.5);
  };
};

type Ground = (x: number, y: number) => C3;
const speck = (x: number, y: number) => {
  const v = Math.sin(x * 12.9898 + y * 78.233) * 43758.5453;
  return v - Math.floor(v);
};
const cloud = (x: number, y: number) => {
  const i = Math.floor(x);
  const j = Math.floor(y);
  const u = x - i;
  const v = y - j;
  const a = speck(i, j) * (1 - u) + speck(i + 1, j) * u;
  return a * (1 - v) + (speck(i, j + 1) * (1 - u) + speck(i + 1, j + 1) * u) * v;
};
const GROUNDS: Record<string, Ground> = {
  snow: (x, y) => mix([0.74, 0.79, 0.86], [0.93, 0.95, 0.98], cloud(x / 21, y / 13)),
  grass: (x, y) =>
    mix(
      mix([0.16, 0.25, 0.09], [0.36, 0.45, 0.17], cloud(x / 15, y / 15)),
      [0.24, 0.31, 0.12],
      speck(x, Math.floor(y / 3)),
    ),
  dark: (x, y) => mix([0.055, 0.06, 0.08], [0.12, 0.12, 0.15], cloud(x / 25, y / 25)),
};

type Shown = {
  wide: number; // of the full version's canvas, in pixels: both versions are for the same portrait
  time: number; // seconds since the circle came up
  ground: Ground;
  simple?: boolean;
  sparks?: boolean;
};
/** One circle into a square tile of `box` pixels. */
function draw(d: Design, art: Drawn, full: number, box: number, how: Shown): Float32Array {
  const out = new Float32Array(box * box * 3);
  const R = how.wide / full;
  const w = d.size * R;
  const cut = how.wide > 290 ? 0 : how.wide > 165 ? 1 : how.wide > 128 ? 2 : 3;
  const name = (n: string) => (d.id.endsWith("-narrow") ? `narrow-${n}` : n);
  const get = (n: string) => {
    const layer = art.get(n);
    if (!layer) throw new Error(`${d.id}: no layer ${n}`);
    return layer;
  };
  const turnOf = (seconds: number) => (seconds ? (360 * how.time) / seconds : 0);
  // The simple form has two colors: the two stops farthest apart.
  let [first, last, most] = [0, d.stops.length - 1, -1];
  d.stops.forEach((a, i) => {
    d.stops.slice(i + 1).forEach((b, j) => {
      const far = a.reduce((sum, v, k) => sum + (v - b[k]!) ** 2, 0);
      if (far > most + 1e-9) [first, last, most] = [i, i + 1 + j, far];
    });
  });
  const pick = (list: C3[]) => (how.simple ? [list[first]!, list[last]!] : list);
  const stops = pick(d.stops);
  const lines = pick(d.lines);
  const n = stops.length;
  const edge = (i: number) => (i === 0 ? 0 : i === n - 1 ? 1 : 0.5 + 0.62 * (i / (n - 1) - 0.5));
  const colorAt = (t: number): [C3, C3] => {
    let i = 0;
    while (i < n - 2 && t > edge(i + 1)) i++;
    const part = Math.min(1, Math.max(0, (t - edge(i)) / (edge(i + 1) - edge(i))));
    return [mix(lines[i]!, lines[i + 1]!, part), mix(stops[i]!, stops[i + 1]!, part)];
  };
  const layers = d.layers.map((l) => ({
    ...l,
    alpha: cut >= 2 ? l.small : l.alpha,
    p: turned(get(name(l.art[Math.min(cut, l.art.length - 1)]!)), turnOf(l.turn)),
    v: l.veil && !how.simple ? turned(get(l.veil[0]), turnOf(l.veil[2]), l.veil[1]) : null,
  }));
  const wedge = turned(get(d.wedge[0]), turnOf(d.wedge[2]) + 25, d.wedge[1]);
  const spark = get(d.spark);
  const lit = how.sparks ? [0, 4, 8].map((i) => d.places[i % d.places.length]!) : [];
  const grid = 2;
  for (let y = 0; y < box; y++)
    for (let x = 0; x < box; x++) {
      const rgb = how.ground(x, y);
      const px = (x + 0.5 - box / 2) / R;
      const py = (y + 0.5 - box / 2) / R;
      const u = px / d.size + 0.5;
      const v = py / d.size + 0.5;
      if (u >= 0 && u <= 1 && v >= 0 && v <= 1) {
        const [line, glow] = colorAt(v);
        const found: number[] = [];
        const put = (c: C3, a: number, over: boolean) => {
          for (let k = 0; k < 3; k++)
            rgb[k] = Math.min(1, over ? rgb[k]! * (1 - a) + c[k]! * a : rgb[k]! + c[k]! * a);
        };
        // The game takes one sample a pixel; two by two here stand for its smoothing of a turned picture's edge.
        const sample = (f: (u: number, v: number) => number) => {
          let sum = 0;
          for (let q = 0; q < grid * grid; q++)
            sum += f(
              u + (((q % grid) + 0.5) / grid - 0.5) / w / 2,
              v + ((Math.floor(q / grid) + 0.5) / grid - 0.5) / w / 2,
            );
          return sum / grid / grid;
        };
        layers.forEach((l, i) => {
          const a = l.alpha > 0 ? sample(l.p) * (l.v ? sample(l.v) : 1) : 0;
          found[i] = a;
          put(colorOf(l.kind, line, glow), a * l.alpha, l.over);
        });
        const beam = how.simple ? 0.5 : wedge(u, v);
        for (const [i, kind, alpha] of d.shimmer)
          put(colorOf(kind, line, glow), found[i - 1]! * beam * alpha, false);
      }
      const [sl, sg] = colorAt(Math.min(1, Math.max(0, v)));
      for (const [deg, r] of lit) {
        const sx = Math.sin((deg * Math.PI) / 180) * r;
        const sy = -Math.cos((deg * Math.PI) / 180) * r;
        for (const [size, c] of [
          [1.05, sg],
          [0.7, mix(sl, ONE, 0.65)],
        ] as [number, C3][]) {
          const a = at(spark, (px - sx) / size + 0.5, (py - sy) / size + 0.5);
          for (let k = 0; k < 3; k++) rgb[k] = Math.min(1, rgb[k]! + c[k]! * a);
        }
      }
      const r = Math.hypot(px, py);
      if (r < 1) rgb.fill(r > 0.93 ? 0.5 : 0.25);
      out.set(rgb, (y * box + x) * 3);
    }
  return out;
}

/** The layers from a folder of PNG files. */
function fromFolder(folder: string, id: string): Drawn {
  const out: Drawn = new Map();
  for (const file of new Bun.Glob(`${id}-*.png`).scanSync(folder)) {
    const { width, rgba } = decodePng(new Uint8Array(readFileSync(join(folder, file))));
    const alpha = Uint8Array.from({ length: width * width }, (_, i) => rgba[i * 4 + 3]!);
    out.set(file.slice(id.length + 1, -4), { size: width, alpha });
  }
  return out;
}

if (import.meta.main) {
  const args = process.argv.slice(2);
  const option = (key: string) => {
    const i = args.indexOf(key);
    return i < 0 ? "" : (args.splice(i, 2)[1] ?? "");
  };
  const folder = option("--art");
  const large = Number(option("--at"));
  if (folder && !existsSync(folder)) throw new Error(`${folder}: no such folder`);
  const list = designs().filter(([d]) => args.length === 0 || args.includes(d.id));

  type Tile = { box: number; how: Shown; gray?: boolean; narrow?: boolean; zoom?: number };
  const tiles: Tile[] = [];
  if (large) {
    const box = Math.round(large * 1.04);
    tiles.push({ box, how: { wide: large, time: 0, ground: GROUNDS.dark! } });
    tiles.push({ box, how: { wide: large, time: 11, ground: GROUNDS.snow!, sparks: true } });
  } else {
    for (const ground of ["dark", "grass", "snow"])
      tiles.push({ box: 210, how: { wide: 200, time: 3, ground: GROUNDS[ground]! } });
    tiles.push({ box: 210, gray: true, how: { wide: 200, time: 3, ground: GROUNDS.dark! } });
    tiles.push({
      box: 210,
      narrow: true,
      how: { wide: 260, time: 3, ground: GROUNDS.dark!, sparks: true },
    });
    tiles.push({ box: 210, how: { wide: 200, time: 3, ground: GROUNDS.dark!, simple: true } });
    for (const [wide, zoom] of [
      [80, 1],
      [40, 1],
      [80, 2],
      [40, 4],
    ])
      for (const [ground, gray] of [
        ["dark", false],
        ["snow", false],
        ["dark", true],
      ] as const)
        tiles.push({
          box: wide === 80 ? 86 : 46,
          zoom,
          gray,
          how: { wide: wide!, time: 3, ground: GROUNDS[ground]! },
        });
  }
  const gap = 6;
  const widths = tiles.map((t) => t.box * (t.zoom ?? 1) + gap);
  const width = widths.reduce((a, b) => a + b, gap);
  const row = Math.max(...tiles.map((t) => t.box * (t.zoom ?? 1))) + gap;
  const rgba = new Uint8Array(width * (row * list.length + gap) * 4).fill(255);
  for (let i = 0; i < rgba.length; i += 4) rgba.fill(30, i, i + 3);
  list.forEach(([full, narrow], j) => {
    const art = folder ? fromFolder(folder, full.id) : DESIGNS_B[full.id]!();
    let left = gap;
    tiles.forEach((t, i) => {
      const zoom = t.zoom ?? 1;
      const got = draw(t.narrow ? narrow : full, art, full.size, t.box, t.how);
      for (let y = 0; y < t.box * zoom; y++)
        for (let x = 0; x < t.box * zoom; x++) {
          const from = (Math.floor(y / zoom) * t.box + Math.floor(x / zoom)) * 3;
          const to = ((gap + j * row + y) * width + left + x) * 4;
          const c = [got[from]!, got[from + 1]!, got[from + 2]!];
          const level = 0.2126 * c[0]! + 0.7152 * c[1]! + 0.0722 * c[2]!;
          for (let k = 0; k < 3; k++) rgba[to + k] = Math.round((t.gray ? level : c[k]!) * 255);
        }
      left += widths[i]!;
    });
  });
  const dir = join(ROOT, "dist", "sheets");
  mkdirSync(dir, { recursive: true });
  const file = join(dir, `circles-pack-b${large ? "-large" : ""}.png`);
  writeFileSync(file, encodePng(width, row * list.length + gap, rgba));
  console.log(`${file}: ${list.map(([d]) => d.id).join(", ")}`);
}
