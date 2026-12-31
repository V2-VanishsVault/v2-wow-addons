#!/usr/bin/env bun
/**
 * The art of Lustre's festive decorations, drawn by code and our own work.
 *
 *   bun scripts/festive-textures.ts build    write addons/Lustre/Textures/festive/ and addons/Lustre/Festive/Layout.lua
 *   bun scripts/festive-textures.ts check    fail when a file is missing, stale, too many, or the budget is broken
 *   bun scripts/festive-textures.ts sheet    draw every holiday on frames into dist/sheets/festive.png
 *
 * Two files for each holiday, 256 x 128:
 *   <id>-strip    two strips of 64 that repeat along x: what lies along the upper edge, and four swags that hang from the
 *                 lower one
 *   <id>-bits     a cluster for a corner (128 x 128), a small one, two pieces that hang, and one that falls (64 x 64 each)
 * And for all: glow (a soft light), flame (two of them), lamps (the light of a lamp of a string, in four colors, for
 * a round one and for a drop) and glint (a star of light).
 *
 * They are not in Textures/Manifest.lua: addons/Lustre/Festive/Art.lua names them. Where things are in them, and where
 * their lights are, goes into Layout.lua, so that the numbers are written once.
 */
import {
  existsSync,
  mkdirSync,
  readdirSync,
  readFileSync,
  unlinkSync,
  writeFileSync,
} from "node:fs";
import { join, resolve } from "node:path";
import * as M from "./festive-motifs.ts";
import { blend, curve, hex, noise, Paper, type Point, type Rgb } from "./festive-paint.ts";
import type { Drawing } from "./frame-art-textures.ts";
import { decodePng, packPng } from "./png.ts";
import { clamp01, gauss, once, smoothstep } from "./texture-kit.ts";

const ADDON = resolve(import.meta.dir, "../addons/Lustre");
export const OUT = join(ADDON, "Textures", "festive");
export const LUA = join(ADDON, "Festive", "Layout.lua");
/** What all files together may take: 0.8 MiB. */
export const BUDGET = Math.floor(0.8 * 1024 * 1024);

/** In pixels of the files, from the upper left of a strip or cell. */
export const LAYOUT = {
  /** Where the frame's edge runs in the upper strip and in the lower one. */
  topEdge: 26,
  lowEdge: 5,
  swags: 4,
  sag: 15,
  /** The frame's corner in a cluster's cell of 128, and in a small one's of 64. */
  cluster: [46, 74],
  knot: [28, 32],
  /** Where a hanging piece is held in its cell of 64. */
  hang: [32, 3],
} as const;
const [EDGE, LOW] = [LAYOUT.topEdge, LAYOUT.lowEdge];
const [CX, CY] = LAYOUT.cluster;

/** A light: where, how wide its glow, its color, and whether a flame burns there. */
export type Lamp = readonly [x: number, y: number, size: number, color: string, flame?: number];
/** A lamp of a string: it is painted dark, and the game lights it. r: the radius of its glass. */
export type Bulb = readonly [x: number, y: number, r: number, color: number, drop?: boolean];
type Lamps = {
  top?: Lamp[];
  low?: Lamp[];
  cluster?: Lamp[];
  knot?: Lamp[];
  hang1?: Lamp[];
  hang2?: Lamp[];
};
type Look = {
  id: string;
  hem?: Rgb;
  top: (p: Paper) => void;
  low: (p: Paper) => void;
  cluster: (p: Paper) => void;
  knot: (p: Paper) => void;
  hang1: (p: Paper) => void;
  hang2: (p: Paper) => void;
  fall: (p: Paper) => void;
  lamps: Lamps;
  bulbs?: { top?: Bulb[]; low?: Bulb[] };
};

const swag = (k: number, t: number, more = 0): Point => [
  64 * (k + t),
  LOW + 2 + (LAYOUT.sag + more) * 4 * t * (1 - t),
];
const swagPath = (k: number, more = 0): Point[] =>
  Array.from({ length: 13 }, (_, i) => swag(k, i / 12, more));
const wave = (from: number, to: number, y: number, high: number, turns: number, off = 0): Point[] =>
  Array.from({ length: 133 }, (_, i): Point => {
    const x = from + ((to - from) * i) / 132;
    return [x, y + high * Math.sin(((x + off) / 256) * 2 * Math.PI * turns)];
  });
const hook = (p: Paper, to: number, c = hex("c9a04a")) =>
  M.cord(
    p,
    [
      [32, 2],
      [32, to],
    ],
    0.8,
    c,
  );

const [RED, GOLD, BLUE, GREEN] = [hex("e8202c"), hex("ffbe2e"), hex("2f7dff"), hex("22b84a")];
/** The colors of the lamps, as their glass and as their light. */
const LIGHTS: readonly (readonly [Rgb, Rgb])[] = [
  [RED, hex("ff2a1a")],
  [GOLD, hex("ffb01e")],
  [GREEN, hex("1fe05a")],
  [BLUE, hex("2f8bff")],
];
const glassOf = (color: number): Rgb => LIGHTS[color]?.[0] ?? RED;
/** Two lamps in each swag. */
const strung = Array.from({ length: 8 }, (_, i): Bulb => {
  const [x, y] = swag(Math.floor(i / 2), i % 2 ? 0.74 : 0.26);
  return [x, y, 5, i % 4, true];
});
/** Fairy lights in the garland. */
const fairy = [10, 41, 77, 93, 125, 165, 206, 219, 248].map(
  (x, i): Bulb => [x, EDGE + (i % 2 ? 7 : -7), 4.6, (i * 3 + 1) % 4],
);

