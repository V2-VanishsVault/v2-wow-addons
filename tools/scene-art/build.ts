/**
 * Cuts the photoreal scenes of Lustre from AI-made pictures (docs/decisions, "banners and scenes").
 *
 *   bun tools/scene-art/build.ts build   writes addons/Lustre/Textures/photo/ and shipped.json, the hashes the tests
 *                                        compare
 *   bun tools/scene-art/build.ts check   makes them again and compares them with the shipped files
 *
 * The files:
 *   <forge, brew, workshop, sewing, campfire>.blp   2048 x 512, what stands along the bottom of the screen
 *   <the same>-cut.png            1024 x 256, its shape, which crumbles away at the rim: Banners/SceneArt.lua lays it on
 *                                 as a mask
 *   water.blp                     2048 x 512, repeats from left to right
 *   glints.blp                    512 x 256, only the light on that water, to add; repeats too
 *   coals.blp, embers.blp         only what glows in the forge and in the campfire, to add over the same spot
 *   flame-a.png, flame-b.png, candle.png   fire with nothing round it
 *   reach.png                     256 x 8, a mask with two soft sides
 *   pool-a.png, pool-b.png        256 x 128, two shapes of a small lake, as masks: where they meet is its shore
 *   foam.png                      512 x 128, the foam along the shore of pool-a
 *   bobber.png, fish.png, splash-a.png, splash-b.png   the lake's float, its trout, and water thrown up
 *   hammer.png, iron.png, gear.png, stand.png, needle.png, steam.png
 *
 * A .blp of ours has no see-through parts but is a third of a .png's size or less, so the large pictures are one .blp
 * and one small .png. Needs ImageMagick (`magick`), so it is not part of `bun run check`. The tests read the shipped
 * files instead. `bun scripts/scene-sheet.ts` draws the scenes as the AddOn lays them out.
 */
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { decodeBlp, encodeBlp } from "../../scripts/blp.ts";
import { decodePng, packPng } from "../../scripts/png.ts";
import { clamp01, mix, smoothstep } from "../../scripts/texture-kit.ts";

const HERE = import.meta.dir;
const SOURCE = join(HERE, "originals");
export const OUT = resolve(HERE, "..", "..", "addons", "Lustre", "Textures", "photo");
export const SHIPPED = join(HERE, "shipped.json");
/** All files together stay below this. */
export const BUDGET = 4.25 * 1024 * 1024;

/** The wide originals' size. */
const [W, H] = [3061, 1312];
type Box = readonly [x0: number, y0: number, x1: number, y1: number];
/** from: the row where the end begins to crumble; inset, soft: how far in and how wide at the very bottom. */
type Rim = "ground" | { from: number; inset: number; soft: number };
/**
 * The part of a wide original that is the scene: from row top to row bottom, all of its width. BENCHES in
 * Banners/SceneArt.lua has the same rows. key: what is taken away round it. gone: boxes that are cut out as well
 * (still flames: the AddOn draws moving ones there). rim: how it ends at both sides, see edge().
 */
export const BENCHES: Record<
  string,
  { top: number; bottom: number; key: "green" | "gray"; gone?: Box[]; rim: Rim }
> = {
  forge: { top: 265, bottom: 1312, key: "green", rim: { from: 830, inset: 520, soft: 330 } },
  brew: {
    top: 347,
    bottom: 1252,
    key: "gray",
    rim: { from: 1000, inset: 400, soft: 300 },
    gone: [
      [270, 700, 370, 806],
      [2690, 700, 2790, 802],
      [1750, 820, 1850, 922],
    ],
  },
  workshop: { top: 551, bottom: 1188, key: "green", rim: { from: 900, inset: 420, soft: 300 } },
  sewing: {
    top: 480,
    bottom: 1312,
    key: "green",
    rim: { from: 900, inset: 700, soft: 340 },
    gone: [
      [300, 480, 460, 608],
      [2600, 480, 2770, 604],
    ],
  },
  campfire: { top: 551, bottom: 1312, key: "green", rim: "ground" },
};
/** Where the glowing parts lie in their originals. SceneArt.lua has the same boxes. */
export const GLOWS = {
  coals: { of: "forge-hot", box: [460, 890, 2700, 1100] as Box, w: 1024, h: 128 },
  embers: { of: "campfire", box: [980, 560, 2060, 1040] as Box, w: 512, h: 256 },
};

