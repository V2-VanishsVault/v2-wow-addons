/**
 * Lustre's strips, drawn by code: 14 gray bar textures, and the six finishes the owner first drew into them
 * (ADR-0110). scripts/textures.ts writes the strips.
 *
 * The owner drew them first for an AddOn of their own (their MIT work), in Python. This file draws the same
 * pixels. So it keeps that program's random numbers (Python's: Mersenne Twister) and its lattice hash, and
 * bar-textures.test.ts holds a hash of the gray values: a change here must be a change somebody wanted.
 *
 * Every strip here is 256 x 32 and opaque gray, because the game tints a bar's texture with the bar's color.
 * DaylightUI stretches one strip over the whole bar; it never repeats it. The strips of 512 x 64
 * have files of their own: sharp-textures.ts, wisps.ts, futhark-runes.ts, arcane-circle.ts and
 * moonscript-strip.ts.
 *
 * No strip ships with a finish in it any more: the game lays a picture of light over the bar (bar-lights.ts,
 * ADR-0116). The finishes stay here as what those pictures are measured against.
 */
import { clamp01, mod, once, type Picture, sdSegment, smoothstep, TAU } from "./texture-kit.ts";

export const BAR_W = 256;
export const BAR_H = 32;

/** A drawing: the gray (0 to 1, clamped later) of the texel x, y; t is its height, 0 top to 1 bottom. */
type Draw = (x: number, y: number, t: number) => number;
type Point = readonly [number, number];
type Stroke = readonly Point[];

const { PI } = Math;
const bump = (v: number, at: number, width: number): number => Math.exp(-(((v - at) / width) ** 2));
const heightOf = (y: number): number => y / (BAR_H - 1);

// -------------------------------------------------------------------------------------------------
// Fixed random numbers, the same as Python's.
// -------------------------------------------------------------------------------------------------

/** Python's random.Random(seed) for a small whole seed: the 32-bit Mersenne Twister. */
export class PythonRandom {
  private readonly state = new Uint32Array(624);
  private at = 624;

  constructor(seed: number) {
    const s = this.state;
    const get = (i: number): number => s[i] as number;
    const last = (i: number): number => get(i - 1) ^ (get(i - 1) >>> 30);
    s[0] = 19650218;
    for (let i = 1; i < 624; i++) s[i] = Math.imul(1812433253, last(i)) + i;
    // Python seeds with a list of 32-bit words; a small seed is a list of one.
    let i = 1;
    const step = () => {
      if (++i < 624) return;
      s[0] = get(623);
      i = 1;
    };
    for (let k = 0; k < 624; k++) {
      s[i] = (get(i) ^ Math.imul(last(i), 1664525)) + seed;
      step();
    }
    for (let k = 0; k < 623; k++) {
      s[i] = (get(i) ^ Math.imul(last(i), 1566083941)) - i;
      step();
    }
    s[0] = 0x80000000;
  }

  private word(): number {
    const s = this.state;
    if (this.at === 624) {
      for (let i = 0; i < 624; i++) {
        const y = ((s[i] as number) & 0x80000000) | ((s[(i + 1) % 624] as number) & 0x7fffffff);
        s[i] = (s[(i + 397) % 624] as number) ^ (y >>> 1) ^ (y & 1 ? 0x9908b0df : 0);
      }
      this.at = 0;
    }
    let y = s[this.at++] as number;
    y ^= y >>> 11;
    y ^= (y << 7) & 0x9d2c5680;
    y ^= (y << 15) & 0xefc60000;
    return (y ^ (y >>> 18)) >>> 0;
  }

  /** 0 up to 1, with 53 random bits. */
  random(): number {
    const a = this.word() >>> 5;
    const b = this.word() >>> 6;
    return (a * 67108864 + b) / 9007199254740992;
  }

  uniform(lo: number, hi: number): number {
    return lo + (hi - lo) * this.random();
  }

  /** A whole number from lo to hi, both included. */
  randint(lo: number, hi: number): number {
    const n = hi - lo + 1;
    const shift = Math.clz32(n);
    for (;;) {
      const r = this.word() >>> shift;
      if (r < n) return lo + r;
    }
  }
}

