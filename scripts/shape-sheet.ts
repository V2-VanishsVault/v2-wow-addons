/**
 * Contact sheets of the shapes for the unit frames: `bun scripts/shape-textures.ts sheet`. The rows are the ends in the
 * order of LIST in Profiles.lua: Straight, Angled /, Angled \, Spearhead, Rounded, Cut corners, Swallowtail, Saber, and
 * Saber turned over. Everything is twice as large as on the screen.
 *   dist/sheets/shapes-mixed.png    each end at the left only and at the right only, then frames with two different ends;
 *                                   with words, for the owner
 * The others have the same end on both sides:
 *   dist/sheets/shapes.png          at the real heights of DaylightUI's frames and cast bars, with its border of 8
 *   dist/sheets/shapes-borders.png  one frame with borders of 2, 4, 8 and 12, without a shadow
 *   dist/sheets/shapes-depth.png    at 15%, 30%, 45% and 60% deep
 *   dist/sheets/shapes-grounds.png  with the shadow, then a glow of 8 and of 20, on a cave, snow and grass
 * The border is laid the way DaylightUI lays it: the same strips, cut by the same two masks each (scripts/shape-sheet.lua
 * asks the AddOn's own Profiles.lua where they lie). So a gap, a step or an uneven band shows here as it would in game.
 * Not shown: the lit line, the small lights under the border, and the client's own rounding to whole pixels. The shadow
 * of a straight end is DaylightUI's own in the game; here it is a plain fade of the same reach.
 */
import { spawnSync } from "node:child_process";
import { resolve } from "node:path";
import { Sheet, write } from "./info-bar-sheet.ts";
import { DRAWINGS, type Side } from "./shape-textures.ts";
import { clamp01, mix } from "./texture-kit.ts";

const ROOT = resolve(import.meta.dir, "..");
const ZOOM = 2;
type Rgb = readonly [number, number, number];

/** A mask or a shadow: its picture, and its box in from the end, the top and the bottom. */
export type Box = {
  picture: string;
  near: number;
  top: number;
  bottom: number;
  width: number;
};
/** An end as the player picks it, at a depth: its cut, and its boxes for either side. A straight one has none. */
export type End = { id: string; name: string; cut: number; boxes: Map<string, Box> };

export function lua(...args: string[]): string[][] {
  const run = spawnSync("luajit", ["scripts/shape-sheet.lua", ...args], {
    cwd: ROOT,
    encoding: "utf8",
  });
  if (run.status !== 0) throw new Error(run.stderr || "luajit did not run");
  return run.stdout
    .trim()
    .split("\n")
    .map((line) => line.split("\t"));
}

/** All ends on a frame, as the AddOn would lay them. */
export function ends(height: number, border: number, reach: number, depth = 0): End[] {
  const out: End[] = [];
  for (const [what, a = "", b = "", ...rest] of lua(`${height},${border},${reach},${depth}`)) {
    if (what === "end") out.push({ id: a, name: b, cut: Number(rest[0]), boxes: new Map() });
    else {
      const [picture = "", ...n] = rest;
      const [near = 0, top = 0, bottom = 0, width = 0] = n.map(Number);
      out.at(-1)?.boxes.set(`${a}-${b}`, { picture, near, top, bottom, width });
    }
  }
  return out;
}

const pictures = new Map(DRAWINGS.map((d) => [d.name, d]));

