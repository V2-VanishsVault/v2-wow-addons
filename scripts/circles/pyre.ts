// Fire mage: a ring of flames that all lean one way, and a salamander coiled inside it.
import { curve, D, type Drawn, type P, pol, rnd, ss } from "./light.ts";
import { type Cut, fbm, flare, px, wedge } from "./martial-kit.ts";
import { around, done, poly, Relief, ribbon, steps, thing } from "./relief-kit.ts";

const angle = (x: number, y: number) => Math.atan2(x, y) / D;
const apart = (a: number, b: number) => ((((a - b) % 360) + 540) % 360) - 180;
type Tongue = { deg: number; high: number; wide: number };
/** One sheet of fire: hollow-sided tongues on a ring, all blown clockwise. Gives the distance to its edge. */
function sheet(all: Tongue[], foot: number, blown: number, seed: number) {
  const over = (x: number, y: number) => {
    const wx = x + 0.075 * (fbm(x * 3.4 + seed, y * 3.4, 3) - 0.5) * 2;
    const wy = y + 0.075 * (fbm(x * 3.4, y * 3.4 + seed, 3) - 0.5) * 2;
    const r = Math.hypot(wx, wy);
    // The higher, the farther it is blown along, and it curls at the tip.
    const up = Math.max(0, r - foot);
    const a = angle(wx, wy) - blown * up ** 1.25 - 5 * Math.sin(up * 9 + seed);
    let top = 0;
    for (const t of all) {
      const d = Math.abs(apart(a, t.deg)) / t.wide;
      if (d < 1) top = Math.max(top, t.high * (1 - d) ** 1.55);
    }
    return r - foot - top;
  };
  return (x: number, y: number) => {
    const r = Math.hypot(x, y);
    if (r < 1.02 || r > 2.18) return 1;
    const f = over(x, y);
    if (f > 0.5) return f;
    const e = 0.004;
    const gx = (over(x + e, y) - f) / e;
    const gy = (over(x, y + e) - f) / e;
    return f / Math.max(1, Math.hypot(gx, gy));
  };
}
function flames(c: Cut) {
  const f = new Relief(c);
  const S = c.lvl === 2;
  const tongues = (seed: number, n: number, high: number, wide: number): Tongue[] => {
    const g = rnd(seed);
    return Array.from({ length: n }, (_, i) => ({
      deg: (i * 360) / n + (g() - 0.5) * 8,
      high: high * (i % 3 === 0 ? 1 : i % 3 === 1 ? 0.55 : 0.8) * (0.92 + 0.16 * g()),
      wide: wide * (0.9 + 0.3 * g()),
    }));
  };
  const n = S ? 12 : 15;
  const all = tongues(41, n, 0.78, S ? 21 : 17);
  // The outer sheet is dark inside with a burning edge, the next one brighter, and the heart nearly white.
  f.stamp(sheet(all, 1.3, 52, 3), null, {
    base: 0.13,
    tone: (_d, x, y) => 0.5 + 1.1 * fbm(x * 5, y * 5, 3),
    rim: 0.95,
    rw: 0.017,
    body: 1,
  });
  f.stamp(sheet(tongues(8, n, 0.47, S ? 17 : 14), 1.3, 50, 11), null, {
    base: 0.42,
    tone: (_d, x, y) => 1.35 - 0.6 * ss(1.35, 1.75, Math.hypot(x, y)),
    rim: S ? 0 : 0.4,
    rw: 0.012,
  });
  f.stamp(sheet(tongues(77, n, 0.25, S ? 14 : 12), 1.3, 46, 29), null, { base: 0.9 });
  // What has torn loose.
  const g = rnd(5);
  if (!S)
    for (const t of all) {
      if (t.high < 0.66) continue;
      const r = 1.93 + 0.08 * g();
      const a = t.deg + 52 * (r - 1.3) ** 1.25 + 14;
      const q = curve([pol(r, a), pol(r + 0.05, a + 2.5), pol(r + 0.14, a + 9)], 8);
      f.line(q, (u) => 0.045 * Math.sin(Math.PI * Math.min(1, u * 0.8 + 0.2)) + 0.002, 0.95, {
        body: 1,
      });
    }
  return f.fade((_x, _y, r) => ss(1.3, 1.45, r));
}

/** The salamander's middle line, from the tip of its tail to its nose. */
const back = (u: number): P =>
  pol(
    1.225 + 0.05 * Math.sin(u * Math.PI * 7) * (1 - 0.35 * u) + 0.12 * (1 - u) ** 4,
    -160 + 300 * u,
  );
const thick = (u: number) =>
  u < 0.5
    ? 0.01 + 0.07 * ss(0, 0.5, u)
    : u < 0.86
      ? 0.08 + 0.03 * Math.sin((Math.PI * (u - 0.5)) / 0.36)
      : 0.08 - 0.018 * ss(0.86, 0.93, u);
