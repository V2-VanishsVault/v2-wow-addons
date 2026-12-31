#!/usr/bin/env bun
/**
 * Draws the ten circles of pack-a.ts as the game shows them, into dist/sheets/ (gitignored):
 *
 *   bun scripts/circles/pack-a-sheet.ts [--new] [id...]          circles-martial.png: each at 200, 80 and 40 pixels, on
 *                                                               dark ground, snow and grass, narrow, simple and in gray
 *   bun scripts/circles/pack-a-sheet.ts --large [--new] [id...]  circles-martial-large.png: each at 440 pixels
 *   --at <seconds>  how long they have turned (default 0)
 *
 * The art comes from addons/LustreCircles/Textures/, or with --new straight from the scripts. The data comes from
 * Martial.lua and Lustre's ns.NarrowCircle, through LuaJIT.
 */
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { decodePng, encodePng, packPng } from "../png.ts";
import type { Layer } from "./light.ts";
import { PACK_A, PACK_A_IDS } from "./pack-a.ts";

const ROOT = resolve(import.meta.dir, "..", "..");
type C3 = [number, number, number];
type Mask = { art: string; width: number; seconds: number };
type Part = {
  art: string[];
  kind: string;
  alpha: number;
  small: number;
  over: boolean;
  seconds: number;
  veil: Mask | "";
};
type Design = {
  id: string;
  size: number;
  narrow: boolean;
  layers: Part[];
  stops: C3[];
  lines: C3[];
};

function designs(): Design[] {
  const lua = `
    local ns, pack = {}, { designs = {} }
    assert(loadfile("addons/Lustre/CircleDesigns.lua"))("Lustre", ns)
    assert(loadfile("addons/LustreCircles/Designs/Martial.lua"))("LustreCircles", pack)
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
    for _, d in ipairs(pack.designs) do
      for _, one in ipairs({ d, ns.NarrowCircle(d) }) do
        local layers = {}
        for i, l in ipairs(one.layers) do
          local veil = type(l.veil) == "table" and l.veil or l.veil and one.veil
          layers[i] = { art = l[1], kind = l[3], alpha = l[4], small = l.small or l[4], over = l.over == true,
            seconds = l[2] and one.turn[l[2]] or 0,
            veil = veil and { art = veil[1], width = veil[2], seconds = veil[3] } or "" }
        end
        out[#out + 1] = { id = d.id, narrow = one ~= d, size = one.size, layers = layers,
          stops = one.gradient.stops, lines = one.gradient.line }
      end
    end
    print(json(out))`;
  const run = Bun.spawnSync(["luajit", "-e", lua], { cwd: ROOT });
  if (run.exitCode !== 0) throw new Error(run.stderr.toString());
  return JSON.parse(run.stdout.toString());
}

const mix = (a: C3, b: C3, t: number): C3 => [
  a[0] + (b[0] - a[0]) * t,
  a[1] + (b[1] - a[1]) * t,
  a[2] + (b[2] - a[2]) * t,
];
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

let fresh = false;
const open = new Map<string, Layer>();
function picture(name: string): Layer {
  let one = open.get(name);
  if (!one) {
    const path = join(ROOT, "addons", "LustreCircles", "Textures", `${name}.png`);
    if (!fresh && existsSync(path)) {
      const { width, rgba } = decodePng(new Uint8Array(readFileSync(path)));
      one = {
        size: width,
        alpha: Uint8Array.from({ length: width * width }, (_, i) => rgba[i * 4 + 3]),
      };
    } else {
      if (!PACK_A[name]) throw new Error(`${name}: nothing draws it`);
      one = PACK_A[name]();
    }
    open.set(name, one);
  }
  return one;
}
/** Between four texels, as the game does it; u and v from 0 to 1. */
function sample({ size, alpha }: Layer, u: number, v: number): number {
  const x = u * size - 0.5;
  const y = v * size - 0.5;
  const i = Math.floor(x);
  const j = Math.floor(y);
  const at = (a: number, b: number) =>
    a < 0 || b < 0 || a >= size || b >= size ? 0 : alpha[b * size + a];
  const s = x - i;
  const t = y - j;
  return (
    ((at(i, j) * (1 - s) + at(i + 1, j) * s) * (1 - t) +
      (at(i, j + 1) * (1 - s) + at(i + 1, j + 1) * s) * t) /
    255
  );
}

/** Circles.TwoOf: the two colors farthest apart stand for all of them when the look is simple. */
function twoOf(stops: C3[]): [number, number] {
  let found: [number, number] = [0, stops.length - 1];
  let most = -1;
  for (let i = 0; i < stops.length; i++)
    for (let j = i + 1; j < stops.length; j++) {
      const far = [0, 1, 2].reduce((s, k) => s + (stops[i][k] - stops[j][k]) ** 2, 0);
      if (far > most + 1e-9) {
        most = far;
        found = [i, j];
      }
    }
  return found;
}

