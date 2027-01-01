#!/usr/bin/env bun
/**
 * The mockup of the flight window and the postcard (docs/plan/flights.md), to judge before anything is built:
 *
 *   bun scripts/flight-sheet.ts [journey|postcard|film]     all three without a word
 *
 *   dist/sheets/flight-journey.png    the window at five moments of one flight over three grounds, at real and at
 *                                     double size; the three joins, no known time, the light of the hour, the other
 *                                     creature, and the large and the small window
 *   dist/sheets/flight-postcard.png   the card on landing in four looks and the short one, growing out of the window
 *   dist/sheets/flight-journey.mp4    the whole flight and the landing, sped up about 20 times, then 20 seconds at
 *                                     their true speed. The creature flaps at its real speed in both
 *
 * One interface unit is one pixel at real size. The art is from tools/flight-art/originals, cut here to the sizes the
 * game would get (1024 x 512 and 128 x 128) and read as the game reads it, 2 by 2 texels for each pixel. Needs
 * ImageMagick, and ffmpeg for the film. Nothing here is shipped. The words are in one of Lustre's fonts, not in the
 * player's, and the grounds only stand in for the world.
 */
import { mkdirSync } from "node:fs";
import { join, resolve } from "node:path";
import { encodePng } from "./png.ts";
import { clamp01, mix, smoothstep } from "./texture-kit.ts";

const ROOT = resolve(import.meta.dir, "..");
const ART = join(ROOT, "tools", "flight-art", "originals");
const SKIES = join(ROOT, "tools", "day-arc-art", "originals");
const BANNERS = join(ROOT, "addons", "Lustre", "Textures", "banners");
const FONTS = join(ROOT, "addons", "Lustre", "Fonts");
const OUT = join(ROOT, "dist", "sheets");

type Rgb = readonly [number, number, number];
type Box = { x: number; y: number; w: number; h: number };
type Image = { w: number; h: number; px: Uint8Array };

const WHITE: Rgb = [255, 255, 255];
const CREAM: Rgb = [255, 245, 222];
const INK: Rgb = [58, 38, 24];
const AMBER: Rgb = [255, 184, 62];
const ACCENT: Rgb = [242, 190, 98];
const PAGE: Rgb = [24, 26, 32];

// ---------------------------------------------------------------------------------------------------------------
// Pictures and words
// ---------------------------------------------------------------------------------------------------------------

function magick(args: string[], input?: Uint8Array): Uint8Array {
  const run = Bun.spawnSync(["magick", ...args], { stdin: input, stdout: "pipe", stderr: "pipe" });
  if (run.exitCode !== 0) throw new Error(`magick ${args.join(" ")}: ${run.stderr}`);
  return run.stdout;
}

const loaded = new Map<string, Image>();
function picture(file: string, w: number, h: number, args: string[] = []): Image {
  const key = [file, w, h, ...args].join(" ");
  let image = loaded.get(key);
  if (!image) {
    const px = magick([file, ...args, "-resize", `${w}x${h}!`, "-depth", "8", "rgba:-"]);
    if (px.length !== w * h * 4) throw new Error(`${file} is not ${w} x ${h}`);
    image = { w, h, px };
    loaded.set(key, image);
  }
  return image;
}

/** The file of a place as the pack would hold it. from: the first row of the 1530 that is kept. */
const place = (name: string, from: number) =>
  picture(join(ART, `${name}.webp`), 1024, 512, ["-crop", `2720x1360+0+${from}`, "+repage"]);

const banner = (name: string, w: number, h: number) => picture(join(BANNERS, `${name}.png`), w, h);

/** Words as a shape: how strong the ink and the dark behind it are. Kept, because a film asks often. */
type Words = { w: number; h: number; ink: Uint8Array; dark: Float32Array; pad: number };
const words = new Map<string, Words>();
function wordsFor(text: string, size: number, font: string, outline: number): Words {
  const key = [text, size, font, outline].join("|");
  const known = words.get(key);
  if (known) return known;
  const pad = Math.ceil(outline * 2) + 2;
  const raw = magick([
    ...["-background", "black", "-fill", "white", "-font", join(FONTS, font)],
    ...["-pointsize", String(size), `label:${text.replace(/%/g, "%%")}`],
    ...["-bordercolor", "black", "-border", String(pad), "-colorspace", "gray", "-depth", "8"],
    "pgm:-",
  ]);
  const head = new TextDecoder().decode(raw.subarray(0, 40)).match(/^P5\s+(\d+)\s+(\d+)\s+255\s/);
  if (!head) throw new Error(`no words for ${text}`);
  const [w, h] = [Number(head[1]), Number(head[2])];
  const ink = raw.slice(head[0].length);
  const dark = new Float32Array(w * h);
  const far = Math.ceil(outline + 0.5);
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) {
      let most = 0;
      for (let j = -far; j <= far; j++)
        for (let i = -far; i <= far; i++) {
          // The shadow lies one unit to the right and below, so the dark reaches further there.
          const d = Math.min(Math.hypot(i, j), Math.hypot(i + outline * 0.8, j + outline * 0.8));
          const at = (y + j) * w + x + i;
          if (x + i < 0 || x + i >= w || at < 0 || at >= ink.length) continue;
          most = Math.max(most, clamp01(outline + 0.5 - d) * (ink[at] ?? 0));
        }
      dark[y * w + x] = most / 255;
    }
  const made = { w, h, ink, dark, pad };
  words.set(key, made);
  return made;
}

// ---------------------------------------------------------------------------------------------------------------
// The canvas
// ---------------------------------------------------------------------------------------------------------------

type Lay = {
  /** The part of the file that shows, 0 to 1: left, top, right, bottom. */
  cut?: readonly [number, number, number, number];
  alpha?: number;
  tint?: Rgb;
  clip?: Box;
  add?: boolean;
  /** Strength at a spot of the picture as laid, 0 to 1 each way. */
  mask?: (u: number, v: number) => number;
  /** Radians, counter-clockwise. */
  turn?: number;
};

