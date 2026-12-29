/**
 * Wisps, one of Lustre's bar textures: soft ribbons of glowing mist that drift, curl, cross and fade over a
 * calm ground. The owner found an earlier drawing too much like wood grain.
 *
 * A ribbon is a veil: some hundred lines side by side that follow one path. They lie close along one side of
 * it and spread to a faint haze on the other. Where the veil turns over, they gather into a fold and change
 * sides, as smoke does. No single line can be seen, so there is no grain. The strip is 512 x 64 and its two
 * ends meet.
 */
import { type BarPicture, type Grays, toPixels } from "./bar-textures.ts";
import { clamp01, mix, mod, once, smoothstep, TAU } from "./texture-kit.ts";

const W = 512;
const H = 64;

/** Light gathered on the strip. Rows go on past both edges, so that a blur sees what lies just outside. */
const PAD = 12;
const ROWS = H + 2 * PAD;
type Light = Float64Array;

/** Leaves some light at a point, shared among the four texels round it. */
function drop(light: Light, x: number, y: number, amount: number): void {
  const px = x - 0.5;
  const py = y - 0.5 + PAD;
  const x0 = Math.floor(px);
  const y0 = Math.floor(py);
  if (y0 < 0 || y0 + 1 >= ROWS) return;
  const fx = px - x0;
  const fy = py - y0;
  const left = mod(x0, W);
  const right = mod(x0 + 1, W);
  const put = (col: number, row: number, share: number): void => {
    light[row * W + col] = (light[row * W + col] as number) + amount * share;
  };
  put(left, y0, (1 - fx) * (1 - fy));
  put(right, y0, fx * (1 - fy));
  put(left, y0 + 1, (1 - fx) * fy);
  put(right, y0 + 1, fx * fy);
}

/** A round blur; it goes on across the bar's two ends. */
function blur(light: Light, sigma: number): Light {
  const reach = Math.ceil(3 * sigma);
  const weights = Array.from({ length: 2 * reach + 1 }, (_, i) =>
    Math.exp(-((i - reach) ** 2) / (2 * sigma * sigma)),
  );
  const total = weights.reduce((sum, w) => sum + w, 0);
  const pass = (from: Light, at: (x: number, y: number, k: number) => number): Light =>
    from.map((_, i) => {
      let sum = 0;
      for (const [k, w] of weights.entries())
        sum += w * (from[at(i % W, Math.floor(i / W), k - reach)] ?? 0);
      return sum / total;
    });
  const wide = pass(light, (x, y, k) => y * W + mod(x + k, W));
  return pass(wide, (x, y, k) => (y + k < 0 || y + k >= ROWS ? -1 : (y + k) * W + x));
}

type Point = readonly [x: number, y: number];

/**
 * One veil: the points its path runs through, how far it opens, how often it turns over on its way and where
 * in a turn it starts (as shares of a full turn), and its light. `curl`: it ends rolled up.
 */
type Veil = {
  path: readonly Point[];
  wide: number;
  turns: number;
  start: number;
  light: number;
  curl?: true;
};