type Ground = "night" | "snow" | "grass";
const hash = (x: number, y: number) => {
  const s = Math.sin(x * 127.1 + y * 311.7) * 43758.5453;
  return s - Math.floor(s);
};
function ground(kind: Ground, x: number, y: number): C3 {
  const n = hash(x, y);
  const m = hash(Math.floor(x / 5), Math.floor(y / 9));
  if (kind === "snow") return [0.86 + 0.05 * n, 0.89 + 0.05 * n, 0.94 + 0.04 * n];
  if (kind === "grass")
    return [0.2 + 0.07 * n + 0.06 * m, 0.33 + 0.1 * n + 0.08 * m, 0.13 + 0.05 * n];
  return [0.07 + 0.015 * n, 0.075 + 0.015 * n, 0.1 + 0.015 * n];
}
/** One circle on its ground, `wide` pixels across when full; the portrait keeps its size when it is narrow. */
function draw(d: Design, wide: number, box: number, on: Ground, seconds: number, simple = false) {
  const out = new Float32Array(box * box * 3);
  const R = wide / 4.4;
  const w = d.size * R;
  const cut = wide > 290 ? 0 : wide > 165 ? 1 : wide > 128 ? 2 : 3;
  const last = d.stops.length - 1;
  const edge = (i: number) => (i === 0 ? 0 : i === last ? 1 : 0.5 + 0.62 * (i / last - 0.5));
  const [p, q] = twoOf(d.stops);
  const at = (t: number): [C3, C3] => {
    if (simple) return [mix(d.lines[p], d.lines[q], t), mix(d.stops[p], d.stops[q], t)];
    let i = 0;
    while (i < last - 1 && t > edge(i + 1)) i++;
    const part = Math.min(1, Math.max(0, (t - edge(i)) / (edge(i + 1) - edge(i))));
    return [mix(d.lines[i], d.lines[i + 1], part), mix(d.stops[i], d.stops[i + 1], part)];
  };
  const id = d.narrow ? `${d.id}-narrow` : d.id;
  const turn = (s: number) => (s ? (seconds / s) * 2 * Math.PI : 0);
  const layers = d.layers
    .map((l) => ({
      ...l,
      a: cut >= 2 ? l.small : l.alpha,
      p: picture(`${id}-${l.art[Math.min(cut, l.art.length - 1)]}`),
      turned: turn(l.seconds),
      v: l.veil && !simple ? picture(`${d.id}-${l.veil.art}`) : null,
      flat: l.veil && simple ? 0.6 : 1,
      away: l.veil ? turn(l.veil.seconds) : 0,
    }))
    .filter((l) => l.a > 0);
  const Q = wide < 100 ? 3 : 2;
  for (let y = 0; y < box; y++)
    for (let x = 0; x < box; x++) {
      const back = ground(on, x, y);
      const sum: C3 = [0, 0, 0];
      for (let q = 0; q < Q * Q; q++) {
        const px = (x + ((q % Q) + 0.5) / Q - box / 2) / w;
        const py = (y + (Math.floor(q / Q) + 0.5) / Q - box / 2) / w;
        let c = back;
        if (Math.abs(px) < 0.5 && Math.abs(py) < 0.5) {
          const [line, glow] = at(py + 0.5);
          for (const l of layers) {
            const s = Math.sin(l.turned);
            const o = Math.cos(l.turned);
            let a = sample(l.p, px * o + py * s + 0.5, -px * s + py * o + 0.5);
            if (a === 0) continue;
            if (l.v) {
              const vs = Math.sin(l.away);
              const vo = Math.cos(l.away);
              a *= sample(l.v, px * vo + py * vs + 0.5, -px * vs + py * vo + 0.5);
            }
            a *= l.a * l.flat;
            const k = colorOf(l.kind, line, glow);
            c = l.over
              ? mix(c, k, a)
              : [
                  Math.min(1, c[0] + k[0] * a),
                  Math.min(1, c[1] + k[1] * a),
                  Math.min(1, c[2] + k[2] * a),
                ];
          }
        }
        const r = Math.hypot(px, py) * d.size;
        if (r < 1) {
          // A stand-in portrait: a thin frame and a soft head and shoulders.
          const X = px * d.size;
          const Y = py * d.size;
          const head =
            Math.hypot(X, (Y + 0.12) * 0.86) < 0.4 || Math.hypot(X * 0.72, Y - 1.05) < 0.62;
          const v = r > 0.94 ? 0.55 : head ? 0.36 : 0.17 + 0.05 * (1 - Y);
          c = [v, v * 0.98, v * 0.97];
        }
        for (let k = 0; k < 3; k++) sum[k] += c[k] / Q / Q;
      }
      out.set(sum, (y * box + x) * 3);
    }
  return out;
}
const gray = (tile: Float32Array) =>
  tile.map((_, i) => {
    const q = i - (i % 3);
    return 0.2126 * tile[q] + 0.7152 * tile[q + 1] + 0.0722 * tile[q + 2];
  });

