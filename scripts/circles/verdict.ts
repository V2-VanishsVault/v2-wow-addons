// Retribution paladin: two war hammers crossed behind the rim, a balance hung round the portrait, rays that strike.
import { curve, D, type Drawn, type P, pol, ss } from "./light.ts";
import { type Cut, fbm, flare, noise, px, wedge } from "./martial-kit.ts";
import {
  around,
  band,
  bevel,
  done,
  frame,
  outline,
  poly,
  Relief,
  ribbon,
  round,
  steps,
  thing,
} from "./relief-kit.ts";

const LEAN = 41;
function hammers(c: Cut) {
  const f = new Relief(c, "top");
  const S = c.lvl === 2;
  const k = S ? 1.25 : 1;
  for (const side of [-1, 1]) {
    const F = frame(0, side * LEAN);
    const haft = [F(0, -2.02), F(0, 1.6)];
    f.stamp(
      ribbon(haft, () => 0.05 * k),
      [0, 0, 2.18],
      {
        h: (d) => 0.05 * Math.sqrt(Math.max(0, 1 - (1 + Math.max(d, -0.05) / 0.05) ** 2)),
        base: 0.2,
        dif: 0.7,
        rim: 0.75,
        rw: 0.009,
        gap: 0.05,
        tone: (_d, _x, _y, u, v) => (S ? 1.2 : 0.55 + 1.2 * ss(0, 0.8, Math.sin(u * 190 + v * 45))),
      },
    );
    for (const y of [-1.26, -1.72]) {
      const ring = [F(-0.075, y), F(0.075, y), F(0.075, y - 0.07), F(-0.075, y - 0.07)];
      f.stamp(poly(ring), around(ring), { h: bevel(0.03), base: 0.36, rim: 0.7, gap: 0.02 });
    }
    const end = [F(0, -2.17), F(0.095, -2.04), F(0.06, -1.94), F(-0.06, -1.94), F(-0.095, -2.04)];
    f.stamp(poly(end), around(end), { h: bevel(0.05), base: 0.35, rim: 0.85, gap: 0.03 });
    // The head: a block with a waist, two flared faces and a spike on top.
    const y = 1.74;
    const spike = [F(-0.06, y + 0.16), F(0, 2.18), F(0.06, y + 0.16)];
    f.stamp(poly(spike), around(spike), { h: bevel(0.06), base: 0.35, rim: 0.9 });
    const block = [
      ...curve(
        [
          F(-0.36, y - 0.17),
          F(-0.2, y - 0.125),
          F(0, y - 0.115),
          F(0.2, y - 0.125),
          F(0.36, y - 0.17),
        ],
        5,
      ),
      ...curve(
        [
          F(0.36, y + 0.17),
          F(0.2, y + 0.135),
          F(0, y + 0.18),
          F(-0.2, y + 0.135),
          F(-0.36, y + 0.17),
        ],
        5,
      ),
    ];
    f.stamp(poly(block), around(block), {
      h: bevel(0.05, 0.9),
      base: 0.3,
      dif: 0.8,
      spec: 0.25,
      rim: 0.85,
      rw: 0.011,
      gap: 0.055,
      tone: (_d, x, y2) => (S ? 1 : 0.7 + 0.55 * fbm(x * 12, y2 * 12, 3)),
    });
    for (const s of [-1, 1]) {
      const face = [
        F(s * 0.33, y - 0.21),
        F(s * 0.42, y - 0.19),
        F(s * 0.45, y - 0.1),
        F(s * 0.45, y + 0.1),
        F(s * 0.42, y + 0.19),
        F(s * 0.33, y + 0.21),
      ];
      f.stamp(poly(face), around(face), {
        h: bevel(0.035),
        base: 0.44,
        dif: 0.7,
        spec: 0.3,
        rim: 0.9,
        rw: 0.011,
        gap: 0.03,
      });
    }
    if (!S) {
      // A sun set in the block.
      const m = F(0, y + 0.02);
      for (let i = 0; i < 12; i++) {
        const a = pol(i % 2 ? 0.085 : 0.105, i * 30);
        const b = pol(0.055, i * 30);
        f.line(
          [
            [m[0] + b[0], m[1] + b[1]],
            [m[0] + a[0], m[1] + a[1]],
          ],
          0.014,
          0.95,
        );
      }
      f.dome(m, 0.048);
    }
  }
  return f;
}
/** The rim before the hammers, and the balance that hangs from it. */
function balance(c: Cut) {
  const f = new Relief(c, "top");
  const S = c.lvl === 2;
  const k = S ? 1.5 : 1;
  f.stamp(band(1.06, 1.24), [0, 0, 1.4], {
    h: (d) => Math.min(0.028, Math.max(0, -d)),
    base: 0.26,
    dif: 0.85,
    rim: 0.75,
    rw: 0.01,
    gap: 0.05,
    tone: (_d, x, y) => 0.75 + 0.5 * noise(x * 11, y * 11),
  });
  if (!S)
    // Weights and measures: long and short marks, as on a rule.
    for (let i = 0; i < 90; i++) {
      const long = i % 5 === 0;
      f.line(
        [pol(long ? 1.1 : 1.13, i * 4), pol(1.2, i * 4)],
        long ? 0.014 : 0.008,
        long ? 1 : 0.7,
      );
    }
  // The beam: two arms that follow the rim, thick at the middle.
  const arm = (s: number) =>
    curve(
      [pol(1.42, 0), pol(1.41, s * 24), pol(1.42, s * 50), pol(1.56, s * 70), pol(1.7, s * 74)],
      12,
    );
  for (const s of [-1, 1]) {
    const q = arm(s);
    f.stamp(
      ribbon(q, (u) => k * (0.052 - 0.03 * u)),
      around(q, 0.12),
      {
        h: (d) => Math.sqrt(Math.max(0, -d)) * 0.17,
        base: 0.38,
        dif: 0.6,
        rim: 0.9,
        rw: 0.01,
        gap: 0.045,
      },
    );
    const top = pol(1.7, s * 74);
    f.dome(top, 0.05 * k);
    // The pan on its chains.
    const X = s * 1.66;
    const Y = -0.36;
    const w = 0.33;
    for (const t of [-1, 0, 1]) {
      const foot: P = [X + t * w * 0.9, Y + 0.01];
      if (S && t === 0) continue;
      f.line([top, foot], S ? 0.018 : 0.011, 0.55, { body: 0.6 });
      if (!S)
        for (let i = 1; i < 13; i++) {
          const u = i / 13;
          f.dot([top[0] + (foot[0] - top[0]) * u, top[1] + (foot[1] - top[1]) * u], 0.0125, 1, 0.8);
        }
    }
    const pan = [
      ...steps(20, (u): P => [X - w + 2 * w * u, Y + 0.02]),
      ...steps(30, (u): P => {
        const a = Math.PI * u;
        return [X + w * Math.cos(a), Y - 0.21 * k ** 0.4 * Math.sin(a) ** 0.8];
      }),
    ];
    f.stamp(poly(pan), around(pan), {
      h: (d) => Math.sqrt(Math.min(0.12, Math.max(0, -d))) * 0.3,
      base: 0.36,
      dif: 0.6,
      spec: 0.25,
      rim: 0.8,
      rw: 0.011,
      gap: 0.04,
    });
    f.line(
      [
        [X - w - 0.02, Y + 0.02],
        [X + w + 0.02, Y + 0.02],
      ],
      0.034,
      1,
      { body: 1 },
    );
  }
  // The post, and a flame of justice over it.
  const post = outline(
    [pol(1.24, 0), pol(1.5, 0), pol(1.62, 0)],
    (u) => k * (0.07 - 0.03 * Math.sin(Math.PI * u)),
  );
  f.stamp(poly(post), around(post), { h: bevel(0.04), base: 0.35, rim: 0.85, gap: 0.03 });
  f.dome(pol(1.42, 0), 0.085 * k, { h: round(0.085 * k, 0.8), gap: 0.03 });
  const leaf = [
    ...curve(
      [
        [0, 1.6],
        [0.1 * k, 1.74],
        [0.045, 1.9],
        [0, 2.1],
      ],
      8,
    ),
    ...curve(
      [
        [0, 2.1],
        [-0.045, 1.9],
        [-0.1 * k, 1.74],
        [0, 1.6],
      ],
      8,
    ),
  ] as P[];
  f.stamp(poly(leaf), around(leaf), { h: bevel(0.1), base: 0.5, dif: 0.5, rim: 0.95, gap: 0.03 });
  return f;
}
export function verdict(): Drawn {
  const out: Parameters<typeof done>[0] = {};
  thing(out, "hammers", hammers, { glow: [0.45, 0.7], steps: 18 });
  thing(out, "balance", balance, { glow: null, steps: 18 });
  // Twenty-four rays, every second one longer.
  out.rays = {
    p: px(256, (_x, _y, r, a) => {
      const i = Math.round(a / 15);
      const top = i % 2 ? 1.98 : 2.18;
      const u = (r - 1.2) / (top - 1.2);
      if (u < 0 || u > 1) return 0;
      const w = 0.045 * Math.sin(Math.PI * Math.min(1, 0.15 + u * 0.85)) ** 1.2;
      const off = Math.abs(a - i * 15) * D * r;
      return Math.exp(-((off / (w * 0.6 + 0.002)) ** 2)) * ss(0, 0.2, u);
    }),
    steps: 18,
  };
  // What lets the rays out: one strong beam and two weaker ones behind it.
  out.strike = {
    p: px(64, (_x, _y, r, a) => {
      const one = (at: number, w: number) => {
        const d = Math.abs(((((a - at) % 360) + 540) % 360) - 180);
        return d < w ? 0.5 + 0.5 * Math.cos((d / w) * Math.PI) : 0;
      };
      return r < 2.2
        ? Math.min(1, 0.16 + one(0, 34) + 0.75 * one(130, 28) + 0.6 * one(235, 24))
        : 0;
    }),
  };
  out.halo = {
    p: px(
      64,
      (_x, _y, r) =>
        (0.8 * Math.exp(-(((r - 1.25) / 0.25) ** 2)) +
          0.35 * Math.exp(-(((r - 1.7) / 0.35) ** 2))) *
        (1 - ss(1.85, 2.17, r)),
    ),
  };
  out.wedge = { p: wedge(18, 50, 0.25) };
  out.spark = { p: flare(56, { v: 0.98, h: 0.55, tilt: 0, x: 0.45, motes: 4 }) };
  return done(out);
}
