// Rogue: an iris of thin crescent blades, three pairs of crossed daggers whose grips run on as long threads,
// venom that curls and drips, cipher marks between them, and shadow smoke over it all.
import { clamp, curve, D, type Drawn, type P, pol, rnd, ss } from "./light.ts";
import {
  add,
  bloom,
  CUTS,
  type Cut,
  Cv,
  fbm,
  flare,
  px,
  shade,
  shipped,
  soft,
  wedge,
} from "./martial-kit.ts";

/** Thin blades that chase each other, each lying over the next, like an eye closing. */
const NB = 7;
function iris(c: Cut) {
  const L = c.lvl,
    S = L === 2,
    one = (i: number) => {
      const f = new Cv(c),
        m = new Cv(c),
        a0 = (i * 360) / NB,
        span = 104,
        n = 90;
      // tail near the portrait, point far out: the back is a spiral, the edge a fuller one
      const R = (u: number) => 1.08 + 0.42 * u ** 1.7,
        th = (u: number) => 0.155 * Math.sin(Math.PI * u ** 0.82) ** 1.25;
      const back = Array.from({ length: n + 1 }, (_, j) =>
          pol(R(j / n) + th(j / n) * 0.5, a0 + (span * j) / n),
        ),
        edge = Array.from({ length: n + 1 }, (_, j) =>
          pol(R(j / n) - th(j / n) * 0.5, a0 + (span * j) / n),
        );
      f.fill([...back, ...edge.slice().reverse()], (x, y) => {
        const r = Math.hypot(x, y);
        let b = Math.atan2(x, y) / D - a0;
        b = ((b % 360) + 360) % 360;
        const u = clamp(b / span),
          v = clamp((r - R(u)) / (th(u) + 1e-4) + 0.5);
        return (S ? 0.3 : 0.42) * v ** 2.4 * (0.4 + 0.6 * u) + 0.03;
      });
      f.line(
        back,
        (u) => 0.0035 + 0.021 * Math.sin(Math.PI * u ** 0.75) ** 1.3,
        (u) => 0.65 + 0.35 * u,
      );
      f.line(
        edge,
        (u) => 0.003 + 0.007 * Math.sin(Math.PI * u),
        (u) => 0.55 + 0.4 * u,
      );
      if (!L)
        f.line(
          Array.from({ length: 51 }, (_, j) => {
            const u = 0.3 + (0.5 * j) / 50;
            return pol(R(u) + th(u) * 0.12, a0 + span * u);
          }),
          (u) => 0.002 + 0.007 * Math.sin(Math.PI * u),
          0.8,
        );
      const tip = pol(R(1), a0 + span),
        dirn = add(tip, back[n - 4], -1),
        l = Math.hypot(...dirn);
      f.line([add(tip, dirn, -0.05 / l), add(tip, dirn, 0.09 / l)], (u) => 0.017 * (1 - u) + 0.002);
      m.fill(
        [
          ...back.map((p) => add(p, p, (S ? 0.05 : 0.018) / Math.hypot(...p))),
          ...edge
            .slice()
            .reverse()
            .map((p) => add(p, p, -(S ? 0.05 : 0.018) / Math.hypot(...p))),
        ],
        1,
      );
      return { f, m };
    };
  const o = new Cv(c),
    all = Array.from({ length: NB }, (_, i) => one(i)); // each hides the two before it, all the way round
  all.forEach(({ f }, i) => {
    const h1 = all[(i + 1) % NB].m.p.d,
      h2 = all[(i + 2) % NB].m.p.d,
      a = f.p.d,
      d = o.p.d;
    for (let j = 0; j < d.length; j++)
      if (a[j]) {
        const v = a[j] * (1 - h1[j]) * (1 - h2[j]);
        if (v > d[j]) d[j] = v;
      }
  });
  return o.out();
}
/** For the small ring: three single daggers, one behind the other, each with its trail of light. The point of each is where
 * the point of a pair would be, so the same places serve. fat > 0 gives the outline alone, that much wider. */
const PT: [number, number] = [2.082, 8.343],
  CLAW = 60;
