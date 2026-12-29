/**
 * Lustre's Moonscript bar texture: our own Moonscript class circle on a bar. It is drawn with that circle's
 * pen and invented alphabet (circles/moonscript-script.ts), not scaled from its picture.
 *
 * One great circle, much wider than the bar, rises and sinks across the left half with its band of writing.
 * The moon's phases climb its left shoulder and a long thin moon lies on the right one, above a round sign at
 * the point of its triangle. Far off on the right stands a small circle: a triangle with a star at each point
 * and a young moon in its heart. Behind it all drifts a soft nebula.
 *
 * Points are texels of the 512 x 64 file, x along the bar and y down it. The two ends do not meet: the nebula
 * would go on, but the great circle's rim starts at the left end.
 */
import { type BarPicture, type Grays, hash01, toPixels } from "./bar-textures.ts";
import { G, pen, spline } from "./circles/moonscript-script.ts";
import { clamp01, mix, mod, once, smoothstep } from "./texture-kit.ts";

const W = 512;
const H = 64;
/** Points per texel, each way. */
const FINE = 4;
const FINE_W = W * FINE;
const FINE_H = H * FINE;
const RAD = Math.PI / 180;

type P = [number, number];
/** A point of a stroke: x, y, width, brightness (1 if left out). */
type Nib = [number, number, number, number?];

// -------------------------------------------------------------------------------------------------
// The sheet the pens draw on.
// -------------------------------------------------------------------------------------------------

/** Ink on a bar. Where shapes overlap, the brightest one shows. */
class Sheet {
  readonly d = new Float32Array(FINE_W * FINE_H);

  /** A shape by its signed distance in texels, inside the box x0, y0, x1, y1. Its edge fades over 0.7. */
  private shape(
    [x0, y0, x1, y1]: readonly [number, number, number, number],
    distance: (x: number, y: number) => number,
    strength = 1,
    erase = false,
  ): void {
    const left = Math.max(0, Math.floor((x0 - 1) * FINE));
    const right = Math.min(FINE_W - 1, Math.ceil((x1 + 1) * FINE));
    const top = Math.max(0, Math.floor((y0 - 1) * FINE));
    const bottom = Math.min(FINE_H - 1, Math.ceil((y1 + 1) * FINE));
    for (let j = top; j <= bottom; j++)
      for (let i = left; i <= right; i++) {
        const v = clamp01(0.5 - distance((i + 0.5) / FINE, (j + 0.5) / FINE) / 0.7) * strength;
        if (v <= 0) continue;
        const o = j * FINE_W + i;
        const was = this.d[o] as number;
        this.d[o] = erase ? was * (1 - v) : Math.max(was, v);
      }
  }

  path(points: readonly Nib[]): void {
    for (const [i, [bx, by, bw, bv = 1]] of points.entries()) {
      if (i === 0) continue;
      const [ax, ay, aw, av = 1] = points[i - 1]!;
      const m = Math.max(aw, bw) / 2;
      const [dx, dy] = [bx - ax, by - ay];
      const length = dx * dx + dy * dy || 1e-12;
      this.shape(
        [Math.min(ax, bx) - m, Math.min(ay, by) - m, Math.max(ax, bx) + m, Math.max(ay, by) + m],
        (x, y) => {
          const t = clamp01(((x - ax) * dx + (y - ay) * dy) / length);
          return Math.hypot(x - ax - dx * t, y - ay - dy * t) - (aw + (bw - aw) * t) / 2;
        },
        (av + bv) / 2,
      );
    }
  }

  disc([x, y]: P, r: number, erase = false): void {
    this.shape([x - r, y - r, x + r, y + r], (a, b) => Math.hypot(a - x, b - y) - r, 1, erase);
  }

  ring([x, y]: P, r: number, width: number): void {
    const m = r + width;
    this.shape(
      [x - m, y - m, x + m, y + m],
      (a, b) => Math.abs(Math.hypot(a - x, b - y) - r) - width / 2,
    );
  }

  /** A disc less a second disc, `cut` times its size and moved by `shift` radii towards `dir` radians. */
  crescent([x, y]: P, r: number, dir: number, shift: number, cut: number): void {
    const cx = x + Math.cos(dir) * r * shift;
    const cy = y + Math.sin(dir) * r * shift;
    this.shape([x - r, y - r, x + r, y + r], (a, b) =>
      Math.max(Math.hypot(a - x, b - y) - r, r * cut - Math.hypot(a - cx, b - cy)),
    );
  }

