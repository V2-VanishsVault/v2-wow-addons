// warlock-hex: a woven pentagram of hard, thorny lines in a double circle, with smoke pouring from every line.
import { clamp, curve, type Drawn, type P, Plane, pol, ss } from "./light.ts";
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
  pentagram,
  ribbon,
  Smoke,
  SOME,
  shift,
  shipped,
  silk,
  smooth,
  sum,
  veil,
  WORDS,
  wedge,
  wispPath,
  write,
} from "./warlock-kit.ts";

const HALF = 2.4,
  TIP = 1.99,
  CROSS = 1.22;
type Cut = 0 | 1 | 2;
const N = 900,
  CUTS = [
    [512, 4],
    [256, 8],
    [128, 16],
  ];
const SIDES = pentagram(TIP, CROSS, 1.45);
const circ = (r: number, n = 1400, wob = (_: number) => 0) =>
  Array.from({ length: n + 1 }, (_, i) => pol(r + wob(i / n), (i / n) * 360));

function sign(c: Canvas, i: number, cut: Cut) {
  // two hooked thorns grow from the tip, close around a sign and flick their points away
  const F = frame(TIP, i * 72, [0.72, 0.69, 0.62][cut]),
    v = [1, 0.95, 1.04, 0.97, 1.02][i],
    g = i % 2 ? -1 : 1;
  const thorn = (q: P[], m: number) =>
    c.line(
      smooth(curve(q, 16), 3).map(([x, y]) => F(g * x * v, y)),
      (_, u) => 5 + m * [1, 1.2, 1.7][cut] * Math.min(1, u / 0.3) ** 0.9 * (1 - u) ** 0.85,
    );
  // Each side runs on past the tip as a long horn of thorn; the pair stands open round the sign and hooks inward.
  thorn(
    [
      [-0.06, -0.16],
      [0.06, 0.0],
      [0.17, 0.11],
      [0.215, 0.2],
      [0.16, 0.3],
      [0.09, 0.39],
      [0.06, 0.5],
    ],
    62,
  );
  thorn(
    [
      [0.1, 0.03],
      [0.2, 0.12],
      [0.3, 0.16],
      [0.37, 0.27],
    ],
    34,
  );
  thorn(
    [
      [0.06, -0.16],
      [-0.06, 0.0],
      [-0.16, 0.1],
      [-0.2, 0.19],
      [-0.16, 0.28],
      [-0.11, 0.36],
    ],
    54,
  );
  if (cut < 2)
    thorn(
      [
        [-0.1, 0.03],
        [-0.19, 0.1],
        [-0.27, 0.13],
        [-0.33, 0.2],
      ],
      28,
    );
  if (cut === 2)
    c.poly(
      [
        [0, 0.1],
        [0.042, 0.22],
        [0, 0.34],
        [-0.042, 0.22],
      ].map((p) => F(p[0], p[1])),
    );
  else heart(c, (x, y) => F(x * 1.05, y * 0.95 + 0.02), i, cut ? 1.15 : 0.9);
}
type Side = (typeof SIDES)[number];
const near = (s: Side, i: number) =>
  Math.hypot(s.q[i][0] - s.q[s.under][0], s.q[i][1] - s.q[s.under][1]);
/** Where wisps leave a side: u along it, which way, length, curl, width. They come from the parts the portrait does not hide. */
const WISPS: [number, number, number, number, number][] = [
  [0.045, 1, 0.62, 3.4, 0.15],
  [0.13, -1, 0.6, 4.2, 0.14],
  [0.2, 1, 0.72, 3.8, 0.18],
  [0.3, -1, 0.55, 3.6, 0.12],
  [0.76, 1, 0.75, 3.6, 0.19],
  [0.93, 1, 0.62, 4, 0.15],
];
function wisps(cut: Cut) {
  const [n, fine] = CUTS[cut],
    c = new Canvas(n, HALF, fine),
    m = new Smoke([1024, 512, 256][cut], HALF, 7, 1.3, () => [0, 0], 0);
  for (const s of SIDES)
    WISPS.forEach(([u0, side, L, curl, w], j) => {
      if (cut === 2 && j !== 2 && j !== 4) return;
      if (cut === 1 && j === 3) return;
      const r = (z: number) => noise(s.k * 3.7 + j * 1.9, z, 66),
        i = Math.round(clamp(u0 + 0.05 * r(1), 0.02, 0.98) * N),
        a = s.q[Math.max(0, i - 4)],
        b = s.q[Math.min(N, i + 4)],
        back = u0 > 0.5 ? 0 : Math.PI; // smoke runs from the tips toward the middle, and out again
      const q = wispPath(
        s.q[i],
        Math.atan2(b[1] - a[1], b[0] - a[0]) + (back ? 0 : Math.PI),
        back ? side : -side,
        L * (1 + 0.3 * r(2)),
        curl * (1 + 0.25 * r(3)),
        0.5 + 0.2 * r(4),
      );
      ribbon(
        m,
        q,
        w * 1.7 * (1 + 0.4 * r(5)),
        [1.1, 1.1, 1.1][cut],
        s.k * 2 + j,
        [170, 90, 36][cut],
      );
      c.line(
        q,
        (_, u) => [6 + 15 * (1 - u) ** 2, 10 + 20 * (1 - u), 18 + 36 * (1 - u)][cut],
        (_, u) => (1 - u) ** [2.4, 2.2, 1.6][cut] * 0.9,
      );
    });
  const p = sum([m.done([0.32, 0.36, 0.4][cut], 2).blur(cut ? 0.4 : 0.7), 1], [c.done(0.55), 0.85]);
  return clearInside(edge(p, 0.93), HALF, 0.93, 1);
}