function claws(c: Cut, fat = 0) {
  const f = new Cv(c),
    b = 1 / c.b;
  for (let i = 0; i < 3; i++) {
    const a = i * 120,
      tip = pol(PT[0], a + PT[1]),
      h = a + CLAW,
      v = pol(1, h),
      n = pol(1, h - 90),
      bow = (x: number) => -0.1 * (x / 0.95) ** 2,
      q = (x: number, y: number): P => add(add(tip, v, -x), n, y + bow(x)); // x back from the point
    const B = 0.68,
      hw = (x: number) =>
        0.108 * Math.min(1, (x / 0.3) ** 0.75) * (0.86 + 0.14 * Math.cos((x / B) * 5)),
      xs = Array.from({ length: 41 }, (_, j) => (j / 40) * B);
    if (fat) {
      f.fill(
        [
          q(-fat, 0),
          ...xs.map((x) => q(x, hw(x) + fat)),
          q(B, 0.2 + fat),
          q(B + 0.1, 0.2 + fat),
          q(B + 0.1, 0.05 + fat),
          q(1.08, 0.05 + fat),
          q(1.08, -0.05 - fat),
          q(B + 0.1, -0.05 - fat),
          q(B + 0.1, -0.2 - fat),
          q(B, -0.2 - fat),
          ...xs
            .slice()
            .reverse()
            .map((x) => q(x, -hw(x) - fat)),
        ],
        1,
      );
      continue;
    }
    f.fill(
      [
        ...xs.map((x) => q(x, hw(x))),
        ...xs
          .slice()
          .reverse()
          .map((x) => q(x, 0)),
      ],
      0.95,
    );
    f.fill(
      [
        ...xs.map((x) => q(x, 0)),
        ...xs
          .slice()
          .reverse()
          .map((x) => q(x, -hw(x))),
      ],
      0.42,
    );
    f.line(
      xs.map((x) => q(x, -hw(x))),
      0.022 * b,
      0.95,
    );
    f.line([q(0.08, 0), q(-0.06, 0)], (u) => 0.03 * b * (1 - u) + 0.003);
    f.line(
      curve(
        [
          q(B - 0.07, 0.215),
          q(B + 0.02, 0.17),
          q(B + 0.035, 0.07),
          q(B + 0.03, 0),
          q(B + 0.035, -0.07),
          q(B + 0.02, -0.17),
          q(B - 0.07, -0.215),
        ],
        8,
      ),
      (u) => (0.014 + 0.062 * Math.sin(Math.PI * u) ** 0.7) * b,
      1,
    );
    f.line([q(B + 0.09, 0), q(B + 0.29, 0)], 0.05 * b, 0.9);
    f.dot(q(B + 0.345, 0), 0.045, 1);
    const e = q(B + 0.4, 0),
      r0 = Math.hypot(...e),
      a0 = Math.atan2(e[0], e[1]) / D;
    f.line(
      Array.from({ length: 41 }, (_, j) =>
        pol(r0 - 0.12 * ss(0, 1, j / 40), a0 - 2 - (62 * j) / 40),
      ),
      (u) => (0.032 * (1 - u) ** 0.8 + 0.006) * b,
      (u) => 0.8 * (1 - u) ** 0.6,
    );
  }
  return f.out();
}
/** The ground the daggers cover, for the veil. */
function under() {
  const f = new Cv({ size: 256, lvl: 0, b: 1 });
  for (let i = 0; i < 3; i++)
    for (const s of [1, -1]) {
      const at = i * 120,
        o = pol(CROSS, at),
        v = pol(1, at + s * LEAN),
        n = pol(1, at + s * LEAN + 90 * s),
        q = (x: number, y: number): P => add(add(o, v, x * 1.13), n, y * 1.13);
      f.fill(
        [
          q(-0.56, 0.07),
          q(-0.36, 0.09),
          q(-0.3, 0.19),
          q(-0.16, 0.2),
          q(-0.14, 0.1),
          q(0.1, 0.105),
          q(0.3, 0.1),
          q(0.5, 0.08),
          q(0.5, 0.02),
          q(0.3, -0.06),
          q(0.1, -0.09),
          q(-0.26, -0.1),
          q(-0.3, -0.16),
          q(-0.42, -0.16),
          q(-0.4, -0.07),
          q(-0.56, -0.07),
        ],
        0.9,
      );
    }
  const k = claws({ size: 256, lvl: 2, b: 1 }, 0.045).map((v) => v * 0.75),
    p = f.out(); // the small ring's daggers, less, for the large ring has none there
  return p.map((v, x, y) => Math.max(v, k.d[y * p.n + x]));
}
/** Three pairs of long knives. Each knife's grip runs on as a thread to the next pair, so the whole is six long strokes. */
const CROSS = 1.7,
  LEAN = 34;
