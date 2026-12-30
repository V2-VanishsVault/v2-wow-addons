#!/usr/bin/env bun
/**
 * Draws the class circles about as the game shows them, to look at before they ship: every design in its own colors,
 * full and narrow, round a stand-in portrait, with sparks at their brightest.
 *
 *   bun scripts/circles/sheet.ts [folder] [--r <portrait radius in pixels>] [design...]
 *
 * folder: where build.ts drew the layers (default: the shipped ones). Writes dist/sheets/circles.png (gitignored).
 * The data comes from CircleDesigns.lua and Circles.lua's narrow version of it, through LuaJIT.
 */
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { decodePng, encodePng } from "../png.ts";
import { SIZES } from "./narrow.ts";

const ROOT = resolve(import.meta.dir, "..", "..");
type C3 = [number, number, number];
type LayerSpec = { art: string[]; alpha: number; kind: string; over: boolean; veil: string | null };
type Design = {
  id: string;
  art: string;
  size: number;
  layers: LayerSpec[];
  stops: C3[];
  lines: C3[] | null;
  veil: [string, number] | null;
  spark: string;
  places: [number, number][];
};

/** The designs, full and narrow, as the AddOn has them. */
function designs(): Design[] {
  const lua = `
    local ns = {}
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
    local out = {}
    for _, d in ipairs(ns.CircleDesigns) do
      for _, one in ipairs({ d, ns.NarrowCircle(d) }) do
        local layers, places = {}, {}
        for i, l in ipairs(one.layers) do
          layers[i] = { art = l[1], kind = l[3], alpha = l[4], over = l.over == true,
            veil = l.veil and one.veil and one.veil[1] or "" }
        end
        for i, p in ipairs(one.places) do places[i] = { p[2], p[3] } end
        out[#out + 1] = { id = one.id .. (one ~= d and " narrow" or ""), art = one.id, size = one.size,
          layers = layers, places = places,
          stops = one.gradient.stops, lines = one.gradient.line or "", veil = one.veil or "", spark = one.spark[1] }
      end
    end
    print(json(out))`;
  const run = Bun.spawnSync(["luajit", "-e", lua], { cwd: ROOT });
  if (run.exitCode !== 0) throw new Error(run.stderr.toString());
  return JSON.parse(run.stdout.toString());
}

const mix = (a: C3, b: C3, t: number): C3 =>
  [0, 1, 2].map((k) => a[k]! + (b[k]! - a[k]!) * t) as C3;
const ONE: C3 = [1, 1, 1];
const lift = (c: C3): C3 => {
  const most = Math.max(...c, 0.001);
  return mix(c.map((v) => v / most) as C3, ONE, 0.3);
};
/** The same rules as KINDS in Circles.lua. */
function colorOf(kind: string, line: C3, glow: C3): C3 {
  if (kind === "glow") return glow;
  if (kind === "orbit") return mix(line, glow, 0.35);
  if (kind === "bloom") return mix(glow, line, 0.15);
  if (kind === "warm") return mix(glow, line, 0.6);
  if (kind === "hot") return mix(line, ONE, 0.5);
  return line;
}

type Picture = { n: number; a: (x: number, y: number) => number };
const open = new Map<string, Picture>();
function picture(folder: string, name: string): Picture {
  const known = open.get(name);
  if (known) return known;
  const path = [folder, join(ROOT, "addons", "Lustre", "Textures", "circles")]
    .map((f) => join(f, `${name}.png`))
    .find(existsSync);
  if (!path) throw new Error(`${name}: no such picture`);
  const { width: n, rgba } = decodePng(new Uint8Array(readFileSync(path)));
  const at = (x: number, y: number) =>
    x < 0 || y < 0 || x >= n || y >= n ? 0 : rgba[(y * n + x) * 4 + 3]! / 255;
  const made = {
    n,
    a: (u: number, v: number) => {
      const x = u * n - 0.5;
      const y = v * n - 0.5;
      const i = Math.floor(x);
      const j = Math.floor(y);
      return (
        (at(i, j) * (1 - x + i) + at(i + 1, j) * (x - i)) * (1 - y + j) +
        (at(i, j + 1) * (1 - x + i) + at(i + 1, j + 1) * (x - i)) * (y - j)
      );
    },
  };
  open.set(name, made);
  return made;
}