const winterveil: Look = {
  id: "winterveil",
  top(p) {
    M.fir(p, wave(-4, 260, EDGE, 2.4, 3), 14, 3, 0.42);
    for (const [x, y, c] of [
      [22, 24, RED],
      [62, 29, GOLD],
      [104, 23, RED],
      [146, 29, RED],
      [186, 23, GOLD],
      [232, 28, RED],
    ] as const)
      if (c === GOLD) M.bauble(p, x, y + 1, 6, c);
      else
        for (const [dx, dy] of [
          [-3, 1],
          [3.4, 0],
          [0.4, 5],
        ] as const)
          M.berry(p, x + dx, y + dy, 3.3);
    for (const [x, y, r, color] of fairy) M.globe(p, x, y, r, glassOf(color));
  },
  low(p) {
    for (let k = 0; k < 4; k++) M.cord(p, swagPath(k), 1, hex("2f6b43"));
    for (const [x, y, r, color] of strung) M.bulb(p, x, y, r, glassOf(color));
  },
  cluster(p) {
    M.fir(p, curve([CX + 4, CY], [84, 66], [105, 71]), 17, 4, 1.5);
    M.fir(p, curve([CX, CY], [36, 88], [38, 104]), 16, 5, 1.5);
    M.fir(p, curve([CX, CY], [32, 64], [20, 61]), 15, 6, 1.4);
    M.holly(p, CX + 4, CY - 4, -0.42, 47);
    M.holly(p, CX - 2, CY - 6, -2.35, 41, -0.06);
    M.holly(p, CX + 2, CY + 2, 0.95, 40, -0.05);
    M.bow(p, CX + 2, CY + 5, 27, hex("cf1626"));
    for (const [x, y, r] of [
      [-9, -10, 6.4],
      [3, -14, 6.8],
      [11, -7, 5.8],
    ] as const)
      M.berry(p, CX + x, CY + y, r);
  },
  knot(p) {
    M.holly(p, 28, 31, -0.2, 32);
    M.holly(p, 28, 31, 2.7, 25, -0.06);
    M.holly(p, 28, 32, 1.35, 26, -0.05);
    for (const [x, y] of [
      [24, 29],
      [32, 28],
      [28, 36],
    ] as const)
      M.berry(p, x, y, 4.7);
  },
  hang1(p) {
    hook(p, 20);
    M.bauble(p, 32, 38, 16, hex("d0142a"), hex("ffd77a"));
  },
  hang2(p) {
    hook(p, 14);
    M.star(p, 32, 31, 19);
  },
  fall(p) {
    M.bauble(p, 32, 34, 15, hex("2458c8"), hex("e8eefc"));
  },
  lamps: {},
  bulbs: {
    top: fairy,
    low: strung.map(([x, y, r, color]) => [x, y + 2 * r, r, color, true]),
  },
};

const hallowsend: Look = {
  id: "hallowsend",
  top(p) {
    for (const x of [28, 92, 160, 224])
      M.web(p, x, EDGE - 1, 0.12, Math.PI - 0.12, 25 + (x % 5), 7);
    M.thorn(
      p,
      wave(-4, 260, EDGE - 1, 3, 4, 20).filter((_, i) => i % 4 === 0),
      2.9,
      7,
    );
    for (const [x, turn, k] of [
      [50, -0.7, 0],
      [118, 2.4, 1],
      [190, -0.4, 0],
      [246, 2.2, 1],
    ] as const)
      M.lobed(p, x, EDGE - 2, turn, 10, "maple", k ? hex("a8330f") : hex("d6731a"), hex("ecb040"));
  },
  low(p) {
    for (let k = 0; k < 4; k++) {
      const across = [1, 2, 3, 4, 5].map((i) => [
        swag(k, 0.5 + (i - 3) * 0.13, -14),
        swag(k, 0.5 + (i - 3) * 0.17, 2),
      ]);
      M.silk(p, [swagPath(k, -7), swagPath(k, 2), ...across], 0.62);
    }
  },
  cluster(p) {
    M.web(p, CX, CY + 1, 0.05, Math.PI / 2 + 0.2, 50, 6);
    M.candle(p, CX - 30, CY + 4, 6.6, 36);
    M.candle(p, CX + 45, CY + 4, 6, 27);
    M.lobed(p, CX - 19, CY + 6, 2.5, 13, "maple", hex("a8330f"), hex("e8a53a"));
    M.lobed(p, CX + 34, CY + 4, 0.5, 13, "maple", hex("c85a14"), hex("f0c050"));
    M.pumpkin(p, CX + 7, CY + 7, 27, true);
  },
  knot(p) {
    M.web(p, 28, 33, 0.1, 1.9, 27, 5);
    M.lobed(p, 40, 34, 0.5, 9, "maple", hex("a8330f"), hex("e8a53a"));
    M.pumpkin(p, 28, 38, 17, true);
  },
  hang1(p) {
    p.line(
      [
        [32, 2],
        [32, 32],
      ],
      0.6,
      hex("dfe3ea"),
      { shine: 0, ambient: 0.7, shadow: 0 },
    );
    M.spider(p, 32, 39, 8.6);
  },
  hang2(p) {
    p.line(
      [
        [32, 2],
        [32, 24],
      ],
      0.6,
      hex("dfe3ea"),
      { shine: 0, ambient: 0.7, shadow: 0 },
    );
    M.bat(p, 32, 34, 12.5);
  },
  fall(p) {
    M.lobed(p, 28, 36, -0.7, 19, "maple", hex("c2500f"), hex("f0b23c"));
  },
  lamps: {
    cluster: [
      [CX - 30, CY - 41, 34, "ffb14a", 19],
      [CX + 45, CY - 31, 30, "ffb14a", 17],
      [CX + 9, CY - 10, 64, "ff8a1e"],
    ],
    knot: [[28, 27, 38, "ff8a1e"]],
  },
};