class Canvas {
  readonly px: Float32Array;
  constructor(
    readonly w: number,
    readonly h: number,
    ground: Rgb = PAGE,
  ) {
    this.px = new Float32Array(w * h * 3);
    for (let i = 0; i < this.px.length; i++) this.px[i] = ground[i % 3] ?? 0;
  }
  dot(x: number, y: number, c: ArrayLike<number>, a: number, add = false): void {
    if (x < 0 || y < 0 || x >= this.w || y >= this.h || a <= 0) return;
    const i = (y * this.w + x) * 3;
    for (let k = 0; k < 3; k++) {
      const was = this.px[i + k] ?? 0;
      this.px[i + k] = add ? Math.min(255, was + (c[k] ?? 0) * a) : was + ((c[k] ?? 0) - was) * a;
    }
  }
  /** A picture in a box, in pixels that need not be whole. */
  lay(p: Image, b: Box, o: Lay = {}): void {
    const { cut = [0, 0, 1, 1], alpha = 1, tint = WHITE, clip, add = false, mask, turn = 0 } = o;
    if (alpha <= 0) return;
    const [c, s] = [Math.cos(turn), Math.sin(turn)];
    const [mx, my] = [b.x + b.w / 2, b.y + b.h / 2];
    const rx = (Math.abs(b.w * c) + Math.abs(b.h * s)) / 2;
    const ry = (Math.abs(b.w * s) + Math.abs(b.h * c)) / 2;
    const x0 = Math.max(0, Math.floor(Math.max(mx - rx, clip ? clip.x : 0)));
    const y0 = Math.max(0, Math.floor(Math.max(my - ry, clip ? clip.y : 0)));
    const x1 = Math.min(this.w, Math.ceil(Math.min(mx + rx, clip ? clip.x + clip.w : this.w)));
    const y1 = Math.min(this.h, Math.ceil(Math.min(my + ry, clip ? clip.y + clip.h : this.h)));
    const color = [0, 0, 0];
    for (let y = y0; y < y1; y++)
      for (let x = x0; x < x1; x++) {
        const [dx, dy] = [x + 0.5 - mx, y + 0.5 - my];
        const [ex, ey] = [dx * c - dy * s, dx * s + dy * c];
        const cover = clamp01(b.w / 2 - Math.abs(ex) + 0.5) * clamp01(b.h / 2 - Math.abs(ey) + 0.5);
        if (cover <= 0) continue;
        const [u, v] = [clamp01(ex / b.w + 0.5), clamp01(ey / b.h + 0.5)];
        let a = alpha * cover * (mask ? mask(u, v) : 1);
        if (a <= 0) continue;
        const tx = mix(cut[0], cut[2], u) * p.w - 0.5;
        const ty = mix(cut[1], cut[3], v) * p.h - 0.5;
        const [ix, iy] = [Math.floor(tx), Math.floor(ty)];
        let [r, g, bl, al] = [0, 0, 0, 0];
        for (let j = 0; j < 2; j++)
          for (let i = 0; i < 2; i++) {
            const share = Math.abs(1 - i - (tx - ix)) * Math.abs(1 - j - (ty - iy));
            const col = Math.max(0, Math.min(p.w - 1, ix + i));
            const at = (Math.max(0, Math.min(p.h - 1, iy + j)) * p.w + col) * 4;
            const q = share * (p.px[at + 3] ?? 0);
            r += q * (p.px[at] ?? 0);
            g += q * (p.px[at + 1] ?? 0);
            bl += q * (p.px[at + 2] ?? 0);
            al += q;
          }
        if (al <= 0) continue;
        color[0] = (r / al) * (tint[0] / 255);
        color[1] = (g / al) * (tint[1] / 255);
        color[2] = (bl / al) * (tint[2] / 255);
        a *= al / 255;
        this.dot(x, y, color, a, add);
      }
  }
  /** One color, its strength from a function of the spot in pixels. */
  paint(b: Box, color: Rgb, strength: number | ((x: number, y: number) => number)): void {
    for (let y = Math.max(0, Math.floor(b.y)); y < Math.min(this.h, b.y + b.h); y++)
      for (let x = Math.max(0, Math.floor(b.x)); x < Math.min(this.w, b.x + b.w); x++) {
        const over = (at: number, from: number, size: number) =>
          clamp01(at + 1 - from) * clamp01(from + size - at);
        const cover = over(x, b.x, b.w) * over(y, b.y, b.h);
        const a = typeof strength === "number" ? strength : strength(x + 0.5, y + 0.5);
        this.dot(x, y, color, a * cover);
      }
  }
  disc(x: number, y: number, r: number, color: Rgb, alpha: number): void {
    this.paint(
      { x: x - r - 1, y: y - r - 1, w: 2 * r + 2, h: 2 * r + 2 },
      color,
      (px, py) => alpha * clamp01(r + 0.5 - Math.hypot(px - x, py - y)),
    );
  }
  /** Words whose line of this size begins at y. at: 0 left, 0.5 middle, 1 right. */
  write(
    text: string,
    x: number,
    y: number,
    size: number,
    o: {
      at?: number;
      color?: Rgb;
      alpha?: number;
      outline?: number;
      font?: string;
      most?: number;
    } = {},
  ): void {
    const { at = 0, color = CREAM, alpha = 1, outline = 1, font = BOLD } = o;
    if (alpha <= 0 || !text) return;
    let shape = wordsFor(text, size, font, outline);
    const wide = shape.w - 2 * shape.pad;
    if (o.most && wide > o.most) {
      shape = wordsFor(text, Math.floor((size * o.most) / wide), font, outline);
    }
    const left = Math.round(x - shape.pad - at * (shape.w - 2 * shape.pad));
    const top = Math.round(y + size / 2 - shape.h / 2);
    for (let j = 0; j < shape.h; j++)
      for (let i = 0; i < shape.w; i++) {
        const k = j * shape.w + i;
        if (outline > 0)
          this.dot(left + i, top + j, [0, 0, 0], alpha * 0.92 * (shape.dark[k] ?? 0));
        this.dot(left + i, top + j, color, (alpha * (shape.ink[k] ?? 0)) / 255);
      }
  }
  bytes(): Uint8Array {
    const out = new Uint8Array(this.w * this.h * 4);
    for (let i = 0, j = 0; i < this.px.length; i += 3, j += 4) {
      for (let k = 0; k < 3; k++) out[j + k] = Math.round(this.px[i + k] ?? 0);
      out[j + 3] = 255;
    }
    return out;
  }
  save(name: string): void {
    mkdirSync(OUT, { recursive: true });
    const file = join(OUT, name);
    Bun.write(file, encodePng(this.w, this.h, this.bytes()));
    console.log(`sheet: ${file} (${this.w} x ${this.h})`);
  }
}

const BOLD = "Overpass/Overpass-Bold.ttf";
const PLAIN = "Overpass/Overpass-Regular.ttf";

// ---------------------------------------------------------------------------------------------------------------
// Art that is drawn here: clouds, the soft seam, mist, paper, a thinner ring
// ---------------------------------------------------------------------------------------------------------------

const hash = (x: number, y: number): number => {
  const n = Math.sin(x * 127.1 + y * 311.7) * 43758.5453;
  return n - Math.floor(n);
};
function noise(x: number, y: number): number {
  const [ix, iy] = [Math.floor(x), Math.floor(y)];
  const [fx, fy] = [smoothstep(0, 1, x - ix), smoothstep(0, 1, y - iy)];
  return mix(
    mix(hash(ix, iy), hash(ix + 1, iy), fx),
    mix(hash(ix, iy + 1), hash(ix + 1, iy + 1), fx),
    fy,
  );
}
/** Clouds of five sizes, 0 to 1. */
function billow(x: number, y: number): number {
  let [sum, all, size] = [0, 0, 1];
  for (let i = 0; i < 5; i++) {
    sum += size * noise(x + 17 * i, y - 9 * i);
    all += size;
    size /= 2;
    x *= 2;
    y *= 2;
  }
  return sum / all;
}

function draw(w: number, h: number, f: (u: number, v: number) => readonly number[]): Image {
  const px = new Uint8Array(w * h * 4);
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) {
      const c = f((x + 0.5) / w, (y + 0.5) / h);
      for (let k = 0; k < 4; k++) px[(y * w + x) * 4 + k] = Math.max(0, Math.min(255, c[k] ?? 255));
    }
  return { w, h, px };
}

/** Long thin clouds that end softly on all sides. */
const CLOUD = draw(512, 128, (u, v) => {
  const body = billow(u * 7 + 3, v * 4);
  const edge = 1 - Math.min(1, Math.hypot((u - 0.5) / 0.5, (v - 0.5) / 0.5)) ** 1.6;
  return [255, 255, 255, 255 * smoothstep(0.3, 0.85, body * edge + edge * 0.25)];
});

/** The left edge of a picture: torn like a cloud instead of a straight fade. */
const SEAM = draw(128, 256, (u, v) => {
  const rough = (billow(u * 3, v * 7 + 20) - 0.5) * 2.2;
  return [255, 255, 255, 255 * smoothstep(0.12, 0.88, u + rough * 2 * u * (1 - u))];
});

/** A bank of pale mist that lies over a join. Uneven, and gone at its left and right end. */
const MIST = draw(256, 128, (u, v) => {
  const side = 1 - Math.abs(2 * u - 1);
  const rough = (billow(u * 3 + 40, v * 4) - 0.5) * 0.7;
  return [255, 255, 255, 255 * smoothstep(0, 0.75, side + rough * side * 1.6)];
});