/** `count` lists of random numbers, one number for each range. */
function scatter<const R extends readonly Point[]>(seed: number, count: number, ranges: R) {
  const rnd = new PythonRandom(seed);
  return Array.from(
    { length: count },
    () => ranges.map(([lo, hi]) => rnd.uniform(lo, hi)) as { [K in keyof R]: number },
  );
}

const BITS_20 = 2 ** 20;
const BITS_24 = 2 ** 24;
const BITS_32 = 2 ** 32;

/**
 * A fixed random number, 0 to 1, for a lattice point. The original works in 64 bits and keeps 24 of them.
 * Those depend only on the low 40 bits of its product, so two halves of 20 bits give the same number
 * without BigInt. ix, iy and seed are never negative.
 */
export function hash01(ix: number, iy: number, seed: number): number {
  const n = ix * 374761393 + iy * 668265263 + seed * 2654435761;
  const high = Math.floor(n / BITS_32);
  const low = n >>> 0;
  // n ^ (n >> 13), as a high and a low 32-bit half.
  const mixed = (low ^ ((low >>> 13) | (high << 19))) >>> 0;
  const top = (high ^ (high >>> 13)) * 4096 + (mixed >>> 20);
  const product =
    (mixed % BITS_20) * 1274126177 + (((top % BITS_20) * 1274126177) % BITS_20) * BITS_20;
  const kept = (product % BITS_24) ^ (Math.floor(product / 65536) % BITS_24);
  return kept / 0xffffff;
}

/** Smooth noise with a step of `cell` texels. Its lattice wraps after the whole bar, rounded to a step. */
function noise(x: number, y: number, cell: number, seed: number): number {
  const period = Math.max(1, Math.round(BAR_W / cell));
  const gx = x / cell;
  const gy = y / cell;
  const x0 = Math.floor(gx);
  const y0 = Math.floor(gy);
  const fx = gx - x0;
  const fy = gy - y0;
  const sx = fx * fx * (3 - 2 * fx);
  const sy = fy * fy * (3 - 2 * fy);
  const row = (j: number): number => {
    const a = hash01(x0 % period, j, seed);
    return a + (hash01((x0 + 1) % period, j, seed) - a) * sx;
  };
  const top = row(y0);
  return top + (row(y0 + 1) - top) * sy;
}

function fbm(x: number, y: number, cell: number, seed: number, octaves: number): number {
  let total = 0;
  let norm = 0;
  for (let o = 0; o < octaves; o++) {
    const amp = 0.5 ** o;
    total += amp * noise(x, y, cell / 2 ** o, seed + o * 101);
    norm += amp;
  }
  return total / norm;
}

/** The light the patterned strips share: a little brighter high up, shaded low down. */
const lit = (v: number, t: number): number =>
  v + 0.06 * bump(t, 0.18, 0.18) - 0.1 * smoothstep(0.72, 1, t);

/** The shortest way across the bar, so a shape that leaves one end comes back at the other. */
const around = (dx: number): number => mod(dx + BAR_W / 2, BAR_W) - BAR_W / 2;

// -------------------------------------------------------------------------------------------------
// The three lights: strips that are nothing but a finish.
// -------------------------------------------------------------------------------------------------

/** Satin ribbon: a soft sheen high up, a gentle shade low down. */
const satin: Draw = (_x, _y, t) =>
  0.74 + 0.26 * bump(t, 0.28, 0.13) + 0.08 * bump(t, 0.62, 0.2) - 0.2 * smoothstep(0.7, 1, t);

/** A cast bar of metal: a bright bevel along the top, a flat face, a dark bevel below. */
const ingot: Draw = (_x, y, t) => {
  if (y <= 2) return 1 - 0.06 * y;
  if (y === 3) return 0.62;
  if (y >= BAR_H - 4) return 0.42 + 0.04 * (BAR_H - 1 - y);
  return 0.86 - 0.14 * smoothstep(0.1, 0.9, t);
};

