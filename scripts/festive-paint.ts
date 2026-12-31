/**
 * The brushes of Lustre's festive decorations: small bodies with a shape and a normal, lit from the upper left like the
 * weather's art, laid one over the other. festive-textures.ts paints with them.
 *
 * Every body throws a soft shadow on what lies below it, and Paper.finish puts a thin dark hem under the whole picture:
 * so a piece stays in sight on snow as well as in the dark.
 */
import { clamp01, mix, mod, smoothstep, TAU } from "./texture-kit.ts";

export type Rgb = readonly [number, number, number];
export type Point = readonly [x: number, y: number];
export type Ink = Rgb | ((u: number, v: number) => Rgb);

/** How a body takes the light. soft: how far the light creeps round it. */
export type Stuff = {
  shine?: number;
  gloss?: number;
  ambient?: number;
  /** It glows by itself: 0 = lit only, 1 = its own color all over. */
  own?: number;
  /** The shadow it throws, 0 to 1. */
  shadow?: number;
  /** How round a line is: 1 a cord, 0 a flat band. */
  round?: number;
};

const SS = 4;
const LIGHT: Rgb = [-0.42, -0.74, 0.53];
const HALF: Rgb = ((): Rgb => {
  const [x, y, z] = [LIGHT[0], LIGHT[1], LIGHT[2] + 1];
  const n = Math.hypot(x, y, z);
  return [x / n, y / n, z / n];
})();

export const blend = (a: Rgb, b: Rgb, t: number): Rgb => [
  mix(a[0], b[0], t),
  mix(a[1], b[1], t),
  mix(a[2], b[2], t),
];
export const times = (c: Rgb, by: number): Rgb => [c[0] * by, c[1] * by, c[2] * by];
export const hex = (code: string): Rgb => {
  const n = Number.parseInt(code, 16);
  return [(n >> 16) / 255, ((n >> 8) & 255) / 255, (n & 255) / 255];
};
/** Steady random numbers: chance(1), chance(2) ... always the same for a seed. */
export const dice = (seed: number): (() => number) => {
  let n = Math.imul(seed + 17, 2654435761) | 0;
  return () => {
    n = Math.imul(n ^ (n >>> 15), 2246822519) + 374761393;
    n ^= n >>> 13;
    return (n >>> 0) / 4294967296;
  };
};
const hash = (i: number, j: number): number => {
  let n = Math.imul(i, 374761393) + Math.imul(j, 668265263);
  n = Math.imul(n ^ (n >>> 13), 1274126177);
  return ((n ^ (n >>> 16)) >>> 0) / 4294967296;
};
export const noise = (x: number, y: number): number => {
  const [i, j] = [Math.floor(x), Math.floor(y)];
  const [u, v] = [smoothstep(0, 1, x - i), smoothstep(0, 1, y - j)];
  return mix(mix(hash(i, j), hash(i + 1, j), u), mix(hash(i, j + 1), hash(i + 1, j + 1), u), v);
};

/** A color in the light: dark and a little cool where it is turned away, with a highlight where it shines. */
function lit(c: Rgb, nx: number, ny: number, nz: number, s: Stuff): Rgb {
  const n = Math.hypot(nx, ny, nz) || 1;
  const face = (nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]) / n;
  const by = Math.max(s.ambient ?? 0.1, smoothstep(-0.45, 0.95, face));
  const deep: Rgb = [c[0] ** 1.5 * 0.34, c[1] ** 1.5 * 0.33, c[2] ** 1.4 * 0.4];
  let out = blend(deep, times(c, 1.1), by);
  if (s.own) out = blend(out, c, s.own);
  const h = Math.max(0, (nx * HALF[0] + ny * HALF[1] + nz * HALF[2]) / n);
  const spark = (s.shine ?? 0.15) * h ** (s.gloss ?? 14);
  return [out[0] + spark, out[1] + spark, out[2] + spark * 0.96];
}

type Hit = { color: Rgb; n: readonly [number, number, number] };

export class Paper {
  private readonly px: Float32Array;
  private readonly wide: number;
  private readonly tall: number;
  /** wrap: what runs out at one side comes in at the other. */
  constructor(
    readonly w: number,
    readonly h: number,
    readonly wrap = false,
  ) {
    [this.wide, this.tall] = [w * SS, h * SS];
    this.px = new Float32Array(this.wide * this.tall * 4);
  }

