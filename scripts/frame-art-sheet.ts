/**
 * The contact sheet of the weather, to judge it before it ships: `bun scripts/frame-art-textures.ts sheet`.
 *
 *   dist/sheets/weather.png   per weather: a little of it and all of it, each on snow, on grass and in a cave. Drawn at
 *                             twice the size of a screen of 768 units, which is what a high screen shows
 *
 * scripts/frame-art-sheet.lua runs the AddOn's own Lua and says where each piece lies; here they are only laid down.
 */
import { spawnSync } from "node:child_process";
import { join, resolve } from "node:path";
import { DRAWINGS, type Drawing } from "./frame-art-textures.ts";
import { Sheet, write } from "./info-bar-sheet.ts";
import { mod } from "./texture-kit.ts";

const ROOT = resolve(import.meta.dir, "..");
const [WIDE, TALL, SCALE] = [1010, 290, 2];
type Rgb = readonly [number, number, number];
const GROUNDS: readonly Rgb[] = [
  [232, 238, 246],
  [104, 116, 78],
  [20, 19, 25],
];

type Quad = {
  level: number;
  file: Drawing;
  alpha: number;
  x: number;
  y: number;
  w: number;
  h: number;
  /** Upper left, lower left, upper right, lower right: u and v. */
  cut: number[];
  /** Turned round its middle, added to what is below, its tint, and where its corners were moved. */
  turn: number;
  add: boolean;
  tint: number[];
  bent: number[];
};
export type Card = { kind: string; quads: Quad[] };

/** What the AddOn would draw, in its order. what: "weather" or "festive"; drawings: its textures. */
export function cards(what = "weather", drawings = DRAWINGS): Card[] {
  const run = spawnSync("luajit", [join("scripts", "frame-art-sheet.lua"), what], {
    cwd: ROOT,
    encoding: "utf8",
    maxBuffer: 1 << 26,
  });
  if (run.status !== 0) throw new Error(run.stderr || "luajit did not run");
  const out: Card[] = [];
  for (const line of run.stdout.trim().split("\n")) {
    const [word, a = "", name = "", ...rest] = line.split("\t");
    if (word === "card") {
      out.push({ kind: a, quads: [] });
      continue;
    }
    const file =
      drawings.find((d) => `${what}/${d.name}` === name) ??
      DRAWINGS.find((d) => `weather/${d.name}` === name);
    if (!file) throw new Error(`${name} is not drawn by the script of its textures`);
    const [alpha = 0, x = 0, y = 0, w = 0, h = 0, ...more] = rest.map(Number);
    const [cut, turn, add] = [more.slice(0, 8), more[8] ?? 0, more[9] === 1];
    const [tint, bent] = [more.slice(10, 13), more.slice(13)];
    out
      .at(-1)
      ?.quads.push({ level: Number(a), file, alpha, x, y, w, h, cut, turn, add, tint, bent });
  }
  return out;
}

/** A file's color and alpha at a spot; it repeats along u, as strips do. */
function texel(d: Drawing, u: number, v: number): number[] {
  const px = d.pixels();
  const [x, y] = [u * d.w - 0.5, v * d.h - 0.5];
  const [x0, y0] = [Math.floor(x), Math.floor(y)];
  const out = [0, 0, 0, 0];
  for (let j = 0; j < 2; j++)
    for (let i = 0; i < 2; i++) {
      const share = (1 - Math.abs(x - x0 - i)) * (1 - Math.abs(y - y0 - j));
      const at = (Math.max(0, Math.min(d.h - 1, y0 + j)) * d.w + mod(x0 + i, d.w)) * 4;
      const a = (share * (px[at + 3] ?? 0)) / 255;
      for (let k = 0; k < 3; k++) out[k] = (out[k] ?? 0) + a * (px[at + k] ?? 0);
      out[3] = (out[3] ?? 0) + a;
    }
  const a = out[3] ?? 0;
  return a > 0 ? [(out[0] ?? 0) / a, (out[1] ?? 0) / a, (out[2] ?? 0) / a, a] : out;
}