  /** A four-pointed star with hollow sides; `long` stretches its upright rays. */
  star([x, y]: P, r: number, long: number, turn = 0): void {
    const [c, s] = [Math.cos(turn), Math.sin(turn)];
    const m = r * long;
    this.shape([x - m, y - m, x + m, y + m], (a, b) => {
      const u = Math.abs((a - x) * c + (b - y) * s) / r;
      const v = Math.abs(-(a - x) * s + (b - y) * c) / (r * long);
      return (Math.sqrt(u) + Math.sqrt(v) - 1) * r * 0.45;
    });
  }
}

/** A soft copy of a sheet, one value a texel; past its edges the outermost texels go on. */
function blurred(source: Float32Array, sigma: number): Float32Array {
  const texels = new Float32Array(W * H);
  for (const [i, v] of source.entries()) {
    const x = i % FINE_W;
    const y = (i - x) / FINE_W;
    texels[Math.floor(y / FINE) * W + Math.floor(x / FINE)]! += v / (FINE * FINE);
  }
  const reach = Math.ceil(sigma * 3);
  const weights = Array.from({ length: 2 * reach + 1 }, (_, i) =>
    Math.exp(-((i - reach) ** 2) / (2 * sigma * sigma)),
  );
  const total = weights.reduce((sum, w) => sum + w, 0);
  const pass = (from: Float32Array, along: boolean): Float32Array =>
    from.map((_, i) => {
      const x = i % W;
      const y = (i - x) / W;
      let sum = 0;
      for (const [k, w] of weights.entries()) {
        const u = along ? Math.max(0, Math.min(W - 1, x + k - reach)) : x;
        const v = along ? y : Math.max(0, Math.min(H - 1, y + k - reach));
        sum += w * (from[v * W + u] as number);
      }
      return sum / total;
    });
  return pass(pass(texels, true), false);
}

/** Reads a soft copy between its texels. */
function read(soft: Float32Array, x: number, y: number): number {
  const u = Math.max(0, Math.min(W - 1.001, x - 0.5));
  const v = Math.max(0, Math.min(H - 1.001, y - 0.5));
  const [i, j] = [Math.floor(u), Math.floor(v)];
  const row = (n: number): number =>
    mix(soft[n * W + i] as number, soft[n * W + i + 1] as number, u - i);
  return mix(row(j), row(j + 1), v - j);
}

// -------------------------------------------------------------------------------------------------
// Parts of the circles.
// -------------------------------------------------------------------------------------------------

/** The point at a radius of a circle round `middle`, in degrees clockwise from its top. */
const onCircle = ([x, y]: P, r: number, deg: number): P => [
  x + r * Math.sin(deg * RAD),
  y - r * Math.cos(deg * RAD),
];

/** Part of a ring; `swell` more texels of width halfway along it. */
const arc = (middle: P, r: number, from: number, to: number, width: number, v = 1, swell = 0) =>
  Array.from({ length: 241 }, (_, i): Nib => {
    const t = i / 120 - 1;
    return [...onCircle(middle, r, mix(from, to, i / 240)), width + swell * (1 - t * t), v];
  });

/** The sides of a circle's triangle: shallow arcs from point to point, `waist` from the middle halfway. */
function triangle(
  sheet: Sheet,
  [x, y]: P,
  tip: number,
  waist: number,
  turn: number,
  width: number,
) {
  const half = tip * Math.sin(60 * RAD);
  const sag = waist - tip * Math.cos(60 * RAD);
  const r = (half * half + sag * sag) / (2 * sag);
  const open = Math.asin(half / r);
  for (const side of [0, 120, 240]) {
    const a = -(turn + side + 60) * RAD;
    const [c, s] = [Math.cos(a), Math.sin(a)];
    sheet.path(
      Array.from({ length: 181 }, (_, i): Nib => {
        const t = -open + (2 * open * i) / 180;
        const [u, v] = [r * Math.sin(t), waist - r + r * Math.cos(t)];
        return [x + u * c - v * s, y - (u * s + v * c), width];
      }),
    );
  }
}

