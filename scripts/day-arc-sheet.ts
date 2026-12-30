#!/usr/bin/env bun
/**
 * A contact sheet of Day and Night, to judge its art before it ships: `bun scripts/day-arc-sheet.ts`. Writes
 * dist/sheets/day-arc.png: every shape and landscape at eight hours. The numbers are those of
 * addons/Lustre/DayArc/Scene.lua; change both.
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
  low: { high: 0.25, rx: 0.37, ry: 0.12, base: 0.075, orb: 0.07, drop: 0.075 },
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
const GOLD: Rgb = [0.93, 0.74, 0.38];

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
) {
  const g = SHAPES[shape];
  const box = [x, y, w, w * g.high] as const;
  const mask = { p: drawn(`${shape}-mask`), box };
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
  lay(s, drawn(`${shape}-rim`), box, GOLD);
}

const HOURS = [0, 5.4, 6.3, 7.5, 9, 12, 16.5, 17.6, 18.3, 19.2, 21];
const s = new Sheet(1500, 1330, [70, 84, 62]);
HOURS.forEach((hour, i) => {
  const land = ["forest", "mountains", "desert"][i % 3] as string;
  dome(s, "arch", land, hour / 24, 20 + (i % 4) * 370, 20 + Math.floor(i / 4) * 200, 350);
  dome(s, "low", land, hour / 24, 20 + (i % 4) * 370, 640 + Math.floor(i / 4) * 110, 350);
});
[3, 6, 10, 14, 19].forEach((hour, i) => {
  const [x, y, w, p] = [20 + i * 290, 1000, 240, hour / 24];
  lay(s, scene("ring.blp"), [x, y, w, w], [1, 1, 1], 1, {
    p: drawn("ring-mask"),
    box: [x, y, w, w],
  });
  lay(s, drawn("ring-rim"), [x, y, w, w], GOLD);
  orb(
    s,
    p,
    x + w * (0.5 - 0.43 * Math.sin(p * TAU)),
    y + w * (0.5 + 0.43 * Math.cos(p * TAU)),
    w * 0.115,
  );
  const line = [x, 1275, 270, 270 / 16] as const;
  lay(s, scene("line.blp"), line, [1, 1, 1], 1, { p: drawn("line-mask"), box: line });
  lay(s, drawn("line-rim"), line, GOLD);
  orb(s, p, x + 270 * (0.03 + 0.94 * p), 1275 + 270 / 32, 270 * 0.075);
});
s.save("day-arc.png");