/** Deep at the edges, a soft glow through the middle. */
const velvet: Draw = (_x, _y, t) => 0.5 + 0.48 * bump(t, 0.48, 0.3);

// -------------------------------------------------------------------------------------------------
// Materials.
// -------------------------------------------------------------------------------------------------

/** Hand-hammered metal: shallow dents, each lit from the top left. */
const hammered = (): Draw => {
  const dents = scatter(7, 90, [
    [0, BAR_W],
    [0, BAR_H],
    [3.5, 7.5],
  ]);
  return (x, y, t) => {
    let v = 0.78 + 0.12 * bump(t, 0.2, 0.25) - 0.12 * smoothstep(0.65, 1, t);
    for (const [cx, cy, r] of dents) {
      const dx = around(x - cx);
      const dy = y - cy;
      const d = Math.hypot(dx, dy);
      if (d < r) v += 0.16 * (1 - d / r) * (-(dx + dy) / (r * 1.4));
    }
    return v;
  };
};

/** A cut gem: slanted planes of uneven width and light, a faint bright ridge where two meet. */
const facet = (): Draw => {
  const rnd = new PythonRandom(11);
  const edges: number[] = [];
  for (let at = 0; at < BAR_W + 64; at += rnd.uniform(26, 58)) edges.push(at);
  const planes = edges.map((from) => ({ from, light: rnd.uniform(0.74, 0.95) }));
  return (x, y, t) => {
    const pos = x + 0.45 * (y - BAR_H / 2) + 16;
    const plane = planes.findLast((p) => p.from <= pos) ?? { from: 0, light: 0 };
    const ridge = pos - plane.from < 1.5 ? 0.07 : 0;
    return plane.light + ridge + 0.08 * bump(t, 0.15, 0.15) - 0.1 * smoothstep(0.75, 1, t);
  };
};

/** Fine lines along the bar over a soft fall of light. */
const pinstripe: Draw = (_x, y, t) => 0.9 - 0.18 * t + ([0, 0.1, -0.05, 0][y % 4] as number);

/** Frosted glass: a fine grain and a bright top edge. */
const hoarfrost = (): Draw => {
  const w = BAR_W / 2;
  const h = BAR_H / 2;
  const rnd = new PythonRandom(23);
  const grain = Float64Array.from({ length: (w + 1) * (h + 1) }, () => rnd.random());
  const at = (x: number, y: number): number =>
    grain[Math.min(y, h) * (w + 1) + Math.min(x, w)] as number;
  return (x, y, t) => {
    const x0 = Math.floor(x / 2);
    const y0 = Math.floor(y / 2);
    const fx = x / 2 - x0;
    const fy = y / 2 - y0;
    const top = at(x0, y0) * (1 - fx) + at(x0 + 1, y0) * fx;
    const low = at(x0, y0 + 1) * (1 - fx) + at(x0 + 1, y0 + 1) * fx;
    const n = top * (1 - fy) + low * fy;
    return 0.8 + 0.14 * (n - 0.5) + 0.16 * smoothstep(0.4, 0, t) - 0.1 * smoothstep(0.75, 1, t);
  };
};

/** Brushed steel: fine streaks along the bar and a broad glint across it. */
const brushedSteel: Draw = (x, y, t) => {
  const streak = noise(x, y, 1, 9) * 0.4 + noise(x / 18, y, 1, 13) * 0.6;
  const glint = bump(t, 0.32, 0.18) * (0.6 + 0.4 * noise(x, 0, 64, 17));
  return lit(0.72 + 0.16 * (streak - 0.5) + 0.22 * glint, t);
};

/** Old parchment: a mottled ground, darker stains, a fine grain. */
const parchment: Draw = (x, y, t) => {
  const ground = fbm(x, y, 28, 3, 4) - 0.5;
  const stain = smoothstep(0.56, 0.74, fbm(x, y, 44, 31, 3));
  return lit(0.8 + 0.3 * ground - 0.2 * stain + 0.05 * (hash01(x, y, 77) - 0.5), t);
};

// -------------------------------------------------------------------------------------------------
// Pictures.
// -------------------------------------------------------------------------------------------------