/** The parchment of the scroll banner without its burnt ends, as a card of w x h with a slightly worn edge. */
function card(w: number, h: number): Image {
  const key = `card ${w} ${h}`;
  let made = loaded.get(key);
  if (made) return made;
  const crop = ["-crop", "430x176+41+38", "+repage"];
  const sheet = picture(join(BANNERS, "paper.png"), w * 2, h * 2, crop);
  made = draw(w * 2, h * 2, (u, v) => {
    const [x, y] = [u * w, v * h];
    const at = (Math.floor(v * h * 2) * sheet.w + Math.floor(u * w * 2)) * 4;
    const far = Math.min(x, w - x, y, h - y) - 2.6 * billow(x / 5, y / 5);
    const worn = 1 - 0.34 * Math.exp(-Math.max(0, far) / 3.5);
    const light = (k: number, less: number) =>
      Math.min(255, (sheet.px[at + k] ?? 0) * 1.06 + 8) * worn ** less;
    return [light(0, 1), light(1, 1.25), light(2, 1.7), 255 * smoothstep(-0.4, 0.8, far)];
  });
  loaded.set(key, made);
  return made;
}

/** The ring of the rune banner made thinner, so that the picture in it has more room. Stands in for a file of its own. */
const THIN = { inner: 110 / 286, was: 101 / 286 };
function thinRing(): Image {
  let made = loaded.get("thin ring");
  if (made) return made;
  const ring = banner("circle", 512, 512);
  made = draw(512, 512, (u, v) => {
    const [x, y] = [u - 0.5, v - 0.5];
    const r = Math.hypot(x, y);
    const part = (r - THIN.inner) / (0.5 - THIN.inner);
    const from = part < 0 ? r + THIN.was - THIN.inner : mix(THIN.was, 0.5, part);
    const scale = r > 0 ? from / r : 0;
    return [255, 255, 255, 255 * (r > 0.5 ? 0 : alphaAt(ring, x * scale + 0.5, y * scale + 0.5))];
  });
  loaded.set("thin ring", made);
  return made;
}

function alphaAt(p: Image, u: number, v: number): number {
  const [x, y] = [clamp01(u) * p.w - 0.5, clamp01(v) * p.h - 0.5];
  const [ix, iy] = [Math.floor(x), Math.floor(y)];
  let sum = 0;
  for (let j = 0; j < 2; j++)
    for (let i = 0; i < 2; i++) {
      const col = Math.max(0, Math.min(p.w - 1, ix + i));
      const row = Math.max(0, Math.min(p.h - 1, iy + j));
      const share = Math.abs(1 - i - (x - ix)) * Math.abs(1 - j - (y - iy));
      sum += share * (p.px[(row * p.w + col) * 4 + 3] ?? 0);
    }
  return sum / 255;
}

// ---------------------------------------------------------------------------------------------------------------
// The flight: four points whose landscapes differ. Times are DaylightUI's, the zones on the way are a guess.
// ---------------------------------------------------------------------------------------------------------------

type Stop = { name: string; image: () => Image; s: number };
const TOTAL = 416;
const ROUTE: Stop[] = [
  { name: "Everlook", image: () => place("everlook", 110), s: 0 },
  { name: "Talrendis Point", image: () => place("talrendis", 150), s: 176 / TOTAL },
  { name: "Ratchet", image: () => place("ratchet", 110), s: 311 / TOTAL },
  { name: "Theramore", image: () => place("theramore", 120), s: 1 },
];
const LAST = ROUTE.length - 1;
const GOAL = ROUTE[LAST] as Stop;
const ZONES: readonly (readonly [number, string])[] = [
  [0, "Winterspring"],
  [0.24, "Azshara"],
  [0.56, "The Barrens"],
  [0.86, "Dustwallow Marsh"],
];

/** How much the strip rests at a point and hurries between two: 0 not at all, 1 stands still there. */
const REST = 0.95;
/** Where the middle of the window is on the band: 0 is the first picture, 1 the second. */
function along(p: number): number {
  for (let i = 0; i < LAST; i++) {
    const [a, b] = [ROUTE[i]?.s ?? 0, ROUTE[i + 1]?.s ?? 1];
    if (p <= b) {
      const u = (p - a) / (b - a);
      return i + u - (REST * Math.sin(2 * Math.PI * u)) / (2 * Math.PI);
    }
  }
  return LAST;
}
const clock = (seconds: number): string =>
  `${Math.floor(seconds / 60)}:${String(Math.floor(seconds % 60)).padStart(2, "0")}`;

/** For how many seconds on each side of it a point has the small line: most, or a fifth of a shorter leg. */
function near(i: number, most: number): number {
  const at = (n: number) => (ROUTE[n]?.s ?? 0) * TOTAL;
  const legs = [i > 0 ? at(i) - at(i - 1) : 1e9, i < LAST ? at(i + 1) - at(i) : 1e9];
  return Math.min(most, Math.min(...legs) / 5);
}
/** The small line: the point left, then each point while the creature is close to it, else the zone. */
function saying(p: number): string {
  const seconds = p * TOTAL;
  if (seconds < near(0, 15)) return `Leaving ${ROUTE[0]?.name}`;
  const stop = ROUTE.find(
    (s, i) => i > 0 && i < LAST && Math.abs(s.s * TOTAL - seconds) <= near(i, 8),
  );
  return `Now passing over ${stop?.name ?? ZONES.findLast(([from]) => p >= from)?.[1]}`;
}
/** 1 on the long way between two points, when the window steps back; 0 near a point and before the landing. */
function calmAt(p: number): number {
  const far = Math.min(...ROUTE.map((s) => Math.abs(s.s - p) * TOTAL));
  return smoothstep(10, 12, far) * smoothstep(15, 17, (1 - p) * TOTAL);
}

/** The creatures: where the square of the first cell lies in the original at half its size, and from row to row. */
const FLYERS = {
  gryphon: { x: -17, y: 23, row: 344, glide: 1 },
  windrider: { x: -22, y: 7, row: 378, glide: 7 },
};
type Flyer = keyof typeof FLYERS;
const CELL = 380;
/** The body's middle in the cell. The cell is as high as the wings reach, so the body is not in its middle. */
const BODY = { x: 0.48, y: 0.6 };
/** One beat in a second: the cells in the order that makes a wing go down and come up again. */
const BEAT = [0, 1, 7, 3, 2, 5, 3, 7, 6];
/** Two beats, then a glide of a length that changes, in seconds. */
const GLIDES = [5, 6.6, 4.2, 5.8];
function flyer(kind: Flyer, cell: number): Image {
  const { x, y, row } = FLYERS[kind];
  const [col, line] = [cell % 4, Math.floor(cell / 4)];
  // Only the cell's own ground is taken: the wings of the row above and below come close.
  const left = Math.max(0, x + col * 340);
  const right = Math.min(1360, x + col * 340 + CELL);
  const [inLeft, inRight] = [Math.max(left, col * 340 + 6), Math.min(right, col * 340 + 334)];
  const top = Math.max(y + line * row, line === 0 ? 0 : 400);
  const end = Math.min(y + line * row + CELL, line === 0 ? 400 : 765);
  const [w, h] = [inRight - inLeft, end - top];
  return picture(join(ART, `${kind}.webp`), 128, 128, [
    ...["-crop", `${w * 2}x${h * 2}+${inLeft * 2}+${top * 2}`, "+repage"],
    ...[
      "-background",
      "none",
      "-splice",
      `${(inLeft - x - col * 340) * 2}x${(top - y - line * row) * 2}`,
    ],
    ...["-extent", `${CELL * 2}x${CELL * 2}`],
  ]);
}
/** The cell at a moment (undefined: the glide), and how far the stroke of the wings has lifted the body, 0 to 1. */
function beatAt(seconds: number): { cell?: number; lift: number } {
  const all = GLIDES.reduce((sum, glide) => sum + glide + 2, 0);
  let t = seconds % all;
  for (const glide of GLIDES) {
    if (t < 2) {
      const part = t % 1;
      return { cell: BEAT[Math.floor(part * BEAT.length)], lift: Math.sin(Math.PI * part) ** 2 };
    }
    if (t < 2 + glide) break;
    t -= 2 + glide;
  }
  return { lift: 0 };
}