function daggers(c: Cut) {
  const L = c.lvl,
    S = L === 2;
  const knife = (at: number, s: 1 | -1) => {
    const f = new Cv(c),
      m = new Cv(c),
      o = pol(L ? CROSS - 0.05 : CROSS, at),
      h = at + s * (L ? 30 : LEAN),
      v = pol(1, h),
      n = pol(1, h + 90 * s); // v along the blade, n toward the outside of the pair
    const Z = L ? 1.27 : 1.13,
      q = (x: number, y: number): P => add(add(o, v, x * Z), n, y * Z);
    const G = -0.3,
      TIP = 0.41,
      w = L ? 0.038 : 0.047,
      N = 60,
      bow = (u: number) => 0.045 * u * u; // the points curve a little apart
    const hw = (u: number) =>
        w * (0.72 + 0.5 * Math.sin(Math.PI * (0.12 + u * 0.8))) * (1 - u ** 3.2),
      xs = Array.from({ length: N + 1 }, (_, i) => i / N),
      X = (u: number) => G + (TIP - G) * u;
    const out = xs.map((u) => q(X(u), hw(u) + bow(u))),
      inn = xs.map((u) => q(X(u), -hw(u) * 0.85 + bow(u)));
    f.fill([...out, ...inn.slice().reverse()], 0.12);
    f.fill(
      [
        ...out,
        ...xs
          .slice()
          .reverse()
          .map((u) => q(X(u), bow(u))),
      ],
      0.32,
    );
    f.line(out, (u) => (L ? 0.009 : 0.012) + (L ? 0.006 : 0.012) * Math.sin(Math.PI * u), 1);
    f.line(inn, L ? 0.008 : 0.0095, 0.9);
    if (!L)
      f.line(
        xs.slice(0, 50).map((u) => q(X(u), bow(u))),
        (u) => 0.009 * (1 - u) + 0.003,
        0.9,
      );
    f.line([q(TIP - 0.05, bow(0.93)), q(TIP + 0.06, bow(1.08))], (u) => 0.016 * (1 - u) + 0.002);
    // guard: one horn up, one down, like a drawn S
    f.line(
      curve(
        [
          q(G + 0.1, 0.165),
          q(G + 0.015, 0.14),
          q(G - 0.005, 0.05),
          q(G, 0),
          q(G - 0.005, -0.045),
          q(G - 0.03, -0.11),
          q(G - 0.105, -0.125),
        ],
        10,
      ),
      (u) => 0.004 + (S ? 0.015 : L ? 0.022 : 0.034) * Math.sin(Math.PI * u) ** 1.3,
    );
    // grip, then a ring, then the thread
    const E = G - 0.2;
    for (const k of [1, -1])
      f.line(
        Array.from({ length: 16 }, (_, i) =>
          q(G - 0.01 - (0.19 * i) / 15, k * (0.014 + 0.013 * Math.sin((i / 15) * Math.PI))),
        ),
        S ? 0.014 : 0.0105,
        1,
      );
    if (!L)
      for (let i = 0; i < 5; i++)
        f.line([q(G - 0.035 - i * 0.033, 0.024), q(G - 0.055 - i * 0.033, -0.024)], 0.008, 0.9);
    const e = q(E - 0.03, 0);
    if (S) f.dot(e, 0.05);
    else
      f.line(
        Array.from({ length: 33 }, (_, i) => add(e, pol(0.036, i * 11.25))),
        0.0105,
        1,
      );
    // the thread: leaves the ring, swings round on the far side, and ends as a hair with a hook
    const r0 = Math.hypot(...e),
      a0 = Math.atan2(e[0], e[1]) / D,
      sgn = -s,
      T: P[] = [];
    for (let i = 0; i <= 70; i++) {
      const u = i / 70;
      T.push(
        pol(
          r0 - 0.034 + (1.46 - r0) * ss(0, 0.75, u) + 0.05 * ss(0.5, 1, u),
          a0 + sgn * (1 + 88 * u),
        ),
      );
    }
    f.line(
      T,
      (u) => 0.003 + 0.014 * Math.sin(Math.PI * Math.min(1, u * 0.9 + 0.1)) ** 1.6,
      (u) => 0.95 - 0.35 * u,
    );
    if (!L)
      f.line(
        T.slice(8, 54).map((p, i) =>
          add(p, p, (0.03 * Math.sin((i / 45) * Math.PI)) / Math.hypot(...p)),
        ),
        (u) => 0.002 + 0.005 * Math.sin(Math.PI * u),
        0.8,
      );
    const g = L ? 0.034 : 0.028;
    m.fill(
      [
        ...out.map((p) => add(p, n, g)),
        q(TIP + 0.05, bow(1.06)),
        ...inn
          .slice()
          .reverse()
          .map((p) => add(p, n, -g)),
      ],
      1,
    );
    return { f, m };
  };
  if (S) return claws(c);
  const o = new Cv(c);
  for (let i = 0; i < 3; i++) {
    const A = knife(i * 120, 1),
      B = knife(i * 120, -1),
      [U, V] = i % 2 ? [A, B] : [B, A],
      a = U.f.p.d,
      h = V.m.p.d;
    for (let j = 0; j < a.length; j++) a[j] *= 1 - h[j];
    o.over(U.f).over(V.f);
  }
  if (!L)
    for (let i = 0; i < 3; i++) {
      const [x, y] = pol(CROSS + 0.33, i * 120);
      o.star([x, y], 0.085, 0.03, i * 120, 1);
    }
  return o.out();
}
/** Venom: strands that wind round the outside, curl at the end, and fling drops behind them on long bent threads. */
// strand, how far along it, length of the thread, how far out it swings, let go or not
const FLING: [number, number, number, number, boolean][] = [
  [0, 0.3, 0.5, 0.15, true],
  [0, 0.78, 0.17, 0.09, false],
  [1, 0.5, 0.33, 0.14, false],
  [2, 0.16, 0.14, 0.08, false],
  [2, 0.6, 0.56, 0.16, true],
  [3, 0.3, 0.24, 0.12, false],
  [3, 0.72, 0.4, 0.13, false],
];
function venom(c: Cut) {
  const L = c.lvl,
    S = L === 2,
    f = new Cv(c);
  const way = (i: number, u: number, off: number) =>
    pol(
      1.86 +
        0.06 * Math.sin(u * 9.5 + i * 1.3 + off) * (0.4 + 0.6 * u) +
        0.02 * Math.sin(u * 23 + i),
      i * 90 + 98 - 90 * u,
    ); // the ring turns to the left, so do they
  for (let i = 0; i < 4; i++) {
    const main = Array.from({ length: 121 }, (_, j) => way(i, j / 120, 0));
    f.line(
      main,
      (u) =>
        ((S ? 0.008 : 0.004) + 0.024 * (0.5 + 0.5 * Math.sin(u * 15 + i * 2)) ** 2.5) *
          Math.min(1, u * 5) +
        0.005 * Math.min(1, u * 3),
      1,
    );
    if (!S)
      f.line(
        Array.from({ length: 101 }, (_, j) => way(i, j / 100, 2.4)),
        (u) => 0.002 + 0.0075 * Math.sin(Math.PI * u),
        0.75,
      );
    // the curl
    if (!S) {
      const flip = i % 2 ? -1 : 1,
        end = main[120],
        b0 = i * 90 + 8;
      f.line(
        Array.from({ length: 50 }, (_, j) => {
          const u = j / 49,
            r = 0.085 * (1 - u) ** 0.8 + 0.012;
          return add(
            add(end, pol(0.09, b0 + (flip > 0 ? 0 : 180))),
            pol(r, b0 + (flip > 0 ? 180 : 0) + flip * 500 * u),
          );
        }),
        (u) => 0.003 + 0.013 * (1 - u) ** 0.6 + 0.008 * u * u,
      );
    }
  }
  for (const [i, u, len, out, loose] of FLING) {
    if (S && len < 0.3) continue;
    const p = way(i, u, 0),
      r = Math.hypot(...p),
      d = Math.atan2(p[0], p[1]) / D,
      deg = len / 1.95 / D,
      z = 0.021 + 0.036 * len;
    // back along the ring, then outward, thin in the middle, gathering in a drop
    const at = (t: number) => pol(Math.min(S ? 2.0 : 2.07, r + out * t ** 1.7), d + deg * t),
      n = 40,
      q = Array.from({ length: n + 1 }, (_, j) => at(j / n)),
      end = q[n];
    f.line(
      q,
      (t) => 0.016 * (1 - t) ** 3 + 0.0055 + ((z * 2) / c.b ** 0.75) * ss(0.45, 1, t) ** 2,
      1,
    );
    f.dot(end, z * c.b ** 0.25, 1);
    if (!L) {
      const h = add(end, pol(z * 0.42, d + deg - 60));
      f.dot(h, z * 0.22, 0.6, true);
    }
    if (loose) {
      const q2 = Array.from({ length: 13 }, (_, j) => at(1.0 + (0.13 + (0.12 * j) / 12) / len));
      f.line(q2, (t) => 0.003 + ((z * 1.15) / c.b ** 0.75) * t ** 1.6, 1);
      f.dot(q2[12], z * 0.575 * c.b ** 0.25, 1);
      if (!S) f.dot(at(1 + 0.34 / len), z * 0.25, 0.8);
    }
  }
  return f.out();
}
/** The cipher: slits, hooks, beads and barbs, read by nobody. Five words of it, each hung between two hair-thin arcs, with room between them. */
function cipher(c: Cut) {
  const f = new Cv(c),
    g = rnd(77),
    R = 1.655;
  type M = (q: (x: number, y: number) => P) => void;
  const st = (q: (x: number, y: number) => P, p: P[], w: number, a = 1) =>
    f.line(
      curve(p, 10).map(([x, y]) => q(x, y)),
      (u) => 0.006 + w * 1.4 * Math.sin(Math.PI * u) ** 1.2,
      a,
    );
  const signs: M[] = [
    (q) => {
      st(
        q,
        [
          [-0.8, 0],
          [0, 0.42],
          [0.8, 0],
        ],
        0.012,
      );
      st(
        q,
        [
          [-0.8, 0],
          [0, -0.42],
          [0.8, 0],
        ],
        0.007,
      );
      st(
        q,
        [
          [0, 0.34],
          [0.04, 0],
          [0, -0.34],
        ],
        0.017,
      );
    }, // a slit eye
    (q) => {
      st(
        q,
        [
          [0.1, 1.05],
          [-0.12, 0.2],
          [0.05, -0.7],
          [0.5, -0.8],
          [0.55, -0.35],
        ],
        0.018,
      );
      f.dot(q(0.5, 0.45), 0.012 * c.b ** 0.6);
    }, // a hook and a bead
    (q) => {
      st(
        q,
        [
          [-0.7, 0.75],
          [-0.15, 0.25],
          [0.05, -0.85],
        ],
        0.02,
      );
      st(
        q,
        [
          [0, 0.85],
          [0.45, 0.2],
          [0.6, -0.55],
        ],
        0.011,
      );
    }, // two cuts side by side
    (q) => {
      for (const y of [-0.55, 0, 0.55])
        f.dot(q(0.12 * Math.cos(y * 3), y), (y ? 0.01 : 0.014) * c.b ** 0.6);
    }, // three beads
    (q) => {
      st(
        q,
        [
          [-0.55, -0.7],
          [-0.45, 0.35],
          [0.1, 0.75],
          [0.6, 0.3],
          [0.35, -0.25],
        ],
        0.017,
      );
      st(
        q,
        [
          [-0.05, 0.1],
          [0.05, -0.4],
          [-0.05, -0.95],
        ],
        0.011,
      );
    }, // a cowl
    (q) => {
      st(
        q,
        [
          [0, 1.15],
          [0.06, 0.2],
          [0, -1.15],
        ],
        0.02,
      );
      st(
        q,
        [
          [-0.4, 0.05],
          [0, -0.22],
          [0.42, 0.12],
        ],
        0.009,
      );
    }, // a needle
    (q) => {
      st(
        q,
        [
          [0.5, 0.8],
          [-0.35, 0.45],
          [-0.35, -0.35],
          [0.5, -0.75],
        ],
        0.02,
      );
      f.dot(q(0.3, 0.02), 0.012 * c.b ** 0.6);
    }, // a dark moon
  ];
  const g2 = [5, 4, 6, 4, 5];
  let last = -1,
    a = 0;
  const pitch = 7.1,
    gap = (360 - pitch * 19) / 5;
  for (const n of g2) {
    const span = pitch * (n - 1);
    for (let j = 0; j < n; j++) {
      let k = Math.floor(g() * signs.length);
      if (k === last || (k === 3 && (j === 0 || j === n - 1))) k = (k + 2) % signs.length;
      last = k;
      const d = a + pitch * j,
        z = 0.112 * (0.92 + 0.16 * g()),
        o = pol(R, d),
        T = pol(1, d + 90),
        N = pol(1, d);
      signs[k]((x, y) => add(add(o, T, x * z), N, y * z));
    }
    for (const [s, w] of [
      [1, 0.011],
      [-1, 0.007],
    ])
      f.arc(
        (u) => R + s * (0.135 + 0.02 * Math.sin(Math.PI * u)),
        a - 6,
        a + span + 6,
        (u) => 0.002 + w * Math.sin(Math.PI * u) ** 1.5,
        0.85,
      );
    f.star(pol(R, a + span + gap / 2), 0.065, 0.032, a + span + gap / 2, 0.95);
    a += span + gap;
  }
  return f.out();
}
export function rogue(): Drawn {
  const tail = ["", "-mid", "-small"],
    tex: Parameters<typeof shipped>[0] = {},
    N3 = ["iris", "daggers", "venom"] as const;
  const L = CUTS.map((c) => ({
    iris: iris(c),
    daggers: daggers(c),
    venom: venom(c),
    cipher: cipher(c),
  }));
  // smoke: wisps that wind round the ring, thick near it and torn at the outside
  tex.smoke = {
    p: px(128, (_x, _y, r, a) => {
      const t = a * D,
        w = fbm(Math.cos(t) * 2.2 + 5, Math.sin(t) * 2.2 + r * 1.2, 3),
        s = fbm(
          Math.cos(t + r * 1.3) * r * 2.4 + 9 + w * 1.6,
          Math.sin(t + r * 1.3) * r * 2.4 + 3 + w * 1.6,
          5,
        ),
        ridge = 1 - Math.abs(2 * s - 1);
      return (
        (0.9 * ss(0.62, 1, ridge) ** 1.4 + 0.12) *
        Math.exp(-(((r - 1.45) / 0.42) ** 2)) *
        (1 - ss(1.85, 2.16, r)) *
        ss(0.85, 1.05, r)
      );
    }),
  };
  tex.smoke.steps = 36;
  for (const n of N3) tex[`${n}-glow`] = { p: bloom(L[0][n], n === "iris" ? 0.9 : 1, 0.7) };
  tex["daggers-glow-small"] = {
    p: bloom(claws({ size: 256, lvl: 2, b: 2 }), 1, 0.9),
    steps: 32,
  };
  L.forEach((l, i) => {
    for (const n of [...N3, "cipher"] as const)
      tex[n + tail[i]] = {
        p: i ? soft(l[n], 0.4, 1.35) : soft(l[n], 0.55, 1.5),
        steps: 20,
      };
  });
  delete tex["cipher-small"]; // the small ring does without it
  tex.wedge = { p: wedge(40, 28, 0.4) };
  tex.veil = { p: shade(11.2, 1.5, 0.56, under()), steps: 26 };
  tex.spark = {
    p: flare(64, { v: 0.98, h: 0.4, tilt: -18, x: 0.25, motes: 4 }),
  };
  return shipped(tex);
}