  private each(
    box: readonly [number, number, number, number],
    fn: (x: number, y: number, i: number) => void,
  ): void {
    const [x0, y0, x1, y1] = box;
    const from = this.wrap ? Math.floor(x0 * SS) : Math.max(0, Math.floor(x0 * SS));
    const to = this.wrap ? Math.ceil(x1 * SS) : Math.min(this.wide - 1, Math.ceil(x1 * SS));
    for (let j = Math.max(0, Math.floor(y0 * SS)); j <= Math.min(this.tall - 1, y1 * SS); j++)
      for (let i = from; i <= to; i++)
        fn((i + 0.5) / SS, (j + 0.5) / SS, (j * this.wide + mod(i, this.wide)) * 4);
  }

  /** Lays a body down. depth: how far a point is inside it, in pixels; below 0 is outside. */
  body(
    box: readonly [number, number, number, number],
    depth: (x: number, y: number) => number,
    hit: (x: number, y: number) => Hit,
    s: Stuff = {},
  ): void {
    const { px } = this;
    const dark = s.shadow ?? 0.5;
    if (dark > 0)
      this.each([box[0] - 1, box[1] - 1, box[2] + 4, box[3] + 5], (x, y, i) => {
        if (!px[i + 3]) return;
        const by = 1 - dark * smoothstep(-1.8, 1.6, depth(x - 0.9, y - 1.7));
        for (let k = 0; k < 3; k++) px[i + k] = (px[i + k] ?? 0) * by;
      });
    this.each([box[0] - 1, box[1] - 1, box[2] + 1, box[3] + 1], (x, y, i) => {
      const a = smoothstep(-0.12, 0.12, depth(x, y));
      if (a <= 0) return;
      const { color, n } = hit(x, y);
      this.lay(i, lit(color, n[0], n[1], n[2], s), a);
    });
  }

  private lay(i: number, c: Rgb, a: number): void {
    const { px } = this;
    for (let k = 0; k < 3; k++) px[i + k] = clamp01(c[k] ?? 0) * a + (px[i + k] ?? 0) * (1 - a);
    px[i + 3] = a + (px[i + 3] ?? 0) * (1 - a);
  }

  /** Paint without a body: light, threads of a web, a face cut into a pumpkin. */
  wash(
    box: readonly [number, number, number, number],
    at: (x: number, y: number) => readonly [Rgb, number],
  ): void {
    this.each(box, (x, y, i) => {
      const [c, a] = at(x, y);
      if (a > 0) this.lay(i, c, clamp01(a));
    });
  }

  ball(x: number, y: number, rx: number, ry: number, ink: Ink, s: Stuff = {}, turn = 0): void {
    const [c, z] = [Math.cos(turn), Math.sin(turn)];
    const reach = Math.max(rx, ry);
    const local = (px: number, py: number): Point => [
      ((px - x) * c + (py - y) * z) / rx,
      (-(px - x) * z + (py - y) * c) / ry,
    ];
    const least = Math.min(rx, ry);
    this.body(
      [x - reach, y - reach, x + reach, y + reach],
      (px, py) => {
        const [u, v] = local(px, py);
        return (1 - Math.hypot(u, v)) * least;
      },
      (px, py) => {
        const [u, v] = local(px, py);
        const nz = Math.sqrt(Math.max(0, 1 - u * u - v * v));
        const [nx, ny] = [(u * least) / rx, (v * least) / ry];
        return {
          color: typeof ink === "function" ? ink(u, v) : ink,
          n: [nx * c - ny * z, nx * z + ny * c, nz],
        };
      },
      s,
    );
  }