// ---------------------------------------------------------------------------------------------------------------
// The window
// ---------------------------------------------------------------------------------------------------------------

type View = {
  /** How far the flight is, 0 to 1. */
  p: number;
  /** Seconds, for what moves by itself. */
  t: number;
  cell?: number;
  flyer?: Flyer;
  /** The light of the hour. */
  tint?: Rgb;
  /** Without a known time the clock counts up, on a thin line without points. */
  unknown?: boolean;
  /** How strong words and line are. */
  words?: number;
  /** The gryphon's way out on the right, 0 to 1. */
  out?: number;
};
/** All places are from the upper left corner. */
type Size = {
  w: number;
  h: number;
  /** A picture's width, and from the middle of one to the next. Its height in full is half its width. */
  pw: number;
  step: number;
  line: { from: number; to: number; y: number; thick: number; dots: [number, number, number] };
  /** The creature's square, and how far its body is above the line. */
  bird: { size: number; up: number };
  pad: number;
  label?: { y: number; size: number };
  name: { y: number; size: number; most: number };
  time: { y: number; size: number };
  foot?: { y: number; size: number; most: number };
};
const STANDARD: Size = {
  ...{ w: 340, h: 124, pw: 490, step: 410, pad: 13 },
  line: { from: 32, to: 308, y: 101, thick: 3, dots: [7, 6, 10] },
  bird: { size: 50, up: 15 },
  label: { y: 8, size: 11 },
  name: { y: 20, size: 18, most: 220 },
  time: { y: 9, size: 17 },
  foot: { y: 107, size: 11, most: 300 },
};
const LARGE: Size = {
  ...{ w: 420, h: 160, pw: 600, step: 500, pad: 16 },
  line: { from: 38, to: 382, y: 133, thick: 3, dots: [7, 6, 10] },
  bird: { size: 62, up: 19 },
  label: { y: 9, size: 11 },
  name: { y: 22, size: 22, most: 280 },
  time: { y: 11, size: 20 },
  foot: { y: 141, size: 12, most: 340 },
};
const SMALL: Size = {
  ...{ w: 300, h: 64, pw: 430, step: 350, pad: 12 },
  line: { from: 18, to: 282, y: 53, thick: 2, dots: [5, 4, 7] },
  bird: { size: 26, up: 8 },
  name: { y: 8, size: 15, most: 200 },
  time: { y: 8, size: 15 },
};

/** The darker of the hour's light and the calm, not both on top of each other: a calm night stays readable. */
function lightOf(v: View): Rgb {
  const calm = 255 * (v.unknown ? 1 : mix(1, 0.75, calmAt(v.p)));
  const [r, g, b] = v.tint ?? WHITE;
  return [Math.min(r, calm), Math.min(g, calm), Math.min(b, calm)];
}

/** The dark color of a picture: the mean of its darkest third, made as dark as a shade has to be. */
const darks = new Map<Image, Rgb>();
function darkOf(p: Image): Rgb {
  let made = darks.get(p);
  if (!made) {
    const found: [number, Rgb][] = [];
    for (let i = 0; i < p.px.length; i += 4 * 97) {
      const c: Rgb = [p.px[i] ?? 0, p.px[i + 1] ?? 0, p.px[i + 2] ?? 0];
      found.push([0.3 * c[0] + 0.55 * c[1] + 0.15 * c[2], c]);
    }
    found.sort((a, b) => a[0] - b[0]);
    const third = found.slice(0, Math.floor(found.length / 3));
    const mean = (k: 0 | 1 | 2) => third.reduce((sum, [, c]) => sum + c[k], 0) / third.length;
    const color: Rgb = [mean(0), mean(1), mean(2)];
    const scale = 20 / (0.3 * color[0] + 0.55 * color[1] + 0.15 * color[2]);
    made = [color[0] * scale, color[1] * scale, color[2] * scale];
    darks.set(p, made);
  }
  return made;
}

function strip(c: Canvas, left: number, top: number, k: number, z: Size, v: View): void {
  const clip = { x: left, y: top, w: z.w * k, h: z.h * k };
  const middle = v.unknown ? Math.round(along(v.p)) : along(v.p);
  const tint = lightOf(v);
  const rows = z.h / (z.pw / 2) / 2;
  const seam = (z.pw - z.step) / z.pw;
  ROUTE.forEach((stop, i) => {
    const x = z.w / 2 + (i - middle) * z.step - z.pw / 2;
    if (x > z.w || x + z.pw < 0) return;
    c.lay(
      stop.image(),
      { x: left + x * k, y: top, w: z.pw * k, h: z.h * k },
      {
        cut: [0, 0.5 - rows, 1, 0.5 + rows],
        clip,
        tint,
        mask: i === 0 ? undefined : (a, b) => (a >= seam ? 1 : alphaAt(SEAM, a / seam, b)),
      },
    );
  });
  // Mist lies over each join and moves with it.
  const wide = 1.6 * (z.pw - z.step);
  for (let i = 0; i < LAST; i++) {
    const x = z.w / 2 + (i + 0.5 - middle) * z.step - wide / 2;
    const mist = { x: left + x * k, y: top, w: wide * k, h: z.h * k };
    const pale: Rgb = [(tint[0] * 226) / 255, (tint[1] * 226) / 255, (tint[2] * 222) / 255];
    c.lay(MIST, mist, { clip, alpha: 0.55, tint: pale, cut: i % 2 ? [1, 0, 0, 1] : [0, 0, 1, 1] });
  }
  // Three thin clouds at different speeds.
  for (let i = 0; i < 3; i++) {
    const size = [300, 220, 260][i] ?? 0;
    const way = z.w + size;
    const x = ((i * 0.37 * way + v.t * (5 + 3 * i) + middle * 200) % way) - size;
    const cloud = {
      x: left + (z.w - size - x) * k,
      y: top + ([0.34, 0.5, 0.42][i] ?? 0) * z.h * k,
      w: size * k,
      h: size * 0.2 * k,
    };
    c.lay(CLOUD, cloud, { clip, alpha: 0.3, tint });
  }
}

/** A soft shadow outside a box. */
function edge(c: Canvas, b: Box, k: number, strength = 1): void {
  const far = 10 * k;
  c.paint({ x: b.x - far, y: b.y - far, w: b.w + 2 * far, h: b.h + 2 * far }, [0, 0, 0], (x, y) => {
    const d = Math.hypot(Math.max(b.x - x, 0, x - b.x - b.w), Math.max(b.y - y, 0, y - b.y - b.h));
    return d <= 0 ? 0 : strength * 0.5 * (1 - clamp01(d / far)) ** 2;
  });
}
function ring(c: Canvas, b: Box, inset: number, t: number, ink: Rgb, a: number): void {
  const [x, y, w, h] = [b.x + inset, b.y + inset, b.w - 2 * inset, b.h - 2 * inset];
  c.paint({ x, y, w, h: t }, ink, a);
  c.paint({ x, y: y + h - t, w, h: t }, ink, a);
  c.paint({ x, y: y + t, w: t, h: h - 2 * t }, ink, a);
  c.paint({ x: x + w - t, y: y + t, w: t, h: h - 2 * t }, ink, a);
}
function rim(c: Canvas, b: Box, k: number, strength = 1, color = ACCENT): void {
  ring(c, b, 2 * k, k, [0, 0, 0], 0.7 * strength);
  ring(c, b, 0, 2 * k, color, strength);
}

