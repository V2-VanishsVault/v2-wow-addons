/**
 * Four of Lustre's bar textures, drawn sharp: Smoke, Holy Beams, Torn Parchment and Beaten Metal. They take up
 * the ideas of the soft Shadow, Holy, Parchment and Hammered with clean edges. Both kinds ship (ADR-0110).
 *
 * A drawing gives the gray of a point in a space of 256 x 32, x along the bar and y down it, and its two ends
 * meet. The files are 512 x 64: DaylightUI stretches one over the whole bar, and on a large unit frame half
 * the texels look soft. Each texel is the average of 4 x 4 points, so an edge is about one texel wide.
 *
 * sharp-textures.test.ts holds a hash of the gray values: a change here must be a change somebody wanted.
 */
import {
  type BarPicture,
  type Grays,
  BAR_H as H,
  hash01,
  PythonRandom,
  toPixels,
  BAR_W as W,
} from "./bar-textures.ts";
import { clamp01, gauss, mix, mod, once, sdSegment, smoothstep } from "./texture-kit.ts";

export const SHARP_W = 512;
export const SHARP_H = 64;

/** The gray (0 to 1, clamped later) at x, y, in units of 256 x 32. */
type Draw = (x: number, y: number) => number;
type Point = readonly [number, number];
type Range = readonly [number, number];

/** How far an edge fades, in units: with the 4 x 4 points of a texel, about one texel in all. */
const EDGE = 0.175;
/** 1 inside a shape (d below 0), 0 outside. */
const inside = (d: number): number => clamp01(0.5 - d / EDGE);
/** A line this half width, d away. */
const line = (d: number, half: number): number => inside(Math.abs(d) - half);
/** The shortest way across the strip, so a shape that leaves one end comes back at the other. */
const around = (dx: number): number => mod(dx + W / 2, W) - W / 2;

// -------------------------------------------------------------------------------------------------
// Smoke.
// -------------------------------------------------------------------------------------------------

/** Smooth noise along the bar, 0 to 1, with n steps. */
function swell(x: number, n: number, seed: number): number {
  const g = (mod(x, W) / W) * n;
  const i = Math.floor(g);
  return mix(hash01(i % n, 0, seed), hash01((i + 1) % n, 0, seed), smoothstep(0, 1, g - i));
}

/**
 * Smoke that rolls: flat sheets in four grays that pinch out to points, wound into curls by a row of whirls.
 * A sheet has a thin lit edge above and a thin shade below. No winding is thinner than about two units.
 */
const smoke = (): Draw => {
  // Chosen by eye among 400: even curls, no slivers.
  const seed = 270;
  const rnd = new PythonRandom(seed);
  const count = 8;
  const whirls = Array.from({ length: count }, (_, i) => ({
    x: ((i + 0.5 * rnd.random()) * W) / count,
    y: i % 2 ? rnd.uniform(9, 12) : rnd.uniform(20, 24),
    r: rnd.uniform(9, 14),
    turn: (i % 2 ? 1 : -1) * rnd.uniform(3.7, 4.8),
  }));
  // Each sheet: its middle, half its depth, its gray, how often it swells. A later one lies on top.
  const sheets = (
    [
      [9, 5.5, 0.64, 9],
      [24, 6, 0.64, 9],
      [5.5, 3, 0.77, 11],
      [26, 3.4, 0.77, 11],
      [16, 3.6, 0.92, 10],
    ] as const
  ).map(([at, half, tone, swells], i) => ({ at, half, tone, swells, seed: 10 * seed + i }));
  /** The gray of the sheet at a point: where was it before the whirls turned it? */
  const tone = (x: number, y: number): number => {
    let px = x;
    let py = y;
    for (const w of whirls) {
      const dx = around(px - w.x);
      const dy = py - w.y;
      const q = Math.hypot(dx, dy) / w.r;
      if (q > 2.4) continue;
      const a = w.turn * Math.exp(-q * q * 1.6);
      px = w.x + dx * Math.cos(a) - dy * Math.sin(a);
      py = w.y + dx * Math.sin(a) + dy * Math.cos(a);
    }
    py += 9 * (swell(px, 8, 10 * seed + 9) - 0.5);
    let gray = 0.51;
    for (const s of sheets) {
      const half = s.half * (1.75 * swell(px, s.swells, s.seed) - 0.12);
      // A sheet ends round, not in a hair, which the whirls would draw out into a scratch.
      const deep = half < 1.6 ? 1.6 * Math.sqrt(clamp01(half - 0.6)) : half;
      if (Math.abs(py - s.at) < deep) gray = s.tone;
    }
    return gray;
  };
  return (x, y) => {
    const here = tone(x, y);
    const above = tone(x - 0.6, y - 1);
    if (above === here) return here;
    return above < here ? here + 0.12 : here * 0.87;
  };
};