  /** A cord, twig, needle or band along points. half: its half width at t (0 to 1); ink gets t and the side, -1 to 1. */
  line(path: readonly Point[], half: number | ((t: number) => number), ink: Ink, s: Stuff = {}) {
    const wide = typeof half === "function" ? half : () => half;
    const round = s.round ?? 1;
    const marks: number[] = [0];
    let [x0, y0, x1, y1, most] = [1e9, 1e9, -1e9, -1e9, 0];
    path.forEach(([x, y], i) => {
      const last = path[i - 1];
      if (last) marks.push((marks[i - 1] ?? 0) + Math.hypot(x - last[0], y - last[1]));
      [x0, y0, x1, y1] = [Math.min(x0, x), Math.min(y0, y), Math.max(x1, x), Math.max(y1, y)];
    });
    const long = marks.at(-1) || 1;
    for (let t = 0; t <= 1; t += 0.05) most = Math.max(most, wide(t));
    const near = (x: number, y: number) => {
      let [best, t, side, nx, ny] = [1e9, 0, 0, 0, 0];
      for (let i = 1; i < path.length; i++) {
        const [a, b] = [path[i - 1] as Point, path[i] as Point];
        const [dx, dy] = [b[0] - a[0], b[1] - a[1]];
        const len = Math.hypot(dx, dy) || 1e-6;
        const p = clamp01(((x - a[0]) * dx + (y - a[1]) * dy) / (len * len));
        const [ex, ey] = [x - a[0] - p * dx, y - a[1] - p * dy];
        const d = Math.hypot(ex, ey);
        if (d >= best) continue;
        best = d;
        t = ((marks[i - 1] ?? 0) + p * len) / long;
        side = Math.sign(ex * -dy + ey * dx) || 1;
        [nx, ny] = [-dy / len, dx / len];
      }
      return { d: best, t, side, nx, ny };
    };
    this.body(
      [x0 - most, y0 - most, x1 + most, y1 + most],
      (x, y) => {
        const p = near(x, y);
        return wide(p.t) - p.d;
      },
      (x, y) => {
        const p = near(x, y);
        const v = (p.side * p.d) / Math.max(0.01, wide(p.t));
        return {
          color: typeof ink === "function" ? ink(p.t, v) : ink,
          n: [p.nx * v * round, p.ny * v * round, Math.sqrt(Math.max(0.04, 1 - (v * round) ** 2))],
        };
      },
      s,
    );
  }

  /** A leaf or petal from its stem. half(t, side): its half width along it. Two faces fold along the midrib. */
  leaf(
    x: number,
    y: number,
    turn: number,
    long: number,
    half: (t: number, side: number) => number,
    ink: Ink,
    s: Stuff & { veins?: number; fold?: number; bend?: number; rib?: Rgb } = {},
  ): void {
    const [c, z] = [Math.cos(turn), Math.sin(turn)];
    const bend = s.bend ?? 0;
    const { veins = 5, fold = 0.45, rib } = s;
    let most = 0;
    for (let t = 0; t <= 1; t += 0.03) most = Math.max(most, half(t, 1), half(t, -1));
    const local = (px: number, py: number): Point => {
      const u = ((px - x) * c + (py - y) * z) / long;
      return [u, -(px - x) * z + (py - y) * c - bend * long * Math.sin(Math.PI * clamp01(u))];
    };
    const reach = most + Math.abs(bend) * long + 1;
    const ends = [0, 1].flatMap((t) =>
      [-reach, reach].map((v): Point => [x + t * long * c - v * z, y + t * long * z + v * c]),
    );
    const [xs, ys] = [ends.map((p) => p[0]), ends.map((p) => p[1])];
    this.body(
      [Math.min(...xs), Math.min(...ys), Math.max(...xs), Math.max(...ys)],
      (px, py) => {
        const [u, v] = local(px, py);
        if (u < 0 || u > 1) return -Math.max(-u, u - 1) * long - 0.2;
        return (half(u, v < 0 ? -1 : 1) - Math.abs(v)) * 0.8;
      },
      (px, py) => {
        const [u, v] = local(px, py);
        const at = Math.min(1, Math.abs(v) / Math.max(0.3, half(clamp01(u), v < 0 ? -1 : 1)));
        const side = v < 0 ? -1 : 1;
        // Side veins run to the tip; the face swells between them.
        const wave = veins > 0 ? Math.sin(TAU * veins * (u - 0.32 * at)) : 0;
        const nv = side * (fold * (0.5 + 0.9 * at)) * 0.9;
        const nu = 0.34 * wave * (1 - 0.4 * at) + 0.5 * (u - 0.45);
        let color = typeof ink === "function" ? ink(u, side * at) : ink;
        if (veins > 0) color = times(color, 1 + 0.12 * wave);
        if (rib)
          color = blend(color, rib, 0.75 * smoothstep(0.95, 0.35, Math.abs(v)) * (1 - 0.6 * u));
        return { color, n: [nu * c - nv * z, nu * z + nv * c, 0.8] };
      },
      s,
    );
  }

