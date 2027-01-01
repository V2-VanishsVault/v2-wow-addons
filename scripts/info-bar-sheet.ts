#!/usr/bin/env bun
/**
 * Contact sheets of the Info Bar's art, to judge it before it ships: `bun scripts/info-bar-sheet.ts [icons|looks]`.
 * Writes dist/sheets/info-bar-icons.png and info-bar-looks.png. Pictures are read as the game reads them, 2 by 2
 * texels for each pixel, and the words are set in one of Lustre's fonts.
 */
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { ICON_PICTURES } from "./info-bar-icons.ts";
import { GLYPHS } from "./info-bar-shapes.ts";
import { encodePng } from "./png.ts";
import type { Picture } from "./texture-kit.ts";

const ROOT = resolve(import.meta.dir, "..");
type Rgb = readonly [number, number, number];
const WHITE: Rgb = [255, 255, 255];

export class Sheet {
  readonly rgba: Uint8Array;
  constructor(
    readonly width: number,
    readonly height: number,
    ground: Rgb = [27, 29, 36],
  ) {
    this.rgba = new Uint8Array(width * height * 4);
    for (let i = 0; i < this.rgba.length; i += 4) this.rgba.set([...ground, 255], i);
  }
  blend(x: number, y: number, color: ArrayLike<number>, alpha: number): void {
    if (x < 0 || y < 0 || x >= this.width || y >= this.height || alpha <= 0) return;
    const i = (y * this.width + x) * 4;
    for (let k = 0; k < 3; k++)
      this.rgba[i + k] = (this.rgba[i + k] ?? 0) * (1 - alpha) + (color[k] ?? 0) * alpha;
  }
  save(name: string): void {
    const out = join(ROOT, "dist", "sheets", name);
    mkdirSync(join(out, ".."), { recursive: true });
    writeFileSync(out, encodePng(this.width, this.height, this.rgba));
    console.log(`sheet: ${out} (${this.width} x ${this.height})`);
  }
}

/** A picture's color at a texel position; u repeats, v stops at the edge. */
export function sample(p: Picture, u: number, v: number): number[] {
  const px = p.pixels();
  const [x, y] = [u - 0.5, v - 0.5];
  const [x0, y0] = [Math.floor(x), Math.floor(y)];
  const out = [0, 0, 0, 0];
  for (const [i, j] of [
    [0, 0],
    [1, 0],
    [0, 1],
    [1, 1],
  ] as const) {
    const share = (1 - Math.abs(x - x0 - i)) * (1 - Math.abs(y - y0 - j));
    const col = (((x0 + i) % p.width) + p.width) % p.width;
    const row = Math.max(0, Math.min(p.height - 1, y0 + j));
    const at = (row * p.width + col) * 4;
    for (let k = 0; k < 4; k++) out[k] = (out[k] ?? 0) + share * (px[at + k] ?? 0);
  }
  return out;
}

/** A picture at a size, tinted. */
export function lay(
  s: Sheet,
  p: Picture,
  left: number,
  top: number,
  w: number,
  h: number,
  tint = WHITE,
) {
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) {
      const c = sample(p, ((x + 0.5) / w) * p.width, ((y + 0.5) / h) * p.height);
      s.blend(
        left + x,
        top + y,
        [0, 1, 2].map((k) => ((c[k] ?? 0) * (tint[k] ?? 0)) / 255),
        (c[3] ?? 0) / 255,
      );
    }
}

// ---------------------------------------------------------------------------------------------------------------
// Words: the outlines of a TrueType font, filled. Only what the sheets need: no hinting.
// ---------------------------------------------------------------------------------------------------------------

type Outline = { advance: number; edges: [number, number, number, number][] };

