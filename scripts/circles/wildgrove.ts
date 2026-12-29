// Wildgrove: a living knot of three vines, antlers that cradle the moon, a seed head opening behind it all.
import { curve, D, type Drawn, len, type P, type Plane, pol, rnd, ss } from "./light.ts";
import {
  bent,
  bloom,
  type Cut,
  draw,
  fbm,
  flat,
  mix,
  Pen,
  shipped,
  side,
  swell,
  TAU,
  taper,
  veil,
} from "./wild-kit.ts";

const SIZE: [number, number, number][] = [
  [512, 4, 1],
  [256, 6, 1.12],
  [256, 6, 1.75],
];
const pen = (c: Cut) => new Pen(...SIZE[c]);

/** A leaf from its foot, growing toward `deg`; bend curls the midrib. */
function leaf(p: Pen, foot: P, deg: number, L: number, W: number, bend: number, c: Cut, a = 1) {
  const n = 28,
    mid: P[] = [],
    F = flat(foot, deg);
  for (let i = 0; i <= n; i++) {
    const u = i / n;
    mid.push(F(bend * L * u * u, L * u));
  }
  const w = (u: number) => W * Math.sin(Math.PI * u ** 0.78) ** 0.9 * (1 - 0.25 * u);
  const l = side(mid, w),
    r = side(mid, (u) => -w(u) * 0.92),
    all = [...l, ...r.slice().reverse()];
  p.fill([...side(mid, (u) => w(u) + 0.02), ...side(mid, (u) => -w(u) - 0.02).reverse()], 1, true);
  const c0 = foot,
    tip = mid[n],
    d2 = (q: P) =>
      Math.min(
        1,
        Math.hypot(q[0] - c0[0], q[1] - c0[1]) / Math.hypot(tip[0] - c0[0], tip[1] - c0[1]),
      );
  if (c < 2) {
    p.fill([...l, ...mid.slice().reverse()], (q) => a * (0.1 + 0.3 * d2(q)));
    p.fill([...r, ...mid.slice().reverse()], (q) => a * (0.04 + 0.12 * d2(q)));
  } else p.fill(all, 0.42 * a);
  p.path(l, swell(c === 2 ? 2 : 1.9, 0.45, 0.6), a);
  p.path(r, swell(c === 2 ? 1.8 : 1.35, 0.45, 0.6), a * 0.9);
  if (c < 2) {
    p.path(mid, taper(1.6, 0.7), a);
    const v = c ? 3 : 5;
    for (let i = 1; i <= v; i++)
      for (const s of [1, -1]) {
        const u = 0.1 + (0.62 * i) / (v + 1),
          q = mid[Math.round(u * n)],
          e = Math.round(Math.min(0.97, u + 0.2) * n),
          E = side(mid, (t) => s * w(t) * 0.86)[e],
          m: P = [
            mix(q[0], E[0], 0.55) + (mid[e][0] - E[0]) * 0.12,
            mix(q[1], E[1], 0.55) + (mid[e][1] - E[1]) * 0.12,
          ];
        p.line([q, m, E], taper(0.95, 0.5), a * 0.7, 5);
      }
  }
  // the tip runs out into a hair
  const t = mid[n],
    t0 = mid[n - 2],
    dx = t[0] - t0[0],
    dy = t[1] - t0[1];
  p.path([t0, t, [t[0] + dx * 1.4, t[1] + dy * 1.4]], taper(1.5, 0.4), a);
}
const Q = 3,
  LOOPS = 11,
  N = 2400;