function salamander(c: Cut) {
  const f = new Relief(c);
  const S = c.lvl === 2;
  const k = S ? 1.25 : 1;
  const leg = (u: number, side: 1 | -1, forward: number) => {
    const p = back(u);
    const deg = (Math.atan2(p[0], p[1]) * 180) / Math.PI;
    const r = Math.hypot(...p);
    const F = (a: number, o: number): P => pol(r + side * o, deg + a * forward);
    const q = curve([F(0, 0.05), F(6, 0.14), F(4, 0.23)], 8);
    f.stamp(
      ribbon(q, (t) => k * (0.04 - 0.013 * t)),
      around(q, 0.12),
      {
        h: (d) => Math.sqrt(Math.max(0, -d)) * 0.16,
        base: 0.3,
        rim: 0.7,
        rw: 0.01,
        gap: 0.02,
      },
    );
    if (!S)
      for (const toe of [-3.4, -0.6, 2.2, 4.6])
        f.line([F(4, 0.225), F(4 + toe, 0.29 - 0.0016 * toe * toe)], 0.02, 0.95, {
          body: 1,
        });
  };
  for (const side of [1, -1] as const) {
    leg(0.57, side, -1);
    leg(0.83, side, 1);
  }
  const q = steps(120, back);
  const w = (u: number) => thick(u) * k;
  f.stamp(ribbon(q, w), [0, 0, 1.5], {
    h: (d, _x, _y, u) => {
      const t = Math.min(1, -d / Math.max(0.012, w(u)));
      return w(u) * Math.sqrt(Math.max(0, 1 - (1 - t) ** 2)) * 0.8;
    },
    base: 0.15,
    dif: 0.7,
    rim: 0.75,
    rw: 0.009,
    gap: 0.025,
    tone: (_d, _x, _y, u, v) => {
      if (S) return 1.2;
      // Spots in two rows, as a fire salamander has them.
      const s = Math.sin(u * 150 + (v > 0 ? 0 : 1.9));
      const spot = ss(0.25, 0.6, s) * (1 - ss(0.02, 0.05, Math.abs(Math.abs(v) - 0.04)));
      return 0.75 + 3.6 * spot * ss(0.12, 0.3, u);
    },
  });
  // The head: broad, with a blunt nose and round eyes.
  const nose = back(1);
  const deg = (Math.atan2(nose[0], nose[1]) * 180) / Math.PI;
  const r0 = Math.hypot(...nose);
  const H = (a: number, o: number): P => pol(r0 + o * k * 1.3, deg + a * k * 1.3);
  const head = curve(
    [
      H(-4.5, 0.045),
      H(-1, 0.09),
      H(3, 0.082),
      H(7, 0.045),
      H(8.6, 0),
      H(7, -0.045),
      H(3, -0.082),
      H(-1, -0.09),
      H(-4.5, -0.045),
    ],
    6,
  );
  f.stamp(poly(head), around(head), {
    h: (d) => Math.min(0.06, Math.sqrt(Math.max(0, -d)) * 0.2),
    base: 0.36,
    rim: 0.9,
    rw: 0.01,
    gap: 0.02,
  });
  for (const s of [1, -1]) {
    f.dot(H(1.8, s * 0.058), S ? 0.05 : 0.026, 1, 1);
    if (!S) f.line([H(1.9, s * 0.058), H(2.1, s * 0.058)], 0.018, 1, { erase: true });
  }
  return f;
}
/** Embers in the air, more of them close to the flames. */
function embers(c: Cut) {
  const f = new Relief(c);
  const g = rnd(7);
  for (let i = 0; i < 70; i++) {
    const r = 1.5 + 0.66 * g() ** 0.8;
    const a = g() * 360;
    const s = 0.008 + 0.016 * g() ** 3;
    f.line([pol(r, a), pol(r + s * (1 + 3 * g()), a + 1.5)], s * 1.7, 0.5 + 0.5 * g());
  }
  return f;
}
export function pyre(): Drawn {
  const out: Parameters<typeof done>[0] = {};
  thing(out, "flames", flames, { glow: [0.55, 0.75], steps: 18 });
  thing(out, "beast", salamander, { glow: null });
  out.embers = { p: embers({ size: 256, lvl: 0, b: 1.2 }).light.down(4), steps: 12 };
  out.halo = {
    p: px(
      64,
      (x, y, r) =>
        Math.exp(-(((r - 1.4) / 0.36) ** 2)) *
        (0.6 + 0.6 * fbm(x * 2.2, y * 2.2)) *
        (1 - ss(1.85, 2.17, r)),
    ),
  };
  out.wedge = { p: wedge(20, 70, 0.3) };
  out.veil = {
    p: px(128, (x, y, r) =>
      r < 2.19 ? 0.3 + 0.7 * ss(0.36, 0.62, fbm(x * 1.7 + 4, y * 1.7 + 8)) : 0,
    ),
    steps: 26,
  };
  out.ember = { p: flare(48, { v: 0.9, h: 0.42, tilt: 8, motes: 7 }) };
  return done(out);
}
