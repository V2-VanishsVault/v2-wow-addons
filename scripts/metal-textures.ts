/**
 * The Brushed metal border's pictures and data. scripts/textures.ts writes the files.
 *
 * Two kinds of file, with two licenses:
 *   Textures/metal/   colors from the V2 Rare Earth Gradients, under that pack's license, not Lustre's own. The
 *                     folder has a NOTICE.md and the license (ADR-0033). Read here from the sampler that
 *                     ships, tools/v2-gradients/sampler.json, never from the full pack.
 *     <key>           64 x 64, art, opaque: one conic gradient turned round the image's middle, polished,
 *                     stretched over a frame.
 *     Metals.lua      ns.MetalData: the faces in the page's order, and 32 colors round each face.
 *   Textures/         our own work, under Lustre's own license, with nothing from the pack in it:
 *     metal-brush     512 x 512, relief: circular brushing, laid one texel to one pixel.
 *     metal-disc, metal-hole   128 x 128 masks: the inside and the outside of a portrait's ring.
 */
import { readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { clamp01, mix, once, type Picture } from "./texture-kit.ts";

const GRADIENT_DIR = resolve(import.meta.dir, "..", "tools", "v2-gradients");
const LICENSE = "LICENSE.v2-rare-earth-gradients.md";

type Rgb = [number, number, number];
/** One gradient of the pack: `finish` is its name without the material's. */
export type Metal = { key: string; group: string; finish: string; stops: Rgb[] };

type SamplerPack = {
  groups: { group: string; gradients: { name: string; value: string; kind: string }[] }[];
};

/** The conic gradients the sampler holds, stops as shares of 1. Throws on stops that are not evenly spread. */
function conics(): Metal[] {
  const sampler = JSON.parse(readFileSync(join(GRADIENT_DIR, "sampler.json"), "utf8")) as {
    packs: Record<string, SamplerPack>;
  };
  const pack = sampler.packs["rare-earth"];
  if (!pack) throw new Error("textures: the sampler has no rare-earth pack");
  return pack.groups.flatMap(({ group, gradients }) =>
    gradients
      .filter((g) => g.kind === "conic")
      .map((g): Metal => {
        if (/%|deg\s+\d|at /.test(g.value.replace(/from 0deg/, "")))
          throw new Error(`textures: ${g.name} is not evenly spread`);
        const stops = [...g.value.matchAll(/rgb\((\d+), (\d+), (\d+)\)/g)].map(
          (m): Rgb => [Number(m[1]) / 255, Number(m[2]) / 255, Number(m[3]) / 255],
        );
        const slug = group.toLowerCase().replaceAll(" ", "-");
        return { key: g.name, group, finish: g.name.replace(`-${slug}`, ""), stops };
      }),
  );
}

/** Stone and soil, not polished faces; opal and pearl read as pale plastic. */
const LEFT_OUT = [
  "Dirt",
  "Granite",
  "Red Clay",
  "Sandstone",
  "Shale",
  "Slate",
  "Opal",
  "Pearl",
] as const;
const METALS: readonly string[] = [
  "Aluminum",
  "Brass",
  "Copper",
  "Gold",
  "Iron",
  "Lead",
  "Platinum",
  "Silver",
  "Steel",
  "Titanium",
  "Tungsten",
];
/** Of the pack's six finishes, the three that differ at real size (a gem has its own names for them). */
const FINISHES = [
  /^(circular-brushed|spiral)-(?!hammered)/,
  /^(radial-polished|divine)-/,
  /^(radial-high-polish|sovereign)-/,
];
const kindOf = (group: string): "metal" | "gem" => (METALS.includes(group) ? "metal" : "gem");

/** The faces on offer: metals first, then gems, each in the pack's order. */
export const METAL_FACES: readonly Metal[] = (() => {
  const all = conics().filter(
    (m) =>
      !(LEFT_OUT as readonly string[]).includes(m.group) && FINISHES.some((f) => f.test(m.key)),
  );
  const of = (kind: "metal" | "gem") => all.filter((m) => kindOf(m.group) === kind);
  return [...of("metal"), ...of("gem")];
})();

/** A gradient's color at t turns, clockwise from the top. */
function conic(stops: readonly Rgb[], t: number): Rgb {
  const at = (t - Math.floor(t)) * (stops.length - 1);
  const i = Math.min(stops.length - 2, Math.floor(at));
  const f = at - i;
  const a = stops[i] as Rgb;
  const b = stops[i + 1] as Rgb;
  return [0, 1, 2].map((k) => (a[k] as number) * (1 - f) + (b[k] as number) * f) as Rgb;
}

const light = (c: Rgb): number => 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2];
const DEEP = 2.1;
const SHINE = 0.45;

