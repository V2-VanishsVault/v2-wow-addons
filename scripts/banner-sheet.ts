/**
 * The contact sheets of the banner styles, to judge them before they ship: `bun scripts/banner-textures.ts sheet`,
 * or `sheet wings crystals` for only those.
 *
 *   dist/sheets/banners.png          every style (three rows each: on snow, on grass, in a cave) for a level, a zone, a
 *                                    reputation and an achievement (left to right), at rest
 *   dist/sheets/banners-motion.png   every style on grass at moments of coming (six) and going (two)
 *
 * scripts/banner-sheet.lua runs the AddOn's own Lua and says where each piece lies; here they are only laid down, as
 * the game blends them. The words are in one of Lustre's fonts, not in the player's.
 */
import { spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { DRAWINGS, type Drawing } from "./banner-textures.ts";
import { Sheet, write } from "./info-bar-sheet.ts";
import { decodePng } from "./png.ts";
import { clamp01, mix } from "./texture-kit.ts";

const ROOT = resolve(import.meta.dir, "..");
type Rgb = readonly [number, number, number];
const GROUNDS: readonly Rgb[] = [
  [232, 238, 246],
  [104, 116, 78],
  [20, 19, 25],
];

type Mask = { file: Drawing; x: number; y: number; w: number; h: number };
type Quad = Mask & {
  add: boolean;
  alpha: number;
  turn: number;
  cut: number[];
  /** Left, then right. */
  colors: number[];
  masks: Mask[];
};
type Words = {
  text: string;
  alpha: number;
  x: number;
  y: number;
  size: number;
  wrap: number;
  ink: number[];
};
export type Cell = { name: string; kind: string; w: number; h: number; parts: (Quad | Words)[] };

const PLAIN: Drawing = {
  name: "white",
  w: 1,
  h: 1,
  pixels: () => new Uint8Array([255, 255, 255, 255]),
};
/** The parts that tools/banner-art/build.ts cuts are read from the AddOn. */
const shipped = new Map<string, Drawing>();
const fileFor = (name = ""): Drawing => {
  if (name.startsWith("banner-art/")) {
    const known = shipped.get(name);
    if (known) return known;
    const path = join(ROOT, "addons/Lustre/Textures", `${name}.png`);
    const { width, height, rgba } = decodePng(new Uint8Array(readFileSync(path)));
    const made = { name, w: width, h: height, pixels: () => rgba };
    shipped.set(name, made);
    return made;
  }
  const file = name === "white" ? PLAIN : DRAWINGS.find((d) => `banners/${d.name}` === name);
  if (!file) throw new Error(`${name} is not drawn by scripts/banner-textures.ts`);
  return file;
};

/** What the AddOn would draw. The cells of a line: see dump() in banner-sheet.lua. */
export function cells(styles: string[] = []): Cell[] {
  const run = spawnSync("luajit", [join("scripts", "banner-sheet.lua"), ...styles], {
    cwd: ROOT,
    encoding: "utf8",
    maxBuffer: 1 << 26,
  });
  if (run.status !== 0) throw new Error(run.stderr || "luajit did not run");
  const out: Cell[] = [];
  for (const line of run.stdout.trim().split("\n")) {
    const [what, a = "", b = "", ...rest] = line.split("\t");
    const n = rest.map(Number);
    if (what === "cell") {
      out.push({ name: a, kind: b, w: n[0] ?? 0, h: n[1] ?? 0, parts: [] });
    } else if (what === "text") {
      const [x = 0, y = 0, size = 0, wrap = 0, ...ink] = n;
      out.at(-1)?.parts.push({ text: a, alpha: Number(b), x, y, size, wrap, ink });
    } else {
      const [alpha = 1, x = 0, y = 0, w = 0, h = 0, turn = 0] = n;
      const masks: Mask[] = [];
      for (let i = 16; i < rest.length; i += 5) {
        const [mx = 0, my = 0, mw = 1, mh = 1] = n.slice(i + 1, i + 5);
        masks.push({ file: fileFor(rest[i]), x: mx, y: my, w: mw, h: mh });
      }
      out.at(-1)?.parts.push({
        file: fileFor(a),
        add: b === "ADD",
        alpha,
        x,
        y,
        w,
        h,
        turn,
        cut: n.slice(6, 10),
        colors: n.slice(10, 16),
        masks,
      });
    }
  }
  return out;
}

/** A file's color and alpha at a spot, 0 to 1 each. Beyond its edge the edge goes on, or with border there is nothing. */
function texel(d: Drawing, u: number, v: number, border = false): number[] {
  if (border && (u < 0 || v < 0 || u > 1 || v > 1)) return [0, 0, 0, 0];
  const px = d.pixels();
  const [x, y] = [u * d.w - 0.5, v * d.h - 0.5];
  const [x0, y0] = [Math.floor(x), Math.floor(y)];
  const out = [0, 0, 0, 0];
  for (let j = 0; j < 2; j++)
    for (let i = 0; i < 2; i++) {
      const share = (1 - Math.abs(x - x0 - i)) * (1 - Math.abs(y - y0 - j));
      const col = Math.max(0, Math.min(d.w - 1, x0 + i));
      const at = (Math.max(0, Math.min(d.h - 1, y0 + j)) * d.w + col) * 4;
      const a = (share * (px[at + 3] ?? 0)) / 255;
      for (let k = 0; k < 3; k++) out[k] = (out[k] ?? 0) + (a * (px[at + k] ?? 0)) / 255;
      out[3] = (out[3] ?? 0) + a;
    }
  const a = out[3] ?? 0;
  return a > 0 ? [(out[0] ?? 0) / a, (out[1] ?? 0) / a, (out[2] ?? 0) / a, a] : out;
}

function layQuad(
  s: Sheet,
  q: Quad,
  cx: number,
  cy: number,
  scale: number,
  clip: readonly number[],
): void {
  const [c, si] = [Math.cos(q.turn), Math.sin(q.turn)];
  const far = ((Math.abs(q.w * c) + Math.abs(q.h * si)) / 2) * scale + 1;
  const tall = ((Math.abs(q.w * si) + Math.abs(q.h * c)) / 2) * scale + 1;
  const [mx, my] = [cx + q.x * scale, cy - q.y * scale];
  const [l = 0, r = 1, t = 0, b = 1] = q.cut;
  const [x0 = 0, x1 = 0, y0 = 0, y1 = 0] = clip;
  for (let y = Math.max(y0, Math.floor(my - tall)); y < Math.min(y1, my + tall); y++)
    for (let x = Math.max(x0, Math.floor(mx - far)); x < Math.min(x1, mx + far); x++) {
      const [dx, dy] = [(x + 0.5 - mx) / scale, -(y + 0.5 - my) / scale];
      const [u, v] = [(dx * c + dy * si) / q.w + 0.5, 0.5 - (dy * c - dx * si) / q.h];
      const soft = q.file === PLAIN ? 0.5 / q.h / scale : 0;
      if (u < 0 || u > 1 || v < -soft || v > 1 + soft) continue;
      const [red = 0, green = 0, blue = 0, a = 0] = texel(q.file, mix(l, r, u), mix(t, b, v));
      let alpha = a * q.alpha;
      for (const m of q.masks) {
        const [ux, uy] = [(x + 0.5 - cx) / scale, -(y + 0.5 - cy) / scale];
        alpha *= texel(m.file, (ux - m.x) / m.w + 0.5, 0.5 - (uy - m.y) / m.h, true)[3] ?? 0;
      }
      if (alpha <= 0) continue;
      const color = [red, green, blue].map(
        (value, k) => 255 * value * mix(q.colors[k] ?? 1, q.colors[k + 3] ?? 1, u),
      );
      if (!q.add) s.blend(x, y, color, clamp01(alpha));
      else {
        const i = (y * s.width + x) * 4;
        for (let k = 0; k < 3; k++)
          s.rgba[i + k] = Math.min(255, (s.rgba[i + k] ?? 0) + (color[k] ?? 0) * alpha);
      }
    }
}

const scratch = new Sheet(1, 1);
const widthOf = (text: string, size: number) => write(scratch, text, 0, -99, size);

function layWords(s: Sheet, w: Words, cx: number, cy: number, scale: number): void {
  if (w.alpha < 0.3) return;
  const text = w.text.replace(/\|c[0-9a-f]{8}|\|r/g, "");
  const size = w.size * scale * 1.12;
  const rows = [""];
  for (const word of text.split(" ")) {
    const longer = `${rows.at(-1)} ${word}`.trim();
    if (w.wrap > 0 && widthOf(longer, size) > w.wrap * scale) rows.push(word);
    else rows[rows.length - 1] = longer;
  }
  const ink = w.ink.map((v) => v * 255) as unknown as Rgb;
  rows.forEach((row, i) => {
    const left = cx + w.x * scale - widthOf(row, size) / 2;
    write(s, row, left, cy - w.y * scale + size * (0.33 + i), size, ink);
  });
}

function layCell(
  s: Sheet,
  cell: Cell,
  ground: Rgb,
  left: number,
  top: number,
  w: number,
  h: number,
  scale: number,
) {
  for (let y = top; y < top + h; y++)
    for (let x = left; x < left + w; x++) s.blend(x, y, ground, 1);
  const [cx, cy] = [left + w / 2, top + h / 2];
  for (const part of cell.parts)
    if ("text" in part) layWords(s, part, cx, cy, scale);
    else if (part.w > 0) layQuad(s, part, cx, cy, scale, [left, left + w, top, top + h]);
}

export function sheet(styles: string[] = []): void {
  const all = cells(styles);
  const rest = all.filter((c) => c.name === "rest");
  const scale = 1;
  const widths = [680, 580, 500, 620];
  const [tall, wide] = [290, widths.reduce((a, b) => a + b)];
  const still = new Sheet(wide, (rest.length / widths.length) * GROUNDS.length * tall);
  rest.forEach((cell, i) => {
    const k = i % widths.length;
    const left = widths.slice(0, k).reduce((a, b) => a + b, 0);
    GROUNDS.forEach((ground, g) => {
      const top = (Math.floor(i / widths.length) * GROUNDS.length + g) * tall;
      layCell(still, cell, ground, left, top, widths[k] ?? 0, tall, scale);
    });
  });
  still.save("banners.png");

  const motion = all.filter((c) => c.name !== "rest");
  const [cw, ch] = [420, 170];
  const film = new Sheet(8 * cw, (motion.length / 8) * ch);
  motion.forEach((cell, i) => {
    layCell(
      film,
      cell,
      GROUNDS[1] as Rgb,
      (i % 8) * cw,
      Math.floor(i / 8) * ch,
      cw - 4,
      ch - 4,
      0.72,
    );
  });
  film.save("banners-motion.png");
}
