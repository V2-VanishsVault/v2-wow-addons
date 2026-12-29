// warlock-smoke: the pentagram, its circles and its writing drawn by curling fumes alone.
import { clamp, type Drawn, type P, type Plane, pol, ss } from "./light.ts";
import {
  along,
  Canvas,
  claws,
  clearInside,
  edge,
  ember,
  FEW,
  frame,
  heart,
  noise,
  normals,
  pentagram,
  ribbon,
  Smoke,
  SOME,
  shipped,
  silk,
  sum,
  veil,
  WORDS,
  wedge,
  wispPath,
  write,
} from "./warlock-kit.ts";

const HALF = 2.4,
  TIP = 1.9,
  CROSS = 1.24,
  N = 900;
type Cut = 0 | 1 | 2;
const SIDES = pentagram(TIP, CROSS, 1.4);
// Past a tip each line runs on and winds up: two horns of smoke at every point.
const tail = (q: P[], fromEnd: boolean, k: number) => {
  const a = fromEnd ? q[q.length - 1] : q[0],
    b = fromEnd ? q[q.length - 8] : q[7];
  let h = Math.atan2(a[1] - b[1], a[0] - b[0]),
    [x, y] = a;
  const side = fromEnd ? 1 : -1,
    out: P[] = [],
    M = 190,
    L = 0.92 + 0.12 * Math.sin(k * 2.4);
  for (let i = 1; i <= M; i++) {
    const u = i / M;
    h -= (side * (-1.2 + 13.5 * u ** 1.5) * L) / M;
    x += (Math.cos(h) * L) / M;
    y += (Math.sin(h) * L) / M;
    out.push([x, y]);
  }
  return out;
};
const LINES = SIDES.map((s) => {
  const a = tail(s.q, false, s.k).reverse(),
    b = tail(s.q, true, s.k + 5),
    q = [...a, ...s.q, ...b];
  return {
    q,
    n: normals(q),
    k: s.k,
    from: a.length,
    x: s.q[s.under],
    under: a.length + s.under,
  };
});
const circ = (r: number, n = 1500) =>
  Array.from({ length: n + 1 }, (_, i) => pol(r, (i / n) * 360));
const loop = (i: number, n = 1500) => Math.abs(i / n - 0.5) * 2;

const CURL = (seed: number, n: number) =>
  new Smoke(
    n,
    HALF,
    seed,
    1.3,
    (x, y) => {
      const r = Math.hypot(x, y) || 1;
      return [(-y / r) * 0.3 + (x / r) * 0.2, (x / r) * 0.3 + (y / r) * 0.2];
    },
    0.6,
  );
type Line = (typeof LINES)[number];
const breath = (l: Line, i: number) => along(i / N, 5.5, l.k * 13.7 + 2);
const tipOf = (l: Line, i: number) => Math.min(Math.abs(i - l.from), Math.abs(i - l.from - N)) / N;
const tailOf = (l: Line, i: number) => {
  const d = i < l.from ? l.from - i : i - l.from - N;
  return d > 0 ? 1 - ss(0.1, 0.72, d / l.from) : 1;
};
const diveOf = (l: Line, i: number, gap: number) =>
  Math.abs(i - l.under) < 160
    ? ss(gap, gap + 0.075, Math.hypot(l.q[i][0] - l.x[0], l.q[i][1] - l.x[1]))
    : 1;