/** The alpha of a mask at a point of the frame, as the game samples it: smooth between texels, the sides go on. */
export function alphaAt(box: Box, side: string, x: number, y: number, W: number, H: number) {
  const d = pictures.get(box.picture);
  if (!d) throw new Error(`no picture ${box.picture}`);
  const px = d.pixels();
  const inward = side === "left" ? x : W - x;
  const along = (inward - box.near) / box.width;
  // A shadow is drawn for the right end only and turned round; a mask has a picture for each.
  const u = (side === "left" && !box.picture.includes("shadow") ? along : 1 - along) * d.w - 0.5;
  const v = ((y - box.top) / (H - box.top - box.bottom)) * d.h - 0.5;
  const [x0, y0] = [Math.floor(u), Math.floor(v)];
  const texel = (i: number, j: number) =>
    px[(Math.max(0, Math.min(d.h - 1, j)) * d.w + Math.max(0, Math.min(d.w - 1, i))) * 4 + 3] ?? 0;
  return (
    mix(
      mix(texel(x0, y0), texel(x0 + 1, y0), u - x0),
      mix(texel(x0, y0 + 1), texel(x0 + 1, y0 + 1), u - x0),
      v - y0,
    ) / 255
  );
}

type Frame = { W: number; H: number; T: number; S: number; left: End; right: End };
type Look = { dark: Rgb; band: Rgb; halo: Rgb; strength: number; filled: number; power: number };
type Layer = { color: Rgb; alpha?: number; at: (x: number, y: number) => number };

const rect = (l: number, t: number, r: number, b: number) => (x: number, y: number) =>
  x >= l && x < r && y >= t && y < b ? 1 : 0;

/** The textures of a frame from the lowest up, in the order of DaylightUI's layers. */
export function layers({ W, H, T, S, left, right }: Frame, look: Look): Layer[] {
  const at = { left, right };
  const sides = ["left", "right"] as const;
  const cut = (name: string, side: Side, x: number, y: number) => {
    const box = at[side].boxes.get(`${name}-${side}`);
    return box ? alphaAt(box, side, x, y, W, H) : 1;
  };
  const both = (name: string, shape: (x: number, y: number) => number) => (x: number, y: number) =>
    shape(x, y) && shape(x, y) * cut(name, "left", x, y) * cut(name, "right", x, y);
  // A strip at one end, between two lines. DaylightUI knows one depth for a frame: the deeper of the two.
  const wide = Math.max(left.cut, right.cut) + 3 * T;
  const lines = { outer: 0, band: 1, line: T - 1, inner: T };
  type Line = keyof typeof lines;
  const strip = (side: Side, from: Line, to: Line, inset: number) => {
    // A straight end has its upright edges instead, which no mask cuts.
    const [near, far] = at[side].cut > 0 ? [0, wide] : [lines[from], lines[to]];
    const shape =
      side === "left"
        ? rect(near, inset, far, H - inset)
        : rect(W - far, inset, W - near, H - inset);
    return (x: number, y: number) =>
      shape(x, y) &&
      (at[side].cut > 0 ? cut(`keep-${from}`, side, x, y) * cut(`stop-${to}`, side, x, y) : 1);
  };
  const out: Layer[] = [];
  if (S > 0) {
    // All pieces take the reach of the drawn ends, or there is a step where they meet. It is the same for every end.
    const drawn = left.boxes.get("shadow-left") ?? right.boxes.get("shadow-right");
    const reach = -(drawn?.top ?? -S);
    const from = (side: Side) => at[side].cut || T;
    const edge = (x: number, y: number) =>
      x < from("left") || x > W - from("right") || (y > 0 && y < H)
        ? 0
        : 1 - Math.max(-y, y - H) / reach;
    const piece = (side: Side) => (x: number, y: number) => {
      const inward = side === "left" ? x : W - x;
      if (at[side].cut === 0) {
        if (inward >= T || (inward > 0 && y > 0 && y < H)) return 0;
        return 1 - Math.hypot(Math.max(0, -inward), Math.max(0, -y, y - H)) / reach;
      }
      const box = at[side].boxes.get(`shadow-${side}`);
      if (!box || inward >= box.near + box.width || inward < box.near) return 0;
      if (y < box.top || y >= H - box.bottom) return 0;
      return alphaAt(box, side, x, y, W, H);
    };
    for (const shade of [edge, piece("left"), piece("right")])
      out.push({ color: look.halo, alpha: look.strength, at: (x, y) => clamp01(shade(x, y)) });
  }
  const top = rect(0, 0, W, T);
  const bottom = rect(0, H - T, W, H);
  out.push({ color: look.dark, at: both("keep-outer", top) });
  out.push({ color: look.dark, at: both("keep-outer", bottom) });
  for (const side of sides)
    out.push({ color: look.dark, at: strip(side, "outer", T > 2 ? "band" : "inner", 0) });
  if (T > 2) {
    out.push({ color: look.band, at: both("keep-band", rect(1, 1, W - 1, T - 1)) });
    out.push({ color: look.band, at: both("keep-band", rect(1, H - T + 1, W - 1, H - 1)) });
    for (const side of sides) {
      out.push({ color: look.band, at: strip(side, "band", "line", 1) });
      out.push({ color: look.dark, at: strip(side, "line", "inner", T - 1) });
    }
  }
  const inside = rect(T, T, W - T, H - T);
  out.push({ color: [22, 23, 28], alpha: 0.92, at: both("keep-inner", inside) });
  const split = Math.round(H - T - look.power * (H - 2 * T));
  const fill = Math.round(mix(T, W - T, look.filled));
  out.push({ color: [74, 178, 92], at: both("keep-inner", rect(T, T, fill, split)) });
  if (look.power > 0)
    out.push({
      color: [62, 110, 214],
      at: both("keep-inner", rect(T, split, mix(T, W - T, 0.85), H - T)),
    });
  return out;
}

