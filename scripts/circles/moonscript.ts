// The Moonscript mage circle: draws its layers as 8-bit alpha. scripts/circles/build.ts shrinks and writes them.
// Units are portrait radii; the canvas is 4.4 wide.
import type { Layers } from "./build.ts";
import { blur, bytes, Field, type P, type W } from "./moonscript-raster.ts";
import { pen, spline, writeRing } from "./moonscript-script.ts";

const D = Math.PI / 180;
const at = (r: number, deg: number): P => [r * Math.sin(deg * D), r * Math.cos(deg * D)];
/** An arc of light: brightness drifts along it, ends fade to nothing. */
function arc(
  f: Field,
  r: number,
  a0: number,
  a1: number,
  w: number,
  v: number,
  o: { fade?: number; drift?: number; seed?: number } = {},
) {
  const n = Math.ceil(Math.abs(a1 - a0) / 0.8),
    closed = Math.abs(a1 - a0) >= 359.9,
    p: W[] = [];
  for (let i = 0; i <= n; i++) {
    const t = i / n,
      a = a0 + (a1 - a0) * t,
      e = closed ? 1 : Math.min(1, t / (o.fade ?? 0.2), (1 - t) / (o.fade ?? 0.2));
    const s = o.seed ?? 0,
      dr =
        1 - (o.drift ?? 0) * (0.5 + 0.5 * Math.sin(a * D * 2 + s) * Math.cos(a * D * 3 + s * 1.7));
    p.push([...at(r, a), w * (0.35 + 0.65 * e), e * dr]);
  }
  f.path(p, v);
}
/** Side of a triangle whose edges are arcs, from tip to tip, passing `mid` at its middle. */
function side(tip: number, mid: number, a0: number, over = 0): P[] {
  const h = tip * Math.sin(60 * D),
    y = tip * Math.cos(60 * D),
    sag = mid - y,
    R = (h * h + sag * sag) / (2 * sag),
    cy = mid - R,
    half = Math.asin(h / R) + over;
  const out: P[] = [];
  for (let i = 0; i <= 90; i++) {
    const t = -half + (2 * half * i) / 90,
      px = R * Math.sin(t),
      py = cy + R * Math.cos(t),
      c = Math.cos(-(a0 + 60) * D),
      s = Math.sin(-(a0 + 60) * D);
    out.push([px * c - py * s, px * s + py * c]);
  }
  return out;
}
export interface Look {
  size: number;
  b: number;
  script: Parameters<typeof writeRing>[1];
  fine: boolean;
}
export const FULL: Look = {
  size: 512,
  b: 1,
  fine: true,
  script: {
    base: 1.398,
    x: 0.106,
    thin: 0.075,
    thick: 0.31,
    gap: 1.2,
    track: 0.14,
    words: "AolwY Dfsuc EbljoT Boywc AfuslQ Dcbow EyfuY Bslcj AwobT",
  },
};
export const SMALL: Look = {
  size: 256,
  b: 1.55,
  fine: false,
  script: {
    base: 1.385,
    x: 0.13,
    thin: 0.17,
    thick: 0.46,
    gap: 1.3,
    track: 0.22,
    words: "AolY Dfsu EbjT Boyc AulQ DbfY",
  },
};
/** The small cut at 128 texels, a third heavier. */
const TINY: Look = {
  ...SMALL,
  size: 128,
  b: 1.55 * 1.33,
  script: { ...SMALL.script, thin: 0.17 * 1.33, thick: 0.46 * 1.33 },
};