function lay(s: Sheet, q: Quad, left: number, top: number): void {
  const [x0, y0] = [left + (q.x - q.w / 2) * SCALE, top + (TALL - q.y - q.h / 2) * SCALE];
  const [w, h] = [q.w * SCALE, q.h * SCALE];
  const [ulx = 0, uly = 0, llx = 0, lly = 0, urx = 0, ury = 0] = q.cut;
  const taps = [0.125, 0.375, 0.625, 0.875];
  for (let y = Math.max(top, Math.floor(y0)); y < Math.min(top + TALL * SCALE, y0 + h); y++)
    for (let x = Math.max(left, Math.floor(x0)); x < Math.min(left + WIDE * SCALE, x0 + w); x++) {
      const sum = [0, 0, 0, 0];
      for (const dy of taps)
        for (const dx of taps) {
          const [p, r] = [(x + dx - x0) / w, (y + dy - y0) / h];
          if (p < 0 || p > 1 || r < 0 || r > 1) continue;
          const t = texel(
            q.file,
            ulx + p * (urx - ulx) + r * (llx - ulx),
            uly + p * (ury - uly) + r * (lly - uly),
          );
          const a = (t[3] ?? 0) / 16;
          for (let k = 0; k < 3; k++) sum[k] = (sum[k] ?? 0) + a * (t[k] ?? 0);
          sum[3] = (sum[3] ?? 0) + a;
        }
      const a = sum[3] ?? 0;
      if (a > 0.003)
        s.blend(x, y, [(sum[0] ?? 0) / a, (sum[1] ?? 0) / a, (sum[2] ?? 0) / a], a * q.alpha);
    }
}

type Corner = readonly [x: number, y: number, u: number, v: number];
/** A piece that is turned, bent, tinted or added: two triangles, as the game draws it. */
function layBent(s: Sheet, q: Quad, left: number, top: number): void {
  const [c, z] = [Math.cos(q.turn), Math.sin(q.turn)];
  const corners = [0, 1, 2, 3].map((i): Corner => {
    const dx = (i < 2 ? -q.w : q.w) / 2 + (q.bent[i * 2] ?? 0);
    const dy = (i % 2 ? -q.h : q.h) / 2 + (q.bent[i * 2 + 1] ?? 0);
    return [
      left + (q.x + dx * c - dy * z) * SCALE,
      top + (TALL - q.y - dx * z - dy * c) * SCALE,
      q.cut[i * 2] ?? 0,
      q.cut[i * 2 + 1] ?? 0,
    ];
  });
  const [xs, ys] = [corners.map((p) => p[0]), corners.map((p) => p[1])];
  const [x0, x1] = [
    Math.max(left, Math.min(...xs)),
    Math.min(left + WIDE * SCALE, Math.max(...xs)),
  ];
  const [y0, y1] = [Math.max(top, Math.min(...ys)), Math.min(top + TALL * SCALE, Math.max(...ys))];
  const three = [
    [0, 1, 2],
    [2, 1, 3],
  ].map((t) => t.map((i) => corners[i] as Corner));
  const at = (x: number, y: number): number[] | undefined => {
    for (const [a, b, d] of three as [Corner, Corner, Corner][]) {
      const all = (b[0] - a[0]) * (d[1] - a[1]) - (d[0] - a[0]) * (b[1] - a[1]);
      const p = ((x - a[0]) * (d[1] - a[1]) - (d[0] - a[0]) * (y - a[1])) / all;
      const r = ((b[0] - a[0]) * (y - a[1]) - (x - a[0]) * (b[1] - a[1])) / all;
      if (p < 0 || r < 0 || p + r > 1) continue;
      return texel(
        q.file,
        a[2] + p * (b[2] - a[2]) + r * (d[2] - a[2]),
        a[3] + p * (b[3] - a[3]) + r * (d[3] - a[3]),
      );
    }
    return undefined;
  };
  const taps = [0.17, 0.5, 0.83];
  for (let y = Math.floor(y0); y < y1; y++)
    for (let x = Math.floor(x0); x < x1; x++) {
      const sum = [0, 0, 0, 0];
      for (const dy of taps)
        for (const dx of taps) {
          const t = at(x + dx, y + dy);
          const a = (t?.[3] ?? 0) / 9;
          for (let k = 0; k < 3; k++) sum[k] = (sum[k] ?? 0) + a * (t?.[k] ?? 0);
          sum[3] = (sum[3] ?? 0) + a;
        }
      const a = sum[3] ?? 0;
      if (a <= 0.003) continue;
      const color = [0, 1, 2].map((k) => ((sum[k] ?? 0) / a) * (q.tint[k] ?? 1));
      if (!q.add) s.blend(x, y, color, a * q.alpha);
      else
        for (let k = 0; k < 3; k++) {
          const i = (y * s.width + x) * 4 + k;
          s.rgba[i] = Math.min(255, (s.rgba[i] ?? 0) + (color[k] ?? 0) * a * q.alpha);
        }
    }
}

const put = (s: Sheet, q: Quad, left: number, top: number): void =>
  (q.turn || q.add || q.bent.length > 0 ? layBent : lay)(s, q, left, top);

type Draw = (x: number, y: number, w: number, h: number, color: Rgb, round?: boolean) => void;