const GROUNDS: readonly Rgb[] = [
  [38, 36, 46],
  [232, 238, 246],
  [92, 112, 58],
];
const DAYLIGHT: Look = {
  dark: [10, 9, 12],
  band: [196, 150, 74],
  halo: [0, 0, 0],
  strength: 0.6,
  filled: 0.7,
  power: 0.26,
};

/** A frame with its upper left corner at a point, both in pixels of the screen. */
function paint(sheet: Sheet, x0: number, y0: number, frame: Frame, look: Partial<Look> = {}) {
  const out = Math.ceil(1.6 * frame.S) + 2;
  for (const layer of layers(frame, { ...DAYLIGHT, ...look }))
    for (let y = -out; y < frame.H + out; y++)
      for (let x = -out; x < frame.W + out; x++) {
        const alpha = (layer.alpha ?? 1) * layer.at(x + 0.5, y + 0.5);
        if (alpha <= 0) continue;
        for (let k = 0; k < ZOOM * ZOOM; k++) {
          const [sx, sy] = [k % ZOOM, Math.floor(k / ZOOM)];
          sheet.blend((x0 + x) * ZOOM + sx, (y0 + y) * ZOOM + sy, layer.color, alpha);
        }
      }
}

type Cell = Omit<Frame, "left" | "right"> & { depth?: number; look?: Partial<Look> };
/** A column for each cell and a row for each end, which is on both sides. */
function draw(name: string, cells: readonly Cell[], grounds: readonly Rgb[]): void {
  // Room around each frame, for its glow.
  const gap = 12 + Math.ceil(1.3 * Math.max(...cells.map((c) => c.S)));
  const tall = Math.max(...cells.map((c) => c.H)) + 2 * gap;
  const wide = cells.reduce((sum, c) => sum + c.W + 2 * gap, 0);
  const made = cells.map((c) => ends(c.H, c.T, c.S, c.depth));
  const rows = made[0]?.length ?? 0;
  const sheet = new Sheet(wide * ZOOM, tall * rows * grounds.length * ZOOM);
  grounds.forEach((ground, g) => {
    for (let y = g * tall * rows * ZOOM; y < sheet.height; y++)
      for (let x = 0; x < sheet.width; x++) sheet.blend(x, y, ground, 1);
    for (let row = 0; row < rows; row++) {
      let x = gap;
      cells.forEach((c, i) => {
        const end = made[i]?.[row];
        if (end)
          paint(sheet, x, gap + (g * rows + row) * tall, { ...c, left: end, right: end }, c.look);
        x += c.W + 2 * gap;
      });
    }
  });
  sheet.save(name);
}