/** The creature with a soft dark shadow round it and a faint dark patch behind. In the game both are in its file. */
function creature(c: Canvas, v: View, x: number, y: number, size: number, clip: Box, k: number) {
  const kind = v.flyer ?? "gryphon";
  const beat = v.cell === undefined ? beatAt(v.t) : { cell: v.cell, lift: 0 };
  const image = flyer(kind, beat.cell ?? FLYERS[kind].glide);
  const at = {
    x: x - BODY.x * size * k,
    y: y - BODY.y * size * k - beat.lift * 2 * k,
    w: size * k,
    h: size * k,
  };
  const spot = {
    x: x - size * 0.8 * k,
    y: y - size * 0.8 * k,
    w: size * 1.6 * k,
    h: size * 1.4 * k,
  };
  const [mx, my] = [spot.x + spot.w / 2, spot.y + spot.h / 2];
  const [x0, y0] = [Math.max(spot.x, clip.x), Math.max(spot.y, clip.y)];
  const [x1, y1] = [
    Math.min(spot.x + spot.w, clip.x + clip.w),
    Math.min(spot.y + spot.h, clip.y + clip.h),
  ];
  c.paint({ x: x0, y: y0, w: x1 - x0, h: y1 - y0 }, [0, 0, 0], (px, py) => {
    const d = Math.hypot((px - mx) / (spot.w / 2), (py - my) / (spot.h / 2));
    return 0.25 * (1 - smoothstep(0.35, 1, d));
  });
  for (const far of [1, 2])
    for (let i = 0; i < 8; i++) {
      const turn = ((i + far / 2) / 8) * 2 * Math.PI;
      const box = { ...at, x: at.x + Math.cos(turn) * far * k, y: at.y + Math.sin(turn) * far * k };
      c.lay(image, box, { clip, alpha: 0.13 / far, tint: [0, 0, 0] });
    }
  c.lay(image, at, { clip });
}

/** The line with its dots. A dot lights up when it is reached, and swells once. */
function track(c: Canvas, left: number, top: number, k: number, z: Size, v: View): void {
  const a = v.words ?? 1;
  const { from, to, thick, dots } = z.line;
  const [x0, y, long] = [left + from * k, top + z.line.y * k, to - from];
  if (v.unknown) {
    c.paint({ x: x0, y: y - 0.5 * k, w: long * k, h: k }, [214, 208, 196], 0.6 * a);
    return;
  }
  const bed = { x: x0 - k, y: y - (thick / 2 + 1) * k, w: (long + 2) * k, h: (thick + 2) * k };
  c.paint(bed, [0, 0, 0], 0.72 * a);
  c.paint({ x: x0, y: y - (thick / 2) * k, w: long * k, h: thick * k }, [150, 146, 138], 0.75 * a);
  c.paint({ x: x0, y: y - (thick / 2) * k, w: long * v.p * k, h: thick * k }, ACCENT, a);
  ROUTE.forEach((stop, i) => {
    const between = i > 0 && i < LAST;
    const off = (Math.abs(stop.s - v.p) * TOTAL) / near(i, 8);
    const swell = between ? 1 + 0.5 * (1 - smoothstep(0, 1, off)) : 1;
    const r = ((i === 0 ? dots[0] : between ? dots[1] : dots[2]) / 2) * swell * k;
    const x = x0 + long * stop.s * k;
    const lit = v.p >= stop.s - 0.001;
    c.disc(x, y, r + 1.2 * k, [0, 0, 0], 0.85 * a);
    c.disc(x, y, r, lit ? ACCENT : [196, 190, 178], a);
    if (i === LAST) c.disc(x, y, r * 0.5, lit ? CREAM : [70, 66, 60], a);
  });
}

/**
 * The dark behind the words, in the dark color of the picture itself: a wide soft pool behind the heading and one behind
 * the time, and the foot of the window. The small window has a light shade over all, and its two pools are stronger.
 */
function shade(c: Canvas, b: Box, k: number, a: number, z: Size, middle: number): void {
  const lower = Math.min(LAST - 1, Math.floor(middle));
  const [one, two] = [
    darkOf((ROUTE[lower] as Stop).image()),
    darkOf((ROUTE[lower + 1] as Stop).image()),
  ];
  const part = clamp01(middle - lower);
  const color: Rgb = [
    mix(one[0], two[0], part),
    mix(one[1], two[1], part),
    mix(one[2], two[2], part),
  ];
  const wide = (text: string, size: number) =>
    Math.min(z.name.most, wordsFor(text, size * k, BOLD, k).w / k);
  const pool = (x: number, y: number, left: number, right: number, low: number) => {
    const d = Math.hypot(Math.max(0, left - x, x - right) / 1.7, Math.max(0, y - low));
    return (z.foot ? 0.47 : 0.55) * (1 - smoothstep(0, z.foot ? 46 : 30, d));
  };
  const head = z.pad + wide(GOAL.name, z.name.size) * 0.9;
  const time = z.w - z.pad - wide("0:00", z.time.size) * 0.9;
  const [nameLow, timeLow] = [z.name.y + z.name.size * 0.6, z.time.y + z.time.size * 0.6];
  c.paint(b, color, (px, py) => {
    const [x, y] = [(px - b.x) / k, (py - b.y) / k];
    const up = Math.max(pool(x, y, 0, head, nameLow), pool(x, y, time, z.w, timeLow));
    const low = z.foot ? 0.7 * smoothstep(z.line.y - 22, z.line.y + 8, y) : 0.2;
    return a * (1 - (1 - up) * (1 - low));
  });
}

/** The window in one of its sizes, at any moment. */
function flight(c: Canvas, left: number, top: number, k: number, z: Size, v: View): void {
  const b = { x: left, y: top, w: z.w * k, h: z.h * k };
  const a = v.words ?? 1;
  const calm = v.unknown ? 0 : calmAt(v.p);
  edge(c, b, k);
  strip(c, left, top, k, z, v);
  shade(c, b, k, a, z, v.unknown ? Math.round(along(v.p)) : along(v.p));
  rim(c, b, k, mix(1, 0.5, calm));
  track(c, left, top, k, z, v);
  const x = mix(z.line.from, z.line.to, v.unknown ? 0.5 : v.p) + (v.out ?? 0) ** 2 * 120;
  creature(c, v, left + x * k, top + (z.line.y - z.bird.up) * k, z.bird.size, b, k);
  const { label, name, time, foot } = z;
  const o = { alpha: a, outline: k };
  if (label)
    c.write("FLYING TO", left + z.pad * k, top + label.y * k, label.size * k, {
      ...o,
      color: ACCENT,
    });
  c.write(GOAL.name, left + z.pad * k, top + name.y * k, name.size * k, {
    ...o,
    most: name.most * k,
  });
  const rest = Math.ceil(TOTAL * (1 - v.p) - 1e-6);
  const right = left + (z.w - z.pad) * k;
  if (v.unknown)
    c.write(
      `${clock(TOTAL * v.p)} in the air`,
      right,
      top + (time.y + 1) * k,
      (time.size - 5) * k,
      {
        ...o,
        at: 1,
        color: [206, 200, 186],
      },
    );
  else
    c.write(clock(rest), right, top + time.y * k, time.size * k, {
      ...o,
      at: 1,
      color: rest <= 10 ? AMBER : CREAM,
    });
  if (foot)
    c.write(saying(v.p), left + (z.w / 2) * k, top + foot.y * k, foot.size * k, {
      ...o,
      at: 0.5,
      most: foot.most * k,
    });
}

// ---------------------------------------------------------------------------------------------------------------
// The grounds: they only stand in for the world
// ---------------------------------------------------------------------------------------------------------------

