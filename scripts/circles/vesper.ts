// Priest, "Vesper": a rose of light petals, wings that open round it, a prayer in one hair, and an eclipse that crosses them.

import { write } from "./holy-hand.ts";
import { bloom, both, type Cut, light, Pen, shipped, spark, veil, wedge } from "./holy-kit.ts";
import { D, type Drawn, type P, type Plane, pol, ss } from "./light.ts";

const HALF = 2.5;
const SIZE = { l: 512, m: 256, s: 256 },
  BOLD = { l: 1, m: 1.15, s: 1.55 };
const pen = (c: Cut) => new Pen(SIZE[c], HALF, BOLD[c]);
const near = (a: number, step: number) => {
  const d = ((a % step) + step) % step;
  return d > step / 2 ? d - step : d;
};

/** Three rows of petals that lie over each other, each brightest at its rim, with fine arcs between. */
function rose(c: Cut) {
  const p = pen(c),
    big = c === "l",
    s = c === "s",
    N = 12,
    st = 360 / N;
  type Row = {
    r0: number;
    r1: number;
    h: number;
    o: number;
    pow: number;
    w: number;
    a: number;
    every?: number;
  };
  const rows: Row[] = s
    ? [{ r0: 1.0, r1: 1.5, h: 16.5, o: 0, pow: 0.9, w: 1.7, a: 1 }]
    : [
        { r0: 1.0, r1: 1.5, h: 16, o: 0, pow: 0.85, w: 2, a: 1 },
        {
          r0: 1.0,
          r1: 1.36,
          h: 30,
          o: st / 2,
          pow: 0.85,
          w: 1.2,
          a: 0.85,
          every: 2,
        },
      ];
  const half = (q: Row, u: number) => q.h * Math.sin(Math.PI * u ** 1.15) ** q.pow;
  for (const q of rows)
    for (let i = 0; i < N; i += q.every ?? 1)
      for (const g of [-1, 1]) {
        const a = i * st + q.o,
          n = 90;
        p.path(
          Array.from({ length: n + 1 }, (_, j) => {
            const u = j / n;
            return pol(q.r0 + (q.r1 - q.r0) * u, a + g * half(q, u));
          }),
          (u: number) => q.w * (0.35 + 0.9 * u ** 2),
          (u: number) => q.a * (0.25 + 0.75 * u),
        );
      }
  for (let i = 0; i < N; i++) {
    const a = i * st;
    if (!s) {
      p.star(p.at(1.41, a), 0.04, 0.022, 1, 0.2);
      p.path([pol(1.27, a), pol(1.38, a)], (u: number) => 0.5 + 1.1 * Math.sin(Math.PI * u), 0.85);
      p.dot(pol(1.42, a + st / 2), 0.012);
    }
    if (big)
      for (const g of [-1, 1])
        p.path(
          Array.from({ length: 31 }, (_, j) => {
            const u = 0.5 + (0.5 * j) / 30;
            return pol(1 + 0.455 * u, a + g * 0.84 * half(rows[0], u));
          }),
          (u: number) => 0.5 + 0.4 * u,
          (u: number) => 0.7 * u,
        ); // a hair inside each rim
  }
  p.circle(1.065, s ? 1.2 : 1, 0.7);
  const soft = light(SIZE[c], HALF, (r, A) => {
    let v = 0;
    for (const q of rows) {
      const u = (r - q.r0) / (q.r1 - q.r0);
      if (u <= 0 || u >= 1) continue;
      const h = half(q, u);
      for (let i = -2; i <= 2; i++) {
        const d = Math.abs(near(A - q.o, st * (q.every ?? 1)) + i * st * (q.every ?? 1));
        if (d < h) {
          const e = d / h;
          v += q.a * u ** 1.3 * (0.05 + 0.3 * e ** 5 + 0.16 * u ** 6);
        }
      }
    }
    return Math.min(0.3, v * 0.22);
  });
  return both(p.done(), soft);
}
/** Six wings in three raised pairs, the main shape: short feathers at the shoulder, long blades at the tip, each lying over the last. */
function wings(c: Cut) {
  const p = pen(c),
    big = c === "l",
    s = c === "s";
  const M = s ? 5 : 9;
  const feather = (
    q: P[],
    wide: number,
    lead: number,
    trail: number,
    quill: number,
    vane: number,
    g: number,
    barbs: boolean,
  ) => {
    const n = q.length - 1,
      prof = (t: number) =>
        Math.min(1, t / 0.3) ** 0.7 * (1 - Math.max(0, (t - 0.55) / 0.45) ** 2.2);
    const side = (k: number) =>
      q.map((v, i) => {
        const a = q[Math.max(0, i - 1)],
          b = q[Math.min(n, i + 1)],
          l = Math.hypot(b[0] - a[0], b[1] - a[1]),
          h = k * wide * prof(i / n);
        return [v[0] - ((b[1] - a[1]) / l) * h, v[1] + ((b[0] - a[0]) / l) * h] as P;
      });
    const A = side(g),
      B = side(-g * 0.8);
    p.cover([...A, ...B.reverse()]);
    B.reverse();
    p.fill([...A, ...[...q].reverse()], vane);
    p.path(
      B,
      (u: number) => trail * (0.45 + 0.6 * u),
      (u: number) => 0.3 + 0.6 * u,
    );
    p.path(
      A,
      (u: number) => lead * (0.5 + 0.7 * Math.sin(Math.PI * Math.min(1, u * 0.8 + 0.1))),
      (u: number) => 0.55 + 0.45 * u,
    );
    p.path(q.slice(0, Math.round(n * 0.92)), (u: number) => quill * (1 - 0.75 * u), 0.8);
    if (barbs)
      for (let i = 7; i < n - 4; i += 4)
        for (const e of [A, B])
          p.path(
            [
              q[i],
              [q[i + 2][0] * 0.25 + e[i + 3][0] * 0.75, q[i + 2][1] * 0.25 + e[i + 3][1] * 0.75],
            ],
            (u: number) => 0.8 - 0.4 * u,
            0.4,
          );
  };
  for (let w = 0; w < 3; w++)
    for (const g of [-1, 1]) {
      const A = w * 120,
        to = (a: number, r: number) => pol(r, A + g * a);
      const line = (a0: number, r0: number, a1: number, r1: number) =>
        Array.from({ length: 29 }, (_, i) => {
          const t = i / 28;
          return to(
            a0 + (a1 - a0) * (0.55 * Math.sin((Math.PI / 2) * t) + 0.45 * t),
            r0 + (r1 - r0) * (0.35 * t * t + 0.65 * t),
          );
        });
      for (let j = 0; j < M; j++) {
        // the long feathers
        const u = j / (M - 1),
          last = j === M - 1,
          L = Math.sin(Math.PI * (0.04 + 0.62 * u)) ** 1.1;
        feather(
          line(3.5 + 35 * u, s ? 1.76 : 1.8, 10 + 45.5 * u, 1.97 + 0.47 * L),
          (s ? 0.098 : 0.054) * (0.85 + 0.3 * L),
          (s ? 2 : 1.9) + (last ? 1.6 : 0.9 * u),
          s ? 1 : 1.1,
          s ? 0 : 1.2,
          (s ? 0.5 : 0.18) + 0.28 * u,
          g,
          big,
        );
      }
      if (!s)
        for (let j = 0; j < 8; j++) {
          const u = j / 7;
          feather(
            line(
              3 + 35 * u,
              1.79,
              6.5 + 39.5 * u,
              1.92 + 0.1 * Math.sin(Math.PI * (0.1 + 0.75 * u)),
            ),
            0.042,
            1.3,
            0.8,
            0.7,
            0.3,
            g,
            false,
          );
        }
      // the arm: a long swelling line that carries the feathers and runs up the first blade
      p.path(
        Array.from({ length: 41 }, (_, i) => {
          const u = i / 40;
          return to(1.2 + 44 * u, 1.785 + 0.03 * Math.sin(Math.PI * u));
        }),
        (u: number) => (s ? 2.6 : 3) * Math.sin(Math.PI * (0.08 + 0.92 * u)) ** 0.7 + 0.5,
        1,
      );
    }
  for (let w = 0; w < 3; w++) {
    // a light where two wings meet, and one where their tips part
    const F = p.at(1.86, w * 120),
      G = p.at(1.9, w * 120 + 60);
    p.star(F, 0.15, 0.055, 1, 0.15);
    if (!s) {
      p.leaf(F, [0, 0.18], [0, 0.4], 0.022);
      p.dot(F(0, 0.45), 0.012);
      for (const g of [-1, 1]) p.leaf(F, [g * 0.02, 0.16], [g * 0.085, 0.3], 0.013, g * -0.012);
    }
    p.star(G, s ? 0.13 : 0.11, 0.05, 1, 0.17);
    if (!s) for (const k of [-0.13, 0.14, 0.22]) p.dot(G(0, k), 0.012 - Math.abs(k) * 0.02);
  }
  return p.done();
}
// Tall blades and hairs, set close: stretched letters read as leaves, not as writing.
const PRAYER = [
  "vB heron vA vF",
  "vE flame vD reed vA",
  "vA drop vB vE",
  "vD horns vE vF",
  "vC reed vA vB bud",
  "heron vD vE vA",
  "vA fork vB vC",
  "vE vD flame vB",
  "vB vA horns vF vE",
  "leaf vF vD vA",
  "vC vA heron vE",
  "reed vB vA vD vF",
  "vE bF vC vA",
];
/** The prayer: one unbroken hair of light, swelling where the voice does. */
function script(c: Cut) {
  const p = pen(c),
    s = c === "s",
    W = c === "l" ? PRAYER : PRAYER.slice(0, 10),
    u = c === "l" ? 0.112 : 0.122,
    r0 = 1.565;
  const seps = write(p, W, r0, 0, 360, u, s ? 0.3 : c === "m" ? 0.3 : 0.23, 0.055, 0.9, {
    least: s ? 0.95 : c === "m" ? 0.75 : 0.8,
    slant: 0.24,
  });
  seps.forEach((a, i) => {
    const F = p.at(r0 + u * 0.5, a);
    i % 2 ? p.dot(F(0, 0), 0.012) : p.star(F, 0.055, 0.025, 1, 0.2);
  });
  seps.forEach((a, i) => {
    for (const g of [-1, 1])
      p.arc(
        (v: number) => r0 + u * (0.5 + 0.12 * Math.sin(Math.PI * v)),
        a + g * (i % 2 ? 0.5 : 1),
        a + g * 2.7,
        0.95,
        0.9,
      );
  }); // a hair joins word to word
  if (!s) {
    p.circle(1.525, 0.8, (v: number) => 0.4 + 0.4 * Math.sin(v * 8 * Math.PI));
  }
  return p.done();
}
/** The shadow: a thin moon that has slid over the light, its corona, and the small dark sun opposite. */
function eclipse(c: Cut) {
  const p = pen(c),
    s = c === "s",
    R = 1.93,
    off = 0.13;
  // corona: hairs of light that leave the dark edge
  for (let i = 0; i < (s ? 0 : 61); i++) {
    const a = -75 + i * 2.5,
      k = Math.cos(((a / 80) * Math.PI) / 2),
      h = [0.15, 0.05, 0.1, 0.04, 0.12, 0.06][i % 6] * k;
    p.path(
      [pol(R + 0.01, a), pol(R + 0.03 + h, a + 2.4)],
      (u: number) => 1.1 * (1 - u) + 0.3,
      (u: number) => 0.75 * k * (1 - 0.8 * u),
    );
  }
  p.arc(
    R,
    -128,
    128,
    (u: number) => 2.6 * Math.sin(Math.PI * u) ** 1.4 + 0.5,
    (u: number) => Math.sin(Math.PI * u) ** 0.6,
  );
  const S = p.at(R - 0.02, 180),
    q = s ? 0.14 : 0.13;
  p.dot(S(0, 0), q + 0.03, 1, true);
  p.path(
    Array.from({ length: 61 }, (_, i) => S(q * Math.sin(i * 6 * D), q * Math.cos(i * 6 * D))),
    (u: number) => 1.6 + 5 * Math.cos(u * Math.PI) ** 6,
    1,
  );
  if (!s)
    for (let i = 0; i < 24; i++) {
      const a = i * 15 * D,
        l = q * [1.75, 1.3, 1.5, 1.25][i % 4];
      p.path(
        [
          S(q * 1.12 * Math.sin(a), q * 1.12 * Math.cos(a)),
          S(l * Math.sin(a + 0.1), l * Math.cos(a + 0.1)),
        ],
        (u: number) => 1 - 0.7 * u,
        0.9,
      );
    }
  for (const g of [-1, 1])
    p.arc(
      R - 0.02,
      180 + g * 9,
      180 + g * 44,
      (u: number) => 1.5 * (1 - u) + 0.3,
      (u: number) => 0.9 * (1 - u),
    );
  const cx = 0,
    cy = -off,
    body = light(SIZE[c], HALF, (r, _a, x, y) => {
      const d = Math.hypot(x - cx, y - cy) - (R - off * 0.55);
      if (r > R || d < 0) return 0;
      return 0.42 * ss(0, 0.14, d) ** 1.4 * ss(-1.4, 0.6, y);
    });
  return both(p.done(), body);
}
export function vesper(): Drawn {
  const T: Record<string, Plane> = {},
    tag = { l: "", m: "-mid", s: "-small" };
  for (const c of ["l", "m", "s"] as const)
    for (const [n, g] of [
      ["rose", rose],
      ["wings", wings],
      ["script", script],
      ["eclipse", eclipse],
    ] as const)
      T[n + tag[c]] = g(c);
  for (const n of ["rose", "wings"])
    T[`${n}-glow`] = bloom(n === "wings" ? T.wings : T[n], HALF, [0.45, 0.55, 0.75], [2, 6, 17]);
  T.halo = light(
    128,
    HALF,
    (r) =>
      0.6 * Math.exp(-(((r - 1.3) / 0.32) ** 2)) + 0.35 * Math.exp(-(((r - 1.95) / 0.28) ** 2)),
  );
  T.wedge = wedge(128, 48);
  T.veil = veil(64, 3, 0.55, 4.2);
  T.spark = spark(64, 0.98, 0.55, 0.3);
  delete T["script-small"]; // the small ring does without it
  return shipped(T);
}