/** Draws a circle in a worker: this file, started again. */
function inWorker(id: string): Promise<Map<string, Layer>> {
  return new Promise((ok, fail) => {
    const worker = new Worker(import.meta.url);
    worker.onmessage = (event: MessageEvent<Map<string, Layer>>) => {
      worker.terminate();
      ok(event.data);
    };
    worker.onerror = (event) => fail(new Error(`${id}: ${event.message}`));
    worker.postMessage(id);
  });
}

async function main() {
  const args = process.argv.slice(2);
  const flag = (name: string) => {
    const i = args.indexOf(name);
    return i >= 0 && args.splice(i, 1).length > 0;
  };
  fresh = flag("--new");
  const large = flag("--large");
  const at = args.indexOf("--at");
  const seconds = at >= 0 ? Number(args.splice(at, 2)[1]) : 0;
  const ids = args.length > 0 ? args : PACK_A_IDS;
  const all = designs().filter((d) => ids.includes(d.id));
  if (fresh)
    await Promise.all(
      ids.map(async (id) => {
        for (const [name, layer] of await inWorker(id)) open.set(name, layer);
      }),
    );

  type Tile = { x: number; y: number; box: number; px: Float32Array };
  const tiles: Tile[] = [];
  let width = 0;
  let height = 0;
  const put = (x: number, y: number, box: number, px: Float32Array) => {
    tiles.push({ x, y, box, px });
    width = Math.max(width, x + box);
    height = Math.max(height, y + box);
  };
  all
    .filter((d) => !d.narrow)
    .forEach((d, row) => {
      if (large) {
        const on: Ground = row % 5 === 4 ? "snow" : row % 5 === 3 ? "grass" : "night";
        put(
          (row % 3) * 450,
          Math.floor(row / 3) * 450,
          450,
          draw(d, 440, 450, args.length ? "night" : on, seconds),
        );
        return;
      }
      const slim = all.find((n) => n.narrow && n.id === d.id) as Design;
      const y = row * 212;
      const grounds: Ground[] = ["night", "snow", "grass"];
      grounds.forEach((g, i) => {
        put(i * 212, y, 212, draw(d, 200, 212, g, seconds));
        put(636, y + i * 70, 70, draw(slim, 80, 70, g, seconds));
        put(706 + 212, y + i * 70, 70, draw(d, 40, 70, g, seconds));
      });
      put(706, y, 212, draw(slim, 200, 212, "night", seconds));
      put(988, y, 106, draw(d, 80, 106, "night", seconds));
      put(988, y + 106, 106, draw(d, 80, 106, "snow", seconds));
      put(1094, y, 212, draw(d, 200, 212, "night", seconds, true));
      put(1306, y, 212, gray(draw(d, 200, 212, "night", seconds)));
      put(1518, y, 106, gray(draw(d, 80, 106, "night", seconds)));
      put(1518, y + 106, 106, gray(draw(d, 80, 106, "snow", seconds)));
      put(1624, y, 70, gray(draw(d, 40, 70, "night", seconds)));
      put(1624, y + 70, 70, gray(draw(d, 40, 70, "snow", seconds)));
      put(1624, y + 140, 70, gray(draw(d, 40, 70, "grass", seconds)));
    });
  const rgba = new Uint8Array(width * height * 4).fill(255);
  for (const { x, y, box, px } of tiles)
    for (let j = 0; j < box; j++)
      for (let i = 0; i < box; i++)
        for (let k = 0; k < 3; k++)
          rgba[((y + j) * width + x + i) * 4 + k] = Math.round(
            Math.min(1, px[(j * box + i) * 3 + k]) * 255,
          );
  const dir = join(ROOT, "dist", "sheets");
  mkdirSync(dir, { recursive: true });
  const file = join(dir, `circles-martial${large ? "-large" : ""}.png`);
  writeFileSync(file, encodePng(width, height, rgba));
  console.log(`${file}: ${ids.join(", ")}`);

  // What each circle weighs, full and narrow together. The limit is 160 KiB.
  if (fresh)
    for (const id of ids) {
      let sum = 0;
      let files = 0;
      for (const name of Object.keys(PACK_A))
        if (name.startsWith(`${id}-`)) {
          const { size, alpha } = picture(name);
          const px = new Uint8Array(size * size * 4).fill(255);
          alpha.forEach((a, i) => {
            px[i * 4 + 3] = a;
          });
          sum += packPng(size, size, px).length;
          files++;
        }
      console.log(
        `${id}: ${files} files, ${(sum / 1024).toFixed(1)} KiB${sum > 160 * 1024 ? "  TOO LARGE" : ""}`,
      );
    }
}

if (Bun.isMainThread) await main();
else
  self.onmessage = (event: MessageEvent<string>) => {
    const out = new Map<string, Layer>();
    for (const [name, make] of Object.entries(PACK_A))
      if (name.startsWith(`${event.data}-`)) out.set(name, make());
    self.postMessage(out);
  };
