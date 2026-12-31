#!/usr/bin/env bun
/**
 * Draws Lustre's arrows (ADR-0113): the gray layers in addons/Lustre/Textures/arrows/ that Arrow.lua colors and
 * turns. See README.md.
 *
 *   bun tools/lustre-arrows/build.ts check           draw them and compare every pixel with the shipped files
 *   bun tools/lustre-arrows/build.ts <folder>        draw them into a folder; then
 *                                                    bun scripts/pinned-textures.ts add arrows <folder>/*.png
 *   bun tools/lustre-arrows/build.ts sheet <file>    every arrow in Gold and Ruby on one picture, large and at
 *                                                    32 pixels, to look at
 *
 * Needs magick (ImageMagick 7 with librsvg) for the shapes. "Modern" is the owner's own arrow art (art/), cut into
 * layers here. "Gilded" and "Flat" are drawn to the same outline and size. The point is at the top, and an arrow
 * fills 200 of the 256 pixels.
 */
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { decodePng, encodePng, packPng } from "../../scripts/png.ts";
import { cutSvg, FIT, SEAT_SIZE, seat, spot } from "./seat.ts";

export const SETS = ["modern", "gilded", "flat"] as const;
export const SHAPES = [
  "arrow",
  "round",
  "teardrop",
  "diamond",
  "trillion",
  "star",
  "heart",
] as const;
type SetName = (typeof SETS)[number];
type Shape = (typeof SHAPES)[number];
type Layers = { outline: Uint8Array; metal: Uint8Array; gem?: Uint8Array };

const SIZE = 256;
/** The clear picture's size: the game's arrow on the world map gets it while ours is there. */
const CLEAR_SIZE = 8;
const TEXTURES = resolve(import.meta.dir, "..", "..", "addons", "Lustre", "Textures", "arrows");

/** The outline's file. The shapes of a set share one, but for the plain arrow; Gilded and Flat share theirs. */
export const outlineName = (set: SetName, shape: Shape): string =>
  `${set === "modern" ? "modern" : "drawn"}${shape === "arrow" ? "-arrow" : ""}-outline`;

/**
 * Every file: outlines, metals, gems (the plain arrow has none), the clear picture, and what the inlay of an arrow
 * seen from the side is made of (seat.ts).
 */
export function names(): string[] {
  const out = new Set(["clear", "spot"]);
  for (const shape of SHAPES) if (shape !== "arrow") out.add(`cut-${shape}-gem`);
  for (const set of SETS) out.add(`seat-${set}-metal`);
  for (const set of SETS)
    for (const shape of SHAPES) {
      out.add(outlineName(set, shape));
      out.add(`${set}-${shape}-metal`);
      if (shape !== "arrow") out.add(`${set}-${shape}-gem`);
    }
  return [...out].sort();
}

// ---------------------------------------------------------------------------------------------
// Pixels: straight RGBA, top row first
// ---------------------------------------------------------------------------------------------

/** Rounds a half to the even neighbor. */
function even(v: number): number {
  const down = Math.floor(v);
  const rest = v - down;
  return rest === 0.5 ? down + (down % 2) : Math.round(v);
}

function render(body: string, defs = "", size = SIZE, view = `0 0 ${SIZE} ${SIZE}`): Uint8Array {
  const svg =
    `<svg xmlns="http://www.w3.org/2000/svg" width="${size}" height="${size}" viewBox="${view}">` +
    `<defs>${defs}</defs>${body}</svg>`;
  const magick = Bun.spawnSync(
    ["magick", "-background", "none", "RSVG:-", "-depth", "8", "RGBA:-"],
    { stdin: new TextEncoder().encode(svg), stderr: "pipe" },
  );
  const rgba = new Uint8Array(magick.stdout);
  if (magick.exitCode !== 0 || rgba.length !== size * size * 4)
    throw new Error(`magick could not draw an arrow: ${magick.stderr.toString()}`);
  return rgba;
}

/** One picture drawn over another. */
function over(below: Uint8Array, above: Uint8Array): Uint8Array {
  const out = below.slice();
  for (let i = 0; i < out.length; i += 4) {
    const top = above[i + 3] as number;
    const under = below[i + 3] as number;
    if (top === 0) continue;
    if (top === 255 || under === 0) {
      out.set(above.subarray(i, i + 4), i);
      continue;
    }
    const a = top / 255;
    const d = (under / 255) * (1 - top / 255);
    for (let k = 0; k < 3; k++)
      out[i + k] = even(((above[i + k] as number) * a + (below[i + k] as number) * d) / (a + d));
    out[i + 3] = even((a + d) * 255);
  }
  return out;
}