const GROUNDS = {
  bright: () =>
    picture(join(ART, "everlook.webp"), 1100, 320, ["-crop", "1100x320+1000+1205", "+repage"]),
  dark: () => picture(join(SKIES, "night.webp"), 1100, 620),
  busy: () =>
    picture(join(SKIES, "forest.webp"), 1100, 380, [
      "-gravity",
      "south",
      "-crop",
      "36%x22%+0+0",
      "+repage",
    ]),
};
type Ground = keyof typeof GROUNDS;
function ground(c: Canvas, kind: Ground, b: Box): void {
  const p = GROUNDS[kind]();
  const shape = b.h / b.w / (p.h / p.w);
  const [wide, high] = [Math.min(1, 1 / shape) / 2, Math.min(1, shape) / 2];
  c.lay(p, b, { cut: [0.5 - wide, 0.5 - high, 0.5 + wide, 0.5 + high] });
}

const note = (
  c: Canvas,
  text: string,
  x: number,
  y: number,
  size = 15,
  color: Rgb = [196, 200, 210],
) => c.write(text, x, y, size, { outline: 0, color, font: PLAIN });
const title = (c: Canvas, text: string, x: number, y: number) =>
  c.write(text, x, y, 24, { outline: 0, color: CREAM });

// ---------------------------------------------------------------------------------------------------------------
// The sheets
// ---------------------------------------------------------------------------------------------------------------

const DAWN: Rgb = [250, 196, 190];
const DUSK: Rgb = [246, 166, 132];
const NIGHT: Rgb = [115, 133, 189];

/** Five moments: leaving, between two, over a point, near the third, and the last seconds. */
const MOMENTS: (View & { says: string })[] = [
  { p: 5 / TOTAL, t: 0.6, cell: 0, says: "5 s after take-off" },
  { p: 88 / TOTAL, t: 1.2, cell: 1, says: "half way to the first stop, and calm" },
  { p: 176 / TOTAL, t: 1.9, cell: 1, says: "over Talrendis Point" },
  { p: 305 / TOTAL, t: 2.5, cell: 5, says: "6 s before Ratchet" },
  { p: 407 / TOTAL, t: 3.1, cell: 6, says: "9 s before landing" },
];
const KINDS: Ground[] = ["bright", "dark", "busy"];

export function journey(): void {
  const [cw, ch, margin] = [452, 168, 30];
  const wide = 5 * cw + 2 * margin;
  const [bw, bh] = [(wide - 2 * margin - 24) / 3, 300];
  const doubleTop = 130 + 3 * ch + 70;
  const joinTop = doubleTop + 5 * (bh + 8) + 90;
  const restTop = joinTop + bh + 110;
  const largeTop = restTop + 2 * (bh + 44) + 60;
  const smallTop = largeTop + 220 + 70;
  const c = new Canvas(wide, smallTop + 270);
  const lit = (m: View, kind: Ground): View => (kind === "dark" ? { ...m, tint: NIGHT } : m);
  title(
    c,
    "The flight window at real size, 340 x 124: one flight of 6:56 at five moments",
    margin,
    26,
  );
  note(c, "Over snow, at night with the light of the hour, and over forest", margin, 60);
  MOMENTS.forEach((m, i) => {
    note(c, m.says, margin + i * cw + 56, 92);
    KINDS.forEach((kind, g) => {
      const [x, y] = [margin + i * cw, 120 + g * ch];
      ground(c, kind, { x, y, w: cw, h: ch });
      flight(c, x + 56, y + 22, 1, STANDARD, lit(m, kind));
    });
  });
  const pair = (i: number) => margin + i * (bw + 12);
  const inBig = (bw - 680) / 2;
  title(c, "The same at double size", margin, doubleTop - 46);
  MOMENTS.forEach((m, i) => {
    KINDS.forEach((kind, g) => {
      const y = doubleTop + i * (bh + 8);
      ground(c, kind, { x: pair(g), y, w: bw, h: bh });
      flight(c, pair(g) + inBig, y + 26, 2, STANDARD, lit(m, kind));
    });
  });
  title(c, "The three joins at their worst, half way between two points", margin, joinTop - 46);
  const joins: [number, string][] = [
    [88, "Snow into autumn forest"],
    [243.5, "Autumn forest into dry land"],
    [363.5, "Dry land into sea"],
  ];
  joins.forEach(([s, says], i) => {
    ground(c, "busy", { x: pair(i), y: joinTop, w: bw, h: bh });
    flight(c, pair(i) + inBig, joinTop + 26, 2, STANDARD, { p: s / TOTAL, t: 1.2 + i, cell: 1 });
    note(c, says, pair(i) + 4, joinTop + bh + 8, 17);
  });
  title(c, "Other cases", margin, restTop - 46);
  const cases: [string, Ground, View][] = [
    ["Time not known: it counts up", "busy", { p: 0.4, t: 1.9, unknown: true, cell: 1 }],
    ["Another creature", "bright", { p: 0.72, t: 2.5, cell: 0, flyer: "windrider" }],
    ["Long way, at night: calm", "dark", { p: 130 / TOTAL, t: 2.5, cell: 1, tint: NIGHT }],
    ["Dawn", "busy", { p: 1 - 14 / TOTAL, t: 2.5, cell: 1, tint: DAWN }],
    ["Day", "busy", { p: 1 - 14 / TOTAL, t: 2.5, cell: 1 }],
    ["Dusk", "busy", { p: 1 - 14 / TOTAL, t: 2.5, cell: 1, tint: DUSK }],
  ];
  cases.forEach(([says, kind, v], i) => {
    const [x, y] = [pair(i % 3), restTop + Math.floor(i / 3) * (bh + 44)];
    ground(c, kind, { x, y, w: bw, h: bh });
    flight(c, x + inBig, y + 26, 2, STANDARD, v);
    note(c, says, x + 4, y + bh + 8, 17);
  });
  title(c, "The large window, 420 x 160, at real size", margin, largeTop - 46);
  title(c, "The small window, 300 x 64, at real and at double size", margin, smallTop - 46);
  KINDS.forEach((kind, i) => {
    const m = lit(MOMENTS[[0, 2, 4][i] ?? 0] as View, kind);
    ground(c, kind, { x: pair(i), y: largeTop, w: bw, h: 204 });
    flight(c, pair(i) + (bw - 420) / 2, largeTop + 22, 1, LARGE, m);
    ground(c, kind, { x: pair(i), y: smallTop, w: bw, h: 240 });
    flight(c, pair(i) + (bw - 300) / 2, smallTop + 16, 1, SMALL, m);
    flight(c, pair(i) + (bw - 600) / 2, smallTop + 96, 2, SMALL, m);
  });
  c.save("flight-journey.png");
}

// ---------------------------------------------------------------------------------------------------------------
// The postcard
// ---------------------------------------------------------------------------------------------------------------

type Style = "postcard" | "runes" | "scroll" | "ribbon" | "short";
const STYLES: [Style, string][] = [
  ["postcard", "Postcard"],
  ["runes", "Rune circle"],
  ["short", "The short one, from the second landing of the day"],
  ["scroll", "Old scroll (later)"],
  ["ribbon", "Silk ribbon (later)"],
];
const ease = (t: number) => smoothstep(0, 1, t);
const PLACE = {
  to: "Welcome to",
  name: "Theramore",
  sub: "Dustwallow Marsh  ·  Alliance Territory",
};
/** The accent as ink on paper. */
const ACCENT_INK: Rgb = [140, 84, 22];