/** Rays that fan up from below the middle of the bar. */
const sunburst: Draw = (x, y, t) => {
  const dx = x - BAR_W / 2;
  const angle = Math.atan2(dx, BAR_H * 1.6 - y);
  const rays = (0.5 + 0.5 * Math.cos(angle * 34)) ** 3;
  const near = Math.exp(-Math.abs(dx) / 70);
  return lit(0.66 + 0.26 * rays * (0.35 + 0.65 * near) + 0.1 * near, t);
};

/** Two rolling crests along the bar, each with a small curl past its peaks. */
const tide: Draw = (x, y, t) => {
  let v = 0.66 + 0.06 * (fbm(x, y, 30, 51, 2) - 0.5);
  for (const [phase, middle] of [
    [0, 11],
    [0.5, 22],
  ] as const) {
    v += 0.28 * bump(y, middle - 5 * Math.sin(TAU * (x / 64 + phase)), 1.3);
    const px = mod(x - 64 * (0.25 - phase), 64) - 8;
    if (px > -2) v += 0.22 * bump(Math.hypot(px, y - (middle - 2)), 3.2, 0.8);
  }
  return lit(v, t);
};

/** Lightning in cloud: bright forks over a softly moving gloom. */
const storm: Draw = (x, y, t) => {
  const drift = fbm(x, y, 36, 71, 2);
  const n = fbm(x + 40 * drift, y * 1.2, 30, 73, 4);
  const forks = (1 - Math.abs(2 * n - 1)) ** 9;
  return lit(0.55 + 0.45 * forks + 0.12 * (drift - 0.5), t);
};

/** Cooling lava: dark plates split by glowing cracks. */
const ember = (): Draw => {
  // One point in each cell of a grid of 12 by 2, so the plates are of even size.
  const rnd = new PythonRandom(67);
  const points: Point[] = [];
  for (let c = 0; c < 12; c++)
    for (let r = 0; r < 2; r++)
      points.push([(c + rnd.uniform(0.15, 0.85)) * 21, (r + rnd.uniform(0.15, 0.85)) * 16]);
  return (x, y, t) => {
    let first = 1e9;
    let second = 1e9;
    for (const [px, py] of points) {
      const d = Math.hypot(around(x - px), (y - py) * 1.4);
      if (d < first) {
        second = first;
        first = d;
      } else if (d < second) second = d;
    }
    const gap = second - first; // 0 on a crack
    const plate = 0.46 + 0.1 * fbm(x, y, 14, 97, 3);
    return lit(plate + 0.22 * Math.exp(-gap / 3.5) + 0.4 * (1 - smoothstep(0, 1.6, gap)), t);
  };
};

// -------------------------------------------------------------------------------------------------
// Writing, drawn from pen strokes.
// -------------------------------------------------------------------------------------------------

const FAR = 9;

/** The distance from a texel to the nearest stroke, across the bar's ends too. Past 9 it stays 9. */
function strokeField(strokes: readonly Stroke[]): (x: number, y: number) => number {
  const field = new Float64Array(BAR_W * BAR_H).fill(FAR);
  for (const points of strokes)
    for (const [k, [bx, by]] of points.entries()) {
      const [ax, ay] = points[k - 1] ?? [bx, by];
      if (k === 0) continue;
      const x0 = Math.trunc(Math.min(ax, bx) - FAR);
      const x1 = Math.trunc(Math.max(ax, bx) + FAR);
      const y0 = Math.max(0, Math.trunc(Math.min(ay, by) - FAR));
      const y1 = Math.min(BAR_H - 1, Math.trunc(Math.max(ay, by) + FAR));
      for (let y = y0; y <= y1; y++)
        for (let x = x0; x <= x1; x++) {
          const i = y * BAR_W + mod(x, BAR_W);
          const d = sdSegment(x + 0.5, y + 0.5, ax, ay, bx, by);
          if (d < (field[i] as number)) field[i] = d;
        }
    }
  return (x, y) => field[y * BAR_W + x] as number;
}