/** One circle into a square tile of `box` pixels; R = the portrait's radius in pixels. */
function draw(folder: string, d: Design, R: number, box: number, sparks: boolean): Float32Array {
  const out = new Float32Array(box * box * 3);
  const w = d.size * R;
  const full = (SIZES[d.art.replace(/-narrow$/, "")] ?? d.size) * R; // both versions change cuts together
  const cut = full > 290 ? 0 : full > 165 ? 1 : full > 128 ? 2 : 3;
  const count = d.stops.length;
  const edge = (i: number) =>
    i === 0 ? 0 : i === count - 1 ? 1 : 0.5 + 0.62 * (i / (count - 1) - 0.5);
  const at = (t: number): [C3, C3] => {
    let i = 0;
    while (i < count - 2 && t > edge(i + 1)) i++;
    const part = Math.min(1, Math.max(0, (t - edge(i)) / (edge(i + 1) - edge(i))));
    const line = (k: number) => (d.lines?.length ? d.lines[k]! : lift(d.stops[k]!));
    return [mix(line(i), line(i + 1), part), mix(d.stops[i]!, d.stops[i + 1]!, part)];
  };
  const layers = d.layers.map((l) => ({
    ...l,
    p: picture(folder, `${d.art}-${l.art[Math.min(cut, l.art.length - 1)]}`),
    v: l.veil && d.veil ? picture(folder, `${d.art.replace(/-narrow$/, "")}-${l.veil}`) : null,
  }));
  const spark = picture(folder, `${d.art.replace(/-narrow$/, "")}-${d.spark}`);
  const lit = sparks ? [0, 4, 9].map((i) => d.places[i % d.places.length]!) : [];
  for (let y = 0; y < box; y++)
    for (let x = 0; x < box; x++) {
      const rgb: C3 = [0.1, 0.105, 0.13];
      const px = (x + 0.5 - box / 2) / R;
      const py = (y + 0.5 - box / 2) / R;
      const u = px / d.size + 0.5;
      const v = py / d.size + 0.5;
      const inside = u >= 0 && u <= 1 && v >= 0 && v <= 1;
      if (inside) {
        const [line, glow] = at(v);
        for (const l of layers) {
          let a = 0;
          for (const [q, r] of [
            [-0.25, -0.25],
            [0.25, -0.25],
            [-0.25, 0.25],
            [0.25, 0.25],
          ])
            a += l.p.a(u + q! / w, v + r! / w) / 4;
          if (l.v) a *= l.v.a((u - 0.5) / d.veil![1] + 0.5, (v - 0.5) / d.veil![1] + 0.5);
          a *= l.alpha;
          const c = colorOf(l.kind, line, glow);
          for (let k = 0; k < 3; k++)
            rgb[k] = l.over ? rgb[k]! * (1 - a) + c[k]! * a : rgb[k]! + c[k]! * a;
        }
      }
      {
        const [sl, sg] = at(Math.min(1, Math.max(0, v)));
        for (const [deg, r] of lit) {
          const sx = Math.sin((deg * Math.PI) / 180) * r;
          const sy = -Math.cos((deg * Math.PI) / 180) * r;
          for (const [size, c] of [
            [1.1, sg],
            [0.7, mix(sl, ONE, 0.65)],
          ] as [number, C3][]) {
            const a = spark.a((px - sx) / size + 0.5, (py - sy) / size + 0.5);
            for (let k = 0; k < 3; k++) rgb[k] = rgb[k]! + c[k]! * a;
          }
        }
      }
      const r = Math.hypot(px, py);
      if (r < 1) rgb.fill(r > 0.93 ? 0.5 : 0.23);
      for (let k = 0; k < 3; k++) out[(y * box + x) * 3 + k] = Math.min(1, rgb[k]!);
    }
  return out;
}

if (import.meta.main) {
  const args = process.argv.slice(2);
  const at = args.indexOf("--r");
  const R = at >= 0 ? Number(args.splice(at, 2)[1]) : 60;
  const folder = args[0] && existsSync(args[0]) ? args.shift()! : "";
  const list = designs().filter(
    (d) => args.length === 0 || args.includes(d.art.replace(/-narrow$/, "")),
  );
  const box = Math.ceil(R * 5);
  const columns = Math.min(6, list.length);
  const rows = Math.ceil(list.length / columns);
  const rgba = new Uint8Array(columns * box * rows * box * 4).fill(255);
  list.forEach((d, i) => {
    const tile = draw(folder, d, R, box, i % 4 > 1);
    const ox = (i % columns) * box;
    const oy = Math.floor(i / columns) * box;
    for (let y = 0; y < box; y++)
      for (let x = 0; x < box; x++)
        for (let k = 0; k < 3; k++)
          rgba[((oy + y) * columns * box + ox + x) * 4 + k] = Math.round(
            tile[(y * box + x) * 3 + k]! * 255,
          );
  });
  const dir = join(ROOT, "dist", "sheets");
  mkdirSync(dir, { recursive: true });
  writeFileSync(join(dir, "circles.png"), encodePng(columns * box, rows * box, rgba));
  console.log(`${join(dir, "circles.png")}: ${list.map((d) => d.id).join(", ")}`);
}
