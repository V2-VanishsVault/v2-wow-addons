// Paladin, "Oathbound": a sunburst behind a woven shield knot of seven, and a vow written between two gold rules.

import { write } from "./holy-hand.ts";
import {
  bloom,
  type Cut,
  knot,
  light,
  type N,
  offset,
  Pen,
  type Strap,
  shipped,
  spark,
  swell,
  weave,
  wedge,
} from "./holy-kit.ts";
import { curve, type Drawn, type P, type Plane, pol } from "./light.ts";

const HALF = 2.3,
  N7 = 360 / 7;
const SIZE = { l: 512, m: 256, s: 256 },
  BOLD = { l: 1, m: 1.12, s: 1.5 };
const pen = (c: Cut) => new Pen(SIZE[c], HALF, BOLD[c]);
const R0 = 1.3,
  R1 = 1.625; // the rules of the writing

/** The knot: a seven-pointed star of one endless band, and a ring of loops woven through it. */
function knotLayer(c: Cut) {
  const p = pen(c),
    big = c === "l",
    band =
      (edge: number, hair: number, body: number) => (p: Pen, s: Strap, i0: number, i1: number) => {
        const n = s.q.length,
          line = (k: number, w: (u: number) => number, a: number) => {
            let A = offset(s.q, i0, k * s.h((((i0 % n) + n) % n) / n));
            for (let i = i0; i < i1; i++) {
              const u = ((((i + 1) % n) + n) % n) / n,
                B = offset(s.q, i + 1, k * s.h(u));
              p.path([A, B], w(u), a);
              A = B;
            }
          };
        if (body) line(0, (u) => (s.h(u) * 1.7 * 256) / HALF / p.w, body);
        line(1, (u) => edge * (0.75 + 0.55 * Math.sin(u * 28 * Math.PI) ** 2), 1);
        line(-1, (_u) => edge * 0.62, 0.85);
        if (hair) line(0, () => hair, 0.55);
      };
  const solid = (w: number) => (p: Pen, s: Strap, i0: number, i1: number) => {
    const n = s.q.length;
    for (let i = i0; i < i1; i++) p.path([s.q[(i + n) % n], s.q[(i + 1 + n) % n]], w, 1);
  };
  const A: Strap = {
    q: knot(2, 5, 1.565, 0.345, 0, 1400),
    h: () => (c === "s" ? 0.03 : 0.04),
    draw: c === "s" ? solid(4.3) : band(2.7, 0, 0.1),
  };
  const B: Strap = {
    q: knot(1, 6, 1.765, 0.135, N7 / 2, 1100),
    h: () => (c === "s" ? 0.02 : 0.024),
    draw: c === "s" ? solid(1.9) : band(1.35, 0, 0.08),
  };
  weave(p, [A, B], c === "s" ? 0.046 : 0.043);
  for (let i = 0; i < 7; i++) {
    const a = i * N7,
      F = p.at(1.91, a),
      G = p.at(1.9, a + N7 / 2);
    // a jewel under the point of the band, a flame-leaf crown over it
    const J = p.at(1.785, a);
    if (c !== "s") p.star(J, 0.085, 0.045, 1, 0.2);
    p.leaf(F, [0, 0.06], [0, 0.25], 0.026);
    for (const g of [-1, 1]) {
      p.leaf(F, [g * 0.02, 0.06], [g * 0.105, 0.17], 0.017, g * -0.02);
      if (big) p.leaf(F, [g * 0.05, 0.045], [g * 0.15, 0.085], 0.01, g * -0.018);
    }
    if (c !== "s") {
      p.dot(G(0, -0.09), 0.018);
      p.leaf(G, [0, 0.05], [0, 0.14], 0.014);
    }
  }
  return p.done();
}
/** The sun behind: blades, waves of flame and needles of light, no two neighbors alike. */
function sunLayer(c: Cut) {
  const p = pen(c),
    big = c === "l",
    s = c === "s";
  for (let i = 0; i < 7; i++) {
    const a = i * N7,
      b = a + N7 / 2;
    const L = p.at(0, a),
      wd = s ? 0.09 : 0.062,
      blade = (r0: number, r1: number, w: number) => (g: number) =>
        curve(
          [
            [0, r0],
            [g * w, r0 + (r1 - r0) * 0.3],
            [g * w * 0.42, r0 + (r1 - r0) * 0.68],
            [0, r1],
          ] as P[],
          12,
        ).map((q) => L(q[0], q[1]));
    for (const g of [-1, 1])
      p.path(blade(1.66, 2.28, wd)(g), (u: number) => 1.7 * (1 - u) + 0.7, 1);
    p.fill([...blade(1.66, 2.28, wd)(1), ...blade(1.66, 2.27, 0)(1).reverse()], s ? 0.75 : 0.55); // one face of the blade is lit
    p.path([L(0, 1.7), L(0, 2.22)], (u: number) => 1.5 - u, 0.9);
    // flame rays
    const M = p.at(0, b),
      wave = (k: number, r1: number, w: number, al: number) =>
        p.path(
          Array.from({ length: 41 }, (_, j) => {
            const u = j / 40;
            return M(
              k + 0.032 * Math.sin(u * 7.5 + (k ? 1.2 : 0)) * (1 - 0.4 * u),
              1.66 + (r1 - 1.66) * u,
            );
          }),
          (u: number) => w * (1 - u) ** 0.8 + 0.35,
          al,
        );
    if (!s) {
      wave(0, 2.2, 5.6, 0.95);
      wave(0.075, 1.98, 1.7, 0.8);
      wave(-0.075, 1.95, 1.7, 0.8);
    }
    // needles, each pair its own length
    if (!s)
      for (const g of [-1, 1])
        for (const [d, r1, w, al] of [
          [6.2, 2.0, 1.5, 0.8],
          [9.6, 1.86, 0.9, 0.7],
          [12.9, 2.12, 2.3, 0.9],
          [16.2, 1.9, 0.9, 0.7],
        ] as number[][]) {
          p.path(
            [pol(1.68, a + g * d), pol(r1 + (g > 0 ? 0.05 : 0), a + g * d)],
            (u: number) => w * (1 - u) + 0.3,
            (u: number) => al * (1 - 0.6 * u),
          );
          if (big && w > 2) p.dot(pol(r1 + 0.1, a + g * d), 0.011);
        }
  }
  if (!s) p.circle(1.68, (u: number) => 1.1 + 0.5 * Math.sin(u * 14 * Math.PI), 0.75);
  return p.done();
}
const LINES = [
  "vC vB vA vE vD",
  "vA vC vF vD vB",
  "vB vD vC vE vA",
  "vC vE vD vA vF",
  "vE vC vB vA vD",
  "vF vA vD vC vE",
  "vC vF vB vD vA",
];
/** The vow: seven words, each opened by a painted initial, a vine curled in a gold frame. */
function scriptLayer(c: Cut) {
  const p = pen(c),
    big = c === "l",
    s = c === "s",
    mid = (R0 + R1) / 2;
  if (!s) p.circle(R0, 1.7, 0.95);
  p.circle(R1, s ? 1.7 : 2.2, 1);
  if (!s) {
    p.circle(R1 - 0.034, 0.75, 0.5);
  }
  if (!s) p.circle(1.1, 1, (u: number) => 0.55 + 0.3 * Math.sin(u * 14 * Math.PI));
  for (let i = 0; i < 7; i++) {
    const a = i * N7,
      u = s ? 0.185 : 0.122,
      r0 = mid - u * 0.52;
    if (!s)
      write(
        p,
        [LINES[i]],
        r0,
        a + (s ? 6.6 : 6.4),
        a + N7 - (s ? 6 : 5.9),
        u,
        s ? 0.34 : 0.33,
        s ? 0.1 : 0.06,
        0.01,
        { slant: 0.06, least: s ? 1 : 0.75, marks: !s },
      );
    const F = p.at(mid, a, 1),
      h = 0.148;
    // a frame like a pointed shield, broken by the vine
    const side = (g: number, k: number) =>
      curve(
        [
          [0, h * 1.18 * k],
          [g * h * 0.62 * k, h * 0.72 * k],
          [g * h * 0.74 * k, -h * 0.1 * k],
          [g * h * 0.4 * k, -h * 0.8 * k],
          [0, -h * 1.2 * k],
        ] as P[],
        10,
      ).map((q) => F(q[0], q[1]));
    if (s) {
      p.star(F, 0.2, 0.1, 1, 0.2);
      for (const g of [-1, 1]) p.path(side(g, 1.05), 1.1, 0.7);
    } else {
      for (const g of [-1, 1]) {
        p.path(side(g, 1), swell(g > 0 ? 2.6 : 1.7, 0.5), 1);
        if (big) p.path(side(g, 0.8), 0.7, 0.5);
      }
      const m = i % 2 ? -1 : 1,
        v = (q: P[], w: N) =>
          p.local(
            F,
            q.map(([x, y]) => [x * h * m, y * h] as P),
            w,
          );
      v(
        [
          [-0.1, -1.0],
          [-0.34, -0.4],
          [0.2, -0.1],
          [0.34, 0.3],
          [0.02, 0.56],
          [-0.26, 0.3],
          [-0.08, 0.1],
          [0.08, 0.24],
        ],
        (t: number) => 2.4 * Math.sin(Math.PI * Math.min(1, t * 1.15 + 0.08)) + 0.5,
      );
      p.leaf(F, [-0.26 * h * m, -0.36 * h], [-0.5 * h * m, 0.12 * h], 0.013, 0.008 * m);
      p.leaf(F, [0.1 * h * m, -0.16 * h], [0.44 * h * m, -0.42 * h], 0.012, 0.006 * m);
      if (big) {
        p.dot(F(0.0, h * 0.84), 0.009);
      }
    }
  }
  return p.done();
}
export function oathbound(): Drawn {
  const T: Record<string, Plane> = {},
    tag = { l: "", m: "-mid", s: "-small" };
  for (const c of ["l", "m", "s"] as const)
    for (const [n, g] of [
      ["knot", knotLayer],
      ["sun", sunLayer],
      ["script", scriptLayer],
    ] as const)
      T[n + tag[c]] = g(c);
  for (const n of ["knot", "sun", "script"]) T[`${n}-glow`] = bloom(T[n], HALF);
  T.halo = light(
    128,
    HALF,
    (r) =>
      0.5 * Math.exp(-(((r - 1.46) / 0.3) ** 2)) +
      0.15 * Math.exp(-(((r - 1.05) / 0.3) ** 2)) +
      0.16 * Math.exp(-(((r - 1.95) / 0.22) ** 2)),
  );
  T.wedge = wedge(128, 40);
  T.spark = spark(64);
  return shipped(T);
}
