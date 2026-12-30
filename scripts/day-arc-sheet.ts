#!/usr/bin/env bun
/**
 * A contact sheet of Day and Night, to judge its art before it ships: `bun scripts/day-arc-sheet.ts`. Writes
 * dist/sheets/day-arc.png: every shape and landscape at several hours. The numbers are those of
 * addons/Lustre/DayArc/Scene.lua; change both. The borders stand for the player's (ADR-0150): a plain beveled band of
 * 8 pixels in a few colors, without the corners DaylightUI rounds.
 */
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { OUT } from "../tools/day-arc-art/build.ts";
import { decodeBlp } from "./blp.ts";
import { ARC_PICTURES } from "./day-arc-textures.ts";
import { Sheet, sample } from "./info-bar-sheet.ts";
import { decodePng } from "./png.ts";
import { clamp01, mix, type Picture, smoothstep, TAU } from "./texture-kit.ts";
import { render, TEXTURES, type Texture } from "./textures.ts";

type Rgb = readonly [number, number, number];
const scene = (name: string): Picture => {
  const bytes = readFileSync(join(OUT, name));
  const { width, height, rgba } = name.endsWith(".blp") ? decodeBlp(bytes) : decodePng(bytes);
  return { name, width, height, kind: "art", pixels: () => rgba };
};
const drawn = (name: string): Picture =>
  ARC_PICTURES.find((p) => p.name === `dayarc/${name}`) as Picture;

const SHAPES = {
  arch: { high: 0.5, rx: 0.38, ry: 0.285, base: 0.12, orb: 0.12, drop: 0 },
  low: { high: 0.25, rx: 0.37, ry: 0.105, base: 0.075, orb: 0.07, drop: 0.075 },
} as const;
const KEYS: readonly [number, string, Rgb][] = [
  [0, "night", [0.2, 0.26, 0.46]],
  [0.19, "night", [0.2, 0.26, 0.46]],
  [0.25, "dawn", [0.82, 0.64, 0.66]],
  [0.33, "day", [1, 1, 1]],
  [0.67, "day", [1, 1, 1]],
  [0.75, "dusk", [0.72, 0.46, 0.42]],
  [0.81, "night", [0.2, 0.26, 0.46]],
  [1, "night", [0.2, 0.26, 0.46]],
];

/** Lays a picture, 2 by 2 texels for a pixel, through a mask that lies on the box (mx, my, mw, mh). */
function lay(
  s: Sheet,
  p: Picture,
  box: readonly [number, number, number, number],
  tint: Rgb = [1, 1, 1],
  alpha = 1,
  mask?: { p: Picture; box: readonly [number, number, number, number] },
  add = false,
): void {
  const [x, y, w, h] = box;
  for (let j = Math.floor(y); j < y + h; j++)
    for (let i = Math.floor(x); i < x + w; i++) {
      const [u, v] = [(i + 0.5 - x) / w, (j + 0.5 - y) / h];
      if (u < 0 || v < 0 || u > 1 || v > 1) continue;
      const c = sample(p, u * p.width, v * p.height);
      let a = (alpha * (c[3] ?? 0)) / 255;
      if (mask) {
        const [mu, mv] = [
          (i + 0.5 - mask.box[0]) / mask.box[2],
          (j + 0.5 - mask.box[1]) / mask.box[3],
        ];
        if (mu < 0 || mv < 0 || mu > 1 || mv > 1) continue;
        a *= (sample(mask.p, mu * mask.p.width, mv * mask.p.height)[3] ?? 0) / 255;
      }
      if (add) {
        const at = (j * s.width + i) * 4;
        for (let k = 0; k < 3; k++)
          s.rgba[at + k] = Math.min(255, (s.rgba[at + k] ?? 0) + (c[k] ?? 0) * (tint[k] ?? 1) * a);
      } else
        s.blend(
          i,
          j,
          [0, 1, 2].map((k) => (c[k] ?? 0) * (tint[k] ?? 1)),
          a,
        );
    }
}

const GLOW: Picture = (() => {
  const core = TEXTURES.find((t) => t.name === "glow-core") as Texture;
  const px = render(core);
  return { name: "glow", width: core.width, height: core.height, kind: "light", pixels: () => px };
})();
const BORDERS: readonly (readonly [Rgb, Rgb])[] = [
  [
    [0.16, 0.5, 0.95],
    [0.16, 0.5, 0.95],
  ],
  [
    [0.95, 0.25, 0.65],
    [0.25, 0.8, 0.95],
  ],
  [
    [0.3, 0.3, 0.33],
    [0.3, 0.3, 0.33],
  ],
];
const WHITE: Picture = {
  name: "white",
  width: 2,
  height: 2,
  kind: "mask",
  pixels: () => new Uint8Array(16).fill(255),
};

/** How wide a border is: Scene.lua's and BorderWidth.lua's rule for a box that is no icon, with DaylightUI's 8. */
const borderPx = (short: number) => Math.max(3, Math.min(8, Math.round(short * 0.2)));

/** The color of a border at a pixel. across: 0 to 1 from the left; down: from the top; line: on the black
 * outline. */
function shade(border: readonly [Rgb, Rgb], across: number, down: number, line: boolean) {
  const light = 0.5 * (1 - down);
  const dark = 0.5 * down;
  return [0, 1, 2].map((k) => {
    if (line) return 0;
    const c = mix(border[0][k] ?? 0, border[1][k] ?? 0, across);
    return 255 * mix(c, 1, light) * (1 - dark);
  });
}