/** The stamp: the flying creature in one color on the player's. */
function stamp(c: Canvas, x: number, y: number, k: number, t: number): void {
  const a = clamp01(t * 2);
  if (a <= 0) return;
  const grow = mix(1.5, 1, ease(t));
  const [w, h] = [44 * k * grow, 52 * k * grow];
  const b = { x: x - w / 2, y: y - h / 2, w, h };
  const hole = h / 10;
  c.paint({ x: b.x + k, y: b.y + 1.5 * k, w, h }, [0, 0, 0], 0.35 * a);
  c.paint(b, [250, 244, 228], (px, py) => {
    // Little round bites along all four sides.
    const from = (at: number) => (at / hole - Math.floor(at / hole) - 0.5) * hole;
    const side = Math.min(px - b.x, b.x + w - px);
    const end = Math.min(py - b.y, b.y + h - py);
    const d = Math.min(Math.hypot(side, from(py - b.y)), Math.hypot(end, from(px - b.x)));
    return a * clamp01(d - hole * 0.27 + 0.5);
  });
  const rand = 4.5 * k * grow;
  const inner = { x: b.x + rand, y: b.y + rand, w: w - 2 * rand, h: h - 2 * rand };
  c.paint(inner, ACCENT, a);
  const size = inner.w * 1.06;
  c.lay(
    flyer("gryphon", 1),
    { x: inner.x + (inner.w - size) / 2, y: inner.y + inner.h * 0.06, w: size, h: size },
    { clip: inner, alpha: a, tint: [40, 20, 8] },
  );
}

/** The three lines of a card, the first at y. */
function greet(
  c: Canvas,
  cx: number,
  y: number,
  k: number,
  a: number,
  o: { paper?: boolean; sub?: boolean; size?: number; label?: Rgb },
): void {
  const { paper = false, sub = true, size = 27 } = o;
  const outline = paper ? 0 : k;
  const base = { at: 0.5, alpha: a, outline };
  const ink = paper ? INK : CREAM;
  const label = o.label ?? (paper ? ACCENT_INK : ACCENT);
  c.write(PLACE.to, cx, y, 12 * k, { ...base, color: label });
  c.write(PLACE.name, cx, y + 12 * k, size * k, { ...base, color: ink });
  if (sub) c.write(PLACE.sub, cx, y + (15 + size) * k, 12 * k, { ...base, color: ink });
}

/** Each card's picture: its width and height, how far below the window's top edge it is, and how wide it is in full. */
const CARDS: Record<Exclude<Style, "short">, { w: number; h: number; y: number; full: number }> = {
  postcard: { w: 360, h: 180, y: 26, full: 360 },
  runes: { w: 220, h: 220, y: 41, full: 440 },
  scroll: { w: 288, h: 144, y: 35, full: 288 },
  ribbon: { w: 360, h: 180, y: 16, full: 360 },
};
const SILK: Rgb = [70, 126, 214];

/**
 * The landing from the standard window. (cx, top) is the middle of the window and its top edge, in pixels, 76 below the
 * top of the screen; t: seconds after touchdown. All is over after 3.4 seconds, with DaylightUI's own welcome.
 */
function landing(c: Canvas, cx: number, top: number, k: number, t: number, style: Style, v: View) {
  cx = Math.round(cx);
  const z = STANDARD;
  const words = 1 - clamp01(t / 0.2);
  const out = clamp01(t / 0.4);
  if (t < 0.1 || style === "short") {
    const left = cx - (z.w / 2) * k;
    if (t < 0.2) {
      flight(c, left, top, k, z, { ...v, words, out });
      return;
    }
    const b = { x: left, y: top, w: z.w * k, h: z.h * k };
    edge(c, b, k);
    strip(c, left, top, k, z, v);
    const say = ease((t - 0.2) / 0.25);
    c.paint(b, darkOf(GOAL.image()), (_, y) => say * 0.72 * smoothstep(0.42, 0.8, (y - top) / b.h));
    rim(c, b, k);
    greet(c, cx, top + 74 * k, k, say, { sub: false, size: 24 });
    return;
  }
  const open = ease((t - 0.1) / 0.45);
  const frame = ease((t - 0.42) / 0.33);
  const say = ease((t - 0.6) / 0.25);
  const goal = CARDS[style];
  const wide = mix(z.w, goal.w, open) * k;
  const b = {
    x: cx - wide / 2,
    y: top + mix(0, goal.y, open) * k,
    w: wide,
    h: mix(z.h, goal.h, open) * k,
  };
  const full = mix(z.pw, goal.full, open) * k;
  const whole = { x: cx - full / 2, y: b.y + b.h / 2 - full / 4, w: full, h: full / 2 };
  const image = GOAL.image();
  const foot = b.y + b.h;

  if (style === "postcard") {
    // The paper slides out from behind the picture on all sides.
    const [rand, below] = [12 * k * frame, 70 * k * frame];
    const box = { x: b.x - rand, y: b.y - rand, w: b.w + 2 * rand, h: b.h + rand + below };
    // The shadow begins under the worn edge, or the ground would shine through between them.
    const under = 3 * k;
    const inner = {
      x: box.x + under,
      y: box.y + under,
      w: box.w - 2 * under,
      h: box.h - 2 * under,
    };
    edge(c, inner, k * 1.5, 1);
    if (frame > 0) c.lay(card(384, 262), box);
  } else if (style === "scroll") {
    const half = mix(144, 172, frame) * k;
    const box = { x: cx - half, y: b.y - 25 * k, w: half * 2, h: 264 * k };
    c.lay(banner("paper", 512, 256), box, { alpha: clamp01(frame * 8) });
  } else if (style === "runes") {
    const disc = { x: cx - 160 * k, y: b.y - 50 * k, w: 320 * k, h: 320 * k };
    c.lay(banner("disc", 128, 128), disc, { alpha: 0.9 * frame });
  } else edge(c, b, k * 1.3, 1);

  if (style === "runes") {
    // The window closes to a round one, and only then the ring comes.
    const far = mix(185, 111, ease((t - 0.1) / 0.3)) * k;
    const middle = b.y + b.h / 2;
    c.lay(image, whole, {
      clip: b,
      mask: (u, w) => {
        const d = Math.hypot(whole.x + u * whole.w - cx, whole.y + w * whole.h - middle);
        return clamp01(far - d + 0.5);
      },
    });
  } else if (style === "scroll") {
    // Printed: the paper shows through a little. The edge is uneven from the first moment.
    c.lay(image, whole, {
      clip: b,
      alpha: mix(1, 0.9, frame),
      tint: [255, mix(255, 240, frame), mix(255, 212, frame)],
      mask: (u, w) => {
        const [x, y] = [whole.x + u * whole.w, whole.y + w * whole.h];
        const d = Math.min(x - b.x, b.x + b.w - x, y - b.y, foot - y) / k;
        const rough = 1 + 6 * billow((x - cx) / (16 * k), (y - b.y) / (16 * k));
        return smoothstep(rough - 2, rough + 2, d);
      },
    });
  } else c.lay(image, whole, { clip: b });

  // The window's own frame is gone before anything of the card comes.
  const fading = 1 - ease((t - 0.1) / (style === "postcard" || style === "ribbon" ? 0.28 : 0.1));
  if (style === "ribbon") ring(c, b, 0, 2 * k, SILK, 1 - fading);
  if (fading > 0) rim(c, b, k, fading);
  // The gryphon leaves on the right while the window opens.
  if (t < 0.45) {
    const y = top + (z.line.y - z.bird.up - 20 * out) * k;
    creature(c, v, cx + (z.line.to - z.w / 2 + out ** 2 * 130) * k, y, z.bird.size, b, k);
  }

  if (style === "postcard") {
    // A thin line in the player's color round the picture, with the diamond of the scroll banner.
    ring(c, b, -4 * k, 1.2 * k, ACCENT_INK, 0.85 * say);
    const gem = draw(8, 8, () => [255, 255, 255, 255]);
    for (const [size, ink] of [
      [9, [236, 214, 166]],
      [6.4, ACCENT_INK],
    ] as [number, Rgb][]) {
      const at = {
        x: cx - (size / 2) * k,
        y: foot + (3.4 - size / 2) * k,
        w: size * k,
        h: size * k,
      };
      c.lay(gem, at, { tint: ink, alpha: say, turn: Math.PI / 4 });
    }
    greet(c, cx, foot + 10 * k, k, say, { paper: true });
    stamp(c, b.x + b.w - 30 * k, b.y + 34 * k, k, (t - 0.72) / 0.15);
  } else if (style === "scroll") {
    for (const side of [-1, 1]) {
      const w = 44 * k;
      const x = cx + side * mix(134, 168, frame) * k - w / 2;
      const at = { x, y: b.y - 28 * k, w, h: 270 * k };
      c.lay(banner("roll", 64, 256), at, {
        alpha: clamp01(frame * 8),
        cut: side < 0 ? [0, 0, 1, 1] : [1, 0, 0, 1],
      });
    }
    greet(c, cx, foot + 4 * k, k, say, { paper: true });
  } else if (style === "ribbon") {
    // The two tails are there from the first moment and move out; the band between them grows.
    const [w, h, y] = [440, 120 * k, Math.round(foot - 33 * k)];
    const middle = mix(40, w * 0.6, frame);
    const silk = banner("ribbon", 1024, 256);
    const o = { tint: SILK, alpha: clamp01(frame * 6) };
    const [tail, half] = [Math.round(w * 0.2 * k), Math.round((middle / 2) * k)];
    c.lay(silk, { x: cx - half, y, w: 2 * half, h }, { ...o, cut: [0.2, 0, 0.8, 1] });
    c.lay(silk, { x: cx - half - tail, y, w: tail, h }, { ...o, cut: [0, 0, 0.2, 1] });
    c.lay(silk, { x: cx + half, y, w: tail, h }, { ...o, cut: [0.8, 0, 1, 1] });
    greet(c, cx, y + 26 * k, k, say, { label: [190, 214, 255] });
  } else {
    const size = mix(330, 286, frame) * k;
    const at = { x: cx - size / 2, y: b.y + b.h / 2 - size / 2, w: size, h: size };
    c.lay(thinRing(), at, { alpha: frame, tint: ACCENT, turn: -t * 0.13 });
    const haze = { x: cx - 210 * k, y: foot - 22 * k, w: 420 * k, h: 116 * k };
    c.lay(banner("haze", 256, 64), haze, { alpha: frame });
    greet(c, cx, foot + 6 * k, k, say, {});
  }
}