/**
 * The gradient's own colors, polished: its darkest turns go deeper and its lightest catch the light, as a
 * turned metal face does. The stops stay where they are and the colors between are the gradient's.
 */
export function polish(m: Metal): (t: number) => Rgb {
  const lights = m.stops.map(light);
  const lo = Math.min(...lights);
  const hi = Math.max(...lights);
  return (t) => {
    const c = conic(m.stops, t);
    const n = hi > lo ? (light(c) - lo) / (hi - lo) : 0.5;
    // A power keeps a dark gold gold: a plain multiply turns it olive.
    const deep = mix(DEEP, 1, n * n * (3 - 2 * n));
    const white = SHINE * n ** 5;
    return c.map((v) => mix(v ** deep, 1, white)) as Rgb;
  };
}

/** 0 at the image's top, clockwise, in turns; x and y from the middle, y down. */
const turn = (x: number, y: number): number => (Math.atan2(x, -y) / (2 * Math.PI) + 1) % 1;

const FACE = 64;
function drawFace(m: Metal): Uint8Array {
  const out = new Uint8Array(FACE * FACE * 4);
  const n = 4;
  const half = FACE / 2;
  const face = polish(m);
  for (let py = 0; py < FACE; py++)
    for (let px = 0; px < FACE; px++) {
      const sum: Rgb = [0, 0, 0];
      for (let k = 0; k < n * n; k++) {
        const x = (px + ((k % n) + 0.5) / n - half) / half;
        const y = (py + (Math.floor(k / n) + 0.5) / n - half) / half;
        const c = face(turn(x, y));
        for (let i = 0; i < 3; i++) sum[i] = (sum[i] as number) + (c[i] as number);
      }
      const o = (py * FACE + px) * 4;
      for (let i = 0; i < 3; i++) out[o + i] = Math.round((255 * (sum[i] as number)) / (n * n));
      out[o + 3] = 255;
    }
  return out;
}

/** A fixed random number, 0 to 1, for two whole numbers. */
function rand(x: number, y: number): number {
  let h = Math.imul(x, 374761393) ^ Math.imul(y, 668265263);
  h = Math.imul(h ^ (h >>> 13), 1274126177);
  return ((h ^ (h >>> 16)) >>> 0) / 4294967296;
}
/** One hair of the brushing: a circle a texel wide, its strength changing slowly along it, without a seam. */
function hair(ring: number, a: number, cells: number): number {
  const t = a * cells + rand(ring, 7) * cells;
  const i = Math.floor(t);
  const f = t - i;
  return mix(rand(ring, i % cells), rand(ring, (i + 1) % cells), f * f * (3 - 2 * f)) * 2 - 1;
}
function brush(x: number, y: number): number {
  const r = Math.hypot(x, y);
  const a = turn(x, y);
  const layer = (width: number, cells: number, seed: number) => {
    const t = r / width;
    const i = Math.floor(t);
    return mix(hair(i + seed, a, cells), hair(i + 1 + seed, a, cells), t - i);
  };
  const v = 0.7 * layer(1, 9, 0) + 0.45 * layer(2.2, 7, 5000) + 0.2 * layer(5, 5, 9000);
  return Math.max(-0.24, Math.min(0.24, v * 0.21));
}

const BRUSH = 512;
function drawBrush(): Uint8Array {
  const out = new Uint8Array(BRUSH * BRUSH * 4);
  const n = 2;
  for (let py = 0; py < BRUSH; py++)
    for (let px = 0; px < BRUSH; px++) {
      let s = 0;
      for (let k = 0; k < n * n; k++)
        s += brush(
          px + ((k % n) + 0.5) / n - BRUSH / 2,
          py + (Math.floor(k / n) + 0.5) / n - BRUSH / 2,
        );
      s /= n * n;
      const o = (py * BRUSH + px) * 4;
      out.fill(s > 0 ? 255 : 0, o, o + 3);
      out[o + 3] = Math.round(255 * Math.abs(s));
    }
  return out;
}

const MASK = 128;
/** disc: solid inside radius 62 of 64, clear outside. hole: the other way round. */
function drawMask(hole: boolean): Uint8Array {
  const out = new Uint8Array(MASK * MASK * 4).fill(255);
  for (let i = 0; i < MASK * MASK; i++) {
    const x = (i % MASK) + 0.5 - MASK / 2;
    const y = Math.floor(i / MASK) + 0.5 - MASK / 2;
    const a = clamp01(62 - Math.hypot(x, y) + 0.5);
    out[i * 4 + 3] = Math.round(255 * (hole ? 1 - a : a));
  }
  return out;
}