/** The star: one steady bright core, thick and thin like a drawn breath, woven, inside a narrow sleeve of its own light. */
function star(cut: Cut) {
  const [n, fine] = CUTS[cut],
    c = new Canvas(n, HALF, fine),
    gap = [0.045, 0.055, 0.085][cut];
  for (const s of SIDES) {
    const cutAt = (i: number) => (near(s, i) > 0.3 ? 1 : ss(gap, gap + 0.035, near(s, i))),
      tip = (i: number) => ss(0, 0.06, Math.min(i, N - i) / N),
      ph = s.k * 17.3;
    c.line(
      shift(s.q, s.n, (i) => (cut === 2 ? 0 : 0.016 * noise((i / N) * 5, ph, 44) * tip(i))),
      (i) =>
        [34, 42, 72][cut] *
        (0.28 + 1.2 * ss(0.2, 0.85, along(i / N, 5, ph))) *
        (0.45 + 0.55 * tip(i)),
      (i) => cutAt(i),
    );
    if (!cut)
      for (let h = 0; h < 4; h++) {
        // threads that let go of the core and find it again
        const q = shift(
          s.q,
          s.n,
          (i) =>
            (h % 2 ? -1 : 1) *
            (h < 2 ? 0.07 : 0.12) *
            ss(-0.1, 0.6, noise((i / N) * 6.5 + h * 5, ph, 60 + h)) *
            tip(i),
        );
        c.line(
          q,
          (i) => 6 + 9 * along(i / N, 7, ph + 9 + h),
          (i) => cutAt(i) * tip(i) * 0.7 * ss(0.3, 0.6, along(i / N, 5, ph + 7 + h)),
        );
      }
  }
  for (let i = 0; i < 5; i++) sign(c, i, cut);
  const core = c.done(cut === 2 ? 0.45 : 0.5);
  if (cut === 2) return sum([core, 1], [core.blur(1), 0.3]);
  const m = new Smoke(cut ? 512 : 1024, HALF, 7, 1.3, () => [0, 0], 0); // the sleeve: soft where the wisps let go, tight elsewhere
  for (const s of SIDES)
    silk(m, s.q, s.n, {
      hairs: cut ? 60 : 130,
      wide: (i) =>
        (0.025 + 0.15 * ss(0.4, 0.85, along(i / N, 5, s.k * 7.7 + 3))) *
        (0.15 + 0.85 * ss(0, 0.08, Math.min(i, N - i) / N)),
      freq: 4,
      z: s.k * 21.3,
      a: (i) => (cut ? 0.2 : 0.2) * ss(0.05, 0.13, near(s, i)),
    });
  return clearInside(
    sum([core, 1], [m.done(cut ? 0.18 : 0.17, 2).blur(cut ? 0.5 : 1), 0.9]),
    HALF,
    0.93,
    1,
  );
}

/** The double circle, a braid of thin smoke between, and the thorn script. */
function circle(cut: Cut) {
  const [n, fine] = CUTS[cut],
    c = new Canvas(n, HALF, fine),
    k = [1, 1.35, 2.1][cut];
  c.line(
    circ(1.875),
    (_, u) => k * (13 + 15 * along(Math.abs(u - 0.5) * 2, 7, 3)),
    (_, u) => 0.75 + 0.25 * along(Math.abs(u - 0.5) * 2, 11, 4),
  );
  c.line(
    circ(1.99),
    (_, u) => k * (8 + 9 * along(Math.abs(u - 0.5) * 2, 6, 8)),
    () => 0.9,
  );
  if (cut < 2) {
    for (let h = 0; h < (cut ? 1 : 2); h++)
      c.line(
        circ(
          1.9325,
          2000,
          (u) =>
            0.042 *
            Math.sin(u * 2 * Math.PI * 20 + h * Math.PI + 1.6 * Math.sin(u * 2 * Math.PI * 3)),
        ),
        (_, u) => k * (5 + 4 * Math.sin(u * 2 * Math.PI * 9 + h) ** 2),
        (_, u) => 0.35 + 0.5 * along(Math.abs(u - 0.5) * 2, 9, 12 + h),
      );
    c.line(
      circ(1.5),
      (_, u) => k * (6 + 5 * along(Math.abs(u - 0.5) * 2, 6, 15)),
      () => 0.7,
    );
  }
  if (cut === 2) {
    claws(c, 1.62, 9, 120, 1.3);
    return c.done(0.45);
  }
  const t = write(
    [WORDS, SOME, FEW][cut],
    [1.6, 1.61, 1.6][cut],
    360,
    8,
    [0.17, 0.19, 0.27][cut],
    [0.03, 0.05, 0.1][cut],
    [1.0, 1.5, 0.9][cut],
    cut === 0,
  );
  for (const s of t.strokes) c.line(s.q, (i) => s.w[i]);
  if (cut < 2)
    t.seps.forEach((a, i) => {
      const F = frame(1.6 + 0.45 * t.k, a, i % 2 ? 0.75 : 1);
      c.poly(
        (
          [
            [0, 0.1],
            [0.022, 0],
            [0, -0.1],
            [-0.022, 0],
          ] as P[]
        ).map((p) => F(p[0], p[1])),
      );
    });
  return c.done();
}

