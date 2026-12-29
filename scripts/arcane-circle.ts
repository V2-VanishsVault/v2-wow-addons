/**
 * Lustre's Arcane Circle bar texture: a mage circle on a bar. It is drawn with the pens and the invented writing of
 * our own Astral class circle (circles/astral-raster.ts and astral-script.ts), not scaled from its picture.
 *
 * One great circle, much wider than the bar, rises and sinks across the left half with its band of writing;
 * the moon's phases climb its left shoulder and a crescent lies on the right one. An orbit runs from there to
 * a small circle, shown whole, and on to a double moon. Behind it all drifts a soft nebula. Nothing appears
 * twice at the same size, and no straight line stands upright, because it would look like the end of the fill.
 *
 * Points are texels of the 512 x 64 file, x along the bar and y down it. The two ends do not meet.
 */
import { type BarPicture, type Grays, hash01, toPixels } from "./bar-textures.ts";
import { type P, Plane, polar } from "./circles/astral-raster.ts";
import { ringText } from "./circles/astral-script.ts";
import { clamp01, mix, once, smoothstep } from "./texture-kit.ts";

const W = 512;
const H = 64;
/** Points per texel, each way. */
const FINE = 6;

// -------------------------------------------------------------------------------------------------
// The sheet the circle's pens draw on.
// -------------------------------------------------------------------------------------------------

/**
 * The circles' square page as a strip. The pens count from `origin`, a texel of the bar, with y up; their
 * lengths and widths are texels.
 */
class Sheet extends Plane {
  private origin: P = [0, 0];

  constructor() {
    super(1, 1);
    this.d = new Float32Array(W * H * FINE * FINE);
  }

  from([x, y]: P): this {
    this.origin = [x, y];
    return this;
  }

  /** The one stroke all the pens are made of. */
  override seg(a: P, b: P, wa: number, wb: number, strength = 1, erase = false): void {
    const [ox, oy] = this.origin;
    const [ax, ay] = [(ox + a[0]) * FINE, (oy - a[1]) * FINE];
    const [bx, by] = [(ox + b[0]) * FINE, (oy - b[1]) * FINE];
    const [ra, rb] = [(wa * FINE) / 2, (wb * FINE) / 2];
    const reach = Math.max(ra, rb) + 1.5;
    const x0 = Math.max(0, Math.floor(Math.min(ax, bx) - reach));
    const x1 = Math.min(W * FINE - 1, Math.ceil(Math.max(ax, bx) + reach));
    const y0 = Math.max(0, Math.floor(Math.min(ay, by) - reach));
    const y1 = Math.min(H * FINE - 1, Math.ceil(Math.max(ay, by) + reach));
    const [dx, dy] = [bx - ax, by - ay];
    const length = dx * dx + dy * dy || 1e-9;
    for (let y = y0; y <= y1; y++)
      for (let x = x0; x <= x1; x++) {
        const [px, py] = [x + 0.5 - ax, y + 0.5 - ay];
        const t = clamp01((px * dx + py * dy) / length);
        const cover = ra + (rb - ra) * t + 0.5 - Math.hypot(px - dx * t, py - dy * t);
        if (cover <= 0) continue;
        const v = Math.min(1, cover) * strength;
        const i = y * W * FINE + x;
        const was = this.d[i] as number;
        this.d[i] = erase ? was * (1 - v) : Math.max(was, v);
      }
  }

  /** The ink of every texel, 0 to 1: the mean of its points. */
  texels(): Float32Array {
    const out = new Float32Array(W * H);
    for (const [i, v] of this.d.entries()) {
      const x = i % (W * FINE);
      const y = (i - x) / (W * FINE);
      out[Math.floor(y / FINE) * W + Math.floor(x / FINE)]! += v / (FINE * FINE);
    }
    return out;
  }
}

/** A soft copy of the whole strip; past its edges the outermost texels go on. */
function blurred(source: Float32Array, sigma: number): Float32Array {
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
  return pass(pass(source, true), false);
}

// -------------------------------------------------------------------------------------------------
// Parts of the circle.
// -------------------------------------------------------------------------------------------------

/** A crescent lying along a ring: thin at its ends, full in between. */
function rimArc(sheet: Sheet, r: number, from: number, to: number, full: number): void {
  sheet.arc(r, from, to, (t) => 0.8 + (full - 0.8) * Math.sin(Math.PI * t) ** 2);
}