export function openFont(file: string): (code: number) => Outline {
  const b = new DataView(new Uint8Array(readFileSync(file)).buffer);
  const tables = new Map<string, number>();
  for (let i = 0; i < b.getUint16(4); i++) {
    const at = 12 + i * 16;
    const tag = String.fromCharCode(...[0, 1, 2, 3].map((k) => b.getUint8(at + k)));
    tables.set(tag, b.getUint32(at + 8));
  }
  const table = (tag: string): number => tables.get(tag) as number;
  const em = b.getUint16(table("head") + 18);
  const long = b.getInt16(table("head") + 50) === 1;
  const wide = b.getUint16(table("hhea") + 34);
  const cmap = table("cmap");
  let map = 0;
  for (let i = 0; i < b.getUint16(cmap + 2); i++) {
    const at = cmap + b.getUint32(cmap + 8 + i * 8);
    if (b.getUint16(at) === 4) map = at;
  }
  const glyphOf = (code: number): number => {
    const n = b.getUint16(map + 6);
    for (let i = 0; i < n; i += 2) {
      if (code > b.getUint16(map + 14 + i)) continue;
      const first = b.getUint16(map + 16 + n + i);
      if (code < first) return 0;
      const delta = b.getUint16(map + 16 + 2 * n + i);
      const at = map + 16 + 3 * n + i;
      const range = b.getUint16(at);
      if (range === 0) return (code + delta) & 0xffff;
      const id = b.getUint16(at + range + 2 * (code - first));
      return id === 0 ? 0 : (id + delta) & 0xffff;
    }
    return 0;
  };
  const where = (id: number): number =>
    long ? b.getUint32(table("loca") + id * 4) : 2 * b.getUint16(table("loca") + id * 2);
  const read = (id: number): Outline => {
    const advance = b.getUint16(table("hmtx") + 4 * Math.min(id, wide - 1)) / em;
    const edges: [number, number, number, number][] = [];
    const contours = where(id) === where(id + 1) ? 0 : b.getInt16(table("glyf") + where(id));
    let at = table("glyf") + where(id) + 10;
    // A letter made of others, such as i: each moved by two numbers.
    for (let more = contours < 0; more; ) {
      const flags = b.getUint16(at);
      const part = read(b.getUint16(at + 2)).edges;
      const words = (flags & 1) !== 0;
      const dx = (words ? b.getInt16(at + 4) : b.getInt8(at + 4)) / em;
      const dy = (words ? b.getInt16(at + 6) : b.getInt8(at + 5)) / em;
      for (const [ax, ay, bx, by] of part) edges.push([ax + dx, ay + dy, bx + dx, by + dy]);
      at += words ? 8 : 6;
      more = (flags & 32) !== 0;
    }
    if (contours <= 0) return { advance, edges };
    const ends = Array.from({ length: contours }, (_, i) => b.getUint16(at + 2 * i));
    at += 2 * contours;
    at += 2 + b.getUint16(at);
    const count = (ends[contours - 1] as number) + 1;
    const flags: number[] = [];
    while (flags.length < count) {
      const flag = b.getUint8(at++);
      flags.push(flag);
      if (flag & 8) for (let n = b.getUint8(at++); n > 0; n--) flags.push(flag);
    }
    const axis = (short: number, same: number): number[] => {
      let v = 0;
      return flags.map((flag) => {
        if (flag & short) v += b.getUint8(at++) * (flag & same ? 1 : -1);
        else if (!(flag & same)) {
          v += b.getInt16(at);
          at += 2;
        }
        return v / em;
      });
    };
    const xs = axis(2, 16);
    const ys = axis(4, 32);
    let start = 0;
    for (const end of ends) {
      const pts = Array.from({ length: end - start + 1 }, (_, i) => ({
        x: xs[start + i] as number,
        y: ys[start + i] as number,
        on: ((flags[start + i] as number) & 1) === 1,
      }));
      start = end + 1;
      // Between two points off the curve lies one on it.
      const full = pts.flatMap((p, i) => {
        const q = pts[(i + 1) % pts.length] as typeof p;
        return p.on || q.on ? [p] : [p, { x: (p.x + q.x) / 2, y: (p.y + q.y) / 2, on: true }];
      });
      const first = Math.max(
        0,
        full.findIndex((p) => p.on),
      );
      const ring = [...full.slice(first), ...full.slice(0, first), full[first] as (typeof full)[0]];
      for (let i = 0; i < ring.length - 1; i++) {
        const [p, q] = [ring[i], ring[i + 1]] as [(typeof full)[0], (typeof full)[0]];
        if (q.on) {
          edges.push([p.x, p.y, q.x, q.y]);
          continue;
        }
        const r = ring[++i + 1] as (typeof full)[0];
        let [ax, ay] = [p.x, p.y];
        for (let k = 1; k <= 6; k++) {
          const t = k / 6;
          const bx = (1 - t) ** 2 * p.x + 2 * t * (1 - t) * q.x + t * t * r.x;
          const by = (1 - t) ** 2 * p.y + 2 * t * (1 - t) * q.y + t * t * r.y;
          edges.push([ax, ay, bx, by]);
          [ax, ay] = [bx, by];
        }
      }
    }
    return { advance, edges };
  };
  return (code) => read(glyphOf(code));
}