const lunar: Look = {
  id: "lunar",
  top(p) {
    for (const half of [0, 1])
      p.line(
        wave(-4, 260, EDGE, 3.3, 8, half * 16),
        3,
        (t, v) =>
          blend(
            half ? hex("c9141f") : hex("e8a92a"),
            half ? hex("ff5a40") : hex("ffe08a"),
            0.5 - 0.5 * v * Math.cos(t * 50),
          ),
        { shine: 0.5, gloss: 10 },
      );
    for (const [x, y, r, c] of [
      [30, 22, 10, "ff9dbb"],
      [47, 31, 7.4, "ffc4d6"],
      [112, 30, 9, "ffb0c8"],
      [160, 22, 10.5, "ff9dbb"],
      [177, 31, 7, "ffc4d6"],
      [232, 27, 8.4, "ffb0c8"],
    ] as const) {
      M.plain(p, x + r * 0.5, y + 1, 0.5, r * 1.3, hex("5a9a48"));
      M.blossom(p, x, y, r, x, hex(c));
    }
  },
  low(p) {
    for (let k = 0; k < 4; k++) M.cord(p, swagPath(k), 1.3, hex("f0b83c"), hex("b81c22"));
    for (let k = 0; k < 4; k++) M.lantern(p, ...swag(k, 0.5), 9, false);
  },
  cluster(p) {
    const twig = (path: Point[], half: number) =>
      p.line(
        path,
        (t) => half * (1 - 0.6 * t),
        (t, v) => blend(hex("4a2f22"), hex("8a6248"), noise(t * 30, v * 2)),
        { shine: 0.1 },
      );
    twig(curve([20, 92], [46, 66], [118, 54]), 3.4);
    twig(curve([52, 72], [66, 44], [60, 22]), 2.4);
    twig(curve([82, 62], [96, 48], [104, 32]), 1.9);
    M.lantern(p, CX - 6, CY + 1, 15.5);
    for (const [x, y, r, c] of [
      [60, 26, 10, "ffc4d6"],
      [103, 34, 9, "ffb0c8"],
      [114, 55, 9.5, "ff9dbb"],
      [84, 58, 12.5, "ff9dbb"],
      [66, 47, 11, "ffb0c8"],
      [49, 66, 14, "ffc4d6"],
      [26, 78, 9.5, "ff9dbb"],
    ] as const)
      M.blossom(p, x, y, r, x * 0.7, hex(c));
  },
  knot(p) {
    M.plain(p, 30, 34, 0.4, 25, hex("5a9a48"));
    M.plain(p, 26, 34, 2.4, 22, hex("4d8c40"));
    M.coin(p, 34, 41, 9.5);
    M.blossom(p, 27, 28, 14, 0.5, hex("ff9dbb"));
    M.blossom(p, 44, 28, 9, 1.2, hex("ffc4d6"));
  },
  hang1(p) {
    hook(p, 7);
    M.lantern(p, 32, 8, 15.5);
  },
  hang2(p) {
    hook(p, 12, RED);
    for (let i = -3; i <= 3; i++)
      p.line(
        [
          [32 + i * 0.8, 36],
          [32 + i * 1.8, 58],
        ],
        0.95,
        i % 2 ? hex("c8161f") : hex("ff5b3c"),
        { shadow: 0.15 },
      );
    M.coin(p, 32, 25, 13);
  },
  fall(p) {
    M.petal(p, 16, 40, -0.5, 34, hex("ffa6c2"));
  },
  lamps: {
    low: [0, 1, 2, 3].map((k): Lamp => [64 * k + 32, LOW + 2 + LAYOUT.sag + 10, 34, "ff7a3a"]),
    cluster: [[CX - 6, CY + 19, 56, "ff7a3a"]],
    hang1: [[32, 26, 50, "ff7a3a"]],
  },
};

const [ROSE, PINK, BLUSH] = [hex("d2122e"), hex("ff7da6"), hex("ffd0dc")];
const love: Look = {
  id: "love",
  top(p) {
    M.ribbon(p, wave(-4, 260, EDGE, 4, 4), 4.4, PINK, 8);
    for (const [x, c, r] of [
      [24, ROSE, 11],
      [88, BLUSH, 9.5],
      [152, ROSE, 11],
      [216, PINK, 10],
    ] as const) {
      M.plain(p, x + 4, EDGE + 2, 0.35, r * 1.9);
      M.plain(p, x - 4, EDGE + 1, Math.PI - 0.3, r * 1.8);
      M.rose(p, x, EDGE, r, x, c);
    }
  },
  low(p) {
    for (let k = 0; k < 4; k++)
      M.ribbon(p, swagPath(k), 2.2, k % 2 ? hex("ff9fbd") : hex("e0355a"), 2);
    for (let k = 0; k < 4; k++) {
      const [x, y] = swag(k, 0.5);
      M.cord(
        p,
        [
          [x, y],
          [x, y + 8],
        ],
        0.8,
        hex("f0b83c"),
      );
      M.heart(p, x, y + 17, 10.5, k % 2 ? ROSE : PINK);
    }
  },
  cluster(p) {
    M.ribbon(p, curve([CX, CY], [30, 86], [44, 104], [24, 124]), (t) => 5 + 2 * t, PINK, 2);
    M.ribbon(p, curve([CX + 4, CY], [70, 84], [56, 102], [74, 122]), (t) => 5 + 2 * t, PINK, 2);
    for (const [turn, long] of [
      [-0.25, 50],
      [-1.1, 42],
      [-2.5, 44],
      [2.75, 42],
      [0.5, 46],
    ] as const)
      M.plain(p, CX + 2, CY - 4, turn, long, hex("33823c"), 0.32);
    M.rose(p, CX + 30, CY - 6, 17, 0.4, PINK);
    M.rose(p, CX - 18, CY - 2, 16, 1.7, BLUSH);
    M.rose(p, CX + 5, CY - 9, 23, 0.9, ROSE);
  },
  knot(p) {
    for (const [turn, long] of [
      [0.1, 30],
      [-2.6, 25],
      [1.9, 24],
    ] as const)
      M.plain(p, 28, 32, turn, long, hex("33823c"), 0.34);
    M.rose(p, 29, 31, 15.5, 0.6, ROSE);
  },
  hang1(p) {
    hook(p, 18);
    M.heart(p, 32, 34, 20, ROSE);
  },
  hang2(p) {
    hook(p, 14);
    M.heart(p, 32, 29, 15, PINK);
    M.cord(
      p,
      [
        [32, 42],
        [32, 48],
      ],
      0.8,
      hex("f0b83c"),
    );
    M.heart(p, 32, 54, 8, ROSE);
  },
  fall(p) {
    M.petal(p, 15, 40, -0.4, 35, hex("e0203f"));
  },
  lamps: {},
};