async function magick(args: string[], input?: Uint8Array): Promise<Uint8Array> {
  const run = Bun.spawn(["magick", ...args], {
    stdin: input ?? "ignore",
    stdout: "pipe",
    stderr: "pipe",
  });
  const [out, err, code] = await Promise.all([
    new Response(run.stdout).bytes(),
    new Response(run.stderr).text(),
    run.exited,
  ]);
  if (code !== 0) throw new Error(`magick ${args.join(" ")}: ${err}`);
  return out;
}
const original = (name: string): string => join(SOURCE, `${name}.webp`);
const read = (name: string, box: Box): Promise<Uint8Array> =>
  magick([
    ...[original(name), "-crop", `${box[2] - box[0]}x${box[3] - box[1]}+${box[0]}+${box[1]}`],
    ...["+repage", "-depth", "8", "rgb:-"],
  ]);
/** Smaller, with the colors weighed by their alpha, so that no dark or green line stays at an edge. */
const shrink = (px: Uint8Array, w: number, h: number, toW: number, toH: number) =>
  magick(
    [
      ...["-size", `${w}x${h}`, "-depth", "8", "rgba:-", "-filter", "Lanczos"],
      ...["-resize", `${toW}x${toH}!`, "-depth", "8", "rgba:-"],
    ],
    px,
  );

const blur = (px: Uint8Array, w: number, h: number, by: number) =>
  magick(
    [
      ...["-size", `${w}x${h}`, "-depth", "8", "rgba:-", "-virtual-pixel", "tile"],
      ...["-blur", `0x${by}`, "-depth", "8", "rgba:-"],
    ],
    px,
  );

type Rgb = readonly [number, number, number];
/** Takes the plain green away: 1 where something stands, and its color without the green light at the edge. */
function ungreen(r: number, g: number, b: number): [number, Rgb] {
  const green = g - Math.max(r, b);
  return [1 - smoothstep(18, 110, green), [r, g - Math.max(0, green), b]];
}

/** Colors go on past the shape, so that a soft edge never shows what stood round it. */
function spread(px: Uint8Array, w: number, h: number): void {
  type Level = { w: number; h: number; px: Float32Array };
  const first = new Float32Array(w * h * 4);
  for (let i = 0; i < w * h; i++) {
    const a = (px[i * 4 + 3] ?? 0) / 255;
    const solid = a > 0.27 ? 1 : 0; // glass is thinner than wood and keeps its color
    for (let k = 0; k < 3; k++) first[i * 4 + k] = (px[i * 4 + k] ?? 0) * solid;
    first[i * 4 + 3] = solid;
  }
  const levels: Level[] = [{ w, h, px: first }];
  for (let at = levels[0] as Level; at.w > 1 && at.h > 1; at = levels.at(-1) as Level) {
    const next: Level = {
      w: at.w >> 1,
      h: at.h >> 1,
      px: new Float32Array((at.w >> 1) * (at.h >> 1) * 4),
    };
    for (let y = 0; y < next.h * 2; y++)
      for (let x = 0; x < next.w * 2; x++)
        for (let k = 0; k < 4; k++) {
          const o = ((y >> 1) * next.w + (x >> 1)) * 4 + k;
          next.px[o] = (next.px[o] ?? 0) + (at.px[(y * at.w + x) * 4 + k] ?? 0) / 4;
        }
    levels.push(next);
  }
  for (let i = 0; i < w * h; i++) {
    const solid = first[i * 4 + 3] ?? 0;
    if (solid >= 1) continue;
    const [x, y] = [i % w, Math.floor(i / w)];
    for (const [n, level] of levels.entries()) {
      const o = (Math.min(level.h - 1, y >> n) * level.w + Math.min(level.w - 1, x >> n)) * 4;
      const a = level.px[o + 3] ?? 0;
      if (a < 0.04) continue;
      for (let k = 0; k < 3; k++) px[i * 4 + k] = (level.px[o + k] ?? 0) / a;
      break;
    }
  }
}