/** The knot: one closed curve that goes round three times and crosses itself 22 times. */
const vine = (i: number): P => {
  const t = (i / N) * Q * 360,
    a = 0.195 * (1 + 0.16 * Math.sin((t * 2 + 40) * D)),
    r = 1.41 + a * Math.cos(((t * LOOPS) / Q) * D) + 0.018 * Math.sin((t * 5 + 20) * D);
  return pol(r, t + 2.4 * Math.sin((t * 3 + 70) * D));
};
function knot(c: Cut) {
  const p = pen(c),
    all = Array.from({ length: N + 1 }, (_, i) => vine(i)),
    at = (i: number) => all[((i % N) + N) % N];
  const plump = (i: number) =>
      (0.5 + 0.5 * Math.sin((i / N) * TAU * 16 + 1 + 1.3 * Math.sin((i / N) * TAU * 3))) ** 1.25,
    thick = (i: number) => (c === 2 ? 0.034 : 0.02) + (c === 2 ? 0.062 : 0.07) * plump(i);
  const piece = (i0: number, i1: number) => {
    const q: P[] = [];
    for (let i = i0; i <= i1; i += 3) q.push(at(i));
    const w = (u: number) => thick(mix(i0, i1, u)) / 2;
    const l = side(q, w),
      r = side(q, (u) => -w(u));
    if (c === 2) {
      p.path(q, (u) => ((thick(mix(i0, i1, u)) * 512) / 4.5 / 1.75) * 0.9, 1);
      return;
    }
    for (let i = 0; i + 1 < q.length; i++)
      p.fill(
        [l[i], l[i + 1], r[i + 1], r[i]],
        0.03 + 0.13 * plump(mix(i0, i1, i / (q.length - 1))),
      );
    const pl = (u: number) => plump(mix(i0, i1, u));
    p.path(l, (u) => 1.5 + 2.1 * pl(u), 1);
    p.path(
      r,
      (u) => 0.5 + 0.9 * pl(u),
      (u) => 0.8 * ss(0.18, 0.5, pl(u)),
    );
    if (!c)
      for (let i = Math.ceil(i0 / 22) * 22; i < i1 - 14; i += 22) {
        if (plump(i) < 0.45) continue;
        const w1 = thick(i) / 2;
        p.path(
          side([at(i), at(i + 7), at(i + 14)], (u) => w1 * mix(0.75, -0.55, u)),
          taper(0.9, 0.5),
          0.5,
        );
      } // bark grain
  };
  // crossings, and which strand is on top: in turn along the vine
  const hits: { i: number; j: number }[] = [];
  const st = 6;
  for (let i = 0; i < N; i += st)
    for (let j = i + st * 8; j < N; j += st) {
      const A = at(i),
        B = at(i + st),
        C = at(j),
        E = at(j + st);
      if (Math.abs(A[0] - C[0]) + Math.abs(A[1] - C[1]) > 0.22) continue;
      const s = (u: P, v: P, w: P) => (v[0] - u[0]) * (w[1] - u[1]) - (v[1] - u[1]) * (w[0] - u[0]);
      if (s(A, B, C) * s(A, B, E) < 0 && s(C, E, A) * s(C, E, B) < 0)
        hits.push({ i: i + st / 2, j: j + st / 2 });
    }
  const order = hits.flatMap((h) => [h.i, h.j]).sort((a, b) => a - b),
    over = (i: number) => order.indexOf(i) % 2 === 0;
  piece(0, N);
  for (const h of hits) {
    const t = over(h.i) ? h.i : h.j,
      R = c === 2 ? 22 : 24,
      q: P[] = [];
    for (let i = t - R; i <= t + R; i += 3) q.push(at(i));
    p.path(q, (thick(t) * 512) / 4.5 + (c === 2 ? 8 : 5), 1, true, true);
    piece(t - R - 12, t + R + 12);
  }
  const body = pen(c);
  {
    const q: P[] = [];
    for (let i = 0; i <= N; i += 3) q.push(at(i));
    body.path(q, (u) => ((thick(u * N) + 0.012) * 512) / 4.5, 1, false, true);
  }
  // a tendril that winds about the vine: seen only where it passes in front
  if (c === 0)
    for (const h of [0, 1, 2]) {
      const s0 = (h * N) / 3 + 90,
        L = 430,
        q: P[] = [];
      for (let i = 0; i <= L; i++) q.push(at(s0 + i));
      const o = side(q, (u) => 0.046 * Math.sin((u * L) / 13));
      for (let i = 0; i < L; i++)
        if (Math.cos(i / 13) > -0.35)
          p.path([o[i], o[i + 1]], 1.05, 0.85 * Math.min(1, i / 20, (L - i) / 20));
    }
  // ivy: hair-thin runners that climb across the loops, with small leaves turned to either side
  if (c < 2)
    for (let k = 0; k < 9; k++) {
      const R2 = rnd(40 + k),
        a = k * 40 + 11,
        L = 46 + 20 * R2(),
        q: P[] = [],
        f = 1 + R2(),
        ph = R2() * 6;
      for (let i = 0; i <= 60; i++) {
        const u = i / 60;
        q.push(pol(1.24 + 0.5 * u + 0.075 * Math.sin(u * TAU * f + ph), a + L * u));
      }
      const under = pen(c);
      under.path(q, taper(1.5, 0.6), (u) => 0.9 * Math.min(1, u * 8));
      if (c === 0)
        for (let i = 8; i < 58; i += 7)
          for (const s of i % 2 ? [1] : [-1]) {
            const b = q[i],
              e = q[i + 1],
              d = Math.atan2(e[0] - b[0], e[1] - b[1]) / D + s * 52,
              F = flat(b, d),
              z = 0.075 + 0.035 * R2();
            const o = curve(
              [
                [0, 0],
                [0.3, 0.35],
                [0.22, 0.7],
                [0, 1],
                [-0.22, 0.7],
                [-0.3, 0.35],
                [0, 0],
              ] as P[],
              5,
            ).map((w) => F(w[0] * z, w[1] * z));
            under.fill(o, 0.5);
            under.path(o, 0.9, 0.9);
            under.path([F(0, 0), F(0, z * 0.8)], 0.7, 1);
          }
      for (let i = 0; i < p.p.d.length; i++) {
        const v = under.p.d[i];
        if (v > 0 && body.p.d[i] < 0.5 && v > p.p.d[i]) p.p.d[i] = v;
      }
    }
  // leaves and thorns stand on the outer bends; every loop is dressed differently
  const R = rnd(5);
  for (let k = 0; k < LOOPS; k++) {
    const i = Math.round((k * N) / LOOPS),
      F = at(i),
      d = Math.atan2(F[0], F[1]) / D,
      out = (u: number, r = 0.02) => {
        const q = at(i + u),
          l = len(q);
        return [(q[0] * (l + r)) / l, (q[1] * (l + r)) / l] as P;
      };
    const e = Math.atan2(at(i + 40)[0], at(i + 40)[1]) / D;
    if (k % 3 !== 2) {
      const big = k % 3 === 0;
      leaf(p, out(38, 0), e + 58 + 8 * R(), big ? 0.47 : 0.38, big ? 0.125 : 0.1, -0.34, c);
      if (c < 2) leaf(p, out(-34, 0), d - 60 + 12 * R(), big ? 0.32 : 0.27, 0.082, 0.3, c, 0.9);
    } else if (c < 2) {
      // a tendril curling off, and two buds
      const s = out(20, 0),
        G = bent(len(s), Math.atan2(s[0], s[1]) / D),
        sp: P[] = [];
      for (let q = 0; q <= 60; q++) {
        const u = q / 60,
          a = -90 + u * 560,
          r = 0.115 * (1 - u) ** 1.15 + 0.008;
        sp.push(G(0.2 + r * Math.sin(a * D), 0.17 + r * Math.cos(a * D)));
      }
      p.line([G(0, 0), G(0.04, 0.08), sp[0]], taper(2, 1.5));
      p.path(sp, taper(1.6, 0.8));
      p.dot(sp[60], 0.014);
      leaf(p, out(-30, 0), d - 46, 0.26, 0.06, 0.25, c, 0.9);
    }
    for (const [u, s] of k % 2
      ? [
          [70, 1],
          [-72, 1],
          [104, -1],
        ]
      : [
          [80, 1],
          [-90, -1],
        ]) {
      const a = at(i + u),
        b = at(i + u + 9),
        m = at(i + u + 5),
        q = side([a, m, b], () => s * thick(i) * 0.4),
        z = side([a, m, b], () => s * (thick(i) * 0.5 + (c === 2 ? 0.0 : 0.068)))[2];
      if (c < 2) p.fill([q[0], [mix(q[1][0], z[0], 0.5), mix(q[1][1], z[1], 0.5)], z, q[2]], 0.95);
    }
  }
  return p.done();
}
/** Three racks of antlers, each a pair grown from two burrs in the knot, with the moon held between them. */
type Tine = [root: number, to: [number, number][], w: number];
// flat, as a stag carries them: x to the side, y away from the portrait
// flat, as a stag carries them: x to the side, y away from the portrait; every tine bows out and leans back in
const BEAM: [number, number][] = [
  [0.075, 1.54],
  [0.17, 1.62],
  [0.36, 1.655],
  [0.6, 1.645],
  [0.83, 1.665],
  [1.01, 1.74],
  [1.1, 1.865],
  [1.1, 1.905],
].slice(0, 7) as [number, number][];
const TINES: Tine[] = [
  [
    0.21,
    [
      [0.375, 1.83],
      [0.385, 1.99],
      [0.3, 2.13],
    ],
    0.062,
  ],
  [
    0.46,
    [
      [0.665, 1.8],
      [0.69, 1.94],
      [0.63, 2.065],
    ],
    0.058,
  ],
  [
    0.7,
    [
      [0.905, 1.79],
      [0.935, 1.9],
      [0.885, 1.965],
    ],
    0.046,
  ],
];
const MOON = 2.0;
function antler(c: Cut) {
  const p = pen(c),
    fat = c === 2 ? 1.12 : 1,
    lw = c === 2 ? 1.5 : 1;
  for (let k = 0; k < 3; k++)
    for (const h of [1, -1]) {
      const a0 = k * 120,
        q = ([u, r]: [number, number]): P => flat([0, 0], a0)(h * u, r),
        beam = curve(BEAM.map(q), 16),
        n = beam.length - 1;
      // one horn: broad at the root, running out to a needle; lit along its outer edge, dark beneath
      const horn = (t: P[], w: (u: number) => number, root: boolean) => {
        const l = side(t, (u) => (h * w(u)) / 2),
          r = side(t, (u) => (-h * w(u)) / 2),
          m = t.length - 1;
        if (c < 2) p.fill([...l, ...r.slice().reverse()], 0.9, true);
        const from = root ? 0 : 0.1;
        for (let i = 0; i < m; i++) {
          const u = i / m,
            M: P[] = [0, 1].map(
              (z) => [mix(l[i + z][0], r[i + z][0], 0.5), mix(l[i + z][1], r[i + z][1], 0.5)] as P,
            );
          if (u < from) continue;
          p.fill([l[i], l[i + 1], M[1], M[0]], 0.22 + 0.4 * u);
          p.fill([M[0], M[1], r[i + 1], r[i]], 0.07 + 0.5 * u * u);
        }
        p.path(l.slice(Math.round(from * m)), (u) => lw * (2.8 - 1.4 * u), 1);
        p.path(r.slice(Math.round(from * 1.3 * m)), (u) => lw * (1.3 - 0.4 * u), 0.85);
        p.path(
          [t[m - 1], t[m], [t[m][0] * 2 - t[m - 2][0], t[m][1] * 2 - t[m - 2][1]]],
          taper(lw * 1.4, 0.4),
        );
      };
      const W = (u: number) => fat * (0.01 + 0.088 * (1 - u) ** 1.1);
      for (const [u, to, w] of TINES) {
        if (c === 2 && u > 0.6) continue;
        const i = Math.round(u * n);
        horn(
          curve([beam[i], ...to.map(q)], 10),
          (v) => fat * (0.008 + w * 1.25 * (1 - v) ** 1.0),
          false,
        );
      }
      horn(beam, W, true);
      // where a tine leaves the beam the wood runs together
      for (const [u, to] of TINES) {
        const i = Math.round(u * n),
          e = q(to[0]);
        p.fill(
          curve(
            [
              beam[Math.max(0, i - 5)],
              [mix(beam[i][0], e[0], 0.75), mix(beam[i][1], e[1], 0.75)],
              beam[Math.min(n, i + 5)],
            ] as P[],
            6,
          ),
          0.3,
        );
      }
      if (c === 0)
        for (let g = 0; g < 5; g++) {
          const i0 = Math.round((0.05 + g * 0.11) * n),
            z = [0.22, -0.12, 0.05, -0.2, 0.12][g];
          p.path(
            side(beam.slice(i0, i0 + 24), (_u) => z * W(0.1 + g * 0.11)),
            swell(1, 0.2),
            0.95,
          );
        } // grain
      // the burr: a flared crown of small pearls round the root
      const B = flat(beam[0], Math.atan2(beam[2][0] - beam[0][0], beam[2][1] - beam[0][1]) / D),
        bw = 0.078 * fat;
      if (c === 2) {
        p.path([B(-bw, 0.0), B(0, -0.028), B(bw, 0.0)], 3.2);
        continue;
      }
      p.fill(
        curve(
          [
            [-bw, 0.025],
            [-bw * 0.7, -0.035],
            [0, -0.055],
            [bw * 0.7, -0.035],
            [bw, 0.025],
            [0, 0.0],
            [-bw, 0.025],
          ].map(([x, y]) => B(x, y)),
          5,
        ),
        0.3,
      );
      for (let i = 0; i < 7; i++) {
        const x = i / 3 - 1;
        p.path(
          [
            B(x * bw * 0.55, 0.055 - 0.02 * Math.abs(x)),
            B(x * bw * 0.85, 0.02),
            B(x * bw * 1.12, 0.004 + 0.03 * x * x),
          ],
          (u) => 0.9 + 1.4 * u,
          0.95,
        );
      }
    }
  for (let k = 0; k < 3; k++) {
    const w = k * 120,
      C = pol(MOON, w),
      R = c === 2 ? 0.125 : 0.115,
      phase = [-0.72, -0.05, 0.62][k],
      F = flat(C, w + 24); // lit from the right; three nights of one month
    p.hole(C, R + 0.035);
    const h = Math.PI / 2,
      body: P[] = [];
    for (let i = 0; i <= 40; i++) {
      const t = -h + (2 * h * i) / 40;
      body.push(F(R * Math.cos(t), R * Math.sin(t)));
    }
    for (let i = 40; i >= 0; i--) {
      const t = -h + (2 * h * i) / 40;
      body.push(F(-R * phase * Math.cos(t), R * Math.sin(t)));
    }
    const inv = (q: P): P => {
      const s = Math.sin((w + 24) * D),
        o = Math.cos((w + 24) * D),
        x = q[0] - C[0],
        y = q[1] - C[1];
      return [(x * o - y * s) / R, (x * s + y * o) / R];
    };
    const lit = (q: P) => {
      const [x, y] = inv(q),
        e = Math.sqrt(Math.max(0, 1 - y * y)),
        edge = -phase * e;
      return ss(edge - 0.05, edge + (c === 2 ? 0.3 : 0.75), x);
    };
    const full = Array.from({ length: 61 }, (_, i) => {
      const t = (i / 60) * TAU;
      return [C[0] + R * Math.sin(t), C[1] + R * Math.cos(t)] as P;
    });
    p.fill(full, (q) => lit(q) * (c === 2 ? 1 : 0.55 + 0.45 * fbm(q[0] * 14 + 3, q[1] * 14, 4)));
    if (c === 0)
      for (let i = 0; i < 14; i++) {
        const y = -0.85 + i * 0.13,
          e = Math.sqrt(1 - y * y),
          x0 = -phase * e;
        p.path(
          [
            F(R * Math.max(-e, x0 - 0.22 - 0.12 * ((i * 7) % 3)), R * (y - 0.07)),
            F(R * Math.min(e, x0 + 0.22), R * (y + 0.05)),
          ],
          taper(0.35, 0.75),
          taper(0.25, 0.8),
        );
      } // hatching into the dark side
    p.path(
      full,
      (u) => {
        const [x] = inv(full[Math.round(u * 60)]);
        return lw * (0.8 + 1.1 * ss(-0.4, 1, x));
      },
      (u) => {
        const [x] = inv(full[Math.round(u * 60)]);
        return 0.4 + 0.6 * ss(-0.5, 0.6, x);
      },
    );
    if (c === 2) p.star(pol(1.99, w + 60), 0.15, 0.1);
    if (c < 2) {
      p.star(pol(MOON - 0.22, w), 0.07, 0.04);
      p.arc(2.17, w + 43, w + 77, swell(1.8, 0.15), 0.9);
      p.arc(2.09, w + 47, w + 73, swell(1, 0.15), 0.6);
      for (const x of [-8.5, 0, 8.5]) {
        const o = pol(1.99, w + 60 + x),
          G = flat(o, w + 60 + x);
        if (!x) {
          p.star(o, 0.1, 0.06);
          continue;
        }
        const z = Math.sign(x) * 0.042,
          m: P[] = [];
        for (let i = 0; i <= 14; i++) {
          const t = (i / 14 - 0.5) * Math.PI;
          m.push(G(z * Math.cos(t), 0.042 * Math.sin(t)));
        }
        for (let i = 14; i >= 0; i--) {
          const t = (i / 14 - 0.5) * Math.PI;
          m.push(G(z * 0.35 * Math.cos(t), 0.042 * Math.sin(t)));
        }
        p.fill(m, 1);
      }
    }
  }
  return p.done();
}
/** The seed head: seeds set by the golden angle, so the eye finds spirals both ways. */
function seeds(c: Cut) {
  const p = pen(c),
    n = 620,
    r1 = 1.3;
  for (let i = 1; i < n; i++) {
    const r = r1 * Math.sqrt(i / n),
      a = i * 137.50776;
    if (r < 0.97) continue;
    const u = ss(0.97, 1.05, r) * (1 - 0.75 * ss(1.1, r1, r)),
      F = bent(r, a),
      s = 0.021 * (0.6 + 0.6 * u);
    p.fill([F(0, s * 1.6), F(s * 0.8, 0), F(0, -s * 1.2), F(-s * 0.8, 0)], 0.35 + 0.65 * u);
  }
  // petals of light behind the vines: fine rays from the head that curl one way
  const R = rnd(3);
  if (c < 2)
    for (let i = 0; i < 55; i++) {
      const a = (i * 360) / 55,
        L = 0.16 + 0.3 * R(),
        q: P[] = [];
      for (let k = 0; k <= 14; k++) {
        const u = k / 14;
        q.push(pol(1.2 + L * u, a + 13 * u * u + 6 * u));
      }
      p.path(q, taper(1.2, 0.4), (u) => 0.6 * (1 - u));
    }
  if (c < 2)
    for (let i = 0; i < 46; i++) {
      const a = R() * 360,
        r = 1.72 + 0.42 * R();
      p.dot(pol(r, a), 0.006 + 0.01 * R() ** 2, 0.35 + 0.6 * R());
    } // pollen
  return p.done();
}
export function wildgrove(): Drawn {
  const art: Record<string, Plane> = {};
  for (const [n, f] of [
    ["knot", knot],
    ["antler", antler],
    ["seeds", seeds],
  ] as const) {
    art[n] = f(0);
    art[`${n}-mid`] = f(1);
    if (n !== "seeds") art[`${n}-small`] = f(2);
  }
  art["knot-bloom"] = bloom(art.knot);
  art["antler-bloom"] = bloom(art.antler);
  art.glow = draw(64, (r) => {
    const g = (c: number, w: number) => Math.exp(-(((r - c) / w) ** 2));
    return 0.8 * g(1.42, 0.32) + 0.3 * g(1.9, 0.22) + 0.35 * g(1.05, 0.25);
  });
  art.veil = veil(64, 1.5, 3, 0.22);
  return shipped(art);
}