// ---------------------------------------------------------------------------------------------
// The gems, sized to fit a circle of radius r round (GX, GY)
// ---------------------------------------------------------------------------------------------

const GX = 128;
const GY = 176;
const JOIN = 'stroke-linejoin="round" stroke-linecap="round"';
const SHINE =
  '<radialGradient id="shine" cx="0.5" cy="0.55" r="0.6">' +
  '<stop offset="0" stop-color="#ffffff"/><stop offset="0.5" stop-color="#c0c0c0"/>' +
  '<stop offset="1" stop-color="#6b6b6b"/></radialGradient>';

/** One decimal. An exact half (.25 or .75) goes to the even neighbor. */
const tenth = (v: number): string =>
  Number.isInteger(v * 4) && !Number.isInteger(v * 2)
    ? (even(v * 10) / 10).toFixed(1)
    : v.toFixed(1);

type Step = string | readonly [number, number];
const BULB = 0.635; // the teardrop's round end
const BULB_Y = 1 - BULB;
const GEM_PATHS: Record<Exclude<Shape, "arrow" | "round">, (r: number) => readonly Step[]> = {
  teardrop: (r) => [
    "M",
    [0, -1],
    "C",
    [0.35 * BULB, -1 + 0.75 * BULB],
    [BULB, BULB_Y - 0.75 * BULB],
    [BULB, BULB_Y],
    `A ${tenth(BULB * r)},${tenth(BULB * r)} 0 0 1`,
    [-BULB, BULB_Y],
    "C",
    [-BULB, BULB_Y - 0.75 * BULB],
    [-0.35 * BULB, -1 + 0.75 * BULB],
    [0, -1],
    "Z",
  ],
  diamond: () => ["M", [0, -1], "L", [0.83, 0], "L", [0, 1], "L", [-0.83, 0], "Z"],
  trillion: () => ["M", [0, -1], "L", [0.94, 0.72], "L", [-0.94, 0.72], "Z"],
  star: () => [
    "M",
    [0, -1],
    "Q",
    [0.22, -0.22],
    [0.95, 0],
    "Q",
    [0.22, 0.22],
    [0, 1],
    "Q",
    [-0.22, 0.22],
    [-0.95, 0],
    "Q",
    [-0.22, -0.22],
    [0, -1],
    "Z",
  ],
  heart: () => [
    "M",
    [0, 1],
    "C",
    [-1.12, 0.25],
    [-1.0, -0.88],
    [-0.38, -0.81],
    "C",
    [-0.12, -0.78],
    [0, -0.56],
    [0, -0.44],
    "C",
    [0, -0.56],
    [0.12, -0.78],
    [0.38, -0.81],
    "C",
    [1.0, -0.88],
    [1.12, 0.25],
    [0, 1],
    "Z",
  ],
};

function gem(shape: Shape, r: number, look: string): string {
  if (shape === "arrow") throw new Error("the plain arrow has no gem");
  if (shape === "round") return `<circle cx="${GX}" cy="${GY}" r="${r}" ${look}/>`;
  const d = GEM_PATHS[shape](r)
    .map((s) => (typeof s === "string" ? s : `${tenth(GX + s[0] * r)},${tenth(GY + s[1] * r)}`))
    .join(" ");
  return `<path d="${d}" ${look}/>`;
}

// ---------------------------------------------------------------------------------------------
// Modern: the owner's arrow art, cut into layers
// ---------------------------------------------------------------------------------------------

const SETTING = 43; // the round hole the gem sits in, with its rim

const MODERN_ART = ["arrow", "round", "teardrop"] as const;
type ModernArt = (typeof MODERN_ART)[number];

/** A silver arrow with a blue gem: its black outline, its metal and its gem in grays. */
function split(px: Uint8Array): Required<Layers> {
  const outline = new Uint8Array(px.length);
  const metal = new Uint8Array(px.length);
  const inlay = new Uint8Array(px.length);
  for (let i = 0; i < px.length; i += 4) {
    const [r, g, b, a] = px.subarray(i, i + 4) as unknown as [number, number, number, number];
    if (a === 0) continue;
    outline[i + 3] = a;
    const light = 0.299 * r + 0.587 * g + 0.114 * b;
    if (b - Math.max(r, g) > 60) {
      const v = Math.trunc(255 * (0.3 + 0.7 * Math.min(1, (r + g) / 2 / 131)));
      inlay.set([v, v, v, a], i);
    } else if (light >= 40) {
      const v = Math.trunc(Math.min(255, (255 * light) / 205));
      metal.set([v, v, v, a], i);
    }
  }
  return { outline, metal, gem: inlay };
}