const inside = (x: number, y: number, box: Box): boolean =>
  x >= box[0] && x < box[2] && y >= box[1] && y < box[3];

/** The table of brew, which the background remover took for background: its rear edge and its two sides. */
const TABLE = { rear: 987, left: 158, right: 2895, front: 1130 };
/** Glass over nothing: the necks of the flask and the bottles, where the gray behind shows through. */
const GLASS: Box[] = [
  [1440, 390, 1620, 625],
  [1340, 600, 1720, 725],
  [950, 795, 1290, 905],
  [1090, 860, 1160, 940],
  [1840, 795, 2190, 905],
  [1975, 860, 2055, 940],
  [2230, 860, 2320, 940],
];

/** Soft random hills from -1 to 1: four sizes of them, the largest this many pixels wide and high. */
function hills(x: number, y: number, wide: number, high: number, seed: number): number {
  const at = (i: number, j: number) => {
    const n = Math.sin(i * 127.1 + j * 311.7 + seed * 74.7) * 43758.5453;
    return (n - Math.floor(n)) * 2 - 1;
  };
  let [sum, part, all] = [0, 1, 0];
  for (let n = 0; n < 4; n++) {
    const [u, v] = [(x / wide) * 2 ** n + n * 17.3, (y / high) * 2 ** n + n * 9.1];
    const [i, j] = [Math.floor(u), Math.floor(v)];
    const [s, t] = [smoothstep(0, 1, u - i), smoothstep(0, 1, v - j)];
    sum += part * mix(mix(at(i, j), at(i + 1, j), s), mix(at(i, j + 1), at(i + 1, j + 1), s), t);
    all += part;
    part *= 0.55;
  }
  return (sum / all) * 1.7;
}

/** The ring of stones of the campfire: middle and half its size. The ground lies round it. */
const RING = { x: 1520, y: 965, w: 850, h: 300 };
const HORIZON = 784;
/**
 * How much of a bench is left at a pixel of its original. No straight line: its end crumbles, wider toward the bottom
 * corners. stands: how much lighter the pixel is than what lies round it, so that a stone, a leaf or a thread stays
 * longer than the dark gap beside it.
 */
function edge(rim: Rim, x: number, y: number, stands: number): number {
  const loose = Math.max(-1, Math.min(1, stands / 26));
  if (rim !== "ground") {
    const side = Math.min(x, W - x);
    const down = smoothstep(rim.from, 1330, y);
    const soft = mix(26, rim.soft, down);
    const rough = down * (150 * hills(x, y, 260, 170, 3) + 95 * loose);
    return (
      smoothstep(0, soft, side - 6 - rim.inset * down ** 1.5 + rough) * smoothstep(0, 24, side)
    );
  }
  const ring = Math.hypot((x - RING.x) / RING.w, (y - RING.y) / RING.h);
  // Above the horizon there are only stones and logs, and the green round them is gone already.
  const above = 1 - smoothstep(HORIZON - 14, HORIZON, y);
  const far = Math.hypot((x - RING.x) / 1360, (y - 1030) / (y < 1030 ? 235 : 520));
  const ground = smoothstep(0, 0.4, 1.02 - far + 0.14 * hills(x, y, 330, 120, 8) + 0.08 * loose);
  const side = smoothstep(0, 60, Math.min(x, W - x));
  return Math.max(above, ground * side, 1 - smoothstep(0.92, 1.06, ring));
}

