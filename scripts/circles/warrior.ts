// Warrior: four swords laid across each other round the portrait, a forged braid, sword-light, fissures of heat.
import { clamp, curve, D, type Drawn, type P, pol, rnd, ss } from "./light.ts";
import {
  bloom,
  CUTS,
  type Cut,
  Cv,
  fbm,
  flare,
  half,
  noise,
  px,
  shade,
  shipped,
  soft,
  wedge,
} from "./martial-kit.ts";

const T = 1.17; // how far out a sword's middle line runs
/** One sword along +x at height T, its point to the right. */
function sword(c: Cut) {
  const f = new Cv(c),
    L = c.lvl,
    S = L === 2,
    at = (x: number, y: number): P => [x, T + y];
  const G = -1.4,
    TIP = 1.8,
    wide = S ? 0.095 : L ? 0.088 : 0.082;
  // the blade: nearly even, a slight waist, then a long point
  const hw = (x: number) => {
    const u = (x - G) / (TIP - G);
    return (
      wide *
      (1 - 0.42 * u + 0.09 * Math.sin(u * 5.4)) *
      (u > 0.72 ? Math.max(0, 1 - ((u - 0.72) / 0.28) ** 1.7) : 1)
    );
  };
  const xs = Array.from({ length: 141 }, (_, i) => G + ((TIP - G) * i) / 140);
  const up = xs.map((x) => at(x, hw(x))),
    dn = xs.map((x) => at(x, -hw(x)));
  f.fill([...up, ...dn.slice().reverse()], (x, y) => {
    const v = (y - T) / wide,
      u = (x - G) / (TIP - G);
    return S
      ? 0.12 + 0.3 * u ** 3
      : (v > 0 ? 0.05 + 0.4 * Math.min(1, v) ** 2.5 : 0.02) + 0.45 * u ** 4;
  }); // steel catches light on one side
  f.line(up, (u) => 0.016 + 0.018 * Math.sin(Math.PI * Math.min(1, u * 1.05)) ** 2 + 0.006 * u, 1);
  f.line(dn, (u) => 0.012 + 0.004 * u, 0.95);
  // engraved: a short plait by the guard that runs out into the one long fuller
  if (!S) {
    const eng = (s: number) =>
      xs
        .slice(3, 46)
        .map((x, i) =>
          at(x, s * 0.036 * Math.sin((i / 42) * Math.PI) ** 0.5 * Math.sin((i / 42) * Math.PI * 4)),
        );
    f.line(eng(1), 0.0095, 0.95);
    if (!L) f.line(eng(-1), 0.007, 0.8);
    f.line([at(xs[45], 0), at(1.35, 0)], (u) => 0.012 * (1 - u) + 0.002, 0.9);
  }
  f.line([at(TIP - 0.12, 0), at(TIP + 0.05, 0)], (u) => 0.022 * (1 - u) + 0.003, 1); // the point runs on as light
  // guard: two horns swept toward the blade, sharp at the ends
  const h = S ? 0.24 : 0.235;
  for (const s of [1, -1]) {
    f.line(
      curve(
        [
          [-0.0, 0],
          [-0.02, 0.08],
          [0.015, 0.165],
          [0.12, h],
        ].map(([x, y]) => at(G + x, s * y)),
        12,
      ),
      (u) => 0.055 * (1 - u) ** 0.8 + 0.004,
      1,
    );
    if (!L)
      f.line(
        curve(
          [
            [-0.045, 0.03],
            [-0.06, 0.1],
            [-0.02, 0.18],
          ].map(([x, y]) => at(G + x, s * y)),
          10,
        ),
        (u) => 0.012 * Math.sin(Math.PI * u) + 0.004,
        0.9,
      );
  }
  // grip bound with cord, then a pommel
  const E = G - 0.27;
  if (S) f.line([at(G, 0), at(E, 0)], 0.022, 0.9);
  else {
    for (const s of [1, -1])
      f.line(
        Array.from({ length: 21 }, (_, i) =>
          at(G - 0.02 - (0.24 * i) / 20, s * (0.02 + 0.01 * Math.sin((i / 20) * Math.PI))),
        ),
        0.008,
        0.9,
      );
    for (let i = 0; i < (L ? 4 : 6); i++) {
      const x = G - 0.045 - (i * 0.21) / (L ? 4 : 6);
      f.line([at(x, 0.022), at(x - 0.026, -0.022)], 0.01, 0.9);
    }
  }
  f.star(at(E - 0.035, 0), 0.06, 0.085, 0, 1);
  // what this sword hides of the one under it: a margin round its front half
  const m = new Cv(c),
    g = S ? 0.06 : L ? 0.05 : 0.042;
  m.fill(
    [
      ...xs.filter((x) => x > 0.2).map((x) => at(x, hw(x) + g)),
      at(TIP + 0.05, 0),
      ...xs
        .filter((x) => x > 0.2)
        .reverse()
        .map((x) => at(x, -hw(x) - g)),
    ],
    1,
  );
  return { f, m };
}
/** Where the swords lie, with a margin: the ground under them is cut away there, wide round the hilts. */
function under() {
  const f = new Cv({ size: 256, lvl: 0, b: 1 });
  for (let i = 0; i < 4; i++) {
    const a = i * 90,
      c = Math.cos(a * D),
      s = Math.sin(a * D),
      Q = (x: number, y: number): P => [x * c + (T + y) * s, -x * s + (T + y) * c];
    f.fill(
      [
        Q(-1.42, 0.125),
        Q(0.9, 0.105),
        Q(1.4, 0.09),
        Q(1.84, 0.02),
        Q(1.84, -0.02),
        Q(1.4, -0.09),
        Q(0.9, -0.105),
        Q(-1.42, -0.125),
      ],
      0.88,
    );
    f.fill(
      Array.from({ length: 48 }, (_, j) =>
        Q(-1.47 + 0.31 * Math.cos((j / 24) * Math.PI), 0.3 * Math.sin((j / 24) * Math.PI)),
      ),
      (x, y) => {
        const X = x * c - y * s,
          Y = x * s + y * c - T;
        return 0.94 * (1 - ss(0.62, 1, Math.hypot((X + 1.47) / 0.31, Y / 0.3)));
      },
    );
  }
  return f.out();
}
/** Turned by quarter turns, exactly. */
const quarter = (d: Float32Array, n: number) => {
  const o = new Float32Array(n * n);
  for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) o[x * n + (n - 1 - y)] = d[y * n + x];
  return o;
};
function swords(c: Cut) {
  const { f, m } = sword(c),
    n = f.p.n,
    F = [f.p.d],
    M = [m.p.d];
  for (let i = 1; i < 4; i++) {
    F.push(quarter(F[i - 1], n));
    M.push(quarter(M[i - 1], n));
  }
  const o = new Cv(c);
  for (let i = 0; i < 4; i++) {
    const a = F[i],
      b = M[(i + 3) % 4];
    for (let j = 0; j < a.length; j++) {
      const v = a[j] * (1 - b[j]);
      if (v > o.p.d[j]) o.p.d[j] = v;
    }
  }
  return o.out();
}
/** Four spindles of war-braid: three cords that spring from one point, swell, are plaited, and run out into one point again,
 * each reaching past the next. Two edges and a vein to a cord. */