function modern(shape: Shape, art: Record<ModernArt, Required<Layers>>): Layers {
  if (shape === "arrow") return { outline: art.arrow.outline, metal: art.arrow.metal };
  if (shape === "round" || shape === "teardrop") return art[shape];
  // Another gem in the round setting: the hole is filled with metal, shaded across like a row of the plain arrow.
  const { outline } = art.round;
  const metal = art.round.metal.slice();
  for (let y = GY - SETTING; y <= GY + SETTING; y++)
    for (let x = GX - SETTING; x <= GX + SETTING; x++) {
      const i = (y * SIZE + x) * 4;
      if ((x - GX) ** 2 + (y - GY) ** 2 > SETTING ** 2 || !outline[i + 3]) continue;
      const v = art.arrow.metal[(150 * SIZE + x) * 4] || 200;
      metal.set([v, v, v, 255], i);
    }
  const rim = render(
    gem(shape, 30, `fill="none" stroke="#f0f0f0" stroke-width="10" ${JOIN}`) +
      gem(shape, 30, `fill="none" stroke="#484848" stroke-width="4" ${JOIN}`),
  );
  return {
    outline,
    metal: over(metal, rim),
    gem: render(gem(shape, 30, 'fill="url(#shine)"'), SHINE),
  };
}

// ---------------------------------------------------------------------------------------------
// Gilded and Flat
// ---------------------------------------------------------------------------------------------

const ARROW = "M128,34 L206,196 L128,166 L50,196 Z";
const LEFT = "M128,34 L128,166 L50,196 Z";
const RIGHT = "M128,34 L206,196 L128,166 Z";
const BASE = 46; // the round base the gem sits on
const disc = (r: number, fill: string) => `<circle cx="${GX}" cy="${GY}" r="${r}" fill="${fill}"/>`;

function drawnOutline(shape: Shape): Uint8Array {
  const body = `<path d="${ARROW}" fill="#000" stroke="#000" stroke-width="44" ${JOIN}/>`;
  return render(shape === "arrow" ? body : body + disc(BASE + 16, "#000"));
}

const slope = (id: string, ends: string, from: string, to: string) =>
  `<linearGradient id="${id}" ${ends}><stop offset="0" stop-color="${from}"/>` +
  `<stop offset="1" stop-color="${to}"/></linearGradient>`;

/** Two facets in a darker rim; the gem sits in a round medallion. */
function gilded(shape: Shape): Layers {
  const set = shape !== "arrow";
  const rim = "#8c8c8c";
  const defs =
    SHINE +
    slope("l", 'x1="0" y1="0" x2="0.4" y2="1"', "#ffffff", "#c4c4c4") +
    slope("r", 'x1="1" y1="0" x2="0.6" y2="1"', "#b0b0b0", "#6a6a6a") +
    slope("m", 'x1="0" y1="0" x2="0" y2="1"', "#f4f4f4", "#8a8a8a");
  const metal = [
    set ? disc(BASE, rim) : "",
    `<path d="${ARROW}" fill="${rim}" stroke="${rim}" stroke-width="12" ${JOIN}/>`,
    `<path d="${LEFT}" fill="url(#l)"/><path d="${RIGHT}" fill="url(#r)"/>`,
    `<path d="M128,42 L128,160" stroke="#ffffff" stroke-opacity="0.8" stroke-width="3" ${JOIN}/>`,
    set ? disc(BASE - 7, "url(#m)") : "",
    set ? gem(shape, 27, `fill="#3c3c3c" stroke="#3c3c3c" stroke-width="5" ${JOIN}`) : "",
  ].join("");
  return {
    outline: drawnOutline(shape),
    metal: render(metal, defs),
    gem: set ? render(gem(shape, 27, 'fill="url(#shine)"'), SHINE) : undefined,
  };
}

