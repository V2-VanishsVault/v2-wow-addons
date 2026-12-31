// Destruction warlock: a disk of dark stone, broken by heat, and three claws of fire that reach in from its rim.
import { curve, type Drawn, type P, pol, rnd, ss } from "./light.ts";
import { type Cut, fbm, flare, half, noise, px, wedge } from "./martial-kit.ts";
import { around, done, outline, poly, Relief, steps, thing } from "./relief-kit.ts";

type Seed = { p: P; out: number; rise: number };
function seeds(): Seed[] {
  const g = rnd(97);
  const all: Seed[] = [];
  for (const [r, n] of [
    [1.12, 13],
    [1.47, 15],
    [1.8, 19],
  ] as const)
    for (let i = 0; i < n; i++)
      all.push({
        p: pol(r + 0.16 * (g() - 0.5), ((i + 0.75 * (g() - 0.5)) * 360) / n + r * 40),
        out: r > 1.7 ? g() : 0,
        rise: g(),
      });
  return all;
}
const SEEDS = seeds();
/** The nearest stone, and the distance to the crack beside it. */
function stone(x: number, y: number) {
  const X = x + 0.05 * (fbm(x * 5, y * 5, 3) - 0.5) * 2;
  const Y = y + 0.05 * (fbm(x * 5 + 40, y * 5, 3) - 0.5) * 2;
  let a = 9;
  let b = 9;
  let A = SEEDS[0];
  let B = SEEDS[0];
  for (const s of SEEDS) {
    const d = (X - s.p[0]) ** 2 + (Y - s.p[1]) ** 2;
    if (d < a) {
      b = a;
      B = A;
      a = d;
      A = s;
    } else if (d < b) {
      b = d;
      B = s;
    }
  }
  const l = Math.hypot(A.p[0] - B.p[0], A.p[1] - B.p[1]) || 1;
  return { s: A, d: (b - a) / 2 / l };
}
/** Where the disk ends: ragged, as each stone at the rim has broken off its own way. */
const rim = (x: number, y: number, s: Seed) =>
  Math.hypot(x, y) - (1.8 + 0.13 * s.out + 0.05 * (noise(x * 7, y * 7) - 0.5));