/** Two different ends each, and a depth where it is not the end's own. */
const MIXED: readonly [left: string, right: string, leftDepth?: number, rightDepth?: number][] = [
  ["spear", "notch"],
  ["round", "rise"],
  ["flat", "saber"],
  ["cut", "spear"],
  ["saberup", "saber"],
  ["fall", "rise", 0.3, 0.6],
  ["notch", "round", 0.45, 0.25],
  ["rise", "spear", 0.2, 0.6],
  ["spear", "flat", 0.6],
];

function mixed(): void {
  const size = { W: 220, H: 60, T: 8, S: 4 };
  const [words, column, row, head] = [130, size.W + 40, 92, 34];
  const all = ends(size.H, size.T, size.S);
  const pick = (id: string, depth = 0) => {
    const end = ends(size.H, size.T, size.S, depth).find((e) => e.id === id);
    if (!end) throw new Error(`no end ${id}`);
    return end;
  };
  const flat = pick("flat");
  const last = words + 2 * column + 30;
  const sheet = new Sheet(
    (last + column + 40) * ZOOM,
    (head + all.length * row) * ZOOM,
    GROUNDS[0],
  );
  const say = (text: string, x: number, y: number, large = false) =>
    write(
      sheet,
      text,
      x * ZOOM,
      y * ZOOM,
      large ? 30 : 24,
      large ? [255, 214, 140] : [215, 220, 232],
    );
  say("Left end only", words, 20, true);
  say("Right end only", words + column, 20, true);
  say("Two different ends", last, 20, true);
  all.forEach((end, i) => {
    const y = head + 18 + i * row;
    say(end.name, 12, y + size.H / 2 + 4);
    paint(sheet, words, y, { ...size, left: end, right: flat });
    paint(sheet, words + column, y, { ...size, left: flat, right: end });
  });
  MIXED.forEach(([a, b, aDepth, bDepth], i) => {
    const y = head + 18 + i * row;
    const [left, right] = [pick(a, aDepth), pick(b, bDepth)];
    const named = (end: End, depth?: number) =>
      depth ? `${end.name} ${Math.round(depth * 100)}%` : end.name;
    say(`${named(left, aDepth)}  +  ${named(right, bDepth)}`, last, y - 7);
    paint(sheet, last, y, { ...size, W: size.W + 40, left, right });
  });
  sheet.save("shapes-mixed.png");
}

export function sheet(): void {
  const cave = GROUNDS.slice(0, 1);
  // In screen pixels at 1080 lines: the player or target (43), the focus or the party (34), a cast bar (27), the
  // target's target or a cast bar (22) and the pet (20).
  const real = (H: number, W: number, look: Partial<Look> = {}): Cell => ({
    W,
    H,
    T: 8,
    S: 4,
    look,
  });
  draw(
    "shapes.png",
    [
      real(60, 262),
      real(48, 214, { filled: 1, power: 0.2 }),
      real(38, 200, { power: 0 }),
      real(31, 132, { power: 0 }),
      real(28, 132, { filled: 1 }),
    ],
    cave,
  );
  const plain = (T: number): Cell => ({ W: 200, H: 60, T, S: 0 });
  draw("shapes-borders.png", [2, 4, 8, 12].map(plain), cave);
  draw(
    "shapes-depth.png",
    [0.15, 0.3, 0.45, 0.6].map((depth) => ({ W: 200, H: 60, T: 8, S: 4, depth })),
    cave,
  );
  const lit = { halo: [255, 196, 96], strength: 0.8 } as const;
  draw(
    "shapes-grounds.png",
    [
      { W: 200, H: 60, T: 8, S: 4 },
      { W: 200, H: 60, T: 8, S: 8, look: lit },
      { W: 200, H: 60, T: 8, S: 20, look: lit },
      { W: 120, H: 31, T: 8, S: 8, look: { ...lit, power: 0 } },
    ],
    GROUNDS,
  );
  mixed();
}