const DYES: readonly M.Dye[] = [
  { base: hex("5fc4e8"), band: hex("fff4d0"), dots: hex("ff7fa8"), kind: 0 },
  { base: hex("ff92b4"), band: hex("fff6dc"), dots: hex("8a6be0"), kind: 1 },
  { base: hex("ffd75a"), band: hex("fff8e8"), dots: hex("4fb86a"), kind: 2 },
  { base: hex("a98bf0"), band: hex("ffe58a"), dots: hex("ffffff"), kind: 0 },
];
const dye = (i: number): M.Dye => DYES[i % DYES.length] as M.Dye;
const noblegarden: Look = {
  id: "noblegarden",
  top(p) {
    M.grass(p, -4, 260, EDGE + 2, 17, 11, 0.95);
    for (const [x, c, lean] of [
      [44, "ff5f8a", 2],
      [126, "ffb02e", -2],
      [206, "b070f0", 2],
    ] as const)
      M.tulip(p, x, EDGE + 2, 17, hex(c), lean);
    for (const [x, i] of [
      [84, 0],
      [172, 1],
      [246, 2],
    ] as const)
      M.egg(p, x, EDGE - 4, 9, dye(i), x % 2 ? 0.3 : -0.25);
    M.grass(p, -4, 260, EDGE + 3, 7, 12, 0.7);
    for (const [x, y, r] of [
      [20, 24, 8.5],
      [64, 27, 6.5],
      [106, 25, 8],
      [150, 26, 7],
      [188, 25, 8],
      [226, 27, 6.6],
    ] as const)
      M.daisy(p, x, y, r);
  },
  low(p) {
    const colors = ["8fd6f2", "ffa9c4", "ffe07a", "bfa6f6"];
    for (let k = 0; k < 4; k++) M.ribbon(p, swagPath(k), 2.3, hex(colors[k] ?? "ffffff"), 2);
    for (let k = 0; k < 4; k++) {
      const [x, y] = swag(k, 0.5);
      M.cord(
        p,
        [
          [x, y],
          [x, y + 6],
        ],
        0.8,
        hex("fff0c0"),
      );
      M.egg(p, x, y + 16, 11, dye(k + 1));
    }
    for (let k = 0; k < 4; k++) M.daisy(p, 64 * k + 1, LOW + 3, 7);
  },
  cluster(p) {
    M.grass(p, 8, 122, CY + 6, 34, 21, 1.1);
    M.tulip(p, 16, CY + 6, 44, hex("ff5f8a"), -4);
    M.tulip(p, 98, CY + 6, 47, hex("ffb02e"), 5);
    M.egg(p, 32, CY - 10, 19, dye(0), -0.28);
    M.egg(p, 81, CY - 9, 18, dye(2), 0.3);
    M.egg(p, 57, CY - 12, 22, dye(1), 0.06);
    M.grass(p, 8, 118, CY + 9, 15, 22, 1);
    M.daisy(p, 17, CY + 3, 11);
    M.daisy(p, 102, CY + 3, 12);
    M.daisy(p, 43, CY + 9, 9, hex("ffd9e6"));
  },
  knot(p) {
    M.grass(p, 8, 54, 38, 17, 31, 1);
    M.egg(p, 30, 28, 13.5, dye(1), 0.15);
    M.grass(p, 8, 54, 40, 8, 32, 1);
    M.daisy(p, 15, 35, 9);
    M.daisy(p, 47, 36, 8, hex("ffd9e6"));
  },
  hang1(p) {
    hook(p, 14, hex("ffa9c4"));
    M.egg(p, 32, 37, 20, dye(3));
    M.bow(p, 32, 16, 13, hex("ff7da6"));
  },
  hang2(p) {
    hook(p, 14, hex("8fd6f2"));
    M.egg(p, 32, 37, 20, dye(2));
    M.bow(p, 32, 16, 13, hex("4aa9d8"));
  },
  fall(p) {
    M.petal(p, 16, 40, -0.5, 34, hex("ffd3e2"));
  },
  lamps: {},
};