function scriptLayer(k: Look) {
  const f = new Field(k.size, 2048 / k.size),
    b = k.b;
  writeRing(f, k.script);
  // the ruled lines the script is written between; longer tails cross them
  arc(f, 1.288, 0, 360, 0.0095 * b, k.fine ? 0.8 : 0.5, { drift: 0.45, seed: 2 });
  arc(f, 1.675, 0, 360, 0.011 * b, 0.85, { drift: 0.4 });
  if (k.fine) arc(f, 1.262, 0, 360, 0.005, 0.7, { drift: 0.6, seed: 4 });
  return f;
}
/** Abstract signs for the circles: 0 a moon that winds inward, 1 a double spiral, 2 three nested moons. */
function sigil(f: Field, i: number, x: number, y: number, r: number, rot: number, b: number) {
  const c = Math.cos(rot),
    s = Math.sin(rot),
    to = (u: number, v: number): P => [x + (u * c - v * s) * r, y + (u * s + v * c) * r];
  const ink = (p: P[], hi = 0.24) =>
    f.path(pen(p, 0.09 * b, hi * b).map(([u, v, w]) => [...to(u, v), w * r] as W));
  if (i === 0) {
    ink(
      spline([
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
      ]),
      0.3,
    );
    f.star(...to(0.6, 0.55), r * 0.24 * Math.sqrt(b), rot, 1, 1.3);
  }
  if (i === 1) {
    for (const k of [1, -1])
      ink(
        spline(
          [
            [0.0, 0.0],
            [0.34, 0.5],
            [0.82, 0.42],
            [0.92, -0.1],
            [0.56, -0.4],
            [0.28, -0.12],
            [0.5, 0.12],
          ].map(([u, v]) => [k * u, k * v] as P),
        ),
        0.27,
      );
    for (const k of [1, -1])
      ink(
        spline([
          [-0.5 * k, 0.74 * k],
          [0.0, 0.94 * k],
          [0.55 * k, 0.8 * k],
        ]),
        0.18,
      );
  }
  if (i === 2) {
    // three thin moons, one inside the other, and a star they lean toward
    for (const [r0, w] of [
      [0.95, 0.3],
      [0.62, 0.25],
      [0.3, 0.2],
    ])
      ink(
        spline(
          [-1, -0.5, 0, 0.5, 1].map(
            (q) =>
              [-0.1 + 0.3 * (0.95 - r0) - r0 * Math.cos(q * 1.75), r0 * Math.sin(q * 1.75)] as P,
          ),
        ),
        w,
      );
    f.star(...to(0.62, 0), r * 0.27 * Math.sqrt(b), rot, 1, 1.4);
  }
}
/** Triangle whose sides are shallow arcs: `mid` is how far out the middle of a side lies. */
function triangle(
  f: Field,
  tip: number,
  mid: number,
  a0: number,
  w: number,
  v: number,
  dip: number,
) {
  for (let i = 0; i < 3; i++)
    f.path(
      side(tip, mid, a0 + i * 120).map(([x, y]) => {
        const r = Math.hypot(x, y),
          in_ = Math.exp(-(((r - 1.47) / 0.13) ** 2)); // gently quieter where it passes the script
        return [x, y, w * (1 - 0.15 * in_), 1 - dip * in_] as W;
      }),
      v,
    );
}
const MAIN = 1.88,
  BOW = 1.8,
  SAG = 1.14;