  /** A flat shape with corners: a flag, a star. ink and normal by the place on the paper. */
  flat(
    corners: readonly Point[],
    ink: Ink,
    normal: (x: number, y: number) => readonly [number, number, number],
    s: Stuff = {},
  ): void {
    const [xs, ys] = [corners.map((p) => p[0]), corners.map((p) => p[1])];
    this.body(
      [Math.min(...xs), Math.min(...ys), Math.max(...xs), Math.max(...ys)],
      (x, y) => inside(corners, x, y),
      (x, y) => ({ color: typeof ink === "function" ? ink(x, y) : ink, n: normal(x, y) }),
      s,
    );
  }

  /** The picture with its dark hem, 0 to 255. steps: shades of a color; fewer make a smaller file. */
  finish(hem: Rgb = [0.03, 0.03, 0.05], dark = 0.62, steps = 51): Uint8Array {
    const { w, h, px } = this;
    const small = new Float32Array(w * h * 4);
    for (let j = 0; j < this.tall; j++)
      for (let i = 0; i < this.wide; i++) {
        const [from, to] = [
          (j * this.wide + i) * 4,
          (Math.floor(j / SS) * w + Math.floor(i / SS)) * 4,
        ];
        for (let k = 0; k < 4; k++)
          small[to + k] = (small[to + k] ?? 0) + (px[from + k] ?? 0) / (SS * SS);
      }
    const out = new Uint8Array(w * h * 4);
    const level = (v: number) => Math.round((255 * Math.round(steps * clamp01(v))) / steps);
    for (let y = 0; y < h; y++)
      for (let x = 0; x < w; x++) {
        const i = (y * w + x) * 4;
        const a = small[i + 3] ?? 0;
        let [near, sum] = [0, 0];
        for (let dy = -2; dy <= 2; dy++)
          for (let dx = -2; dx <= 2; dx++) {
            const share = Math.exp(-(dx * dx + dy * dy) / 2.6);
            sum += share;
            const [sx, sy] = [this.wrap ? mod(x + dx, w) : x + dx, y + dy - 0];
            if (sx < 0 || sy < 0 || sx >= w || sy >= h) continue;
            near += share * (small[(sy * w + sx) * 4 + 3] ?? 0);
          }
        const under = dark * clamp01((1.5 * near) / sum) * (1 - a);
        const all = a + under;
        if (level(all) === 0) continue;
        for (let k = 0; k < 3; k++)
          out[i + k] = level(((small[i + k] ?? 0) + (hem[k] ?? 0) * under) / all);
        out[i + 3] = level(all);
      }
    return out;
  }
}

/** How far a point is inside a shape with corners; below 0 is outside. */
export function inside(corners: readonly Point[], x: number, y: number): number {
  let [near, odd] = [1e9, false];
  for (let i = 0; i < corners.length; i++) {
    const [a, b] = [corners[i] as Point, corners[(i + 1) % corners.length] as Point];
    const [dx, dy] = [b[0] - a[0], b[1] - a[1]];
    const p = clamp01(((x - a[0]) * dx + (y - a[1]) * dy) / (dx * dx + dy * dy || 1e-6));
    near = Math.min(near, Math.hypot(x - a[0] - p * dx, y - a[1] - p * dy));
    if (a[1] > y !== b[1] > y && x < ((b[0] - a[0]) * (y - a[1])) / (b[1] - a[1]) + a[0])
      odd = !odd;
  }
  return odd ? near : -near;
}

/** Points along a curve with one or two handles. */
export const curve = (a: Point, b: Point, c: Point, d?: Point, n = 14): Point[] =>
  Array.from({ length: n + 1 }, (_, i) => {
    const t = i / n;
    const u = 1 - t;
    return d
      ? [
          u ** 3 * a[0] + 3 * u * u * t * b[0] + 3 * u * t * t * c[0] + t ** 3 * d[0],
          u ** 3 * a[1] + 3 * u * u * t * b[1] + 3 * u * t * t * c[1] + t ** 3 * d[1],
        ]
      : [
          u * u * a[0] + 2 * u * t * b[0] + t * t * c[0],
          u * u * a[1] + 2 * u * t * b[1] + t * t * c[1],
        ];
  });