const FLAMES = [hex("f4511e"), hex("ff9a1f"), hex("ffc93a"), hex("e23a1c")] as const;
const midsummer: Look = {
  id: "midsummer",
  top(p) {
    for (let i = 0; i < 26; i++) {
      const x = i * 10 + 2;
      M.plain(
        p,
        x,
        EDGE + (i % 3) - 1,
        i % 2 ? -0.75 : 0.6,
        17,
        i % 3 ? hex("4c8f3a") : hex("6fae3f"),
        0.27,
      );
    }
    [18, 50, 84, 116, 148, 180, 212, 242].forEach((x, i) => {
      M.marigold(p, x, EDGE + (i % 2 ? 2.4 : -1.6), i % 2 ? 9 : 11.5, FLAMES[i % 4] as Rgb, i);
    });
  },
  low(p) {
    for (let k = 0; k < 4; k++) M.cord(p, swagPath(k), 1.3, hex("ff9a1f"), hex("b3301a"));
    for (let k = 0; k < 4; k++) M.lamp(p, ...swag(k, 0.5), 10.5);
    for (let k = 0; k < 4; k++)
      M.marigold(p, 64 * k + 1, LOW + 4, 7.5, FLAMES[(k + 1) % 4] as Rgb, k + 40);
  },
  cluster(p) {
    M.torch(p, CX + 8, CY + 44, 88, -Math.PI / 2 - 0.12);
    for (const [turn, long] of [
      [0.15, 48],
      [-0.4, 40],
      [2.9, 40],
      [-2.6, 34],
      [1.1, 38],
      [2.2, 38],
    ] as const)
      M.plain(p, CX + 3, CY + 8, turn, long, hex("4c8f3a"), 0.27);
    M.marigold(p, CX + 29, CY + 3, 14, FLAMES[2], 51);
    M.marigold(p, CX - 19, CY + 6, 14, FLAMES[1], 52);
    M.marigold(p, CX + 5, CY + 10, 18, FLAMES[0], 53);
  },
  knot(p) {
    for (const [turn, long] of [
      [0.1, 29],
      [-0.7, 23],
      [2.8, 24],
      [1.7, 22],
    ] as const)
      M.plain(p, 28, 32, turn, long, hex("4c8f3a"), 0.3);
    M.marigold(p, 41, 34, 9.5, FLAMES[2], 61);
    M.marigold(p, 26, 31, 14, FLAMES[0], 62);
  },
  hang1(p) {
    hook(p, 14);
    M.lamp(p, 32, 13, 19);
  },
  hang2(p) {
    hook(p, 12);
    M.sun(p, 32, 33, 21);
  },
  fall(p) {
    M.petal(p, 15, 40, -0.4, 35, hex("ff8a1e"));
  },
  lamps: {
    low: [0, 1, 2, 3].map((k): Lamp => [64 * k + 32, LOW + 2 + LAYOUT.sag + 9, 36, "ffa03a"]),
    cluster: [[43.5, 14, 66, "ff9a35", 36]],
    hang1: [[32, 28, 34, "ff8a2a"]],
  },
};

const FLAGS = [
  [hex("2f63c8"), hex("f4ecd8")],
  [hex("f0b83c"), hex("9c2a1c")],
  [hex("c3282c"), hex("ffd873")],
  [hex("f1ead8"), hex("2f63c8")],
] as const;
const [HOP, HOP2] = [hex("3f8b38"), hex("7dbb4a")];
const brewfest: Look = {
  id: "brewfest",
  top(p) {
    p.line(wave(-4, 260, EDGE, 3, 4), 1.4, hex("7d8f3c"));
    for (let i = 0; i < 9; i++)
      M.lobed(p, i * 28.5 + 6, EDGE + (i % 2 ? 1 : -1), i % 2 ? 0.7 : -0.8, 11, "hop", HOP, HOP2);
    for (const x of [20, 62, 108, 150, 194, 236])
      M.hop(p, x, EDGE - 5, 6.6, Math.PI / 2 + (x % 3) * 0.3 - 0.3);
  },
  low(p) {
    for (let k = 0; k < 4; k++) M.cord(p, swagPath(k, -7), 1.2, hex("d9b679"));
    for (let k = 0; k < 4; k++)
      [0.2, 0.5, 0.8].forEach((t, i) => {
        const [c, mark] = FLAGS[(k * 3 + i) % 4] as (typeof FLAGS)[number];
        const [x, y] = swag(k, t, -7);
        M.pennant(p, x, y, 17, 27, c, mark);
      });
  },
  cluster(p) {
    M.wheat(p, CX - 12, CY + 4, -1.95, 46, 71);
    M.wheat(p, CX - 12, CY + 4, -1.65, 46, 72);
    M.wheat(p, CX - 12, CY + 4, -2.25, 34, 73);
    M.lobed(p, CX + 40, CY + 2, 0.3, 19, "hop", HOP, HOP2);
    M.lobed(p, CX - 16, CY + 6, 2.6, 19, "hop", HOP, HOP2);
    M.mug(p, CX + 6, CY + 6, 24);
    M.lobed(p, CX + 2, CY + 8, 1.2, 15, "hop", HOP, HOP2);
    M.hop(p, CX + 34, CY - 4, 11, 1.2);
    M.hop(p, CX - 20, CY, 11, 1.9);
    M.hop(p, CX - 5, CY + 5, 10, 1.5);
  },
  knot(p) {
    M.lobed(p, 30, 30, 0.2, 17, "hop", HOP, HOP2);
    M.lobed(p, 26, 30, 2.6, 15, "hop", HOP, HOP2);
    M.hop(p, 38, 27, 8.6, 1.1);
    M.hop(p, 22, 27, 8.6, 1.9);
  },
  hang1(p) {
    hook(p, 20, hex("d9b679"));
    M.pretzel(p, 32, 36, 19);
  },
  hang2(p) {
    hook(p, 14, hex("7d8f3c"));
    M.lobed(p, 32, 15, 0.5, 13, "hop", HOP, HOP2);
    M.lobed(p, 32, 15, 2.7, 13, "hop", HOP, HOP2);
    M.hop(p, 32, 20, 13);
  },
  fall(p) {
    M.lobed(p, 28, 36, -0.7, 19, "hop", HOP, HOP2);
  },
  lamps: {},
};