/** Plain frames in the look of the game's dark ones, at the places of FRAMES in frame-art-sheet.lua. */
function frames(s: Sheet, left: number, top: number, faces: boolean): void {
  const put: Draw = (x, y, w, h, color, round) => {
    const [x0, y0] = [left + x * SCALE, top + (TALL - y - h) * SCALE];
    for (let j = 0; j < h * SCALE; j++)
      for (let i = 0; i < w * SCALE; i++) {
        const r = Math.hypot(i + 0.5 - (w * SCALE) / 2, j + 0.5 - (h * SCALE) / 2);
        const a = round ? Math.max(0, Math.min(1, (w * SCALE) / 2 - r + 0.5)) : 1;
        if (a > 0) s.blend(x0 + i, y0 + j, color, a);
      }
  };
  const box = (x: number, y: number, w: number, h: number, inner: Rgb = [24, 23, 28]) => {
    put(x, y, w, h, [92, 88, 96]);
    put(x + 1.5, y + 1.5, w - 3, h - 3, inner);
  };
  // Day and Night: half an ellipse with a border, a sky and a hill.
  const arch = (x: number, y: number, w: number, h: number): void => {
    for (let j = 0; j < h * SCALE; j++)
      for (let i = 0; i < w * SCALE; i++) {
        const [u, v] = [(2 * (i + 0.5)) / (w * SCALE) - 1, 1 - (j + 0.5) / (h * SCALE)];
        const far = Math.hypot(u, v);
        if (far > 1) continue;
        const edge = far > 1 - 8 / w || v < 4 / h;
        const hill = v < 0.22 + 0.08 * Math.sin(u * 6);
        const color: Rgb = edge ? [92, 88, 96] : hill ? [46, 66, 44] : [96, 146, 206];
        s.blend(left + x * SCALE + i, top + (TALL - y - h) * SCALE + j, color, 1);
      }
  };
  const say = (text: string, x: number, y: number, size = 11) =>
    write(s, text, left + x * SCALE, top + (TALL - y) * SCALE, size * SCALE, [240, 238, 232]);
  if (faces) {
    put(18, 187, 70, 70, [156, 130, 80], true);
    put(23, 192, 60, 60, [40, 48, 66], true);
    put(38, 208, 30, 30, [190, 152, 122], true);
    put(484, 190, 64, 64, [156, 130, 80]);
    put(489, 195, 54, 54, [40, 48, 66]);
    return;
  }
  box(46, 196, 214, 52);
  put(88, 217, 168, 27, [62, 150, 76]);
  put(88, 200, 168, 15, [50, 90, 178]);
  say("Traveler", 96, 226);
  say("84%", 224, 226);
  say("1240", 224, 204, 9);
  box(330, 200, 190, 44);
  put(334, 219, 150, 21, [170, 58, 50]);
  put(334, 204, 150, 13, [50, 90, 178]);
  say("Young wolf", 342, 226);
  const icons: Rgb[] = [
    [130, 52, 32],
    [42, 78, 134],
    [78, 108, 46],
    [104, 72, 128],
  ];
  icons.forEach((color, i) => {
    box(26 + 44 * i, 112, 40, 40, color);
    say(String(i + 1), 54 + 44 * i, 140, 10);
  });
  box(226, 114, 78, 36, [62, 150, 76]);
  say("Healer", 246, 128, 10);
  box(308, 114, 78, 36, [150, 110, 60]);
  say("Hunter", 328, 128, 10);
  box(410, 124, 150, 20);
  put(413, 127, 88, 14, [214, 160, 60]);
  say("Frostbolt", 418, 130, 10);
  put(594, 70, 120, 120, [156, 130, 80], true);
  put(600, 76, 108, 108, [74, 92, 60], true);
  for (const [y, h] of [
    [120, 115],
    [30, 57.5],
  ] as const)
    arch(760, y, 230, h);
  box(20, 40, 540, 24);
  say("Gold 12", 34, 48);
  say("Durability 96%", 180, 48);
  say("21:40", 500, 48);
}

/** One row for each card. */
export function sheet(all = cards(), name = "weather.png"): void {
  const s = new Sheet(WIDE * SCALE * GROUNDS.length, TALL * SCALE * all.length);
  all.forEach((card, row) => {
    GROUNDS.forEach((ground, col) => {
      const [left, top] = [col * WIDE * SCALE, row * TALL * SCALE];
      for (let y = 0; y < TALL * SCALE; y++)
        for (let x = 0; x < WIDE * SCALE; x++) s.blend(left + x, top + y, ground, 1);
      frames(s, left, top, false);
      for (const q of card.quads) if (q.level < 30) put(s, q, left, top);
      frames(s, left, top, true);
      for (const q of card.quads) if (q.level >= 30) put(s, q, left, top);
    });
  });
  s.save(name);
}