function disk(c: Cut) {
  const f = new Relief(c);
  const S = c.lvl === 2;
  const wide = S ? 0.03 : 0.017;
  f.stamp(
    (x, y) => {
      const r = Math.hypot(x, y);
      if (r < 0.95 || r > 2.05) return 1;
      const { s, d } = stone(x, y);
      return Math.max(wide * (0.5 + s.rise) - d, rim(x, y, s));
    },
    null,
    {
      h: (d, x, y) =>
        Math.min(0.045, Math.max(0, -d)) * 1.1 + (S ? 0 : 0.03 * fbm(x * 11, y * 11, 4)),
      base: 0.07,
      dif: 0.42,
      spec: 0.1,
      rim: 0.1,
      rw: 0.02,
      tone: (_d, x, y) => 0.5 + 0.9 * fbm(x * 3 + 7, y * 3, 3),
      body: 1,
    },
  );
  return f;
}
/** The heat in the cracks, stronger near the portrait and in some places. */
function cracks(c: Cut) {
  const f = new Relief(c);
  const S = c.lvl === 2;
  const w = S ? 0.022 : c.lvl ? 0.013 : 0.0105;
  const L = f.light;
  L.d = px(L.n, (x, y, r) => {
    if (r < 0.95 || r > 2) return 0;
    const { s, d } = stone(x, y);
    const e = rim(x, y, s);
    if (e > 0.01) return 0;
    const hot = 0.3 + 0.9 * ss(0.35, 0.62, fbm(x * 1.6 + 3, y * 1.6 + 1, 3));
    const line = Math.exp(-((d / (w * (0.7 + 0.8 * hot))) ** 2));
    return Math.min(1, hot * (line + 0.22 * Math.exp(-d / 0.035))) * ss(0, 0.05, -e);
  }).d;
  return f;
}
/** One claw: a hooked talon of flame, its root outside, its point close to the portrait. */
function claws(c: Cut) {
  const f = new Relief(c);
  const S = c.lvl === 2;
  for (let i = 0; i < 3; i++) {
    const a = i * 120 + 8;
    const mid = (u: number): P =>
      pol(
        1.93 + 0.08 * Math.sin(u * Math.PI) - 0.86 * ss(0.1, 1.06, u) * u ** 0.5,
        a - 38 + 88 * u ** 0.9,
      );
    const q = outline(
      steps(44, mid),
      (u) => 0.19 * (1 - u) ** 0.7 * ss(-0.03, 0.26, u) + 0.002,
      (u) => 0.2 * (1 - u) ** 0.75 * ss(-0.03, 0.26, u) + 0.002,
    );
    // Flames torn back from its outer edge.
    for (let j = 0; j < (S ? 3 : 7); j++) {
      const u = S ? 0.12 + j * 0.2 : 0.04 + j * 0.105;
      const p = mid(u);
      const r = Math.hypot(...p);
      const deg = (Math.atan2(p[0], p[1]) * 180) / Math.PI;
      const long = (0.3 - 0.16 * u) * (0.75 + 0.5 * noise(j * 3.1, i * 7.7));
      const lick = outline(
        curve(
          [
            pol(r + 0.02, deg + 6),
            pol(r + 0.1 + long * 0.32, deg - 4),
            pol(Math.min(2.14, r + 0.16 + long * 0.75), deg - 14 - 26 * long),
          ],
          10,
        ),
        (t) => (S ? 0.085 : 0.065) * (1 - t) ** 0.8 * ss(-0.02, 0.3, t),
      );
      f.stamp(poly(lick), around(lick), {
        base: 0.32,
        rim: 0.8,
        rw: 0.011,
        gap: 0.012,
        body: 0.95,
      });
    }
    f.stamp(poly(q), around(q), {
      h: (d) => Math.min(0.09, Math.max(0, -d)) * 1.1,
      base: 0.26,
      dif: 0.55,
      rim: 0.85,
      rw: 0.014,
      gap: 0.035,
      tone: (d, x, y) => {
        const flow = fbm(
          Math.hypot(x, y) * 8 + 2 * Math.sin(Math.atan2(x, y) * 3),
          Math.sin(Math.atan2(x, y)) * 4,
          3,
        );
        return S ? 1.1 : 0.1 + 1.7 * flow ** 2 + 0.8 * Math.exp(d / 0.03);
      },
    });
    if (!S)
      for (const s of [0.3, -0.35])
        f.line(
          steps(30, (u) => {
            const p = mid(0.1 + 0.82 * u);
            const r = Math.hypot(...p) + s * 0.17 * (1 - u) ** 0.8;
            return pol(r, (Math.atan2(p[0], p[1]) * 180) / Math.PI);
          }),
          (u) => 0.016 * Math.sin(Math.PI * u) + 0.002,
          0.95,
        );
  }
  return f;
}
/** Ash: small torn flecks. */
function ash(c: Cut) {
  const f = new Relief(c);
  const g = rnd(19);
  for (let i = 0; i < 60; i++) {
    const p = pol(1.25 + 0.92 * g() ** 0.7, g() * 360);
    const s = 0.01 + 0.022 * g() ** 2;
    const q = Array.from({ length: 5 }, (_, j): P => {
      const [x, y] = pol(s * (0.5 + g()), j * 72 + 40 * g());
      return [p[0] + x, p[1] + y * 0.7];
    });
    f.stamp(poly(q), around(q, 0.03), { base: 0.45 + 0.5 * g() });
  }
  return f;
}
export function cinderfall(): Drawn {
  const out: Parameters<typeof done>[0] = {};
  thing(out, "disk", disk, { glow: null, steps: 9, large: 256 });
  thing(out, "cracks", cracks, { glow: [1, 0.9], steps: 11, body: false });
  thing(out, "claws", claws, { glow: null, steps: 14 });
  out.ash = { p: half(ash({ size: 256, lvl: 0, b: 1.2 }).light.down(2)), steps: 10 };
  out.halo = {
    p: px(
      64,
      (x, y, r) =>
        Math.exp(-(((r - 1.6) / 0.4) ** 2)) *
        (0.5 + 0.7 * fbm(x * 1.8, y * 1.8)) *
        (1 - ss(1.85, 2.17, r)),
    ),
  };
  out.wedge = { p: wedge(22, 80, 0.3) };
  out.veil = {
    p: px(128, (x, y, r) =>
      r < 2.19 ? 0.35 + 0.65 * ss(0.38, 0.6, fbm(x * 1.3 + 14, y * 1.3 + 2)) : 0,
    ),
    steps: 26,
  };
  out.ember = { p: flare(48, { v: 0.8, h: 0.4, tilt: -14, motes: 9 }) };
  return done(out);
}