// -------------------------------------------------------------------------------------------------
// Holy Beams.
// -------------------------------------------------------------------------------------------------

/** Where a beam starts on the top edge, its width there and at the bottom, and its light. */
type Beam = readonly [x: number, top: number, low: number, light: number];
/** Broad faint beams behind, slim bright ones in front. Placed by hand, so that they make no stripes. */
const BROAD: readonly Beam[] = [
  [4, 9, 21, 0.15],
  [47, 6, 15, 0.13],
  [86, 11, 25, 0.16],
  [134, 7, 17, 0.13],
  [173, 10, 23, 0.16],
  [219, 6, 15, 0.14],
];
const SLIM: readonly Beam[] = [
  [7, 3, 6.5, 0.2],
  [28, 1.6, 3.6, 0.17],
  [62, 2, 4.4, 0.17],
  [83, 2.4, 5, 0.2],
  [94, 1.4, 3, 0.17],
  [120, 2, 4.6, 0.17],
  [153, 1.6, 3.4, 0.17],
  [171, 3, 6.5, 0.2],
  [200, 2, 4.2, 0.17],
  [236, 2.2, 4.8, 0.18],
];
/** Glints in the dark between the beams: where, and how far their points reach. */
const GLINTS: readonly (readonly [x: number, y: number, r: number])[] = [
  [57, 17, 7.5],
  [114, 9, 5],
  [149, 19, 7.5],
  [196, 11, 5.5],
  [241, 21, 6.5],
];

/** A glint of light: four long needle points, the upright ones longer. */
function glint(dx: number, dy: number, r: number): number {
  const ax = Math.abs(dx);
  const ay = Math.abs(dy);
  if (ax > r + 1 || ay > r + 1) return 0;
  const needle = (a: number, b: number, long: number): number => {
    const t = clamp01(1 - a / long);
    return b - (0.1 + 0.095 * r * t * t);
  };
  const up = ay < r ? needle(ay, ax, r) : 1;
  const flat = ax < 0.72 * r ? needle(ax, ay, 0.72 * r) : 1;
  return inside(Math.min(up, flat, Math.hypot(ax, ay) - 0.15 * r));
}

/** Slanted light from a window: each beam is narrow at the top edge and widens as it falls. */
const holyBeams: Draw = (x, y) => {
  const t = y / H;
  const fall = 1.22 - 0.5 * t;
  const edgeOf = ([at, top, low]: Beam): number =>
    (Math.abs(around(x - at - 0.85 * y)) - mix(top, low, t) / 2) * 0.76;
  let v = 0.62 - 0.02 * t;
  for (const beam of BROAD) {
    const d = edgeOf(beam);
    v += fall * (0.93 * beam[3] * inside(d) + 0.07 * line(d + 0.6, 0.6));
  }
  for (const beam of SLIM) {
    const d = edgeOf(beam);
    v += fall * beam[3] * inside(d) - 0.06 * line(d - 0.5, 0.5);
  }
  for (const [gx, gy, r] of GLINTS) v = mix(v, 1, glint(around(x - gx), y - gy, r));
  return v;
};

// -------------------------------------------------------------------------------------------------
// Torn Parchment.
// -------------------------------------------------------------------------------------------------

/** The uneven outline of a tear: straight runs between random points, coarse and fine. */
function torn(x: number, seed: number): number {
  let v = 0;
  for (const [k, [step, amount]] of [
    [16, 1],
    [4, 0.55],
    [1.6, 0.3],
  ].entries() as Iterable<[number, Point]>) {
    const n = Math.round(W / step);
    const g = (mod(x, W) / W) * n;
    const i = Math.floor(g);
    v += amount * (mix(hash01(i, k, seed), hash01((i + 1) % n, k, seed), g - i) - 0.5);
  }
  return v;
}

