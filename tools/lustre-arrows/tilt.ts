#!/usr/bin/env bun
/**
 * Draws Lustre's arrows lying down, as the game draws them (ArrowTilt.lua): the shipped flat layers, bent into four
 * facets round the inset, turned, seen from the side and stacked for a thick edge. To look at only; nothing ships.
 *
 *   bun tools/lustre-arrows/tilt.ts <file.png>     the picture
 *   bun tools/lustre-arrows/tilt.ts gems           where each inset lies in its picture, for ArrowTilt.lua
 */
import { readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { decodePng, encodePng } from "../../scripts/png.ts";
import { outlineName } from "./build.ts";

const ART = resolve(import.meta.dir, "..", "..", "addons", "Lustre", "Textures", "arrows");
type Picture = ReturnType<typeof decodePng>;
type Color = [number, number, number];
type Point = [number, number];
const SETS = ["modern", "gilded", "flat"] as const;
const SHAPES = ["arrow", "round", "teardrop", "diamond", "trillion", "star", "heart"] as const;
type Look = {
  set: (typeof SETS)[number];
  shape: (typeof SHAPES)[number];
  metal: Color;
  gem: Color;
};
const load = (name: string): Picture =>
  decodePng(new Uint8Array(readFileSync(join(ART, `${name}.png`))));

/** The box round what a picture shows, as parts of its width and height: left, right, top, bottom. */
function boxOf(p: Picture): [number, number, number, number] {
  let [l, r, t, b] = [p.width, 0, p.height, 0];
  for (let y = 0; y < p.height; y++)
    for (let x = 0; x < p.width; x++)
      if ((p.rgba[(y * p.width + x) * 4 + 3] ?? 0) > 40) {
        l = Math.min(l, x);
        r = Math.max(r, x + 1);
        t = Math.min(t, y);
        b = Math.max(b, y + 1);
      }
  return [l / p.width, r / p.width, t / p.height, b / p.height];
}

if (process.argv[2] === "gems") {
  for (const set of SETS)
    for (const shape of SHAPES)
      console.log(
        set,
        shape,
        boxOf(load(`${set}-${shape}-${shape === "arrow" ? "metal" : "gem"}`))
          .map((n) => n.toFixed(3))
          .join(" "),
      );
  process.exit(0);
}

// The same numbers as in ArrowTilt.lua. Heights are parts of the picture's side.
const SQUASH = 0.6; // how much of its depth we see from the side
const RISE = 0.8; // how much of its height
const GROW = 1.05; // lying down it looks smaller
const EDGE = 0.045; // the edge of the plate
const DOME = 0.17; // how much higher the middle is
const SIDE = 0.3; // what the body falls by from the ridge to the picture's side
const LONG = 0.17; // and from the inset to the picture's top or bottom
const STONE = 0.03; // the edge of the inset
const CROWN = 0.035; // how much higher its middle is
const SLABS = 5;

const SS = 2;
const COLUMNS = 9;
const CELL = 170;
const GAME_CELL = 70;
const LOOKS: Look[] = [
  { set: "modern", shape: "round", metal: [235, 235, 240], gem: [100, 150, 250] },
  { set: "gilded", shape: "diamond", metal: [255, 223, 145], gem: [220, 20, 60] },
  { set: "gilded", shape: "teardrop", metal: [235, 235, 240], gem: [60, 200, 120] },
  { set: "flat", shape: "heart", metal: [232, 155, 128], gem: [150, 255, 180] },
  { set: "gilded", shape: "arrow", metal: [255, 223, 145], gem: [255, 255, 255] },
];
const W = COLUMNS * CELL * SS;
const H = LOOKS.length * (CELL + GAME_CELL) * SS;
const out = new Float32Array(W * H * 3);
for (let i = 0; i < out.length; i += 3) out.set([46, 58, 44], i);

/** A picture made smaller by halves, so that one drawn small is not grainy. */
function mips(p: Picture): { side: number; px: Float32Array }[] {
  let px = new Float32Array(p.width * p.height * 4);
  for (let i = 0; i < px.length; i += 4) {
    const a = (p.rgba[i + 3] ?? 0) / 255;
    for (let k = 0; k < 3; k++) px[i + k] = (p.rgba[i + k] ?? 0) * a;
    px[i + 3] = a;
  }
  let side = p.width;
  const list = [{ side, px }];
  while (side > 8) {
    const half = side / 2;
    const next = new Float32Array(half * half * 4);
    for (let y = 0; y < half; y++)
      for (let x = 0; x < half; x++)
        for (let k = 0; k < 4; k++) {
          const at = (a: number, b: number) => px[((y * 2 + b) * side + x * 2 + a) * 4 + k] ?? 0;
          next[(y * half + x) * 4 + k] = (at(0, 0) + at(1, 0) + at(0, 1) + at(1, 1)) / 4;
        }
    px = next;
    side = half;
    list.push({ side, px });
  }
  return list;
}
type Mips = ReturnType<typeof mips>;

/** One flat piece of a picture on the screen: its box in the picture (0 to 1) and where three corners go. */
function piece(
  tex: Mips,
  size: number,
  box: [number, number, number, number],
  ul: Point,
  ur: Point,
  ll: Point,
  tint: Color,
) {
  const [l, r, t, b] = box;
  const ex: Point = [ur[0] - ul[0], ur[1] - ul[1]];
  const ey: Point = [ll[0] - ul[0], ll[1] - ul[1]];
  const det = ex[0] * ey[1] - ex[1] * ey[0];
  if (Math.abs(det) < 1e-6) return;
  const m = tex.reduce(
    (best, one) => (one.side >= size * 0.8 ? one : best),
    tex[0] as Mips[number],
  );
  const xs = [ul[0], ur[0], ll[0], ur[0] + ey[0]];
  const ys = [ul[1], ur[1], ll[1], ur[1] + ey[1]];
  for (let y = Math.max(0, Math.floor(Math.min(...ys))); y <= Math.min(H - 1, Math.max(...ys)); y++)
    for (
      let x = Math.max(0, Math.floor(Math.min(...xs)));
      x <= Math.min(W - 1, Math.max(...xs));
      x++
    ) {
      const dx = x + 0.5 - ul[0];
      const dy = y + 0.5 - ul[1];
      const u = (dx * ey[1] - dy * ey[0]) / det;
      const v = (ex[0] * dy - ex[1] * dx) / det;
      if (u < 0 || v < 0 || u >= 1 || v >= 1) continue;
      const fx = (l + u * (r - l)) * m.side - 0.5;
      const fy = (t + v * (b - t)) * m.side - 0.5;
      const x0 = Math.floor(fx);
      const y0 = Math.floor(fy);
      const c = [0, 0, 0, 0];
      for (let j = 0; j < 2; j++)
        for (let i = 0; i < 2; i++) {
          const w = (i ? fx - x0 : 1 - fx + x0) * (j ? fy - y0 : 1 - fy + y0);
          const px = Math.min(m.side - 1, Math.max(0, x0 + i));
          const py = Math.min(m.side - 1, Math.max(0, y0 + j));
          for (let k = 0; k < 4; k++)
            c[k] = (c[k] ?? 0) + w * (m.px[(py * m.side + px) * 4 + k] ?? 0);
        }
      const o = (y * W + x) * 3;
      for (let k = 0; k < 3; k++)
        out[o + k] =
          Math.min(255, ((c[k] ?? 0) * (tint[k] ?? 0)) / 255) +
          (out[o + k] ?? 0) * (1 - (c[3] ?? 0));
    }
}

const dim = (c: Color, by: number): Color => [c[0] * by, c[1] * by, c[2] * by];
const WHITE: Color = [255, 255, 255];

LOOKS.forEach((look, row) => {
  const outline = mips(load(outlineName(look.set, look.shape)));
  const metal = mips(load(`${look.set}-${look.shape}-metal`));
  const gemArt = look.shape === "arrow" ? undefined : load(`${look.set}-${look.shape}-gem`);
  const gem = gemArt && mips(gemArt);
  const box = gemArt ? boxOf(gemArt) : ([0.4, 0.6, 0.55, 0.75] as [number, number, number, number]);
  const cy = (box[2] + box[3]) / 2;

  const draw = (midX: number, midY: number, side: number, angle: number, tilted: boolean) => {
    const size = side * SS;
    const cos = Math.cos(angle);
    const sin = Math.sin(angle);
    const place = (u: number, v: number, z: number): Point => {
      const x = (u - 0.5) * size;
      const y = (0.5 - v) * size;
      const up = x * sin + y * cos;
      return [
        midX * SS + x * cos - y * sin,
        midY * SS - (tilted ? up * SQUASH + (z - 0.09) * RISE * size : up),
      ];
    };
    // over = four pieces that meet at (0.5, cy), each a plane, so each stays exact
    const lay = (
      tex: Mips,
      b: [number, number, number, number],
      z: (u: number, v: number) => number,
      tint: Color,
      lit: number,
    ) => {
      const bits: [number, number, number, number][] = [
        [b[0], 0.5, b[2], cy],
        [0.5, b[1], b[2], cy],
        [b[0], 0.5, cy, b[3]],
        [0.5, b[1], cy, b[3]],
      ];
      for (const [l, r, t, bot] of bits) {
        const nx = l < 0.5 ? -1 : 1;
        const ny = t < cy ? 1 : -1;
        // How much the facet faces the light, which comes from the upper left of the screen.
        const sx = nx * SIDE * cos - ny * LONG * sin;
        const sy = nx * SIDE * sin + ny * LONG * cos;
        // Never over 1: the game cannot make a picture brighter than it is.
        const light = lit === 0 ? 1 : Math.min(1, 0.88 + lit * (-0.5 * sx + 0.85 * sy));
        piece(
          tex,
          size,
          [l, r, t, bot],
          place(l, t, z(l, t)),
          place(r, t, z(r, t)),
          place(l, bot, z(l, bot)),
          dim(tint, light),
        );
      }
    };
    const all: [number, number, number, number] = [0, 1, 0, 1];
    const fall = (u: number, v: number) =>
      Math.abs(u - 0.5) * 2 * SIDE + Math.abs(v - cy) * LONG * 1.6;
    if (!tilted) {
      lay(outline, all, () => 0, WHITE, 0);
      lay(metal, all, () => 0, look.metal, 0);
      if (gem) lay(gem, box, () => 0, look.gem, 0);
      return;
    }
    const body = (part: number) => (u: number, v: number) =>
      part * (EDGE + DOME - fall(u, v) * 0.5);
    // All outlines first: between the edge and the face there is no black line.
    for (let i = 0; i <= SLABS; i++) lay(outline, all, body(i / SLABS), WHITE, 0);
    for (let i = 0; i < SLABS; i++) lay(metal, all, body(i / SLABS), dim(look.metal, 0.44), 0);
    lay(metal, all, body(1), look.metal, 1);
    if (gem) {
      const far = (u: number, v: number) =>
        Math.abs(u - 0.5) / (box[1] - box[0]) + Math.abs(v - cy) / (box[3] - box[2]);
      const stone = (part: number, crown: number) => (u: number, v: number) =>
        body(1)(u, v) + part * STONE + crown * CROWN * (1 - far(u, v));
      for (let i = 0; i < 3; i++) lay(gem, box, stone(i / 3, 0), dim(look.gem, 0.44), 0);
      lay(gem, box, stone(1, 1), look.gem, 0.4);
    }
  };
  const top = row * (CELL + GAME_CELL);
  for (let i = 0; i < COLUMNS; i++) {
    const cx = i * CELL + CELL / 2;
    const flat = i === 0; // the first column: seen from above, as on the maps
    const angle = flat ? 0 : -((i - 1) * Math.PI) / 4;
    draw(cx, top + CELL / 2, flat ? 175 : 175 * GROW, angle, !flat);
    draw(cx, top + CELL + GAME_CELL / 2 - 4, flat ? 60 : 60 * GROW, angle, !flat);
  }
});

const small = new Uint8Array((W / SS) * (H / SS) * 4).fill(255);
for (let y = 0; y < H / SS; y++)
  for (let x = 0; x < W / SS; x++)
    for (let k = 0; k < 3; k++) {
      let sum = 0;
      for (let j = 0; j < SS; j++)
        for (let i = 0; i < SS; i++) sum += out[((y * SS + j) * W + x * SS + i) * 3 + k] ?? 0;
      small[(y * (W / SS) + x) * 4 + k] = sum / SS / SS;
    }
writeFileSync(process.argv[2] ?? "tilt.png", encodePng(W / SS, H / SS, small));