const glyphFor = openFont(
  join(ROOT, "addons", "Lustre", "Fonts", "SourceSans3", "SourceSans3-Regular.ttf"),
);

/** Words with the game's one-pixel shadow; y is the baseline. font = openFont(file). Returns where they end. */
export function write(
  s: Sheet,
  words: string,
  x: number,
  y: number,
  size: number,
  color = WHITE,
  font = glyphFor,
): number {
  const SS = 4;
  const mark = (outline: Outline, left: number, base: number, ink: Rgb, strength: number) => {
    const { edges } = outline;
    if (edges.length === 0) return;
    const right = left + outline.advance * size + 2;
    for (let py = Math.floor(base - size); py < base + size * 0.4; py++)
      for (let px = Math.floor(left) - 1; px < right; px++) {
        let n = 0;
        for (let j = 0; j < SS; j++)
          for (let i = 0; i < SS; i++) {
            const gx = (px + (i + 0.5) / SS - left) / size;
            const gy = (base - py - (j + 0.5) / SS) / size;
            let winding = 0;
            for (const [ax, ay, bx, by] of edges)
              if (ay > gy !== by > gy && gx < ((bx - ax) * (gy - ay)) / (by - ay) + ax)
                winding += by > ay ? 1 : -1;
            if (winding !== 0) n++;
          }
        s.blend(px, py, ink, (strength * n) / SS ** 2);
      }
  };
  let at = x;
  for (const ch of words) {
    const outline = font(ch.codePointAt(0) ?? 32);
    mark(outline, at + 1, y + 1, [0, 0, 0], 0.9);
    mark(outline, at, y, color, 1);
    at += outline.advance * size;
  }
  return at;
}

// ---------------------------------------------------------------------------------------------------------------

export const icon = (name: string, size: number, color = false): Picture => {
  const p = ICON_PICTURES.find((x) => x.name === `infobar/${name}${color ? "-color" : ""}-${size}`);
  if (!p) throw new Error(`no icon ${name}`);
  return p;
};

function icons(): void {
  const [cols, cw, ch] = [6, 262, 98];
  const s = new Sheet(cols * cw, Math.ceil(GLYPHS.length / cols) * ch + 6);
  GLYPHS.forEach((glyph, i) => {
    const left = (i % cols) * cw + 8;
    const top = Math.floor(i / cols) * ch + 6;
    [false, true].forEach((color, k) => {
      if (color && !ICON_PICTURES.some((p) => p.name === `infobar/${glyph.name}-color-64`)) return;
      const x = left + k * 122;
      lay(s, icon(glyph.name, 64, color), x, top, 64, 64);
      lay(s, icon(glyph.name, 32, color), x + 72, top + 4, 20, 20);
      lay(s, icon(glyph.name, 32, color), x + 72, top + 34, 14, 14);
    });
    write(s, glyph.name, left, top + 82, 13, [170, 180, 200]);
  });
  s.save("info-bar-icons.png");
}

if (import.meta.main) {
  const asked = process.argv[2];
  if (asked !== "looks") icons();
  if (asked !== "icons") (await import("./info-bar-look-sheet.ts")).looks();
}