const RB = 1.45,
  HALFSPAN = 56;
function braid(c: Cut) {
  const f = new Cv(c),
    L = c.lvl,
    S = L === 2,
    line = S ? 0.036 : L ? 0.018 : 0.0125,
    k = S ? 9 : 12;
  const saw = (t: number) => {
    const s = Math.sin(t);
    return s * (1.18 - 0.18 * s * s);
  };
  for (let i = 0; i < 4; i++)
    f.each(
      1.2,
      1.72,
      (_x, _y, r, a) => {
        let b = a - i * 90;
        b = ((((b + 180) % 360) + 360) % 360) - 180;
        const u = b / HALFSPAN;
        if (Math.abs(u) > 1) return 0;
        const env = (1 - Math.abs(u) ** 2.1) ** 1.15,
          mid = RB + 0.085 * u,
          amp = 0.128 * env,
          w = 0.056 * env ** 0.5; // it leans: one point inside, one outside
        if (Math.abs(r - mid) > amp + w + 0.05) return 0;
        const all = [0, 1, 2]
          .map((j) => {
            const t = b * D * k + (j * 2 * Math.PI) / 3,
              R = mid + amp * saw(t),
              slope = (amp * k * Math.cos(t)) / RB;
            return {
              d: (r - R) / Math.hypot(1, slope),
              z: Math.sin(2 * t),
              j,
              t,
            };
          })
          .sort((p, q) => q.z - p.z);
        let v = 0,
          open = 1;
        const gap = 0.014;
        for (const { d, j, t } of all) {
          const e = Math.abs(d),
            lit = 0.72 + 0.28 * Math.sin(t + 0.6);
          if (S || w < line * 1.6) {
            const W = S ? line * (0.45 + 0.75 * env) : line * 0.85;
            if (e < W / 2 + gap + 0.01) {
              v = Math.max(v, open * lit * clamp((W / 2 - e) * f.k + 0.5));
              if (S || w > line) open = 0;
            }
            continue;
          }
          if (e > w / 2 + line + gap) continue;
          const W = line * (d > 0 ? 1.5 : 0.75) * (0.65 + 0.5 * lit),
            edge = clamp((W / 2 - Math.abs(e - w / 2)) * f.k + 0.5),
            vein = L
              ? 0
              : clamp((0.0035 * (1 + Math.sin(t + j)) - Math.abs(d - 0.004)) * f.k + 0.5) * 0.7;
          v = Math.max(v, open * Math.max(edge * lit, vein, e < w / 2 ? 0.05 : 0));
          open = 0;
        }
        return v;
      },
      [...pol(0.85, i * 90), 1.45],
    );
  for (let i = 0; i < 4; i++) {
    const a = i * 90,
      P = (r: number, d: number) => pol(r, a + d);
    // the points run on as long light, inside and outside
    f.line(
      Array.from({ length: 31 }, (_, j) => P(RB + 0.075 + 0.0055 * j, 48 + j * 0.9)),
      (u) => 0.02 * (1 - u) ** 1.2 + 0.003,
    );
    f.line(
      Array.from({ length: 31 }, (_, j) => P(RB - 0.075 - 0.0045 * j, -48 - j * 0.9)),
      (u) => 0.016 * (1 - u) ** 1.2 + 0.003,
    );
    // rims that follow the swelling, thick where it is widest
    f.arc(
      (u) => RB + 0.075 + 0.105 * Math.sin(Math.PI * u) + 0.08 * (u - 0.5),
      a - 34,
      a + 34,
      (u) => 0.003 + 0.017 * Math.sin(Math.PI * u) ** 2,
      0.95,
    );
    if (!S)
      f.arc(
        (u) => RB - 0.075 - 0.1 * Math.sin(Math.PI * u) + 0.08 * (u - 0.5),
        a - 30,
        a + 30,
        (u) => 0.003 + 0.009 * Math.sin(Math.PI * u) ** 2,
        0.8,
      );
    // the forged crown on each: a tall cusp between two that lean away
    const top = RB + 0.185;
    for (const s of [1, -1]) {
      f.line(
        curve(
          [P(top, s * 6.5), P(top + 0.025, s * 3), P(top + 0.09, s * 1.0), P(top + 0.23, 0)],
          14,
        ),
        (u) => 0.022 * Math.sin(Math.PI * Math.min(1, u + 0.15)) + 0.0085,
      );
      if (!L)
        f.line(
          curve([P(top - 0.004, s * 3.6), P(top + 0.035, s * 1.3), P(top + 0.1, 0)], 10),
          0.0065,
          0.85,
        );
      if (!S)
        f.line(
          curve(
            [
              P(top - 0.006, s * 10),
              P(top + 0.012, s * 13),
              P(top + 0.07, s * 14.6),
              P(top + 0.14, s * 13.4),
            ],
            12,
          ),
          (u) => 0.022 * (1 - u) ** 0.9 + 0.003,
          0.95,
        );
      if (!L)
        f.line(
          curve(
            [
              P(top - 0.02, s * 18),
              P(top - 0.012, s * 21),
              P(top + 0.035, s * 22.6),
              P(top + 0.08, s * 21.8),
            ],
            10,
          ),
          (u) => 0.013 * (1 - u) + 0.003,
          0.9,
        );
    }
    if (!L) f.star(P(top + 0.29, 0), 0.05, 0.02, a);
  }
  return f.out();
}
/** Sword-light: a crescent about its own middle point; the outer edge burns, the rest is brushed light that thins toward the tail. */
type Cut_ = {
  x: number;
  y: number;
  r: number;
  head: number;
  span: number;
  w: number;
  dir: 1 | -1;
  v: number;
  seed: number;
};
const SL: Cut_[] = [];
/** Where each pair of cuts crosses: there the sparks fly. */
const STRIKE = (i: number): P => pol(1.8, i * 120 + 20);
for (let i = 0; i < 3; i++)
  for (const [tilt, r, w, dir, past, span, v] of [
    [-17, 1.5, 0.36, -1, 38, 112, 1],
    [27, 1.22, 0.17, 1, 34, 84, 1],
  ] as const) {
    const g = i * 120 + 20,
      [x, y] = STRIKE(i),
      n = pol(r, g + tilt);
    SL.push({
      x: x - n[0],
      y: y - n[1],
      r,
      head: g + tilt + dir * past,
      span,
      w,
      dir,
      v,
      seed: i + (dir > 0 ? 7 : 1),
    });
  }