/** One tone, the right half a little darker, no shine. */
function flat(shape: Shape): Layers {
  const set = shape !== "arrow";
  const tone = "#d6d6d6";
  const metal = [
    set ? disc(BASE, tone) : "",
    `<path d="${ARROW}" fill="${tone}" stroke="${tone}" stroke-width="12" ${JOIN}/>`,
    `<path d="${RIGHT}" fill="#000000" fill-opacity="0.16"/>`,
    set ? gem(shape, 26, `fill="#383838" stroke="#383838" stroke-width="8" ${JOIN}`) : "",
  ].join("");
  return {
    outline: drawnOutline(shape),
    metal: render(metal),
    gem: set ? render(gem(shape, 26, 'fill="#f2f2f2"')) : undefined,
  };
}

// ---------------------------------------------------------------------------------------------
// The cut stones of an arrow seen from the side
// ---------------------------------------------------------------------------------------------

/** Points on the rim of each shape, radius 1 round (0, 0), y down. The heart's and the teardrop's follow the curve. */
function rimOf(shape: Exclude<Shape, "arrow">): [number, number][] {
  const round = (n: number, r: number, cy: number, from = 0, to = 2 * Math.PI) =>
    Array.from({ length: n }, (_, i): [number, number] => {
      const a = from + ((to - from) * i) / n;
      return [r * Math.sin(a), cy - r * Math.cos(a)];
    });
  const mirror = (half: [number, number][]): [number, number][] => [
    ...half,
    ...half
      .slice(1, -1)
      .reverse()
      .map(([x, y]): [number, number] => [-x, y]),
  ];
  if (shape === "round") return round(12, 1, 0);
  if (shape === "teardrop")
    return mirror([
      [0, -1],
      [0.36, -0.42],
      [0.62, 0.17],
      [0.55, 0.68],
      [0.32, 0.92],
      [0, 1],
    ]);
  if (shape === "diamond")
    return mirror([
      [0, -1],
      [0.415, -0.5],
      [0.83, 0],
      [0.415, 0.5],
      [0, 1],
    ]);
  if (shape === "trillion")
    return mirror([
      [0, -1],
      [0.47, -0.14],
      [0.94, 0.72],
      [0.4, 0.72],
      [0, 0.72],
    ]);
  if (shape === "star")
    return mirror([
      [0, -1],
      [0.29, -0.3],
      [0.95, 0],
      [0.29, 0.3],
      [0, 1],
    ]);
  return mirror([
    [0, -0.5],
    [0.38, -0.81],
    [0.78, -0.5],
    [0.72, 0.1],
    [0.42, 0.62],
    [0, 1],
  ]);
}

function cut(shape: Exclude<Shape, "arrow">): Uint8Array {
  // The gem's own path is made for whole pixels round (GX, GY), so it is drawn large and brought back.
  const large = 1000;
  const path =
    shape === "round"
      ? "M0,-1 A1,1 0 0 1 0,1 A1,1 0 0 1 0,-1 Z"
      : GEM_PATHS[shape](1)
          .map((s) =>
            typeof s === "string"
              ? s.startsWith("A")
                ? `A ${BULB},${BULB} 0 0 1`
                : s
              : `${Math.round(s[0] * large) / large},${Math.round(s[1] * large) / large}`,
          )
          .join(" ");
  const middle: [number, number] = [
    0,
    { teardrop: 0.36, trillion: 0.15, heart: 0 }[shape as string] ?? 0,
  ];
  const reach = 1 / FIT;
  return render(
    cutSvg({ rim: rimOf(shape), middle, path }),
    "",
    SEAT_SIZE,
    `${-reach} ${-reach} ${2 * reach} ${2 * reach}`,
  );
}

// ---------------------------------------------------------------------------------------------
// All of them
// ---------------------------------------------------------------------------------------------

function draw(): Map<string, Uint8Array> {
  const art = Object.fromEntries(
    MODERN_ART.map((name) => {
      const file = decodePng(
        new Uint8Array(readFileSync(join(import.meta.dir, "art", `${name}.png`))),
      );
      return [name, split(file.rgba)];
    }),
  ) as Record<ModernArt, Required<Layers>>;
  const out = new Map<string, Uint8Array>([["clear", new Uint8Array(CLEAR_SIZE ** 2 * 4)]]);
  const put = (name: string, rgba: Uint8Array) => {
    const had = out.get(name);
    if (had && Buffer.compare(had, rgba) !== 0) throw new Error(`two different pictures: ${name}`);
    out.set(name, rgba);
  };
  put("spot", spot());
  for (const set of SETS) put(`seat-${set}-metal`, seat(set));
  for (const shape of SHAPES) if (shape !== "arrow") put(`cut-${shape}-gem`, cut(shape));
  for (const set of SETS)
    for (const shape of SHAPES) {
      const layers =
        set === "modern" ? modern(shape, art) : (set === "gilded" ? gilded : flat)(shape);
      put(outlineName(set, shape), layers.outline);
      put(`${set}-${shape}-metal`, layers.metal);
      if (layers.gem) put(`${set}-${shape}-gem`, layers.gem);
    }
  return out;
}