/** One word of the Astral writing, `height` texels large, with its middle at `middle` degrees of a ring. */
function word(sheet: Sheet, text: string, r: number, height: number, middle: number): void {
  const hand = { r, h: height, w: height * 0.36, thin: height * 0.13 };
  // Written once on nothing, only to learn how much of the ring it takes.
  const nowhere = new Sheet();
  nowhere.seg = () => {};
  const span = 360 / ringText(nowhere, text, hand);
  ringText(sheet, text, { ...hand, start: middle + span / 2, span });
}

/** A moon in one of its phases: a disc less a second disc that covers it from the side at `dark` degrees. */
function phase(sheet: Sheet, at: P, r: number, dark: number, cover: number): void {
  const moon = new Sheet().from(at);
  moon.disc([0, 0], r);
  if (cover > 0) moon.disc(polar(r * cover, dark), r * 0.88, 1, true);
  for (const [i, v] of moon.d.entries()) if (v > (sheet.d[i] as number)) sheet.d[i] = v;
}

/** The circle's open crescent with a finer one inside it, both open towards `open` degrees. */
function doubleMoon(sheet: Sheet, r: number, open: number): void {
  const crescent = (size: number, c: P, half: number, full: number): void =>
    sheet.arc(
      size,
      open + half,
      open + 360 - half,
      (t) => 0.7 + full * Math.sin(Math.PI * t) ** 1.3,
      1,
      c,
    );
  crescent(r, [0, 0], 56, r * 0.42);
  crescent(r * 0.46, polar(r * 0.12, open), 72, r * 0.22);
}

type Triangle = { width: number; strength: number };

/**
 * The circle's three triangles, each turned from the one before by 40 degrees and woven: at every crossing
 * the side that passes below stops a little before the other. The first passes below the third, the second
 * below the first, the third below the second.
 */
function weave(
  sheet: Sheet,
  r: number,
  turn: number,
  triangles: readonly [Triangle, Triangle, Triangle],
  gap: number,
): void {
  const sides = triangles.map((_, k) =>
    [0, 120, 240].map((side): [P, P] => {
      const at = turn - k * 40 + side;
      return [polar(r, at), polar(r, at + 120)];
    }),
  );
  for (const [k, { width, strength }] of triangles.entries())
    for (const [a, b] of sides[k]!) {
      const u: P = [b[0] - a[0], b[1] - a[1]];
      const on = (t: number): P => [a[0] + u[0] * t, a[1] + u[1] * t];
      const half = gap / Math.hypot(...u);
      const cuts: [number, number][] = [];
      for (const [c, d] of sides[(k + 2) % 3]!) {
        const v: P = [d[0] - c[0], d[1] - c[1]];
        const cross = u[0] * v[1] - u[1] * v[0];
        const t = ((c[0] - a[0]) * v[1] - (c[1] - a[1]) * v[0]) / cross;
        if (t > 0 && t < 1) cuts.push([t - half, t + half]);
      }
      cuts.sort((p, q) => p[0] - q[0]);
      let start = 0;
      for (const [stop, next] of [...cuts, [1, 1] as const]) {
        if (stop > start) sheet.seg(on(start), on(stop), width, width, strength);
        start = next;
      }
    }
}

// -------------------------------------------------------------------------------------------------
// The ground.
// -------------------------------------------------------------------------------------------------

/** Smooth noise, 0 to 1, with a step of 1. */
function noise(x: number, y: number, seed: number): number {
  const [i, j] = [Math.floor(x), Math.floor(y)];
  const [s, t] = [smoothstep(0, 1, x - i), smoothstep(0, 1, y - j)];
  const row = (n: number): number => mix(hash01(i, n, seed), hash01(i + 1, n, seed), s);
  return mix(row(j), row(j + 1), t);
}
const cloud = (x: number, y: number, seed: number): number =>
  0.6 * noise(x, y, seed) +
  0.28 * noise(x * 2.1, y * 2.1, seed + 1) +
  0.12 * noise(x * 4.3, y * 4.3, seed + 2);

/** A drifting nebula, 0 to 1. Its veils lean far over, so that none has an upright edge. */
function nebula(x: number, y: number, seed: number): number {
  const u = x + 2.4 * y;
  const a = cloud(u / 96, y / 44, seed);
  const b = cloud(u / 80 + 9, y / 40 + 5, seed + 7);
  return smoothstep(0.22, 0.78, cloud(u / 104 + 1.5 * a, y / 40 + 1.4 * b, seed + 13));
}

// -------------------------------------------------------------------------------------------------
// The picture.
// -------------------------------------------------------------------------------------------------