/** A bent line that thins toward its end (a crack) or toward both (a fiber, which has a light of its own). */
type Stroke = { points: readonly Point[]; half: number; both: boolean; light: number };

/** The strokes near a place: a search through all of them for every point would take far too long. */
function strokesNear(strokes: readonly Stroke[]): (x: number) => readonly Stroke[] {
  const cell = 4;
  const cells = Array.from({ length: W / cell }, (_, i) =>
    strokes.filter(({ points }) => {
      const xs = points.map(([x]) => x);
      const lo = Math.min(...xs) - 3;
      const span = Math.max(...xs) + 3 - lo;
      return mod(i * cell - lo, W) <= span || mod(lo - i * cell, W) <= cell;
    }),
  );
  return (x) => cells[Math.floor(mod(x, W) / cell)] as Stroke[];
}

/** How much of a point a stroke covers. */
function covers({ points, half, both }: Stroke, x: number, y: number): number {
  let best = 0;
  const px = (points[0] as Point)[0] + around(x - (points[0] as Point)[0]);
  const last = points.length - 1;
  for (let i = 0; i < last; i++) {
    const [ax, ay] = points[i] as Point;
    const [bx, by] = points[i + 1] as Point;
    const d = sdSegment(px, y, ax, ay, bx, by);
    if (d > half + EDGE) continue;
    const h = clamp01(
      ((px - ax) * (bx - ax) + (y - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2),
    );
    const along = (i + h) / last;
    const thin = both ? Math.abs(2 * along - 1) : along;
    best = Math.max(best, line(d, mix(half, 0.12, thin)));
  }
  return best;
}

/** Fibers pressed into the sheet: short bent hairs, lighter and darker, mostly along it. */
function fibers(seed: number, count: number, strength: number): Stroke[] {
  const rnd = new PythonRandom(seed);
  return Array.from({ length: count }, () => {
    const [x, y, long] = [rnd.uniform(0, W), rnd.uniform(0, H), rnd.uniform(4, 15)];
    const turn = rnd.uniform(-0.6, 0.6) + (rnd.random() < 0.14 ? 1.2 : 0);
    const bend = rnd.uniform(-0.55, 0.55);
    const points = [-0.5, -0.25, 0, 0.25, 0.5].map((t): Point => {
      const a = turn + bend * t;
      return [x + long * t * Math.cos(a), y + long * t * Math.sin(a)];
    });
    const light = (rnd.random() < 0.55 ? 1 : -1) * rnd.uniform(0.5, 1) * strength;
    return { points, half: rnd.uniform(0.28, 0.5), both: true, light };
  });
}

/** Cracks that run in from the torn edges, spread evenly. The long ones stay clear of the middle. */
function cracks(seed: number): Stroke[] {
  const rnd = new PythonRandom(seed);
  const count = 11;
  const out: Stroke[] = [];
  const run = (from: Point, turn: number, long: number, half: number, branches: boolean): void => {
    const points: Point[] = [from];
    let [x, y] = from;
    const steps = Math.max(3, Math.round(long / 2.4));
    for (let i = 0; i < steps; i++) {
      const a = turn + rnd.uniform(-0.55, 0.55);
      x += (long / steps) * Math.cos(a);
      y += (long / steps) * Math.sin(a);
      points.push([x, y]);
      if (branches && i === Math.floor(steps / 2) - 1)
        run([x, y], turn + (rnd.random() < 0.5 ? -0.8 : 0.8), 0.45 * long, 0.62 * half, false);
    }
    out.push({ points, half, both: false, light: 0 });
  };
  for (let i = 0; i < count; i++) {
    const long = [1, 3, 8, 10].includes(i);
    const down = [0, 1, 4, 6, 8].includes(i);
    const x = ((i + rnd.uniform(0.3, 0.7)) * W) / count;
    const lean = rnd.uniform(0.35, 0.75) * (rnd.random() < 0.5 ? 1 : -1);
    const turn = (down ? 1 : -1) * (Math.PI / 2 + lean);
    const half = long ? rnd.uniform(1.2, 1.45) : 1;
    run([x, down ? 0 : H], turn, long ? rnd.uniform(15, 19) : rnd.uniform(8, 10), half, long);
  }
  return out;
}

/** An old sheet with torn edges on a darker one: a pale rim, bites, cracks that run in, fine fibers. */
const tornParchment = (): Draw => {
  const over = strokesNear(fibers(11, 150, 0.09));
  const under = strokesNear(fibers(12, 120, 0.06));
  const cut = strokesNear(cracks(5));
  const rnd = new PythonRandom(6);
  const bites = Array.from({ length: 9 }, (_, i) => ({
    x: ((i + rnd.uniform(0.1, 0.9)) * W) / 9,
    top: rnd.random() < 0.5,
    wide: rnd.uniform(3, 7),
    deep: rnd.uniform(1.5, 3.4),
  }));
  const bite = (x: number, top: boolean): number =>
    Math.max(
      0,
      ...bites.map((b) => (b.top === top ? b.deep * (1 - Math.abs(around(x - b.x)) / b.wide) : 0)),
    );
  const hairs = (list: readonly Stroke[], x: number, y: number): number =>
    list.reduce((sum, s) => sum + s.light * covers(s, x, y), 0);
  const deepest = (x: number, y: number): number =>
    cut(x).reduce((most, s) => Math.max(most, covers(s, x, y)), 0);
  return (x, y) => {
    const top = 2.3 + 2.2 * torn(x, 21) + bite(x, true);
    const low = H - 3.3 - 2.1 * torn(x, 22) - bite(x, false);
    const d = Math.max(top - y, y - low);
    const light = 0.03 * gauss(y / H - 0.2, 0.15) - 0.05 * smoothstep(0.7, 1, y / H);
    const sheet = inside(d);
    // The sheet below, with the thin shade the torn one throws on it.
    let v =
      0.58 +
      (sheet < 1 ? hairs(under(x), x, y) - 0.06 * inside(y - low - 1.4) * inside(low - y) : 0);
    if (sheet > 0) {
      let skin = 0.763 + hairs(over(x), x, y);
      // Its rim is bare, pale fibers; a thin line of shade shows where the skin starts.
      const rim = 1.9 + 0.7 * torn(1.7 * x, 31);
      skin -= 0.15 * line(d + rim + 0.5, 0.45);
      skin = mix(skin, 0.95, inside(-(d + rim)));
      // A crack is a dark gap with a lit lip at its lower right.
      skin = mix(skin + 0.15 * deepest(x - 0.8, y - 0.8), 0.52, deepest(x, y));
      v = mix(v, skin, sheet);
    }
    return v + light;
  };
};

// -------------------------------------------------------------------------------------------------
// Beaten Metal.
// -------------------------------------------------------------------------------------------------

/** A dish struck into the metal: where, how it is turned, how steeply it rises, how deep it is. */
type Dent = {
  x: number;
  y: number;
  cos: number;
  sin: number;
  p: number;
  q: number;
  depth: number;
  tone: number;
  shine: number;
};

/** Blows of a round hammer in staggered rows, each a little off. One row above and one below the bar too. */
function blows(seed: number): Dent[] {
  const [columns, rows, miss] = [17, 2, 0.7];
  const dents: Dent[] = [];
  for (let row = -1; row <= rows; row++)
    for (let column = 0; column < columns; column++) {
      const r = (k: number): number => hash01(column, row + 1, seed + k);
      const span = ([lo, hi]: Range, k: number): number => mix(lo, hi, r(k));
      const turn = span([0, 3], 4);
      dents.push({
        x: ((column + (mod(row, 2) ? 0.5 : 0) + miss * (r(0) - 0.5) + 0.25) * W) / columns,
        y: ((row + 0.5 + miss * (r(1) - 0.5)) * H) / rows,
        cos: Math.cos(turn),
        sin: Math.sin(turn),
        p: 1 / span([8, 12], 2),
        q: 1 / span([8, 11], 3),
        depth: span([0, 0.7], 5),
        tone: r(6) - 0.5,
        // A third of the blows hardly shine, so the glints are no repeated shape.
        shine: r(7) < 0.36 ? 0.15 : 1,
      });
    }
  return dents;
}

/**
 * Metal beaten by hand. The surface at a point is its lowest dish, so two dishes meet in a sharp curved crease,
 * bright where it faces the light at the top left. The far wall of a dish has a glint.
 */
const beatenMetal = (): Draw => {
  const dents = blows(75);
  const FAR = { h: Infinity, gx: 0, gy: 0, sx: 0, sy: 0, tone: 0, shine: 0 };
  return (x, y) => {
    let one = FAR;
    let two = FAR;
    for (const d of dents) {
      const dx = around(x - d.x);
      const dy = y - d.y;
      const u = (dx * d.cos + dy * d.sin) * d.p;
      const w = (dy * d.cos - dx * d.sin) * d.q;
      const h = u * u + w * w - d.depth;
      if (h >= two.h) continue;
      const it = {
        h,
        gx: 2 * (u * d.p * d.cos - w * d.q * d.sin),
        gy: 2 * (u * d.p * d.sin + w * d.q * d.cos),
        // The slope in the dish's own measure: 1 at the rim of a dish that stands alone.
        sx: u * d.cos - w * d.sin,
        sy: u * d.sin + w * d.cos,
        tone: d.tone,
        shine: d.shine,
      };
      if (h < one.h) [two, one] = [one, it];
      else two = it;
    }
    const { sx, sy, tone, shine } = one;
    const lit = 0.6 * sx + 0.8 * sy;
    const side = 0.8 * sx - 0.6 * sy;
    const t = y / H;
    let v = 0.69 + 0.05 * (1 - smoothstep(0, 0.55, t)) - 0.06 * smoothstep(0.6, 1, t);
    v += 0.07 * tone + 0.185 * lit;
    // The glint slides along the wall and changes in length from blow to blow.
    const off = Math.hypot(
      (lit - 0.5 + 0.4 * side * side) / 0.11,
      (side - 0.5 * tone) / (0.5 + 0.55 * tone),
    );
    v += 0.2 * shine * (0.8 + 0.8 * tone) * (1 - smoothstep(0.8, 1, off));
    // The deepest bowls level out, so none is a hole in the bar.
    if (v < 0.54) v = 0.44 + 0.1 * Math.exp((v - 0.54) / 0.1);
    const nx = one.gx - two.gx;
    const ny = one.gy - two.gy;
    const steep = Math.hypot(nx, ny) || 1e-9;
    if ((two.h - one.h) / steep < 0.75)
      v += 0.26 * clamp01(0.35 - (0.9 * (0.6 * nx + 0.8 * ny)) / steep);
    return v;
  };
};

// -------------------------------------------------------------------------------------------------
// The strips, as pictures.
// -------------------------------------------------------------------------------------------------

/** The gray of every texel: the average of 4 x 4 points of the drawing. */
function sample(draw: Draw): Grays {
  const step = W / SHARP_W;
  return Float64Array.from({ length: SHARP_W * SHARP_H }, (_, i) => {
    let sum = 0;
    for (let k = 0; k < 16; k++)
      sum += clamp01(
        draw(
          ((i % SHARP_W) + ((k % 4) + 0.5) / 4) * step,
          (Math.floor(i / SHARP_W) + (Math.floor(k / 4) + 0.5) / 4) * step,
        ),
      );
    return sum / 16;
  });
}

const DRAWINGS: Record<string, () => Draw> = {
  // The file smoke.tga is a cloud of the animations. Media.lua leaves "bar-" out of the name players see.
  "bar-smoke": smoke,
  "beaten-metal": beatenMetal,
  "holy-beams": () => holyBeams,
  "torn-parchment": tornParchment,
};

/** The four strips. */
export const SHARP_PICTURES: readonly BarPicture[] = Object.entries(DRAWINGS).map(
  ([name, draw]) => ({
    name,
    width: SHARP_W,
    height: SHARP_H,
    kind: "bar",
    tile: "x",
    pixels: once(() => toPixels(sample(draw()))),
  }),
);