const widthOf = (rgba: Uint8Array) => Math.sqrt(rgba.length / 4);

/** Every shipped file that is not what this script draws. */
function check(): string[] {
  const problems: string[] = [];
  for (const [name, rgba] of draw()) {
    const file = decodePng(new Uint8Array(readFileSync(join(TEXTURES, `${name}.png`))));
    let off = file.width === widthOf(rgba) && file.height === file.width ? 0 : Infinity;
    if (off === 0)
      for (let i = 0; i < rgba.length; i += 4) {
        // A clear pixel has no color to compare.
        const same = [0, 1, 2, 3].every((k) => rgba[i + k] === file.rgba[i + k]);
        if (!same && (rgba[i + 3] || file.rgba[i + 3])) off++;
      }
    console.log(`${name}: ${off === 0 ? "the same" : `${off} pixels differ`}`);
    if (off > 0) problems.push(name);
  }
  return problems;
}

/** What the game shows on a map-like green: each arrow at half its size, and below it at 32 pixels. */
function sheet(path: string): void {
  const pictures = draw();
  const [tile, small] = [128, 32];
  const width = SHAPES.length * tile;
  const height = SETS.length * (tile + small + 8);
  const page = new Uint8Array(width * height * 4);
  for (let i = 0; i < page.length; i += 4) page.set([74, 79, 69, 255], i);
  const lay = (rgba: Uint8Array, tint: number[], left: number, top: number, size: number) => {
    const step = SIZE / size;
    for (let y = 0; y < size; y++)
      for (let x = 0; x < size; x++) {
        const sum = [0, 0, 0, 0];
        for (let v = 0; v < step; v++)
          for (let u = 0; u < step; u++) {
            const i = ((y * step + v) * SIZE + x * step + u) * 4;
            const a = (rgba[i + 3] as number) / 255 / step ** 2;
            for (let k = 0; k < 3; k++)
              sum[k] =
                (sum[k] as number) + (((rgba[i + k] as number) * (tint[k] as number)) / 255) * a;
            sum[3] = (sum[3] as number) + a;
          }
        const at = ((top + y) * width + left + x) * 4;
        for (let k = 0; k < 3; k++)
          page[at + k] = Math.round(
            (sum[k] as number) + (page[at + k] as number) * (1 - (sum[3] as number)),
          );
      }
  };
  SETS.forEach((set, row) => {
    SHAPES.forEach((shape, column) => {
      const top = row * (tile + small + 8);
      const layers: [string, number[]][] = [
        [outlineName(set, shape), [255, 255, 255]],
        [`${set}-${shape}-metal`, [255, 223, 145]],
        [`${set}-${shape}-gem`, [220, 20, 60]],
      ];
      for (const [name, tint] of layers) {
        const rgba = pictures.get(name);
        if (!rgba) continue;
        lay(rgba, tint, column * tile, top, tile);
        lay(rgba, tint, column * tile + (tile - small) / 2, top + tile, small);
      }
    });
  });
  writeFileSync(path, encodePng(width, height, page));
}

if (import.meta.main) {
  const [command, file] = process.argv.slice(2);
  if (command === "check") {
    const problems = check();
    if (problems.length > 0) {
      console.error(`${problems.length} arrow pictures are not what this script draws`);
      process.exit(1);
    }
    console.log("arrows check: OK");
  } else if (command === "sheet" && file) sheet(file);
  else if (command && command !== "sheet") {
    mkdirSync(command, { recursive: true });
    for (const [name, rgba] of draw())
      writeFileSync(join(command, `${name}.png`), packPng(widthOf(rgba), widthOf(rgba), rgba));
  } else {
    console.error("usage: bun tools/lustre-arrows/build.ts check | <folder> | sheet <file.png>");
    process.exit(1);
  }
}