async function bench(name: string): Promise<[string, Uint8Array][]> {
  const it = BENCHES[name];
  if (!it) throw new Error(name);
  const tall = it.bottom - it.top;
  const rgb = await read(name, [0, it.top, W, it.bottom]);
  const cut =
    it.key === "gray"
      ? await magick([
          ...[original("brew-cut"), "-resize", `${W}x${H}!`, "-crop", `${W}x${tall}+0+${it.top}`],
          ...["+repage", "-colorspace", "gray", "-depth", "8", "gray:-"],
        ])
      : null;
  const px = new Uint8Array(W * tall * 4);
  for (let y = 0; y < tall; y++)
    for (let x = 0; x < W; x++) {
      const i = y * W + x;
      const [r, g, b] = [rgb[i * 3] ?? 0, rgb[i * 3 + 1] ?? 0, rgb[i * 3 + 2] ?? 0];
      let [a, color] = ungreen(r, g, b);
      if (cut) {
        [a, color] = [(cut[i] ?? 0) / 255, [r, g, b]];
        const row = y + it.top;
        const down = clamp01((row - TABLE.rear) / (TABLE.front - TABLE.rear));
        const far = Math.max(mix(TABLE.left, -8, down) - x, x - mix(TABLE.right, W + 8, down));
        // The rear edge is worn: gray is no wood there.
        const wood = smoothstep(14, 34, Math.max(r, g, b) - Math.min(r, g, b) + (127 - g) / 4);
        const table =
          row > TABLE.rear + 14
            ? 1
            : row > TABLE.rear - 12
              ? wood * smoothstep(-12, 0, row - TABLE.rear)
              : 0;
        a = Math.max(a, table * (1 - smoothstep(-1, 1, far)));
        if (
          GLASS.some((box) => inside(x, row, box)) &&
          Math.max(r, g, b) - Math.min(r, g, b) < 34
        ) {
          const apart = Math.abs((r + g + b) / 3 - 127) / 60;
          const thin = Math.max(0.3, clamp01(apart));
          const clear = color.map((v) => Math.max(0, Math.min(255, (v - (1 - thin) * 127) / thin)));
          [a, color] = [a * thin, clear as unknown as Rgb];
        }
      }
      if (it.gone?.some((box) => inside(x, y + it.top, box))) a = 0;
      px.set([...color, Math.round(a * 255)], i * 4);
    }
  const big = await shrink(px, W, tall, 2048, 512);
  spread(big, 2048, 512);
  for (let i = 3; i < big.length; i += 4) big[i] = 255;
  const small = await shrink(px, W, tall, 1024, 256);
  const lum = (p: Uint8Array, i: number) =>
    0.3 * (p[i * 4] ?? 0) + 0.59 * (p[i * 4 + 1] ?? 0) + 0.11 * (p[i * 4 + 2] ?? 0);
  const fine = await shrink(big, 2048, 512, 1024, 256);
  const round = await blur(fine, 1024, 256, 9);
  for (let i = 0; i < 1024 * 256; i++) {
    const [x, y] = [(((i % 1024) + 0.5) / 1024) * W, ((Math.floor(i / 1024) + 0.5) / 256) * tall];
    const left = edge(it.rim, x, y + it.top, lum(fine, i) - lum(round, i));
    const a = Math.round((small[i * 4 + 3] ?? 0) * left);
    // Steps of 5 are not seen and pack far better.
    small.set([255, 255, 255, a < 6 ? 0 : a > 250 ? 255 : Math.round(a / 5) * 5], i * 4);
  }
  return [
    [`${name}.blp`, encodeBlp(2048, 512, big)],
    [`${name}-cut.png`, packPng(1024, 256, small)],
  ];
}