/** Placed by hand: three big slow ones, some small ones, and calm stretches between them. */
const VEILS: readonly Veil[] = [
  {
    path: [
      [-40, 50],
      [8, 47],
      [52, 31],
      [98, 17],
      [143, 17],
      [157, 22],
      [162, 33],
      [156, 45],
      [145, 49],
      [134, 45],
      [129, 35],
      [133, 27],
      [142, 26],
      [147, 33],
    ],
    wide: 30,
    turns: 0.8,
    start: 0.02,
    light: 1.05,
    curl: true,
  },
  {
    path: [
      [118, 8],
      [160, 13],
      [205, 34],
      [254, 50],
      [300, 48],
      [316, 44],
      [323, 32],
      [318, 20],
      [306, 15],
      [294, 18],
      [288, 28],
      [292, 37],
      [301, 39],
      [307, 32],
    ],
    wide: 30,
    turns: 0.8,
    start: 0.5,
    light: 1.05,
    curl: true,
  },
  {
    path: [
      [270, 40],
      [318, 42],
      [362, 26],
      [404, 14],
      [446, 24],
      [486, 42],
      [530, 44],
      [572, 30],
    ],
    wide: 32,
    turns: 1.1,
    start: 0,
    light: 1,
  },
  {
    path: [
      [168, 57],
      [204, 58],
      [240, 49],
      [270, 38],
      [296, 36],
    ],
    wide: 14,
    turns: 0.6,
    start: 0,
    light: 0.4,
  },
  {
    path: [
      [330, 10],
      [364, 6],
      [398, 12],
      [430, 24],
      [462, 27],
    ],
    wide: 14,
    turns: 0.6,
    start: 0.5,
    light: 0.4,
  },
  {
    path: [
      [448, 8],
      [482, 6],
      [516, 12],
      [548, 22],
      [574, 22],
    ],
    wide: 14,
    turns: 0.6,
    start: 0.5,
    light: 0.45,
  },
  {
    path: [
      [372, 56],
      [404, 58],
      [438, 54],
      [466, 56],
    ],
    wide: 7,
    turns: 0.5,
    start: 0,
    light: 0.3,
  },
];

/** The place on a smooth line through the points; u runs from 0 to the last one. */
function along(path: readonly Point[], u: number): Point {
  const i = Math.min(Math.floor(u), path.length - 2);
  const t = u - i;
  const at = (k: number): Point => path[Math.max(0, Math.min(path.length - 1, i + k))] as Point;
  const [a, b, c, d] = [at(-1), at(0), at(1), at(2)];
  const mixed = (n: 0 | 1): number =>
    0.5 *
    (2 * b[n] +
      (c[n] - a[n]) * t +
      (2 * a[n] - 5 * b[n] + 4 * c[n] - d[n]) * t * t +
      (3 * b[n] - a[n] - 3 * c[n] + d[n]) * t * t * t);
  return [mixed(0), mixed(1)];
}

const LINES = 160;
/** Steps from one point of a path to the next. */
const STEPS = 90;

function veil(light: Light, v: Veil): void {
  const steps = (v.path.length - 1) * STEPS;
  for (let step = 0; step < steps; step++) {
    const s = (step + 0.5) / steps;
    const [x, y] = along(v.path, (step + 0.5) / STEPS);
    const [bx, by] = along(v.path, (step + 1) / STEPS);
    const [ax, ay] = along(v.path, step / STEPS);
    const run = Math.hypot(bx - ax, by - ay) || 1e-9;
    // It opens on its way. In a curl it stays slim, or its lines would meet in the middle like a knot.
    const body = smoothstep(0, 0.3, s) * mix(1, v.curl ? 0.2 : 0.75, smoothstep(0.26, 0.48, s));
    const open = v.wide * body * Math.cos(TAU * (v.start + v.turns * s));
    const fade = v.light * smoothstep(0, 0.35, s) * smoothstep(1, v.curl ? 0.62 : 0.75, s);
    for (let line = 0; line < LINES; line++) {
      const k = (line + 0.5) / LINES;
      const off = open * k ** 1.35;
      // Most of the light keeps to the path; the far side is a breath.
      const share = (1 - k) ** 0.9 * 1.9;
      drop(
        light,
        x + (off * (by - ay)) / run,
        y - (off * (bx - ax)) / run,
        (fade * share * run) / LINES,
      );
    }
  }
}

function draw(): Grays {
  const veils = new Float64Array(W * ROWS);
  for (const v of VEILS) veil(veils, v);
  const fine = blur(veils, 1.3);
  const haze = blur(veils, 7);
  return Float64Array.from({ length: W * H }, (_, i) => {
    const at = i + PAD * W;
    const glow = 4 * (fine[at] as number) + 2.2 * (haze[at] as number);
    return clamp01(0.6 + 0.4 * (1 - Math.exp(-glow)));
  });
}

export const WISPS_PICTURE: BarPicture = {
  name: "wisps",
  width: W,
  height: H,
  kind: "bar",
  tile: "x",
  pixels: once(() => toPixels(draw())),
};