/** The wide sheets of smoke that hang from the star: their own soft picture, so they can be drawn with many hairs. */
const LETGO: [number, number, number, number, number][] = [
  [0.03, 1, 1.0, 3.6, 0.2],
  [0.12, -1, 0.8, 4.4, 0.13],
  [0.24, 1, 1.1, 4.0, 0.24],
  [0.36, 1, 0.8, -4, 0.15],
  [0.62, 1, 1.05, 3.8, 0.22],
  [0.72, -1, 0.8, 4.4, 0.13],
  [0.84, 1, 1.0, 4.2, 0.2],
  [0.95, -1, 0.8, 4, 0.14],
];
function sheets(cut: Cut) {
  const m = CURL(7, 1024),
    w = CURL(7, 1024);
  for (const l of LINES) {
    silk(m, l.q, l.n, {
      hairs: [420, 300, 160][cut],
      wide: (i) =>
        [1.1, 0.95, 0.7][cut] *
        (0.04 + 0.22 * ss(0.3, 0.85, breath(l, i))) *
        (0.25 + 0.75 * ss(0, 0.09, tipOf(l, i))),
      freq: 3.6,
      z: l.k * 21.3,
      a: (i) => diveOf(l, i, 0.04) * tailOf(l, i) * [0.08, 0.11, 0.18][cut],
    });
    LETGO.forEach(([u0, side, L, curl, wd], j) => {
      // big soft wisps that let go of the star, run a while beside it and wind up
      if (cut === 2 && j % 2) return;
      const r = (z: number) => noise(l.k * 4.1 + j * 1.7, z, 68),
        i = l.from + Math.round(clamp(u0 + 0.04 * r(1), 0.02, 0.98) * N),
        a = l.q[i - 4],
        b = l.q[i + 4],
        on = u0 < 0.5,
        h = Math.atan2(b[1] - a[1], b[0] - a[0]) + (on ? 0 : Math.PI);
      ribbon(
        w,
        wispPath(
          l.q[i],
          h,
          on ? side : -side,
          L * (1 + 0.3 * r(2)),
          curl * (1 + 0.25 * r(3)),
          0.5 + 0.2 * r(4),
        ),
        wd * 1.7 * (1 + 0.4 * r(5)),
        [0.3, 0.33, 0.45][cut],
        l.k * 2 + j,
        260,
      );
    });
  }
  const fine = sum(
    [m.done([0.1, 0.1, 0.11][cut], 2), 0.8],
    [w.done([0.3, 0.32, 0.4][cut], 2), 0.95],
  );
  return edge(sum([fine.blur(1.2), 1.4], [fine.blur(6), 0.8]), 0.93).down([2, 4, 4][cut]);
}
/** The star itself: a rope of fumes drawn tight, with a bright frayed thread in it. */
function star(cut: Cut) {
  const m = CURL(7, [1024, 512, 256][cut]),
    c = new Canvas([512, 256, 128][cut], HALF, [4, 8, 16][cut]),
    gap = [0.05, 0.06, 0.09][cut];
  for (const l of LINES) {
    silk(m, l.q, l.n, {
      hairs: [150, 70, 20][cut],
      wide: (i) =>
        [1, 0.8, 0.5][cut] *
        (0.02 + 0.085 * ss(0.3, 0.8, breath(l, i))) *
        (0.3 + 0.7 * ss(0, 0.09, tipOf(l, i))),
      freq: 4.2,
      z: l.k * 21.3,
      a: (i) => diveOf(l, i, gap) * tailOf(l, i) * [0.17, 0.2, 0.4][cut],
    });
    // two threads that wind round each other like the fumes of two candles, each thick where the other is thin
    if (cut < 2)
      for (const z of [0, 1]) {
        const f = (i: number) =>
          ((i - l.from) / N) * 26 + 2.2 * noise((i / N) * 3, l.k * 3, 71) + z * Math.PI;
        c.line(
          l.q.map((p, i) => {
            const d =
              (0.014 + 0.034 * ss(0.3, 0.8, breath(l, i))) *
              Math.sin(f(i)) *
              ss(0, 0.06, tipOf(l, i)) *
              (tailOf(l, i) < 1 ? 0 : 1);
            return [p[0] + l.n[i][0] * d, p[1] + l.n[i][1] * d] as P;
          }),
          (i) =>
            tailOf(l, i) *
            [27, 34][cut] *
            (0.22 + 0.9 * (0.5 + 0.5 * Math.cos(f(i) * 0.5 + z)) ** 1.5),
          (i) => diveOf(l, i, gap) * (0.35 + 0.65 * tailOf(l, i)) * (z ? 0.8 : 1),
        );
      }
    else
      c.line(
        l.q,
        (i) => tailOf(l, i) * [30, 38, 68][cut] * (0.25 + 1.2 * along(i / N, 6, l.k * 5.1 + 40)),
        (i) =>
          diveOf(l, i, gap) *
          (0.55 + 0.45 * ss(0.3, 0.6, along(i / N, 8, l.k * 3.3 + 50))) *
          (0.35 + 0.65 * tailOf(l, i)),
      );
  }
  for (let i = 0; i < 5; i++) {
    const F = frame(TIP + 0.05, i * 72, 1.05);
    if (cut < 2) heart(c, F, i, cut ? 1.05 : 0.72);
    else
      c.poly(
        [
          [0, 0.06],
          [0.036, 0.18],
          [0, 0.32],
          [-0.036, 0.18],
        ].map((p) => F(p[0], p[1])),
      );
  }
  const thread = c.done(0.55),
    fume = m.done([0.12, 0.13, 0.13][cut], 2).blur(cut ? 0.5 : 0.8);
  return edge(
    sum([fume, 0.85], [thread, [0.85, 0.9, 0.95][cut]], [thread.blur([1.6, 1.2, 0.7][cut]), 0.35]),
    0.95,
  );
}
function circle(cut: Cut) {
  const m = new Smoke(
      [1024, 512, 256][cut],
      HALF,
      33,
      1.6,
      (x, y) => {
        const r = Math.hypot(x, y) || 1;
        return [(y / r) * 0.24 + (x / r) * 0.06, (-x / r) * 0.24 + (y / r) * 0.06];
      },
      0.55,
    ),
    c = new Canvas([512, 256, 128][cut], HALF, [4, 8, 16][cut]);
  for (const [r, z, w] of [
    [1.83, 3, 1],
    [1.97, 60, 0.7],
  ] as const) {
    const q = circ(r);
    silk(m, q, normals(q), {
      hairs: [110, 50, 12][cut],
      wide: (i) =>
        [1, 0.7, 0.3][cut] *
        (0.02 + 0.1 * ss(0.35, 0.8, along(loop(i), 9, z))) *
        ss(0, 0.04, 1 - loop(i)),
      freq: 7,
      z,
      a: (i) => w * (0.35 + 0.65 * along(loop(i), 7, z + 4)) * [0.17, 0.2, 0.37][cut],
    });
    c.line(
      q,
      (i) => [10, 14, 34][cut] * (0.4 + 0.9 * along(loop(i), 9, z + 7)),
      (i) => 0.35 + 0.6 * along(loop(i), 8, z + 9),
    );
  }
  if (cut === 2) claws(c, 1.585, 12, 115, 1.25);
  else {
    const t = write(
      [WORDS, SOME, FEW][cut],
      1.565,
      360,
      4,
      [0.16, 0.19, 0.26][cut],
      [0.03, 0.05, 0.1][cut],
      [1.0, 1.5, 0.9][cut],
      cut === 0,
    );
    for (const s of t.strokes) {
      const q = s.q.map((p) => {
        const k = [0.02, 0.012, 0][cut];
        return [
          p[0] + k * noise(p[0] * 7, p[1] * 7, 90),
          p[1] + k * noise(p[0] * 7, p[1] * 7, 91),
        ] as P;
      });
      c.line(
        q,
        (i) => s.w[i],
        (i) => 0.6 + 0.4 * ss(-0.3, 0.3, noise(q[i][0] * 4, q[i][1] * 4, 95)),
      );
      if (!cut) m.pour(q, (i) => 0.5 * clamp(s.w[i] / 30), { life: 0.42, fade: 1.3 });
    }
  }
  const thread = c.done(0.6);
  return edge(
    sum(
      [m.done([0.1, 0.13, 0.13][cut], 2).blur(cut ? 0.5 : 1.1), 0.8],
      [thread, 0.88],
      [thread.blur([2, 1.4, 0.7][cut]), 0.35],
    ),
    0.95,
  );
}
/** The bank of smoke everything rises from. */
function haze() {
  const m = new Smoke(
    512,
    HALF,
    65,
    1.0,
    (x, y) => {
      const r = Math.hypot(x, y) || 1;
      return [(-y / r) * 0.4 + (x / r) * 0.2, (x / r) * 0.4 + (y / r) * 0.2];
    },
    1,
  );
  for (const r of [1.05, 1.2, 1.4, 1.65, 1.9])
    for (let h = 0; h < 5; h++)
      m.pour(circ(r + h * 0.02), (i) => ss(0.35, 0.8, along(loop(i), 5, r * 7 + h * 0.2)), {
        life: 1.1,
        fade: 1.2,
      });
  return clearInside(edge(m.done(0.05, 1).blur(1.6), 0.82), HALF, 0.93, 1);
}
/** Every layer: name, drawing, the largest size it is shown at, how far a smaller copy may be off, steps of light. */
export function warlockSmoke(): Drawn {
  const st = ([0, 1, 2] as Cut[]).map(star),
    ri = ([0, 1, 2] as Cut[]).map(circle),
    fu = ([0, 1, 2] as Cut[]).map(sheets),
    hz = haze(),
    inside = (p: Plane) => clearInside(p, HALF, 0.93, 1);
  const glow = inside(
      edge(sum([st[0].blur(4), 0.5], [st[0].blur(12), 0.9], [ri[0].blur(10), 0.5]), 0.9),
    ),
    gs = inside(edge(sum([st[2].blur(1.6), 0.7], [st[2].blur(4), 0.6], [ri[2].blur(3), 0.3]), 0.9));
  const jobs: [string, Plane, number, number, number][] = [
    ["star", inside(st[0]), 420, 9, 24],
    ["star-mid", inside(st[1]), 290, 9, 18],
    ["star-small", inside(st[2]), 165, 9, 18],
    ["fumes", inside(fu[0]), 420, 5, 34],
    ["fumes-mid", inside(fu[1]), 290, 9, 36],
    ["fumes-small", inside(fu[2]), 165, 9, 32],
    ["ring", ri[0], 420, 8, 15],
    ["ring-mid", ri[1], 290, 9, 16],
    ["ring-small", ri[2], 165, 9, 16],
    ["haze", hz.down(2), 420, 14, 48],
    ["glow", glow, 420, 14, 48],
    ["glow-small", gs, 165, 8, 64],
    ["wedge", wedge(128), 420, 8, 80],
    ["veil", veil(64, 7, 0.36, 13), 480, 7, 40],
    ["ember", ember(64), 40, 5, 90],
  ];
  return new Map(
    jobs.map(([n, p, px, tol, steps]) => [n, shipped(p, px, tol, steps, /fumes|haze/.test(n))]),
  );
}