/** The lake as one round: its right end runs softly into its left one. */
async function lake(): Promise<{ round: number; px: Uint8Array }> {
  const rgb = await read("water", [0, 0, W, H]);
  const over = 620;
  const round = W - over;
  const px = new Uint8Array(round * H * 4).fill(255);
  for (let y = 0; y < H; y++)
    for (let x = 0; x < round; x++) {
      const t = smoothstep(0, 1, x / over);
      for (let k = 0; k < 3; k++) {
        const here = rgb[(y * W + x) * 3 + k] ?? 0;
        const there = rgb[(y * W + Math.min(W - 1, x + round)) * 3 + k] ?? 0;
        px[(y * round + x) * 4 + k] = x < over ? mix(there, here, t) : here;
      }
    }
  return { round, px };
}

async function water(): Promise<[string, Uint8Array][]> {
  const { round, px } = await lake();
  const big = await shrink(px, round, H, 2048, 512);
  const fine = await shrink(px, round, H, 1024, 256);
  const soft = await blur(fine, 1024, 256, 14);
  const light = new Uint8Array(1024 * 256 * 4).fill(255);
  for (let i = 0; i < 1024 * 256; i++) {
    const lum = (p: Uint8Array) =>
      0.3 * (p[i * 4] ?? 0) + 0.59 * (p[i * 4 + 1] ?? 0) + 0.11 * (p[i * 4 + 2] ?? 0);
    const more = smoothstep(9, 52, lum(fine) - lum(soft));
    light.set([more * 226, more * 240, more * 255], i * 4);
  }
  return [
    ["water.blp", encodeBlp(2048, 512, big)],
    ["glints.blp", encodeBlp(512, 256, await shrink(light, 1024, 256, 512, 256))],
  ];
}

/** Only what glows: orange and yellow, on black. */
async function glow(name: keyof typeof GLOWS): Promise<[string, Uint8Array][]> {
  const { of, box, w, h } = GLOWS[name];
  const rgb = await read(of, box);
  const [bw, bh] = [box[2] - box[0], box[3] - box[1]];
  const px = new Uint8Array(bw * bh * 4).fill(255);
  for (let i = 0; i < bw * bh; i++) {
    const [r, g, b] = [rgb[i * 3] ?? 0, rgb[i * 3 + 1] ?? 0, rgb[i * 3 + 2] ?? 0];
    const [x, y] = [(i % bw) / bw, Math.floor(i / bw) / bh];
    const edge = smoothstep(0, 0.05, Math.min(x, 1 - x)) * smoothstep(0, 0.1, Math.min(y, 1 - y));
    const on = smoothstep(70, 150, r - b) * smoothstep(120, 200, r) * edge;
    px.set([r * on, g * on, b * on], i * 4);
  }
  return [[`${name}.blp`, encodeBlp(w, h, await shrink(px, bw, bh, w, h))]];
}

/** Solid in the middle, soft at both sides: the mask that grows with the work and closes in on the bobber. */
function reach(): [string, Uint8Array][] {
  const px = new Uint8Array(256 * 8 * 4).fill(255);
  for (let i = 0; i < 256 * 8; i++) {
    const x = ((i % 256) + 0.5) / 256;
    px[i * 4 + 3] = Math.round(255 * smoothstep(0.004, 0.36, Math.min(x, 1 - x)));
  }
  return [["reach.png", packPng(256, 8, px)]];
}

/**
 * A small lake seen from low above the water, 1 inside and 0 on land. Its shore is eaten by waves: long flat tongues
 * at both sides, never a line. x, y: from -1 to 1.
 */