const LANDED: View = { p: 1, t: 0.2, cell: 1 };

export function postcard(): void {
  const [cw, ch, margin] = [470, 372, 30];
  const wide = 5 * cw + 2 * margin;
  const steps: [number, string][] = [
    [0.02, "touchdown"],
    [0.3, "0.3 seconds"],
    [0.5, "0.5 seconds"],
    [0.7, "0.7 seconds"],
    [2, "at rest"],
  ];
  const bigTop = 120 + 5 * ch + 76;
  const [bw, bh] = [(wide - 2 * margin - 12) / 2, 736];
  const c = new Canvas(wide, bigTop + 2 * bh + 42);
  title(c, "Landing at real size: the window opens into the card", margin, 26);
  steps.forEach(([, says], i) => {
    note(c, says, margin + i * cw + 12, 90);
  });
  STYLES.forEach(([style, says], r) => {
    const kind = (["busy", "dark", "busy", "dark", "bright"] as Ground[])[r] as Ground;
    steps.forEach(([t], i) => {
      const [x, y] = [margin + i * cw, 118 + r * ch];
      ground(c, kind, { x, y, w: cw - 6, h: ch - 6 });
      landing(c, x + (cw - 6) / 2, y + 30, 1, t, style, LANDED);
      if (i === 0) c.write(says, x + 10, y + ch - 32, 15, { outline: 1.2 });
    });
  });
  title(c, "At rest, at double size", margin, bigTop - 48);
  STYLES.filter(([style]) => style !== "short").forEach(([style, says], i) => {
    const [x, y] = [margin + (i % 2) * (bw + 12), bigTop + Math.floor(i / 2) * (bh + 12)];
    ground(c, KINDS[i % 3] as Ground, { x, y, w: bw, h: bh });
    landing(c, x + bw / 2, y + 40, 2, 2, style, LANDED);
    c.write(says, x + 16, y + bh - 34, 20, { outline: 1.5 });
  });
  c.save("flight-postcard.png");
}

// ---------------------------------------------------------------------------------------------------------------
// The film
// ---------------------------------------------------------------------------------------------------------------

/** First the whole flight about 20 times too fast, with its landing. Then 20 seconds of it as slow as they are. */
export async function film(): Promise<void> {
  const [w, h, k, fps] = [960, 660, 2, 30];
  const [hold, air, land, slow] = [0.8, 20, 3.4, 20];
  /** Where the slow part begins, in seconds of the flight: the join passes, and the zone changes. */
  const from = 82;
  const file = join(OUT, "flight-journey.mp4");
  mkdirSync(OUT, { recursive: true });
  const ffmpeg = Bun.spawn(
    [
      ...["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgba", "-s", `${w}x${h}`],
      ...["-r", String(fps), "-i", "-", "-c:v", "libx264", "-crf", "20", "-preset", "slow"],
      ...["-pix_fmt", "yuv420p", "-movflags", "+faststart", file],
    ],
    { stdin: "pipe", stdout: "ignore", stderr: "inherit" },
  );
  const back = new Canvas(w, h);
  ground(back, "busy", { x: 0, y: 0, w, h });
  const parts = [hold + air + land + 0.4, slow];
  for (const [part, long] of parts.entries()) {
    for (let i = 0; i < Math.round(long * fps); i++) {
      const t = i / fps;
      const frame = new Canvas(w, h);
      frame.px.set(back.px);
      let after = -1;
      if (part === 0) {
        after = t - hold - air;
        const v: View = { p: clamp01((t - hold) / air), t };
        if (after < 0) flight(frame, w / 2 - 170 * k, 30, k, STANDARD, v);
        else landing(frame, w / 2, 30, k, after, "postcard", v);
      } else flight(frame, w / 2 - 170 * k, 30, k, STANDARD, { p: (from + t) / TOTAL, t });
      const says = part
        ? "True speed, 20 seconds of the first leg"
        : "The whole flight, about 20 times too fast";
      // Each part comes out of the ground and goes back into it. The card goes in its last 0.4 seconds.
      const gone =
        part === 0 ? smoothstep(land - 0.4, land, after) : smoothstep(slow - 0.4, slow, t);
      const leave = clamp01(gone + 1 - smoothstep(0, 0.35, t));
      if (leave > 0)
        for (let j = 0; j < frame.px.length; j++)
          frame.px[j] = mix(frame.px[j] ?? 0, back.px[j] ?? 0, leave);
      frame.write(says, w / 2, h - 50, 22, { at: 0.5, outline: 1.5 });
      ffmpeg.stdin.write(frame.bytes());
      await ffmpeg.stdin.flush();
    }
  }
  ffmpeg.stdin.end();
  if ((await ffmpeg.exited) !== 0) throw new Error("ffmpeg failed");
  const seconds = parts.reduce((sum, one) => sum + one, 0);
  console.log(`film: ${file} (${(Bun.file(file).size / 1048576).toFixed(1)} MiB, ${seconds} s)`);
}

if (import.meta.main) {
  const asked = process.argv.slice(2);
  const wants = (name: string) => asked.length === 0 || asked.includes(name);
  if (wants("journey")) journey();
  if (wants("postcard")) postcard();
  if (wants("film")) await film();
}