/** Part of an ellipse as a stroke, from the angle a0 to a1 (0 is right, and up is a quarter turn). */
function arc(
  cx: number,
  cy: number,
  rx: number,
  ry: number,
  a0: number,
  a1: number,
  steps: number,
) {
  return Array.from({ length: steps + 1 }, (_, k): Point => {
    const a = a0 + ((a1 - a0) * k) / steps;
    return [cx + rx * Math.cos(a), cy - ry * Math.sin(a)];
  });
}

/**
 * A flowing script of our own, in no language. Each word is one pen line that loops along the baseline,
 * with a swash in and a curl out. Some loops rise tall, some drop below the line, some carry a mark.
 */
const elvenScript = (): Draw => {
  const rnd = new PythonRandom(131);
  const base = 20;
  const pitch = 7;
  const words: number[][] = []; // the height of every loop; below 0 it drops
  let used = 0;
  for (;;) {
    const n = rnd.randint(4, 7);
    if (used + n * pitch + 14 + 5 * (words.length + 1) > BAR_W) break;
    words.push(
      Array.from({ length: n }, () => {
        const r = rnd.random();
        return r < 0.22 ? 13 : r < 0.36 ? -9 : rnd.uniform(5, 7);
      }),
    );
    used += n * pitch + 14;
  }
  const gap = (BAR_W - used) / words.length;
  const strokes: Stroke[] = [];
  let x = gap / 2;
  for (const heights of words) {
    const line = arc(x + 3, base + 1, 4, 3, 1.25 * PI, 1.95 * PI, 8);
    const left = x + 7;
    for (const [k, height] of heights.entries()) {
      for (let step = 0; step <= 18; step++) {
        const a = (TAU * step) / 18;
        const lift = ((1 - Math.cos(a)) / 2) * (height > 0 ? 1 : 0.9);
        line.push([left + pitch * (k + step / 18) - 2.6 * Math.sin(a), base - height * lift]);
      }
      if (height > 0 && rnd.random() < 0.3) {
        const middle = left + pitch * (k + 0.5);
        const top = base - height - 3.5;
        if (rnd.random() < 0.5)
          strokes.push([
            [middle - 0.3, top],
            [middle + 0.3, top - 0.4],
          ]);
        else strokes.push(arc(middle, top + 0.6, 2.4, 1.3, 0.15 * PI, 0.85 * PI, 8));
      }
    }
    const end = left + pitch * heights.length;
    line.push(...arc(end + 2.2, base - 2.2, 2.2, 2.2, 1.5 * PI, 2.6 * PI, 10));
    strokes.push(line);
    x = end + 7 + gap;
  }
  // Slanted a little, like a quick hand.
  const distance = strokeField(
    strokes.map((s) => s.map(([px, py]): Point => [px + 0.25 * (base - py), py])),
  );
  return (px, py, t) => {
    const d = distance(px, py);
    const ground = 0.58 + 0.07 * (fbm(px, py, 34, 141, 2) - 0.5);
    return lit(ground + 0.4 * clamp01(1.15 - d) + 0.14 * Math.exp(-d / 1.8), t);
  };
};

// -------------------------------------------------------------------------------------------------
// The finishes.
// -------------------------------------------------------------------------------------------------

/**
 * The gray of a strip's texel under a light: v is the gray without it, y the row, t its height.
 */
type Light = (v: number, y: number, t: number) => number;

/** A round rod: dark along both edges, with a bright line a third of the way down. */
const tube: Light = (v, _y, t) => {
  const body = Math.sin(PI * (t * 0.94 + 0.03)) ** 0.7;
  return v * (0.42 + 0.58 * body) + 0.3 * bump(t, 0.3, 0.09);
};

/** A glass face: the top half lit, down to a sharp line; the lower half in shade, less so at its foot. */
const glass: Light = (v, _y, t) =>
  t < 0.48
    ? v * 0.9 + 0.1 + 0.26 * (1 - t / 0.48) ** 1.5
    : v * (0.72 + 0.18 * smoothstep(0.75, 1, t));