/** The great circle: its middle, far below the bar, and the radius its writing runs on. */
const GREAT: P = [168, 382];
const BAND = 349;
/** The small circle, whole. */
const SMALL: P = [420, 31];

/** The gray of every texel, 0 to 1, row by row from the top. */
function arcaneCircle(): Grays {
  /** Rings, orbit and triangles: they step back where the ink comes near. */
  const lines = new Sheet();
  /** Writing, moons and stars. */
  const ink = new Sheet();

  lines.from(GREAT);
  lines.circle([0, 0], BAND + 19, 3, 0.95);
  lines.circle([0, 0], BAND - 19.5, 2.2, 0.85);
  rimArc(lines, BAND + 26, 62, 80.5, 4.8);
  ink.from(GREAT);
  word(ink, "3bac", BAND, 11.2, 106.9);
  word(ink, "1lk^b7", BAND + 0.5, 12.6, 91.5);
  word(ink, "2jah", BAND + 1, 11.2, 75.8);
  ink.star(polar(BAND, 99.6), 8.5, 99.6, 1, 0.42);
  ink.moon(polar(BAND, 82.4), 4.6, -8);
  for (const [k, r] of [2.8, 3.8, 5, 3.8, 2.8].entries()) {
    const deg = 110.2 - k * 2.7;
    const [x, y] = polar(BAND + 33, deg);
    // Waxing on the way up, waning after the full moon.
    phase(ink, [GREAT[0] + x, GREAT[1] - y], r, k < 2 ? deg + 90 : deg - 90, k === 2 ? 0 : 0.5);
  }

  // An orbit comes down from the bar's upper edge, carries the small circle, and goes on to the moon.
  lines.from([420, -299]);
  lines.arc(330, 238, 287, (t) => 0.6 + 1.6 * Math.min(1, t * 3), 0.75);
  lines.from(SMALL);
  lines.disc([0, 0], 34, 1, true);
  lines.circle([0, 0], 25.5, 2.8);
  weave(
    lines,
    25.5,
    97,
    [
      { width: 2.5, strength: 1 },
      { width: 1.8, strength: 0.75 },
      { width: 1.8, strength: 0.75 },
    ],
    2.4,
  );
  lines.disc([0, 0], 8.5, 1, true);
  for (const middle of [125, 245, 5]) rimArc(lines, 31, middle - 50, middle + 50, 3.2);
  ink.from(SMALL).star([0, 0], 11, 90, 1, 0.42, 0.72);
  lines.from([483, 24]).disc([0, 0], 10, 1, true);
  ink.from([483, 24]);
  doubleMoon(ink, 7.5, 40);

  for (const [x, y, r] of [
    [345, 14, 6.5],
    [364, 48, 4.5],
    [503, 50, 6],
    [459, 56, 4.5],
  ] as const)
    ink.from([x, y]).star([0, 0], r, 90, 1, 0.4, 0.72);
  for (const [x, y, r] of [
    [322, 27, 1.4],
    [382, 58, 1.3],
    [8, 14, 1.4],
  ] as const)
    ink.from([x, y]).disc([0, 0], r);

  const [line, written] = [lines.texels(), ink.texels()];
  const all = line.map((v, i) => Math.max(v, written[i] as number));
  const [close, wide, near] = [blurred(all, 1.7), blurred(all, 7), blurred(written, 1.6)];
  return Float64Array.from(all, (_, i) => {
    const x = i % W;
    const y = (i - x) / W;
    const heart = Math.hypot(x + 0.5 - SMALL[0], y + 0.5 - SMALL[1]);
    const ring = Math.hypot(x + 0.5 - GREAT[0], y + 0.5 - GREAT[1]) - BAND;
    // The ground, a little darker inside the band and the small circle, which lifts their lines off it.
    let v = 0.5 + 0.21 * nebula(x, y, 11);
    v -= 0.06 * (1 - smoothstep(16, 18, Math.abs(ring)));
    v = mix(v, 0.5, 0.8 * (1 - smoothstep(20, 26, heart)));
    // Light, near and far, from everything drawn.
    v += 0.24 * (wide[i] as number) + 0.12 * (close[i] as number);
    v = mix(v, 0.95, (line[i] as number) * (1 - smoothstep(0.05, 0.3, near[i] as number)));
    return clamp01(Math.max(0.42, mix(v, 1, written[i] as number)));
  });
}

/** The strip. No `tile`: its ends do not meet. */
export const ARCANE_CIRCLE_PICTURE: BarPicture = {
  name: "arcane-circle",
  width: W,
  height: H,
  kind: "bar",
  pixels: once(() => toPixels(arcaneCircle())),
};