function pool(x: number, y: number, seed: number): number {
  const round = Math.atan2(y, x);
  const bays =
    0.075 * hills(Math.cos(round) * 2 + 9, Math.sin(round) * 2 + 9, 1.3, 1.3, seed) +
    0.085 * hills(x + 5, y + 5, 0.7, 0.16, seed + 4);
  return 0.8 + bays - Math.hypot(x, y);
}
function pools(): [string, Uint8Array][] {
  const draw = (w: number, h: number, at: (x: number, y: number) => number[]) => {
    const px = new Uint8Array(w * h * 4);
    for (let i = 0; i < w * h; i++) {
      const [x, y] = [(((i % w) + 0.5) / w) * 2 - 1, ((Math.floor(i / w) + 0.5) / h) * 2 - 1];
      const [r = 255, g = 255, b = 255, a = 0] = at(x, y);
      const solid = Math.round((255 * a) / 5) * 5;
      px.set(solid > 5 ? [r, g, b, solid] : [255, 255, 255, 0], i * 4);
    }
    return packPng(w, h, px);
  };
  const mask = (seed: number, more: number) =>
    draw(256, 128, (x, y) => [255, 255, 255, smoothstep(0, 0.13, pool(x, y, seed) + more)]);
  // Lace: thin where the hills of a second noise cross zero, in a band along the shore.
  const foam = draw(512, 128, (x, y) => {
    const d = pool(x, y, 11);
    const band = smoothstep(0.03, 0.09, d) * (1 - smoothstep(0.1, 0.3, d));
    const net = 1 - smoothstep(0, 0.2, Math.abs(hills(x + 3, y + 3, 0.17, 0.11, 21)));
    const patch = smoothstep(-0.25, 0.5, hills(x + 7, y + 7, 0.4, 0.3, 31));
    return [232, 242, 247, clamp01(band * (0.16 + 0.84 * net) * (0.25 + 0.75 * patch))];
  });
  return [
    ["pool-a.png", mask(11, 0)],
    ["pool-b.png", mask(29, 0.05)],
    ["foam.png", foam],
  ];
}

/** Colors in steps of 4, which nobody sees in what moves, and a file a quarter smaller. */
const coarse = (px: Uint8Array): Uint8Array => px.map((v) => (v > 251 ? 255 : v & 0xfc));

/** Something that shines on black: how bright it is becomes how solid it is. */
async function bright(
  name: string,
  of: string,
  box: Box,
  w: number,
  h: number,
  how: (light: number) => number,
  plain = false,
): Promise<[string, Uint8Array][]> {
  const rgb = await read(of, box);
  const [bw, bh] = [box[2] - box[0], box[3] - box[1]];
  const px = new Uint8Array(bw * bh * 4);
  for (let i = 0; i < bw * bh; i++) {
    const c = [rgb[i * 3] ?? 0, rgb[i * 3 + 1] ?? 0, rgb[i * 3 + 2] ?? 0];
    const [x, y] = [(i % bw) / bw, Math.floor(i / bw) / bh];
    const edge = smoothstep(0, 0.03, Math.min(x, 1 - x, y, 1 - y));
    const a = clamp01(how(Math.max(...c) / 255)) * edge;
    if (a <= 0.004) continue;
    const full = plain ? [255, 255, 255] : c.map((v) => Math.min(255, v / Math.max(a, 0.05)));
    px.set([...full, Math.round(a * 255)], i * 4);
  }
  const small = await shrink(px, bw, bh, w, h);
  for (let i = 0; i < w * h; i++) if ((small[i * 4 + 3] ?? 0) < 4) small.fill(0, i * 4, i * 4 + 4);
  return [[`${name}.png`, packPng(w, h, coarse(small))]];
}

/** A thing before green. */
async function thing(
  name: string,
  box: Box,
  w: number,
  h: number,
): Promise<[string, Uint8Array][]> {
  const rgb = await read(name, box);
  const [bw, bh] = [box[2] - box[0], box[3] - box[1]];
  const px = new Uint8Array(bw * bh * 4);
  for (let i = 0; i < bw * bh; i++) {
    const [a, color] = ungreen(rgb[i * 3] ?? 0, rgb[i * 3 + 1] ?? 0, rgb[i * 3 + 2] ?? 0);
    if (a > 0) px.set([...color, Math.round(a * 255)], i * 4);
  }
  const small = await shrink(px, bw, bh, w, h);
  for (let i = 0; i < w * h; i++) if ((small[i * 4 + 3] ?? 0) < 4) small.fill(0, i * 4, i * 4 + 4);
  return [[`${name}.png`, packPng(w, h, coarse(small))]];
}