/** Height of a small letter in texels; the pen's widths and the spaces are parts of it. */
const HAND = { x: 11.5, thin: 0.17, thick: 0.37, gap: 1, track: 0.16 };

/** Writes Moonscript words along a ring of radius `foot`, from `from` degrees on, tops outward. */
function write(sheet: Sheet, words: string, middle: P, foot: number, from: number): void {
  const { x: size, thin, thick, gap, track } = HAND;
  let x = 0;
  // The hand leans a little; angles are measured where the letters are about half their height.
  const at = (a: number, b: number): P =>
    onCircle(middle, foot + b * size, from + ((a + b * 0.18) * size) / (foot + 0.6 * size) / RAD);
  const put = (stroke: readonly (readonly [number, number, number, number?])[]): void =>
    sheet.path(stroke.map(([a, b, w]): Nib => [...at(a, b), w * size]));
  for (const [n, word] of words.split(" ").entries()) {
    let last: P | undefined;
    for (const letter of word) {
      const glyph = G[letter]!;
      for (const s of glyph.s) put(pen(spline(s.map(([a, b]): P => [x + a, b])), thin, thick));
      const to: P = [x + glyph.i[0], glyph.i[1]];
      if (last) {
        // The link from the letter before: a sagging hairline, a little fuller in the middle.
        const sag: P = [
          (last[0] + to[0]) / 2 + 0.05,
          Math.min(last[1], to[1]) - 0.12 + Math.abs(last[1] - to[1]) * 0.25,
        ];
        const link = spline([last, sag, to]);
        put(
          link.map(([a, b], k): [number, number, number] => [
            a,
            b,
            thin * (0.95 + 0.5 * Math.sin((Math.PI * k) / (link.length - 1))),
          ]),
        );
      }
      last = [x + glyph.o[0], glyph.o[1]];
      x += glyph.adv + track;
    }
    x += gap;
    const between = at(x - gap / 2 - track / 2 + 0.1, 0.55);
    if (n % 2) sheet.star(between, size * 0.42, 1.5);
    else sheet.disc(between, size * 0.17);
  }
}

/** The circle's first sign, a moon that winds inward, with a star in its mouth. */
function windingMoon(
  sheet: Sheet,
  [x, y]: P,
  r: number,
  turn: number,
  thin: number,
  thick: number,
) {
  const [c, s] = [Math.cos(turn), Math.sin(turn)];
  const to = (a: number, b: number): P => [x + (a * c - b * s) * r, y - (a * s + b * c) * r];
  const moon = spline([
    [0.62, 0.95],
    [-0.25, 0.86],
    [-0.86, 0.2],
    [-0.66, -0.6],
    [0.1, -0.92],
    [0.74, -0.5],
    [0.62, 0.16],
    [0.06, 0.32],
    [-0.24, -0.08],
    [0.08, -0.34],
  ]);
  sheet.path(pen(moon, thin / r, thick / r).map(([a, b, w]): Nib => [...to(a, b), w * r]));
  sheet.star(to(0.6, 0.55), r * 0.3, 1.3, -turn);
}

// -------------------------------------------------------------------------------------------------
// The ground.
// -------------------------------------------------------------------------------------------------

/** Smooth noise, 0 to 1, with `cells` steps along the bar. */
function noise(x: number, y: number, cells: number, seed: number): number {
  const u = x / (W / cells);
  const v = y / (W / cells) + 50;
  const [i, j] = [Math.floor(u), Math.floor(v)];
  const s = smoothstep(0, 1, u - i);
  const row = (n: number): number =>
    mix(hash01(mod(i, cells), n, seed), hash01(mod(i + 1, cells), n, seed), s);
  return mix(row(j), row(j + 1), smoothstep(0, 1, v - j));
}

/** A drifting nebula, 0 to 1: slow veils folded over each other. */
function nebula(x: number, y: number, seed: number): number {
  const u = x + 90 * (noise(x, y * 1.5, 6, seed) - 0.5);
  const v = y * 1.7 + 70 * (noise(x, y * 1.5, 8, seed + 1) - 0.5);
  const veils =
    0.6 * noise(u, v, 7, seed + 2) +
    0.27 * noise(u, v, 16, seed + 3) +
    0.13 * noise(u, v, 34, seed + 4);
  return smoothstep(0.24, 0.76, veils);
}