const AUTUMN = [
  [hex("b8280f"), hex("f0782a")],
  [hex("e08a18"), hex("ffd45a")],
  [hex("8a4a1c"), hex("d99a4a")],
  [hex("cf4a12"), hex("ffae3a")],
] as const;
const harvest: Look = {
  id: "harvest",
  top(p) {
    p.line(wave(-4, 260, EDGE, 2.5, 4), 1.4, hex("6b4a2a"));
    for (let i = 0; i < 16; i++) {
      const [c, c2] = AUTUMN[(i * 3) % 4] as (typeof AUTUMN)[number];
      const turn = [-0.5, 0.9, -2.5, 2.3][i % 4] as number;
      M.lobed(
        p,
        i * 16 + 6,
        EDGE + ((i * 7) % 5) - 2,
        turn,
        i % 3 ? 11.5 : 10,
        i % 4 === 1 ? "oak" : "maple",
        c,
        c2,
      );
    }
    for (const x of [36, 122, 206])
      for (const [dx, dy] of [
        [-3, 0],
        [3, 1],
        [0, 5],
      ] as const)
        M.berry(p, x + dx, EDGE + dy, 3.1, hex("c22218"));
    M.acorn(p, 80, EDGE + 2, 6, 0.3);
    M.acorn(p, 164, EDGE + 2, 6, -0.3);
  },
  low(p) {
    for (let k = 0; k < 4; k++) M.cord(p, swagPath(k, -3), 1.2, hex("c79a5a"));
    for (let k = 0; k < 4; k++)
      [0.22, 0.5, 0.78].forEach((t, i) => {
        const [c, c2] = AUTUMN[(k + i * 2 + 1) % 4] as (typeof AUTUMN)[number];
        const [x, y] = swag(k, t, -3);
        if (i === 1) M.acorn(p, x, y + 9, 6.4);
        else M.lobed(p, x, y + 5, Math.PI / 2 + (i - 1) * 0.25, 11, "maple", c, c2);
      });
  },
  cluster(p) {
    for (const [turn, long, seed] of [
      [-2.35, 37, 81],
      [-1.95, 46, 82],
      [-1.6, 48, 83],
      [-1.22, 48, 84],
      [-0.85, 48, 85],
    ] as const)
      M.wheat(p, CX - 2, CY + 10, turn, long, seed);
    M.lobed(p, CX + 34, CY + 2, 0.15, 21, "maple", ...(AUTUMN[0] as [Rgb, Rgb]));
    M.lobed(p, CX - 22, CY + 4, 2.8, 19, "maple", ...(AUTUMN[1] as [Rgb, Rgb]));
    M.lobed(p, CX + 22, CY + 8, 1, 14, "oak", ...(AUTUMN[2] as [Rgb, Rgb]));
    M.pumpkin(p, CX + 16, CY + 7, 21, false);
    M.lobed(p, CX - 12, CY + 5, 1.7, 17, "maple", ...(AUTUMN[3] as [Rgb, Rgb]));
    M.acorn(p, CX - 14, CY - 3, 8.5, -0.5);
    M.berry(p, CX - 1, CY + 2, 4.6, hex("c22218"));
    M.berry(p, CX - 4, CY + 9, 4.6, hex("c22218"));
  },
  knot(p) {
    M.lobed(p, 31, 31, 0.1, 17, "maple", ...(AUTUMN[0] as [Rgb, Rgb]));
    M.lobed(p, 25, 31, 2.7, 15, "maple", ...(AUTUMN[1] as [Rgb, Rgb]));
    M.lobed(p, 28, 33, 1.4, 13, "oak", ...(AUTUMN[2] as [Rgb, Rgb]));
    M.acorn(p, 28, 28, 7.5, 0.3);
  },
  hang1(p) {
    hook(p, 14, hex("c79a5a"));
    M.lobed(p, 32, 26, Math.PI / 2, 24, "maple", ...(AUTUMN[3] as [Rgb, Rgb]));
  },
  hang2(p) {
    hook(p, 14, hex("c79a5a"));
    M.lobed(p, 32, 14, 0.5, 12, "oak", ...(AUTUMN[2] as [Rgb, Rgb]));
    M.lobed(p, 32, 14, 2.6, 12, "oak", ...(AUTUMN[0] as [Rgb, Rgb]));
    M.acorn(p, 24, 32, 11, -0.2);
    M.acorn(p, 42, 34, 10, 0.25);
  },
  fall(p) {
    M.lobed(p, 28, 36, -0.7, 19, "maple", hex("cf4a12"), hex("ffc04a"));
  },
  lamps: {},
};

export const LOOKS: readonly Look[] = [
  winterveil,
  hallowsend,
  lunar,
  love,
  noblegarden,
  midsummer,
  brewfest,
  harvest,
];