function triangleLayer(k: Look) {
  const ss = 2048 / k.size,
    b = k.b,
    A = new Field(k.size, ss),
    B = new Field(k.size, ss);
  triangle(A, MAIN, 1.045, 0, 0.026 * b, 1, 0.22);
  triangle(B, BOW, SAG, 60, 0.017 * b, 0.95, 0.22);
  if (k.fine) {
    triangle(A, MAIN - 0.085, 0.99, 0, 0.007, 0.8, 0.3);
    triangle(B, BOW - 0.05, SAG - 0.04, 60, 0.006, 0.75, 0.3);
  }
  // weave: at every other crossing the lines swap which one passes under
  for (let i = 0; i < 3; i++)
    for (let j = 0; j < 3; j++) {
      const p = side(MAIN, 1.045, i * 120),
        q = side(BOW, SAG, 60 + j * 120);
      const best: [number, number, number][] = [];
      for (let s = 1; s < 90; s++)
        for (let t = 1; t < 90; t++) {
          const d = Math.hypot(p[s][0] - q[t][0], p[s][1] - q[t][1]);
          if (d < 0.03) best.push([d, s, t]);
        }
      best.sort((x, y) => x[0] - y[0]);
      const seen: number[] = [];
      for (const [, s, t] of best) {
        if (seen.some((z) => Math.abs(z - s) < 12)) continue;
        seen.push(s);
        const [under, line, at_] = s > 45 ? ([B, p, s] as const) : ([A, q, t] as const);
        under.cut(line.slice(Math.max(0, at_ - 3), at_ + 4), 0.07 * Math.sqrt(b));
      }
    }
  const f = A;
  for (let i = 0; i < 3; i++) {
    const a = i * 120,
      [x, y] = at(MAIN, a),
      r = 0.15,
      rot = -a * D;
    A.clear(x, y, r);
    B.clear(x, y, r);
    f.ring(x, y, r, 0.015 * b, 1);
    if (k.fine) f.ring(x, y, r - 0.024, 0.0055, 0.75);
    sigil(f, i, x, y, r * (k.fine ? 0.64 : 0.66), rot, k.fine ? 1.05 : 1.7);
    // the point goes on past the circle
    f.path([
      [...at(MAIN + r, a), 0.034 * Math.sqrt(b)],
      [...at(MAIN + r + 0.03, a), 0.016 * Math.sqrt(b)],
      [...at(2.135, a), 0.003 * b],
    ]);
    if (k.fine)
      for (const d of [-1, 1])
        f.path(
          Array.from(
            { length: 21 },
            (_, j) =>
              [
                ...at(MAIN + r + 0.028 - 0.0006 * j * 0.6, a + d * (1.4 + j * 0.16)),
                0.009 * (1 - j / 21) + 0.002,
              ] as W,
          ),
        );
    // second triangle: an open moon that holds its point, and a slender ray through it
    const m = a + 60,
      [u, v] = at(BOW + 0.06, m);
    B.clear(u, v, 0.1);
    f.crescent(u, v, 0.115, Math.PI / 2 - m * D, 0.42, 0.86);
    f.star(...at(BOW + 0.145, m), 0.026 * Math.sqrt(b), -m * D, 1, 4.2);
    // arcs of moonlight between the points: a long swelling moon, and the phases along a hairline
    for (const s of [-1, 1]) {
      const c = a + s * 30.5,
        run = (r0: number, h: number, bow_: number, w: number, lo: number, v0: number) =>
          f.path(
            Array.from({ length: 61 }, (_, j) => {
              const t = j / 30 - 1;
              return [
                ...at(r0 + bow_ * (1 - t * t), c + t * h),
                w * (1 - t * t) + lo,
                v0 * (1 - 0.5 * t ** 6),
              ] as W;
            }),
          );
      if (s > 0) {
        run(1.8, 19.5, 0.1, 0.03 * Math.sqrt(b), 0.004 * b, 1);
        if (k.fine) run(1.84, 15, 0.1, 0.002, 0.005, 0.8);
        f.star(...at(1.99, c), 0.042 * Math.sqrt(b), -c * D, 1, 1.6);
        if (k.fine) for (const d of [-6, 6]) f.disc(...at(1.972, c + d), 0.009);
      } else {
        run(1.78, 19.5, 0.055, 0.004 * b, 0.007 * b, 0.95);
        const ph = k.fine ? [-2, -1, 0, 1, 2] : [-1, 0, 1];
        for (const d of ph) {
          const g = c + d * (k.fine ? 5.6 : 8),
            z = (k.fine ? 0.047 : 0.055) - 0.008 * Math.abs(d),
            [e, h] = at(1.925 - 0.012 * d * d, g),
            o = -g * D;
          if (d === 0) {
            f.disc(e, h, z);
          } else
            f.crescent(
              e,
              h,
              z,
              o + (d < 0 ? 0 : Math.PI),
              k.fine && Math.abs(d) === 1 ? 0.85 : 0.5,
              k.fine && Math.abs(d) === 1 ? 1.05 : 0.88,
            );
        }
      }
    }
  }
  A.over(B);
  return A;
}
/** Slow layer: long tapering moons that cross the outer circle, a hairline triangle, and the circle at the portrait. */
function moonLayer(k: Look) {
  const f = new Field(k.size, 2048 / k.size),
    b = k.b;
  for (let i = 0; i < 3; i++) {
    const a = i * 120;
    for (const [c, h, r0, r1, w] of [[a, 38, 1.695, 1.725, 0.021]] as const)
      f.path(
        Array.from({ length: 81 }, (_, j) => {
          const t = j / 40 - 1;
          return [
            ...at(r0 + (r1 - r0) * (1 - t * t), c + t * h),
            w * Math.sqrt(b) * (1 - t * t) + 0.004 * b,
            1,
          ] as W;
        }),
      );
    f.star(...at(1.71, a + 60), 0.05 * Math.sqrt(b), -(a + 60) * D, 1, 1.5);
  }
  if (k.fine) triangle(f, 1.71, 1.12, 60, 0.0085, 0.95, 0.3);
  arc(f, 1.085, 0, 360, 0.011 * b, k.fine ? 0.9 : 0.6, { drift: 0.4 });
  if (k.fine) arc(f, 1.115, 20, 200, 0.006, 0.8, { fade: 0.3 });
  return f;
}
function make(layers: Layers, k: Look, tag: string) {
  const n = k.size,
    u = n / 512;
  for (const [name, f] of [
    ["script", scriptLayer(k)],
    ["triangles", triangleLayer(k)],
    ["moons", moonLayer(k)],
  ] as const) {
    const a = f.down(),
      g1 = blur(a, n, 2.6 * u),
      g2 = blur(a, n, 9 * u);
    layers.set(
      `moonscript-${name}${tag}`,
      bytes(k.fine ? blur(a, n, 0.62).map((v) => Math.min(1, v * 1.25)) : a, n),
    ); // hairlines need a soft edge or they show steps when turned
    layers.set(
      `moonscript-${name}-glow${tag}`,
      bytes(
        a.map((_, i) => 1 - Math.exp(-(g1[i] * 0.95 + g2[i] * 0.8))),
        n,
      ),
    );
  }
}
export function moonscript(layers: Layers) {
  make(layers, FULL, "");
  make(layers, SMALL, "-small");
  make(layers, TINY, "-tiny");
  const n = 512,
    k = n / 4.4;
  const px = (fn: (x: number, y: number) => number) =>
    Float32Array.from({ length: n * n }, (_, i) =>
      fn(((i % n) + 0.5 - n / 2) / k, (n / 2 - ((i / n) | 0) - 0.5) / k),
    );
  // soft pool of light on the floor
  const halo = px((x, y) => {
    const r = Math.hypot(x, y);
    return 0.55 * Math.exp(-(((r - 1.4) / 0.33) ** 2)) * Math.max(0, Math.min(1, (2.15 - r) / 0.3));
  });
  // shimmer mask: a soft wedge, about 80 degrees, brightest at 12 o'clock
  const wedge = px((x, y) => {
    const a = Math.abs(Math.atan2(x, y)) / D;
    return a < 42
      ? (0.5 + 0.5 * Math.cos((a / 42) * Math.PI)) *
          Math.max(0, Math.min(1, (2.19 - Math.hypot(x, y)) / 0.05))
      : 0;
  });
  layers.set("moonscript-halo", bytes(halo, n));
  layers.set("moonscript-wedge", bytes(wedge, n));
  // spark: a flare with long thin rays and a few motes, 64 px
  const m = 64,
    s = new Float32Array(m * m);
  for (let i = 0; i < m * m; i++) {
    const x = ((i % m) + 0.5) / 32 - 1,
      y = 1 - (((i / m) | 0) + 0.5) / 32,
      r = Math.hypot(x, y),
      e = Math.max(0, 1 - r);
    const ray = (u: number, v: number, l: number) =>
      Math.exp(-((v / 0.028) ** 2) / (1 + 0.2 / (Math.abs(u) + 0.1))) *
      Math.max(0, 1 - Math.abs(u) / l) ** 1.6;
    const p = (x + y) / Math.SQRT2,
      q = (x - y) / Math.SQRT2;
    s[i] =
      e ** 0.3 *
      Math.min(
        1,
        Math.exp(-((r / 0.065) ** 2)) +
          0.3 * Math.exp(-((r / 0.24) ** 2)) +
          ray(x, y, 0.8) +
          ray(y, x, 0.98) +
          0.4 * ray(p, q, 0.42) +
          0.4 * ray(q, p, 0.42),
      );
  }
  layers.set("moonscript-spark", bytes(s, m));
}
