// What the pack's circles for the wild classes and the shadow priest share, on top of wild-kit.ts: the three cuts,
// pictures worked out point by point, bodies under the lines, and the finishing. Units as in light.ts.
import { clamp, D, type Drawn, finish, type P, Plane, stepped } from "./light.ts";
import { press } from "./narrow.ts";
import { spark } from "./summoner.ts";
import { type Cut, HALF, noise, Pen, TAU, wedge } from "./wild-kit.ts";

/** The canvas's width in portrait radii of every circle here; also in Designs/Wild.lua. */
export const SIZE = 2 * HALF;
const CUTS: [number, number, number][] = [
  [512, 4, 1],
  [256, 6, 1.15],
  [128, 8, 1.95],
];
/** A pen for a cut: large, middle, small. A small circle has a quarter of the texels and lines twice as heavy. */
export const pen = (c: Cut) => new Pen(...CUTS[c]);
/** A picture worked out at every point: f gets the distance from the middle, the angle and the place. */
export function field(
  n: number,
  f: (r: number, deg: number, x: number, y: number) => number,
  grid = 3,
): Plane {
  return new Plane(n).map((_, i, j) => {
    let sum = 0;
    for (let q = 0; q < grid * grid; q++) {
      const x = ((i + ((q % grid) + 0.5) / grid) / n - 0.5) * SIZE;
      const y = (0.5 - (j + (Math.floor(q / grid) + 0.5) / grid) / n) * SIZE;
      sum += clamp(f(Math.hypot(x, y), Math.atan2(x, y) / D, x, y));
    }
    return sum / grid / grid;
  });
}
export const fieldSize = (c: Cut) => CUTS[c][0];
/** Noise that closes round the ring: k = how many waves fit about the circle. */
export const ringNoise = (deg: number, k: number, seed: number, z = 0) =>
  noise((Math.sin(deg * D) * k) / TAU + 40 + z, (Math.cos(deg * D) * k) / TAU + 40 - z * 0.7, seed);
/** A soft band of light round a radius. */
export const band = (r: number, at: number, wide: number) => Math.exp(-(((r - at) / wide) ** 2));
/** The angle from b to a, between -180 and 180. */
export const turnTo = (a: number, b: number) => ((((a - b + 180) % 360) + 360) % 360) - 180;
/** The outline of a shape, its first point again at the end. */
export const closed = (q: P[]): P[] => [...q, q[0]];

/** A jagged path: midpoints thrown aside again and again, less each time. */
export function jag(a: P, b: P, amp: number, R: () => number, levels = 4): P[] {
  let q: P[] = [a, b];
  let throwBy = amp;
  for (let l = 0; l < levels; l++) {
    const o: P[] = [q[0]];
    for (let i = 1; i < q.length; i++) {
      const A = q[i - 1];
      const B = q[i];
      const t = 0.36 + 0.28 * R();
      const s = (R() < 0.5 ? -1 : 1) * throwBy * (0.5 + 0.6 * R());
      const dx = B[0] - A[0];
      const dy = B[1] - A[1];
      o.push([A[0] + dx * t - dy * s, A[1] + dy * t + dx * s], B);
    }
    q = o;
    throwBy *= 0.9;
  }
  return q;
}

/** Twelve strengths of light, closest together where it is faint. */
const LEVELS = [0, 0.05, 0.1, 0.16, 0.23, 0.31, 0.41, 0.52, 0.64, 0.77, 0.89, 1];
const nearest = (v: number) => LEVELS.reduce((a, b) => (Math.abs(b - v) < Math.abs(a - v) ? b : a));
const SOFT = /glow|bloom|wedge|veil|spark|halo/;

/** Finishes the layers and adds what every circle has. "over": a wedge or spark of the circle's own. */
export function shipped(art: Record<string, Plane>): Drawn {
  const own: Record<string, Plane> = art.drop ? {} : { spark: spark(64) };
  const all = Object.entries({ wedge: wedge(64), ...own, ...art });
  return new Map(
    all.map(([name, p]) => {
      const level = SOFT.test(name)
        ? (v: number) => (v < 0.012 ? 0 : stepped(v, 40))
        : (v: number) => nearest(v);
      return [name, finish(p, level, true)];
    }),
  );
}

/** Whether a layer has a narrow version: middle cuts have none, and the wedge, the veil and the spark serve both. */
export const hasNarrow = (art: string) => !/^(wedge|veil|spark|drop)$|-(mid|tiny)$/.test(art);
/** The layers of the narrow version, by the rules of narrow.ts, for a circle of this kit's size. */
export function withNarrow(full: Drawn): Drawn {
  const out: Drawn = new Map(full);
  for (const [name, layer] of full) {
    if (!hasNarrow(name)) continue;
    const n = Math.min(layer.size, name.endsWith("-small") ? 128 : 256);
    const soft = SOFT.test(name) || /body/.test(name);
    const pressed = press(layer, SIZE, n, soft ? 1 : 1.2);
    pressed.alpha.forEach((a, i) => {
      pressed.alpha[i] = Math.round((soft ? stepped(a / 255, 40) : nearest(a / 255)) * 255);
    });
    out.set(`narrow-${name}`, pressed);
  }
  return out;
}