async function files(): Promise<[string, Uint8Array][]> {
  const fire = (light: number) => light ** 0.85 * 1.15;
  const lists = await Promise.all([
    ...Object.keys(BENCHES).map(bench),
    water(),
    reach(),
    pools(),
    glow("coals"),
    glow("embers"),
    bright("flame-a", "flame-a", [180, 50, 844, 944], 256, 512, fire),
    bright("flame-b", "flame-b", [40, 200, 984, 776], 512, 256, fire),
    // A candle's flame stands before gray in its original, so only what is brighter than that.
    bright("candle", "brew", [276, 690, 364, 806], 64, 128, (l) => smoothstep(0.62, 0.9, l)),
    bright("steam", "steam", [130, 80, 910, 920], 256, 256, (l) => l * 1.35, true),
    bright("iron", "iron", [36, 436, 988, 590], 256, 64, (l) => smoothstep(0.1, 0.24, l)),
    bright("splash-a", "splash-a", [75, 100, 2023, 2048], 256, 256, (l) =>
      smoothstep(0.05, 0.8, l),
    ),
    bright("splash-b", "splash-b", [24, 791, 2024, 1791], 256, 128, (l) =>
      smoothstep(0.05, 0.8, l),
    ),
    thing("bobber", [271, 128, 1391, 2368], 128, 256),
    thing("fish", [144, 168, 2544, 1368], 512, 256),
    thing("hammer", [6, 256, 1006, 756], 512, 256),
    thing("gear", [42, 42, 982, 982], 256, 256),
    thing("stand", [376, 240, 1376, 2336], 256, 512),
    thing("needle", [172, 60, 672, 960], 256, 512),
  ]);
  return lists.flat();
}

export const hash = (bytes: Uint8Array): string =>
  new Bun.CryptoHasher("sha256").update(bytes).digest("hex");

/** The mean difference of two pictures, 0 to 255. Another ImageMagick may round differently. */
function apart(name: string, a: Uint8Array, b: Uint8Array): number {
  const open = name.endsWith(".blp") ? decodeBlp : decodePng;
  const [p, q] = [open(a).rgba, open(b).rgba];
  if (p.length !== q.length) return 255;
  return p.reduce((sum, v, i) => sum + Math.abs(v - (q[i] ?? 0)), 0) / p.length;
}

if (import.meta.main) {
  const task = process.argv[2];
  if (task !== "build" && task !== "check")
    throw new Error("Usage: bun tools/scene-art/build.ts build | check");
  const made = (await files()).sort(([a], [b]) => (a < b ? -1 : 1));
  if (task === "build") {
    mkdirSync(OUT, { recursive: true });
    for (const [name, bytes] of made) writeFileSync(join(OUT, name), bytes);
    const list = Object.fromEntries(made.map(([name, bytes]) => [name, hash(bytes)]));
    writeFileSync(SHIPPED, `${JSON.stringify(list, null, 2)}\n`);
    const size = made.reduce((sum, [, bytes]) => sum + bytes.length, 0);
    console.log(`scene-art build: ${made.length} files, ${(size / 1048576).toFixed(2)} MiB`);
    if (size > BUDGET) throw new Error("scene-art: over the budget");
  } else {
    const wrong = made.filter(([name, bytes]) => {
      const file = join(OUT, name);
      return !existsSync(file) || apart(name, bytes, readFileSync(file)) > 0.5;
    });
    for (const [name] of wrong) console.error(`scene-art: ${name} is not what the sources give`);
    const known = new Set(made.map(([name]) => name));
    const more = readdirSync(OUT).filter((name) => !known.has(name));
    for (const name of more) console.error(`scene-art: ${name} is made by nothing`);
    if (wrong.length || more.length) process.exit(1);
    console.log("scene-art check: OK");
  }
}