function frame(s: Sheet, x: number, y: number, w: number, h: number, t: number, b: number) {
  for (let j = 0; j < h; j++)
    for (let i = 0; i < w; i++) {
      const deep = Math.min(i, j, w - 1 - i, h - 1 - j);
      if (deep >= t) continue;
      const line = deep < 1 || deep >= t - 1;
      s.blend(x + i, y + j, shade(BORDERS[b] as (typeof BORDERS)[0], i / w, j / h, line), 1);
    }
}

/** The ring's two round borders. */
function rounds(s: Sheet, x: number, y: number, w: number, b: number) {
  const t = borderPx(((1 - 0.74) / 2) * w);
  for (const radius of [0.49 * w, 0.37 * w]) {
    const [from, to] = [radius - t / 2, radius + t / 2];
    for (let j = Math.floor(-to); j <= to; j++)
      for (let i = Math.floor(-to); i <= to; i++) {
        const d = Math.hypot(i + 0.5, j + 0.5);
        const a = clamp01(Math.min(to - d, d - from) + 0.5);
        if (a <= 0) continue;
        const [across, down] = [(i + to) / (2 * to), (j + to) / (2 * to)];
        const line = clamp01(Math.min(to - 1 - d, d - from - 1) + 0.5);
        const [px, py] = [Math.floor(x + w / 2 + i), Math.floor(y + w / 2 + j)];
        s.blend(px, py, [0, 0, 0], a);
        s.blend(px, py, shade(BORDERS[b] as (typeof BORDERS)[0], across, down, false), line);
      }
  }
}

function orb(
  s: Sheet,
  p: number,
  cx: number,
  cy: number,
  size: number,
  mask?: Parameters<typeof lay>[5],
) {
  const day = p >= 0.25 && p < 0.75;
  const height = day ? Math.sin((p - 0.25) * TAU) : 1;
  const warm = smoothstep(0, 0.45, height);
  const tint: Rgb = day ? [1, mix(0.6, 0.97, warm), mix(0.3, 0.84, warm)] : [1, 1, 1];
  const light: Rgb = day ? tint : [0.55, 0.68, 1];
  const wide = size * (day ? 4 : 2.6);
  lay(s, GLOW, [cx - wide / 2, cy - wide / 2, wide, wide], light, day ? 1 : 0.6, mask, true);
  const own = day ? size * 1.5 : size;
  lay(
    s,
    day ? drawn("sun") : scene("moon.png"),
    [cx - own / 2, cy - own / 2, own, own],
    tint,
    1,
    mask,
  );
}

function dome(
  s: Sheet,
  shape: keyof typeof SHAPES,
  land: string,
  p: number,
  x: number,
  y: number,
  w: number,
  border: number,
) {
  const g = SHAPES[shape];
  const h = Math.round(w * g.high);
  const edge = borderPx(h);
  const mask = { p: WHITE, box: [x + edge, y + edge, w - 2 * edge, h - 2 * edge] as const };
  const foot = y + w * g.high + g.drop * w;
  const i = Math.max(
    1,
    KEYS.findIndex((k) => k[0] > p),
  );
  const [a, b] = [KEYS[i - 1], KEYS[i]] as [(typeof KEYS)[0], (typeof KEYS)[0]];
  const t = clamp01((p - a[0]) / (b[0] - a[0]));
  const whole = [x, foot - w / 2, w, w / 2] as const;
  lay(s, scene(`sky-${a[1]}.blp`), whole, [1, 1, 1], 1, mask);
  if (a[1] !== b[1]) lay(s, scene(`sky-${b[1]}.blp`), whole, [1, 1, 1], t, mask);
  const along = ((p + 0.25) % 0.5) * 2;
  const angle = Math.PI * along;
  const cy = y + w * (g.high - g.base - g.ry * Math.sin(angle));
  orb(s, p, x + w * (0.5 - g.rx * Math.cos(angle)), cy, g.orb * w, mask);
  const tint = [0, 1, 2].map((k) => mix(a[2][k] ?? 1, b[2][k] ?? 1, t)) as unknown as Rgb;
  lay(s, scene(`land-${land}.png`), [x, foot - w / 4, w, w / 4], tint, 1, mask);
  frame(s, x, y, w, h, edge, border);
}

const HOURS = [0, 5.4, 6.3, 7.5, 9, 12, 16.5, 17.6, 18.3, 19.2, 21];
const s = new Sheet(1500, 1330, [70, 84, 62]);
HOURS.forEach((hour, i) => {
  const land = ["forest", "mountains", "desert"][i % 3] as string;
  dome(s, "arch", land, hour / 24, 20 + (i % 4) * 370, 20 + Math.floor(i / 4) * 200, 350, i % 3);
  dome(s, "low", land, hour / 24, 20 + (i % 4) * 370, 640 + Math.floor(i / 4) * 110, 350, i % 3);
});
[3, 6, 10, 14, 19].forEach((hour, i) => {
  const [x, y, w, p] = [20 + i * 290, 1000, 240, hour / 24];
  lay(s, scene("ring.blp"), [x, y, w, w], [1, 1, 1], 1, {
    p: drawn("ring-mask"),
    box: [x, y, w, w],
  });
  rounds(s, x, y, w, i % 3);
  orb(
    s,
    p,
    x + w * (0.5 - 0.43 * Math.sin(p * TAU)),
    y + w * (0.5 + 0.43 * Math.cos(p * TAU)),
    w * 0.115,
  );
  const [long, high] = [270, 23];
  const t = borderPx(high);
  lay(s, scene("line.blp"), [x, 1275, long, high], [1, 1, 1], 1, {
    p: WHITE,
    box: [x + t, 1275 + t, long - 2 * t, high - 2 * t],
  });
  frame(s, x, 1275, long, high, t, i % 3);
  orb(s, p, x + 270 * (0.03 + 0.94 * p), 1275 + 23 / 2, 270 * 0.075);
});
s.save("day-arc.png");