/** A raised plate: a bright edge along the top, a dark one below. */
const bevel: Light = (v, y) => {
  if (y <= 1) return v * 0.6 + 0.4;
  if (y === 2) return v * 0.9 + 0.12;
  if (y >= BAR_H - 2) return v * 0.45;
  if (y === BAR_H - 3) return v * 0.7;
  return v * 0.96;
};

/** The light of a plain strip: its rows of gray over their average, multiplied in. */
function lightOf(draw: Draw): Light {
  const rows = Array.from({ length: BAR_H }, (_, y) => clamp01(draw(0, y, heightOf(y))));
  const mean = rows.reduce((sum, v) => sum + v, 0) / BAR_H;
  return (v, y, t) => (v * clamp01(draw(0, y, t))) / mean;
}

const FINISH_LIGHTS = {
  tube,
  glass,
  bevel,
  ingot: lightOf(ingot),
  satin: lightOf(satin),
  velvet: lightOf(velvet),
} as const;
export type Finish = keyof typeof FINISH_LIGHTS;
/** The six finishes, in the order the player sees them. */
export const FINISHES = Object.keys(FINISH_LIGHTS) as Finish[];

/** Strips that are themselves a light. The page says so, because a finish on top gives two. */
export const LIGHTS: readonly string[] = ["gloss", "ingot", "matte", "satin", "soft", "velvet"];

// -------------------------------------------------------------------------------------------------
// The strips, as pictures.
// -------------------------------------------------------------------------------------------------

/** A strip's gray, 0 to 1, row by row from the top. */
export type Grays = Float64Array;

/** A strip of Lustre's: 256 x 32, or 512 x 64. */
export type BarPicture = Picture & { kind: "bar" };

/** Rounds as Python does: a half goes to the even neighbor. A few texels of ember-bevel are exact halves. */
const toByte = (v: number): number => (v % 1 === 0.5 ? 2 * Math.round(v / 2) : Math.round(v));

export function toPixels(grays: Grays): Uint8Array {
  const out = new Uint8Array(grays.length * 4).fill(255);
  for (const [i, v] of grays.entries()) out.fill(toByte(clamp01(v) * 255), i * 4, i * 4 + 3);
  return out;
}

function drawGrays(draw: Draw): Grays {
  return Float64Array.from({ length: BAR_W * BAR_H }, (_, i) => {
    const y = Math.floor(i / BAR_W);
    return clamp01(draw(i % BAR_W, y, heightOf(y)));
  });
}

/** A strip of 256 x 32 with a finish drawn into it, as the owner's own files were. Not shipped. */
export function finished(grays: Grays, finish: Finish): Grays {
  const light = FINISH_LIGHTS[finish];
  return grays.map((v, i) => {
    const y = Math.floor(i / BAR_W);
    return light(v, y, heightOf(y));
  });
}

/** Each drawing by its name. The ones in a function first draw their random numbers or their strokes. */
const DRAWINGS: Record<string, () => Draw> = {
  "brushed-steel": () => brushedSteel,
  "elven-script": elvenScript,
  ember,
  facet,
  hammered,
  hoarfrost,
  ingot: () => ingot,
  parchment: () => parchment,
  pinstripe: () => pinstripe,
  satin: () => satin,
  storm: () => storm,
  sunburst: () => sunburst,
  tide: () => tide,
  velvet: () => velvet,
};

/** Strips whose two ends do not meet: their planes or their noise do not wrap after 256 texels. */
export const ONE_WAY: readonly string[] = ["brushed-steel", "facet", "hoarfrost", "storm"];

/** The grays of the 14 strips, before they are rounded to bytes. */
export const STRIP_GRAYS: Readonly<Record<string, () => Grays>> = Object.fromEntries(
  Object.entries(DRAWINGS).map(([name, draw]) => [name, once(() => drawGrays(draw()))]),
);

/** The 14 strips. */
export const STRIP_PICTURES: readonly BarPicture[] = Object.entries(STRIP_GRAYS).map(
  ([name, grays]) => ({
    name,
    width: BAR_W,
    height: BAR_H,
    kind: "bar",
    ...(ONE_WAY.includes(name) ? {} : { tile: "x" }),
    pixels: once(() => toPixels(grays())),
  }),
);