function slashes(c: Cut) {
  const f = new Cv(c),
    S = c.lvl === 2;
  for (const q of SL)
    f.each(
      1.0,
      2.19,
      (X, Y) => {
        const x = X - q.x,
          y = Y - q.y,
          r = Math.sqrt(x * x + y * y);
        if (r > q.r + 0.02 || r < q.r - q.w - 0.02) return 0;
        const a = Math.atan2(x, y) / D;
        let u = ((q.head - a) * q.dir) % 360;
        if (u < 0) u += 360;
        u = 1 - u / q.span;
        if (u < 0 || u > 1) return 0; // 0 tail, 1 head
        const th = q.w * u ** 0.9 * Math.sqrt(Math.max(0, 1 - ss(0.62, 1, u))) + 0.002,
          e = (q.r - r) / th; // 0 outer edge, 1 inner
        if (e < -0.5 || e > 1.02) return 0;
        const px_ = 1 / f.k,
          edge = clamp((q.r - r) / px_ + 0.5),
          brush = S ? 0.6 : 0.3 + 1.1 * noise(e * 8 + q.seed * 31, u * 2) ** 1.8,
          burn = Math.exp(-(((q.r - r) / ((0.004 + 0.013 * u) * c.b ** 0.8)) ** 2));
        return (
          q.v *
          edge *
          Math.min(
            1,
            burn * (0.45 + 0.55 * u) +
              (S ? 0.55 : 0.85) * brush * Math.max(0, 1 - e) ** 0.9 * u ** 0.5,
          ) *
          ss(0, 0.45, u)
        );
      },
      [q.x, q.y, q.r + 0.02],
    );
  // sparks thrown where two cuts meet
  const g = rnd(11);
  for (let i = 0; i < 3; i++) {
    const [hx, hy] = STRIKE(i),
      out = Math.atan2(hx, hy) / D;
    f.star([hx, hy], 0.13, 0.05, out + 5, 1);
    for (let j = 0; j < (S ? 4 : c.lvl ? 8 : 15); j++) {
      const a = out - 110 + g() * 220,
        l = 0.04 + 0.15 * g() ** 1.6,
        s = 0.05 + 0.12 * g(),
        p0 = pol(s, a),
        p1 = pol(s + l, a + 6),
        p2 = pol(s + l * 1.5, a + 9);
      f.line(
        curve(
          [
            [hx + p0[0], hy + p0[1]],
            [hx + p1[0], hy + p1[1]],
            [hx + p2[0], hy + p2[1]],
          ],
          8,
        ),
        (u) => 0.003 + 0.013 * u ** 1.5 * (1 - u ** 6),
        (u) => 0.25 + 0.75 * u,
      );
    }
  }
  return f.out();
}
/** Heat in broken ground: sharp fissures that run out from the portrait, kink, fork and close into plates. */
function cracks(c: Cut) {
  const f = new Cv(c),
    g = rnd(29),
    S = c.lvl === 2;
  const run = (r: number, a: number, h: number, w: number, left: number, deep: number) => {
    const q: P[] = [pol(r, a)];
    let turn = g() < 0.5 ? 1 : -1,
      been = 0,
      home = h;
    const kids: [number, number, number, number][] = [];
    while (been < left) {
      const s = 0.035 + 0.1 * g() ** 1.5;
      turn = -turn;
      h = home + turn * (0.2 + 0.65 * g());
      r += s * Math.cos(h);
      a += (s * Math.sin(h)) / r / D;
      been += s;
      q.push(pol(r, a));
      if (deep && g() < 0.5) kids.push([r, a, -turn, been / left]);
    }
    f.line(
      q,
      (u) => w * (1 - u) + 0.0035,
      (u) => 1 - 0.5 * u,
    );
    for (const [R, A, t, u] of kids)
      run(
        R,
        A,
        home + t * (0.7 + 0.6 * g()),
        w * (1 - u * 0.7) * 0.55,
        left * (0.2 + 0.4 * g()),
        deep - 1,
      );
  };
  const N = S ? 9 : 13;
  for (let i = 0; i < N; i++)
    run(
      1.02,
      i * (360 / N) + g() * 16,
      (g() - 0.5) * 0.9,
      0.018 + 0.016 * g(),
      [1.0, 0.4, 0.65][i % 3],
      S ? 1 : 2,
    );
  return f.out();
}
export function warrior(): Drawn {
  const L = CUTS.map((c) => ({
    swords: swords(c),
    braid: braid(c),
    slash: slashes(c),
    cracks: cracks(c),
  }));
  const tail = ["", "-mid", "-small"],
    tex: Parameters<typeof shipped>[0] = {};
  tex.halo = {
    p: px(
      64,
      (x, y, r, _a) =>
        (0.75 * Math.exp(-(((r - 1.32) / 0.34) ** 2)) +
          0.25 * Math.exp(-(((r - 1.75) / 0.3) ** 2)) * fbm(x * 2, y * 2)) *
        (1 - ss(1.9, 2.18, r)),
    ),
  };
  for (const n of ["swords", "braid", "slash"] as const)
    tex[`${n}-glow`] = {
      p: bloom(L[0][n], n === "slash" ? 0.7 : 1, n === "slash" ? 0.6 : 0.8),
    };
  L.forEach((l, i) => {
    for (const n of ["swords", "braid", "slash"] as const)
      tex[n + tail[i]] = {
        p: i ? soft(l[n], 0.4, 1.35) : soft(l[n], 0.55, 1.5),
        steps: n === "braid" ? 16 : 24,
      };
  });
  const a = bloom(L[0].cracks, 0.9, 0.7),
    b = half(L[0].cracks);
  tex.cracks = {
    p: soft(b, 0.4, 1.5).map((v, x, y) => Math.min(1, v + 0.35 * a.at(x / 2 + 0.25, y / 2 + 0.25))),
    steps: 18,
  };
  tex.wedge = { p: wedge(16, 60, 0.4) };
  tex.veil = { p: shade(3.7, 1.5, 0.62, under()), steps: 26 };
  tex.spark = {
    p: flare(64, { v: 0.98, h: 0.55, tilt: 24, x: 0.5, motes: 9 }),
  };
  return shipped(tex);
}