const swirl =
  (back: number, out: number) =>
  (x: number, y: number): P => {
    const r = Math.hypot(x, y) || 1,
      o = out * (r < 1.35 ? 1 : r > 1.95 ? 0.3 : 0.6);
    return [(-y / r) * back + (x / r) * o, (x / r) * back + (y / r) * o];
  }; // counter-clockwise: the smoke trails behind the clockwise star
function smoke() {
  const wisps = new Smoke(1024, HALF, 5, 1.25, swirl(0.3, 0.2), 0.8),
    haze = new Smoke(512, HALF, 65, 1.6, swirl(0.2, 0.16), 0.9);
  for (const s of SIDES) {
    for (let h = 0; h < 5; h++)
      wisps.pour(
        shift(s.q, s.n, (i) => (h - 2) * 0.012 + 0.02 * noise((i / N) * 9, h, 70 + h)),
        (i) => ss(0.3, 0.72, along(i / N, 7, s.k * 9.1 + h * 0.15)),
        { life: 0.9, fade: 1.6 },
      );
    for (let h = 0; h < 6; h++)
      haze.pour(
        shift(s.q, s.n, () => (h - 2.5) * 0.02),
        (i) => ss(0.2, 0.8, along(i / N, 5, s.k * 5.1 + h)),
        { life: 0.5, fade: 1.2 },
      );
  }
  for (let h = 0; h < 3; h++)
    wisps.pour(
      circ(1.9 + h * 0.045),
      (i) => 0.8 * ss(0.45, 0.8, along(Math.abs(i / 1400 - 0.5) * 2, 8, 60 + h * 0.4)),
      { life: 0.7 },
    );
  const a = wisps.done(0.26, 2),
    b = haze.done(0.07, 1).blur(3);
  return clearInside(edge(sum([a, 0.95], [b, 0.55])), HALF, 0.93, 1.0);
}
/** Every layer: name, drawing, the largest size it is shown at, how far a smaller copy may be off, steps of light. */
export function warlockHex(): Drawn {
  const st = [0, 1, 2].map((c) => star(c as Cut)),
    ri = [0, 1, 2].map((c) => circle(c as Cut)),
    both = smoke(),
    wi = [0, 1, 2].map((c) => (c === 1 ? new Plane(2) : wisps(c as Cut)));
  const glow = edge(
    sum([st[0].blur(3), 0.7], [st[0].blur(10), 1.0], [ri[0].blur(8), 0.45], [both.blur(9), 0.5]),
    0.9,
  );
  const small = both.down(4).map((v) => Math.min(1, v * 1.3)),
    gs = edge(sum([st[2].blur(1.6), 0.75], [st[2].blur(4), 0.6], [ri[2].blur(3), 0.3]), 0.9);
  const jobs: [string, Plane, number, number, number][] = [
    ["star", st[0], 420, 5, 14],
    ["star-mid", st[1], 290, 6, 18],
    ["star-small", st[2], 165, 6, 18],
    ["wisps", wi[0].down(2), 420, 7, 24],
    ["wisps-small", wi[2], 165, 8, 24],
    ["ring", ri[0], 420, 6, 11],
    ["ring-mid", ri[1], 290, 7, 12],
    ["ring-small", ri[2], 165, 7, 32],
    ["smoke", both.down(2), 420, 11, 20],
    ["smoke-small", small, 165, 9, 36],
    ["glow", glow, 420, 14, 48],
    ["glow-small", gs, 165, 8, 64],
    ["wedge", wedge(128), 420, 8, 80],
    ["veil", veil(64, 7, 0.25, 3), 480, 7, 40],
    ["ember", ember(64), 40, 5, 90],
  ];
  return new Map(jobs.map(([n, p, px, tol, steps]) => [n, shipped(p, px, tol, steps)]));
}