/** Cells side by side in one file. */
function atlas(
  w: number,
  h: number,
  cells: readonly { x: number; y: number; p: Paper; hem?: Rgb }[],
) {
  const out = new Uint8Array(w * h * 4);
  for (const { x, y, p, hem } of cells) {
    const px = p.finish(hem);
    for (let j = 0; j < p.h; j++)
      out.set(px.subarray(j * p.w * 4, (j + 1) * p.w * 4), ((y + j) * w + x) * 4);
  }
  return out;
}
const painted = (w: number, h: number, paint: (p: Paper) => void, wrap = false): Paper => {
  const p = new Paper(w, h, wrap);
  paint(p);
  return p;
};

const pictures = (look: Look): Drawing[] => [
  {
    name: `${look.id}-strip`,
    w: 256,
    h: 128,
    pixels: once(() =>
      atlas(256, 128, [
        { x: 0, y: 0, p: painted(256, 64, look.top, true), hem: look.hem },
        { x: 0, y: 64, p: painted(256, 64, look.low, true), hem: look.hem },
      ]),
    ),
  },
  {
    name: `${look.id}-bits`,
    w: 256,
    h: 128,
    pixels: once(() =>
      atlas(256, 128, [
        { x: 0, y: 0, p: painted(128, 128, look.cluster), hem: look.hem },
        { x: 128, y: 0, p: painted(64, 64, look.knot), hem: look.hem },
        { x: 192, y: 0, p: painted(64, 64, look.hang1), hem: look.hem },
        { x: 128, y: 64, p: painted(64, 64, look.hang2), hem: look.hem },
        { x: 192, y: 64, p: painted(64, 64, look.fall), hem: look.hem },
      ]),
    ),
  },
];

/** A picture from a color and an alpha at each point. */
const light = (
  name: string,
  w: number,
  h: number,
  at: (x: number, y: number) => [Rgb, number],
): Drawing => ({
  name,
  w,
  h,
  pixels: once(() => {
    const out = new Uint8Array(w * h * 4);
    for (let y = 0; y < h; y++)
      for (let x = 0; x < w; x++) {
        const [c, a] = at(x + 0.5, y + 0.5);
        const shown = Math.round(255 * clamp01(a));
        if (shown) out.set([...c.map((v) => Math.round(255 * clamp01(v))), shown], (y * w + x) * 4);
      }
    return out;
  }),
});
/** A soft light, white: the game gives it the color and adds it to what is there. */
const glow = light("glow", 64, 64, (x, y) => {
  const d = Math.hypot(x - 32, y - 32) / 32;
  return [[1, 1, 1], (0.62 * gauss(d, 0.3) + 0.38 * gauss(d, 0.12)) * smoothstep(1, 0.72, d)];
});
/** Two flames, each with its foot at 32, 58 of its cell: they take turns. */
const flame = light("flame", 128, 64, (px, y) => {
  const i = Math.floor(px / 64);
  const up = (58 - y) / 52;
  if (up < -0.05 || up > 1) return [[1, 1, 1], 0];
  const sway =
    (i ? -1 : 1) * 5 * up * up * Math.sin(up * 4.2 + i) + 2.4 * (noise(up * 6 + 3, i * 9) - 0.5);
  const half = 13.5 * Math.sin(Math.PI * clamp01(up + 0.05) ** 0.62) ** 0.9 * (1 - 0.32 * up);
  const d = Math.abs(px - i * 64 - 32 - sway) / Math.max(0.6, half);
  const core = clamp01(1.12 - d * 1.05 - up * 0.72);
  const c = blend(
    blend(hex("ff5a12"), hex("ffb52a"), smoothstep(0.02, 0.4, core)),
    hex("fffbe0"),
    smoothstep(0.35, 0.8, core),
  );
  // Blue at the wick.
  const wick = gauss(up, 0.07) * smoothstep(1, 0.4, d);
  return [
    blend(c, hex("5a7dff"), 0.5 * wick),
    smoothstep(1.08, 0.62, d) * smoothstep(-0.04, 0.07, up) * smoothstep(1, 0.82, up),
  ];
});

/**
 * Lamps that are lit, one for each of LIGHTS: above round ones, below drops, each in the middle of its cell of 64. It
 * covers the dark glass, and its light lies round it. Laid down as it is, not added: so it also shows on snow.
 */
export const LAMP = 9;
const lamps = light("lamps", 256, 128, (px, py) => {
  const [i, drop] = [Math.floor(px / 64), py > 64];
  const [x, y] = [px - i * 64 - 32, (py % 64) - 32];
  const c = LIGHTS[i]?.[1] ?? RED;
  const pale = blend(c, [1, 1, 1], 0.3);
  const [wide, tall] = drop ? [0.86, 1.35] : [1, 1];
  const d = Math.hypot(x / wide, y / tall) / LAMP;
  const far = Math.hypot(x, y / (drop ? 1.15 : 1)) / 32;
  // The wire in it, white; then its color; at the edge of the glass the color is full.
  const inside = blend(
    blend(pale, [1, 1, 0.96], gauss(d, 0.42)),
    c,
    0.75 * smoothstep(0.55, 1.05, d),
  );
  const glass = smoothstep(1.14, 0.98, d);
  const round = (0.74 * gauss(far, 0.3) + 0.2 * gauss(far, 0.55)) * smoothstep(1, 0.7, far);
  const a = glass + (1 - glass) * round;
  return [a > 0 ? blend(blend(c, pale, 0.5 * gauss(d, 1.3)), inside, glass / a) : c, a];
});
/** A star of light: four long rays, four short ones. */
const glint = light("glint", 64, 64, (px, py) => {
  const [x, y] = [Math.abs(px - 32) / 31, Math.abs(py - 32) / 31];
  const ray = (along: number, off: number, long: number, thin: number) =>
    clamp01(1 - along / long) ** 1.6 * gauss(off, thin * (1.1 - along / long));
  const [p, q] = [(x + y) / Math.SQRT2, Math.abs(x - y) / Math.SQRT2];
  const a =
    Math.max(ray(x, y, 1, 0.05), ray(y, x, 1, 0.05)) +
    0.5 * ray(p, q, 0.5, 0.045) +
    0.9 * gauss(Math.hypot(x, y), 0.09);
  return [[1, 1, 1], a];
});