export const METAL_PICTURES: readonly Picture[] = [
  ...METAL_FACES.map(
    (m): Picture => ({
      name: `metal/${m.key}`,
      width: FACE,
      height: FACE,
      kind: "art",
      pixels: once(() => drawFace(m)),
    }),
  ),
  { name: "metal-brush", width: BRUSH, height: BRUSH, kind: "relief", pixels: once(drawBrush) },
  ...[false, true].map(
    (hole): Picture => ({
      name: hole ? "metal-hole" : "metal-disc",
      width: MASK,
      height: MASK,
      kind: "mask",
      pixels: once(() => drawMask(hole)),
    }),
  ),
];

const words = (s: string): string =>
  s.replace(/(^|-)(\w)/g, (_, dash: string, c: string) => (dash ? " " : "") + c.toUpperCase());
const label = (m: Metal): string => words(m.finish.replace(/^(circular|radial)-/, ""));

/** 32 colors round a face, clockwise from the top, as one string of hex digits. */
export function around(m: Metal): string {
  const face = polish(m);
  return Array.from({ length: 32 }, (_, i) =>
    face(i / 32)
      .map((v) =>
        Math.round(v * 255)
          .toString(16)
          .padStart(2, "0"),
      )
      .join(""),
  ).join("");
}

function metalsLua(): string {
  const groups = [...new Set(METAL_FACES.map((m) => m.group))];
  const lines = [
    "-- The faces of the Brushed metal border: the page's list, and the colors its corners are drawn in.",
    "-- Generated by `bun run textures:build` from tools/v2-gradients/sampler.json. Do not edit.",
    "--",
    "-- Colors from the V2 Rare Earth Gradients by Vanish's Vault. (c) 2026 Vanish's Vault.",
    `-- Licensed under ${LICENSE} in this folder, not Lustre's own license. See NOTICE.md.`,
    "local _, ns = ...",
    "",
    "ns.MetalData = {",
    "    order = {",
  ];
  for (const group of groups) {
    lines.push(
      "        {",
      `            group = "${group}",`,
      `            kind = "${kindOf(group)}",`,
      "            faces = {",
      ...METAL_FACES.filter((m) => m.group === group).map(
        (m) => `                { key = "${m.key}", label = "${label(m)}" },`,
      ),
      "            },",
      "        },",
    );
  }
  lines.push(
    "    },",
    "    -- 32 colors round each face, clockwise from the top.",
    "    around = {",
  );
  for (const m of METAL_FACES) {
    const [first, ...rest] = around(m).match(/.{64}/g) ?? [];
    lines.push(
      `        ["${m.key}"] = "${first}"`,
      ...rest.map((part) => `            .. "${part}"`),
    );
    lines.push(`${lines.pop()},`);
  }
  lines.push("    },", "}", "");
  return lines.join("\n");
}

const notice = (): string => `# Notice: V2 Rare Earth colors

The ${METAL_FACES.length} pictures and the Lua file in this folder hold colors by **Vanish's Vault**, © 2026 Vanish's Vault:

- \`*.png\`: ${METAL_FACES.length} gradients of the V2 Rare Earth Gradients, drawn as round metal and gem faces. Licensed under [${LICENSE}](${LICENSE}).
- \`Metals.lua\`: the names of those faces, and 32 colors taken from each. Licensed under [${LICENSE}](${LICENSE}).

They are **not** covered by Lustre's own license (ADR-0033, ADR-0111). The license file is the license; nothing here replaces it.

The rest of Lustre is All Rights Reserved (its \`LICENSE\` file), apart from the files that \`Data/NOTICE.md\` names. That includes the code that uses these files, and the pictures \`metal-brush\`, \`metal-disc\` and \`metal-hole\` in the folder above: they are drawn by our own code and hold no color of the pack.

Every file in this folder is written by \`bun run textures:build\` in the v2-wow-addons repository. Do not edit them by hand.
`;

/** The text files of Textures/metal/, by path under Textures/. */
export function metalTexts(): Map<string, string> {
  return new Map([
    ["metal/Metals.lua", metalsLua()],
    ["metal/NOTICE.md", notice()],
    [`metal/${LICENSE}`, readFileSync(join(GRADIENT_DIR, LICENSE), "utf8")],
  ]);
}