// -------------------------------------------------------------------------------------------------
// The picture.
// -------------------------------------------------------------------------------------------------

/** The great circle: its middle, far below the bar, its radius and the width of its band. */
const GREAT: P = [158, 308];
const RIM = 300;
const BAND = 42;
/** Where its triangle's point stands outside it, in degrees. */
const POINT = 38.5;
/** The small circle. */
const SMALL: P = [456, 21];

/** The gray of every texel, 0 to 1, row by row from the top. */
function moonscriptStrip(): Grays {
  /** Rings and triangles: they step back where the ink comes near. */
  const lines = new Sheet();
  /** Writing, signs, moons and stars. */
  const ink = new Sheet();

  write(ink, "Dfsuc EbljoT Aolwb", GREAT, RIM - 28, -33);
  lines.path(arc(GREAT, RIM, -60, 60, 2.3));
  lines.path(arc(GREAT, RIM - BAND, -60, 60, 1.9, 0.9));
  triangle(lines, GREAT, 330, 190, POINT, 2.3);
  const sign = onCircle(GREAT, 327, POINT);
  ink.disc(sign, 23, true);
  lines.disc(sign, 23, true);
  ink.ring(sign, 22, 2.3);
  windingMoon(ink, sign, 15, -POINT * RAD, 1.9, 4.6);
  for (const [k, r] of [3.4, 4.8, 6.2, 4.8, 3.4].entries()) {
    const deg = -26.5 + k * 3.6;
    const moon = onCircle(GREAT, RIM + 14, deg);
    // Waxing on the way up, waning after the full moon.
    if (k === 2) ink.disc(moon, r);
    else ink.crescent(moon, r, deg * RAD + (k < 2 ? 0 : Math.PI), 0.5, 0.86);
  }
  ink.path(arc(GREAT, RIM + 13, 6, 28, 0.6, 1, 3));

  lines.path(arc(SMALL, 45, 0, 360, 2.2));
  triangle(lines, SMALL, 45, 27, 7, 1.9);
  lines.ring(SMALL, 22, 1.9);
  for (const deg of [7, 127, 247]) ink.star(onCircle(SMALL, 45, deg), 8, 1.35);
  ink.crescent(SMALL, 12, -0.6, 0.42, 0.84);

  ink.star([389, 12], 6, 1.35);
  for (const [x, y, r] of [
    [396, 47, 1.6],
    [503, 10, 1.5],
    [404, 33, 1.4],
    [462, 59, 1.3],
    [120, 60, 1.4],
  ] as const)
    ink.disc([x, y], r);

  const near = blurred(ink.d, 1.6);
  const all = ink.d.map((v, i) => Math.max(v, 0.55 * (lines.d[i] as number)));
  const [close, wide] = [blurred(all, 2.6), blurred(all, 9)];
  const grayAt = (i: number, j: number): number => {
    const [x, y] = [(i + 0.5) / FINE, (j + 0.5) / FINE];
    const o = j * FINE_W + i;
    // The ground, a little darker inside the great circle's band, which lifts the writing off it.
    const r = Math.hypot(x - GREAT[0], y - GREAT[1]);
    const band = smoothstep(RIM - BAND, RIM - BAND + 1, r) * (1 - smoothstep(RIM - 1, RIM, r));
    let v = 0.44 + 0.27 * nebula(x, y, 21) - 0.03 * band;
    // Light, near and far, from everything drawn.
    v += 0.16 * read(close, x, y) + 0.2 * read(wide, x, y);
    const gap = 1 - smoothstep(0.05, 0.3, read(near, x, y));
    v = mix(v, 0.95, 0.8 * (lines.d[o] as number) * gap);
    return clamp01(mix(v, 1, ink.d[o] as number));
  };
  return Float64Array.from({ length: W * H }, (_, i) => {
    const x = i % W;
    const y = (i - x) / W;
    let sum = 0;
    for (let k = 0; k < FINE * FINE; k++)
      sum += grayAt(x * FINE + (k % FINE), y * FINE + Math.floor(k / FINE));
    return sum / (FINE * FINE);
  });
}

/** The strip. No `tile`: its ends do not meet. */
export const MOONSCRIPT_PICTURE: BarPicture = {
  name: "moonscript",
  width: W,
  height: H,
  kind: "bar",
  pixels: once(() => toPixels(moonscriptStrip())),
};