export const DRAWINGS: readonly Drawing[] = [...LOOKS.flatMap(pictures), glow, flame, lamps, glint];

/** The same numbers for the Lua. */
export function layout(): string {
  const list = (values: readonly (number | string)[]) => `{ ${values.join(", ")} }`;
  const lines = [
    "-- Written by scripts/festive-textures.ts: do not edit. Where things are in the pictures of Textures/festive/, in",
    "-- pixels from the upper left of a strip or cell. A light: x, y, how wide it glows, red, green, blue, and how tall its",
    "-- flame is, if one burns there. A bulb: x, y, the radius of its glass, its column in lamps.png, and 1 for a drop.",
    "local _, ns = ...",
    "if not ns.me then",
    "    return",
    "end",
    "",
    "ns.FestiveLayout = {",
    `    topEdge = ${LAYOUT.topEdge},`,
    `    lowEdge = ${LAYOUT.lowEdge},`,
    `    swags = ${LAYOUT.swags},`,
    `    sag = ${LAYOUT.sag},`,
    `    cluster = ${list(LAYOUT.cluster)},`,
    `    knot = ${list(LAYOUT.knot)},`,
    `    hang = ${list(LAYOUT.hang)},`,
    `    lamp = ${LAMP},`,
    "    lights = {",
  ];
  const short = (v: number) => String(Math.round(v * 1000) / 1000);
  for (const look of LOOKS) {
    const parts = Object.entries(look.lamps);
    if (parts.length === 0) {
      lines.push(`        ${look.id} = {},`);
      continue;
    }
    lines.push(`        ${look.id} = {`);
    for (const [part, lamps] of parts) {
      lines.push(`            ${part} = {`);
      for (const [x, y, size, color, burns] of lamps)
        lines.push(
          `                ${list([...[x, y, size, ...hex(color)].map(short), ...(burns ? [short(burns)] : [])])},`,
        );
      lines.push("            },");
    }
    lines.push("        },");
  }
  lines.push("    },", "    bulbs = {");
  for (const { id, bulbs } of LOOKS) {
    if (!bulbs) continue;
    lines.push(`        ${id} = {`);
    for (const [part, all] of Object.entries(bulbs)) {
      lines.push(`            ${part} = {`);
      for (const [x, y, r, color, drop] of all)
        lines.push(`                ${list([...[x, y, r, color, drop ? 1 : 0].map(short)])},`);
      lines.push("            },");
    }
    lines.push("        },");
  }
  return `${[...lines, "    },", "}"].join("\n")}\n`;
}

const fileOf = (d: Drawing) => `${d.name}.png`;

export function build(): number {
  mkdirSync(OUT, { recursive: true });
  mkdirSync(join(LUA, ".."), { recursive: true });
  let bytes = 0;
  for (const d of DRAWINGS) {
    const file = packPng(d.w, d.h, d.pixels());
    writeFileSync(join(OUT, fileOf(d)), file);
    bytes += file.length;
  }
  for (const name of readdirSync(OUT))
    if (/\.(png|tga|blp)$/.test(name) && !DRAWINGS.some((d) => fileOf(d) === name))
      unlinkSync(join(OUT, name));
  writeFileSync(LUA, layout());
  return bytes;
}

/** What is wrong with the files, and how many bytes they take. Pixels count, not bytes: zlib versions differ. */
export function check(): { problems: string[]; bytes: number } {
  const problems: string[] = [];
  let bytes = 0;
  for (const d of DRAWINGS) {
    const path = join(OUT, fileOf(d));
    if (!existsSync(path)) {
      problems.push(`${path} is missing`);
      continue;
    }
    const file = new Uint8Array(readFileSync(path));
    bytes += file.length;
    const { width, height, rgba } = decodePng(file);
    const want = d.pixels();
    if (width !== d.w || height !== d.h || !rgba.every((v, i) => v === want[i]))
      problems.push(`${path} is stale`);
  }
  for (const name of existsSync(OUT) ? readdirSync(OUT) : [])
    if (!name.startsWith(".") && !DRAWINGS.some((d) => fileOf(d) === name))
      problems.push(`${join(OUT, name)} is not drawn by this script`);
  if (!existsSync(LUA) || readFileSync(LUA, "utf8") !== layout()) problems.push(`${LUA} is stale`);
  if (bytes > BUDGET) problems.push(`the files take ${bytes} bytes, more than ${BUDGET}`);
  return { problems, bytes };
}

if (import.meta.main) {
  const command = process.argv[2];
  if (command === "build") console.log(`festive: ${DRAWINGS.length} files, ${build()} bytes`);
  else if (command === "check") {
    const { problems, bytes } = check();
    for (const problem of problems)
      console.error(`festive: ${problem}; run bun scripts/festive-textures.ts build`);
    if (problems.length > 0) process.exit(1);
    console.log(`festive check: OK (${bytes} bytes)`);
  } else if (command === "sheet") {
    const { cards, sheet } = await import("./frame-art-sheet.ts");
    sheet(cards("festive", DRAWINGS), "festive.png");
  } else {
    console.error("usage: bun scripts/festive-textures.ts build | check | sheet");
    process.exit(1);
  }
}
