/**
 * The icons of Lustre, Lustre Circles, Lustre Postcards, Guide Tandem and Sundry (ADR-0130, ADR-0131): a photorealistic, colorless object, tinted from top to
 * bottom with the orange, coral, purple and blue of DaylightUI's plugins, on the dark rounded tile
 * they share. The gem has a glint. The icon of Lustre Postcards is one of its own pictures as a card, with the
 * colors on its edge. Only the light and dark of the picture count; the colors are ours, so they match exactly.
 * scripts/icons.ts writes and checks the files.
 */
import { readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { decodeBlp } from "./blp.ts";
import { shrink } from "./picture.ts";
import { decodePng } from "./png.ts";

const TOOLS = join(resolve(import.meta.dir, ".."), "tools");
const SIZE = 400;
type Color = readonly [number, number, number];
/** The blend, from top to bottom. */
const COLORS: readonly Color[] = [
  [255, 154, 31],
  [240, 100, 79],
  [162, 94, 199],
  [30, 144, 255],
];

interface Subject {
  /** The picture, 400 x 400, under tools/. */
  art: string;
  /** Where each color stands on the object, from 0 at its top to 1 at its bottom. */
  stops: readonly [number, number, number, number];
  /** How much smaller than the art the object is, and how far down it moves. */
  scale: number;
  down: number;
  /** Only the gem sparkles. */
  glint?: { x: number; y: number; arm: number };
  /** A turning circle round the object. */
  ring?: boolean;
}
/** The gem's tip is narrow, so its blue starts early. */
const GEM: Subject = {
  art: "lustre-art/icon/diamond.png",
  stops: [0, 0.3, 0.58, 0.86],
  scale: 0.86,
  down: 14,
  glint: { x: 336, y: 66, arm: 42 },
};
/** The arrow is widest at its bottom, so its colors are spread evenly. */
const ARROW: Subject = {
  art: "guide-tandem-art/arrow.png",
  stops: [0.04, 0.36, 0.66, 0.96],
  scale: 0.88,
  down: 0,
};
/** The pouch fills its square: its frill is orange, its round bottom blue. */
const POUCH: Subject = {
  art: "sundry-art/pouch.png",
  stops: [0.04, 0.34, 0.62, 0.94],
  scale: 0.84,
  down: 0,
};
/** Lustre's gem, small, in the middle of a circle with three stones: one for each talent tree. */
const CIRCLE: Subject = { ...GEM, scale: 0.4, down: 6, glint: undefined, ring: true };
const TILE: Color = [20, 20, 22];
/** The tile's margin and the radius of its corners. */
const MARGIN = 16;
const RADIUS = 88;
/** Under this light the color darkens to the shadow, over it the color goes to white. */
const FULL = 0.6;
const SHADOW = 0.36;
/** How white the brightest spot gets. */
const WHITE = 0.72;

function blend(stops: Subject["stops"], t: number): Color {
  let from = stops[0];
  let a = COLORS[0] as Color;
  for (const [n, to] of stops.entries()) {
    const b = COLORS[n] as Color;
    if (t <= to && to > from) {
      const k = Math.max(0, (t - from) / (to - from));
      return [a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k];
    }
    from = to;
    a = b;
  }
  return a;
}

/** How solid the tile is at a point, with a soft edge of one pixel. */
function tile(x: number, y: number): number {
  const half = SIZE / 2 - MARGIN - RADIUS;
  const dx = Math.max(0, Math.abs(x + 0.5 - SIZE / 2) - half);
  const dy = Math.max(0, Math.abs(y + 0.5 - SIZE / 2) - half);
  return Math.max(0, Math.min(1, RADIUS + 0.5 - Math.hypot(dx, dy)));
}

/** The glint: a thin four-pointed star with a soft middle. */
function glint(at: NonNullable<Subject["glint"]>, x: number, y: number): number {
  const dx = Math.abs(x + 0.5 - at.x) / at.arm;
  const dy = Math.abs(y + 0.5 - at.y) / at.arm;
  const star = Math.max(0, Math.min(1, (1 - (Math.sqrt(dx) + Math.sqrt(dy))) * 5));
  return Math.max(star, 0.55 * Math.max(0, 1 - Math.hypot(dx, dy) * 1.5) ** 2);
}

/** The stones of the ring stand at these angles, clockwise from the top. */
const STONES = [0, 120, 240].map((d) => (d * Math.PI) / 180);
/** The ring at a point: how strong its line is and how strong its glow is, 0 to 1. Distances are in pixels of 400. */
function ring(x: number, y: number): { line: number; glow: number; hot: number } {
  const dx = x + 0.5 - SIZE / 2;
  const dy = y + 0.5 - SIZE / 2;
  const r = Math.hypot(dx, dy);
  const turn = Math.atan2(dx, -dy);
  const band = (at: number, half: number) =>
    Math.max(0, Math.min(1, half + 0.5 - Math.abs(r - at)));
  // How far, as a diamond, from the nearest stone.
  let stone = 1e9;
  let along = 1e9;
  for (const angle of STONES) {
    const u = dx * Math.cos(angle) + dy * Math.sin(angle);
    const v = dx * Math.sin(angle) - dy * Math.cos(angle) - 140;
    stone = Math.min(stone, Math.abs(u) * 1.3 + Math.abs(v));
    let off = Math.abs(turn - angle) % (2 * Math.PI);
    off = Math.min(off, 2 * Math.PI - off);
    along = Math.min(along, off);
  }
  const gap = stone < 46 ? 0 : 1; // the lines stop short of a stone
  const marks = 24;
  const step = (((turn / (2 * Math.PI)) * marks) % 1) + 1;
  const mark = Math.abs((step % 1) - 0.5) < 0.16 && along > 0.3 ? band(127, 7) : 0;
  const line = Math.max(band(146, 5) * gap, band(108, 3) * gap, mark * gap);
  const gem = Math.max(0, Math.min(1, 34.5 - stone));
  const soft = Math.exp(-(((r - 142) / 17) ** 2)) * 0.34 + Math.exp(-((stone / 46) ** 2)) * 0.5;
  return {
    line: Math.max(line * 0.95, gem),
    glow: Math.min(1, soft),
    hot: gem * Math.max(0, 1 - stone / 26),
  };
}

const made = new Map<Subject, Float64Array>();

/** The finished picture: red, green and blue times alpha, then alpha, 0 to 1. */
function picture(subject: Subject): Float64Array {
  const before = made.get(subject);
  if (before) return before;
  const { art, stops, scale, down } = subject;
  const { width, height, rgba } = decodePng(new Uint8Array(readFileSync(join(TOOLS, art))));
  if (width !== SIZE || height !== SIZE) throw new Error(`${art}: expected ${SIZE} x ${SIZE}`);
  const at = (i: number, c: number): number => rgba[i * 4 + c] ?? 0;
  const light = (i: number): number => 0.3 * at(i, 0) + 0.59 * at(i, 1) + 0.11 * at(i, 2);
  const lights: number[] = [];
  let top = SIZE;
  let tip = 0;
  for (let i = 0; i < SIZE * SIZE; i++) {
    if (at(i, 3) < 200) continue;
    top = Math.min(top, Math.floor(i / SIZE));
    tip = Math.max(tip, Math.floor(i / SIZE));
    lights.push(light(i));
  }
  lights.sort((a, b) => a - b);
  const part = (p: number): number => lights[Math.floor(p * (lights.length - 1))] ?? 0;
  const dark = part(0.02);
  const bright = part(0.995);
  const tint = (i: number): number[] => {
    const l = Math.max(0, Math.min(1, (light(i) - dark) / (bright - dark)));
    return blend(stops, (Math.floor(i / SIZE) - top) / (tip - top)).map((v) =>
      l < FULL
        ? (v / 255) * (SHADOW + ((1 - SHADOW) * l) / FULL)
        : v / 255 + (1 - v / 255) * WHITE * ((l - FULL) / (1 - FULL)) ** 1.3,
    );
  };
  const middle = (top + tip) / 2;
  const out = new Float64Array(SIZE * SIZE * 4);
  for (let y = 0; y < SIZE; y++) {
    for (let x = 0; x < SIZE; x++) {
      const ground = tile(x, y);
      if (ground <= 0) continue;
      const color = TILE.map((v) => v / 255);
      // The object, read between four pixels of the art.
      const u = (x - SIZE / 2) / scale + SIZE / 2;
      const v = (y - SIZE / 2 - down) / scale + middle;
      const [u0, v0] = [Math.floor(u), Math.floor(v)];
      const sum = [0, 0, 0, 0];
      for (const [px, py] of [
        [u0, v0],
        [u0 + 1, v0],
        [u0, v0 + 1],
        [u0 + 1, v0 + 1],
      ] as const) {
        if (px < 0 || py < 0 || px >= SIZE || py >= SIZE) continue;
        const i = py * SIZE + px;
        const w = (1 - Math.abs(u - px)) * (1 - Math.abs(v - py)) * (at(i, 3) / 255);
        if (w <= 0) continue;
        const c = tint(i);
        for (let k = 0; k < 3; k++) sum[k] = (sum[k] ?? 0) + (c[k] ?? 0) * w;
        sum[3] = (sum[3] ?? 0) + w;
      }
      if (subject.ring) {
        const { line, glow, hot } = ring(x, y);
        const own = blend([0.12, 0.38, 0.62, 0.88], y / SIZE);
        const strong = line + (1 - line) * glow;
        for (let k = 0; k < 3; k++) {
          const lit = ((own[k] ?? 0) / 255) * (1 - 0.35 * (1 - line));
          color[k] =
            (color[k] ?? 0) * (1 - strong) + (lit + (1 - lit) * (0.12 * line + 0.7 * hot)) * strong;
        }
      }
      const shine = subject.glint ? glint(subject.glint, x, y) : 0;
      const o = (y * SIZE + x) * 4;
      for (let k = 0; k < 3; k++) {
        const lit = (color[k] ?? 0) * (1 - (sum[3] ?? 0)) + (sum[k] ?? 0);
        out[o + k] = (lit + (1 - lit) * shine) * ground;
      }
      out[o + 3] = ground;
    }
  }
  made.set(subject, out);
  return out;
}

/** The picture on the card: where its left edge and its top are in the file, and how many of its pixels are one of ours. */
const CARD = { art: "aerie-peak.blp", left: 318, top: 82, step: 1.28 };
/** Half of the card's sides, the radius of its corners, its edge, and how far it is turned. */
const [WIDE, TALL, ROUND, EDGE, TURN] = [146, 112, 16, 15, (-8 * Math.PI) / 180];

/** A postcard, a little turned, on the tile: the same form as picture(). */
function card(): Float64Array {
  const file = join(TOOLS, "..", "addons", "LustrePostcards", "Textures", CARD.art);
  const art = decodeBlp(new Uint8Array(readFileSync(file)));
  const out = new Float64Array(SIZE * SIZE * 4);
  for (let y = 0; y < SIZE; y++)
    for (let x = 0; x < SIZE; x++) {
      const ground = tile(x, y);
      if (ground <= 0) continue;
      const [dx, dy] = [x + 0.5 - SIZE / 2, y + 0.5 - SIZE / 2];
      const u = dx * Math.cos(TURN) + dy * Math.sin(TURN);
      const v = dy * Math.cos(TURN) - dx * Math.sin(TURN);
      // How far outside the card's rounded edge; inside it is less than 0.
      const [ox, oy] = [Math.abs(u) - WIDE + ROUND, Math.abs(v) - TALL + ROUND];
      const away =
        Math.hypot(Math.max(0, ox), Math.max(0, oy)) + Math.min(0, Math.max(ox, oy)) - ROUND;
      const px = Math.round(CARD.left + (u + WIDE) * CARD.step);
      const py = Math.round(CARD.top + (v + TALL) * CARD.step);
      const i = (Math.min(art.height - 1, py) * art.width + Math.min(art.width - 1, px)) * 4;
      const own = blend([0.12, 0.38, 0.62, 0.88], y / SIZE);
      const solid = Math.max(0, Math.min(1, 0.5 - away));
      const inner = Math.max(0, Math.min(1, 0.5 - away - EDGE));
      for (let k = 0; k < 3; k++) {
        const shown = (own[k] ?? 0) * (1 - inner) + (art.rgba[i + k] ?? 0) * inner;
        out[(y * SIZE + x) * 4 + k] =
          (((TILE[k] ?? 0) * (1 - solid) + shown * solid) / 255) * ground;
      }
      out[(y * SIZE + x) * 4 + 3] = ground;
    }
  return out;
}

/** The icon of Lustre Postcards at size x size as RGBA bytes. */
export const postcard = (size: number): Uint8Array => shrink(card(), SIZE, size);
/** Lustre's icon at size x size as RGBA bytes. */
export const jewel = (size: number): Uint8Array => shrink(picture(GEM), SIZE, size);
/** Guide Tandem's icon at size x size as RGBA bytes. */
export const arrow = (size: number): Uint8Array => shrink(picture(ARROW), SIZE, size);
/** Sundry's icon at size x size as RGBA bytes. */
export const pouch = (size: number): Uint8Array => shrink(picture(POUCH), SIZE, size);
/** The icon of Lustre Circles at size x size as RGBA bytes. */
export const circles = (size: number): Uint8Array => shrink(picture(CIRCLE), SIZE, size);
