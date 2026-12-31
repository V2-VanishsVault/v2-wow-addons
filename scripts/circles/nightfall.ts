// Subtlety rogue: a hood of smoke that is open at the bottom, a crescent of small knives, and fading footprints.
import { curve, D, type Drawn, pol, rnd, ss } from "./light.ts";
import { type Cut, fbm, flare, noise, px, wedge } from "./martial-kit.ts";
import { around, bevel, done, frame, outline, poly, Relief, steps, thing } from "./relief-kit.ts";

const angle = (x: number, y: number) => Math.atan2(x, y) / D;
/** How far out the hood reaches: a peak that has slipped to one side, shoulders, and ends that run out. */
function crown(a: number) {
  const s = Math.abs(a);
  const peak = 0.3 * Math.exp(-Math.abs(a + 7) / 15) + 0.1 * Math.exp(-(((a + 4) / 34) ** 2));
  return 1.74 + peak + 0.1 * ss(45, 105, s) - 0.42 * ss(112, 158, s);
}
const brow = (a: number) => 1.03 + 0.1 * Math.exp(-((a / 26) ** 2));
/** How much of the cloth, from the face outward, is the dark inside. */
const LINING = 0.24;
function hood(c: Cut) {
  const f = new Relief(c, "top");
  const S = c.lvl === 2;
  const smoke = (x: number, y: number) => fbm(x * 2.6 + 3, y * 2.6 + 9, 4) - 0.5;
  f.stamp(
    (x, y) => {
      const r = Math.hypot(x, y);
      if (r < 0.9) return 1;
      const a = angle(x, y);
      const n = smoke(x, y);
      const torn = 0.1 + 0.34 * ss(85, 150, Math.abs(a));
      const end = (Math.abs(a) - 146 - 22 * n) * 0.02;
      return Math.max(r - crown(a) - n * torn, brow(a) - r, end);
    },
    null,
    {
      // Folds: they start at the peak and run down along both sides, and the cloth turns in round the face.
      h: (d, x, y) => {
        const a = angle(x, y);
        const s = Math.abs(a + 5);
        const t = (Math.hypot(x, y) - brow(a)) / (crown(a) - brow(a));
        const n = smoke(x, y);
        const w = t * (1 + 0.004 * s) + 0.3 * n;
        const fold = 0.5 + 0.5 * Math.sin(w * (S ? 10 : 19) + 1.3 * Math.sin(s * 0.045));
        return Math.min(0.05, Math.max(0, -d)) * 0.7 + 0.075 * fold ** 2 * ss(LINING, 0.45, t);
      },
      base: 0.12,
      dif: 0.75,
      rim: 0.4,
      rw: 0.012,
      tone: (_d, x, y) => {
        const a = angle(x, y);
        const t = (Math.hypot(x, y) - brow(a)) / (crown(a) - brow(a));
        const wisp = 0.6 + 0.9 * fbm(x * 3.5 + 3, y * 3.5, 3);
        // Dark inside the hood: only a few creases catch light there.
        const inside = 0.22 + 0.25 * noise(a * 0.45, 3);
        return wisp * (inside + (1 - inside) * ss(LINING, LINING + 0.06, t));
      },
      body: (_d, x, y) => 1 - 0.6 * ss(108, 156, Math.abs(angle(x, y)) + 26 * smoke(x, y)),
    },
  );
  // The hem round the face, thick, with a stitched line behind it.
  const at = (t: number) => (u: number) => {
    const a = -132 + 264 * u;
    return brow(a) + t * (crown(a) - brow(a));
  };
  f.arc(at(LINING), -132, 132, (u) => 0.04 * Math.sin(Math.PI * u) ** 0.5 + 0.004, 1, { body: 1 });
  if (!S)
    for (let i = 0; i < 58; i++) {
      const u = 0.05 + (0.9 * i) / 58;
      const r = at(LINING + 0.075)(u);
      f.arc(r, -132 + 264 * u, -132 + 264 * u + 2.6, 0.009, 0.75);
    }
  // The seam from the peak to the brow.
  if (!S)
    f.line(
      curve([pol(2.08, -7), pol(1.8, -5), pol(1.45, -1.5), pol(1.18, 0)], 12),
      (u) => 0.018 * Math.sin(Math.PI * u) + 0.003,
      0.8,
    );
  // Smoke that curls away from both ends.
  const g = rnd(3);
  // Wisps that come off the cloth and trail down behind it.
  if (!S)
    for (let j = 0; j < 22; j++) {
      const s = j % 2 ? 1 : -1;
      const a = s * (22 + 5 * j + 7 * g());
      const r = crown(a) - 0.05;
      const l = s * (15 + 16 * g());
      const up = 0.06 + 0.12 * g();
      const q = steps(24, (u) =>
        pol(Math.min(2.14, r + up * Math.sin(u * 2.2) - 0.05 * u ** 3), a + l * u),
      );
      f.line(
        q,
        (u) => 0.06 * (1 - u) ** 0.9 + 0.003,
        (u) => 0.4 * (1 - 0.5 * u),
        { body: 1.6 },
      );
    }
  for (const s of [1, -1])
    for (let j = 0; j < (S ? 2 : 6); j++) {
      const a = 118 + j * (S ? 16 : 7);
      const r = 1.22 + 0.5 * g();
      const l = 18 + 22 * g();
      // A curl: it runs on along the ring and winds in at its end.
      const q = steps(30, (u) => {
        const t = Math.max(0, u - 0.55) * 11;
        const w = 0.075 * (1 - 0.45 * Math.max(0, u - 0.55));
        return pol(
          r + 0.09 * u - w * (1 - Math.cos(t)) * 0.8,
          s * (a + l * Math.min(u, 0.55) * 1.5 + (w * Math.sin(t) * 34) / r),
        );
      });
      f.line(
        q,
        (u) => 0.03 * (1 - u) ** 0.7 + 0.003,
        (u) => 0.55 * (1 - u * 0.4),
        { body: 0.8 },
      );
    }
  return f;
}
/** Nine throwing knives in a crescent, points outward, the longest in the middle. */
export const KNIVES = Array.from({ length: 9 }, (_, i) => {
  const t = (i - 4) / 4;
  return { deg: 180 + 74 * t, r1: 1.72 + 0.4 * (1 - t * t), w: 0.055 + 0.03 * (1 - t * t) };
});
function knives(c: Cut) {
  const f = new Relief(c);
  const S = c.lvl === 2;
  for (const [i, o] of KNIVES.entries()) {
    if (S && i % 2) continue;
    const F = frame(0, o.deg);
    const w = o.w * (S ? 1.7 : 1);
    const r0 = 1.3;
    const m = r0 + (o.r1 - r0) * 0.38;
    const q = [F(-w * 0.45, r0 + 0.02), F(-w, m), F(0, o.r1), F(w, m), F(w * 0.45, r0 + 0.02)];
    const grip = outline([F(0, 1.12), F(0, r0 + 0.03)], () => w * 0.3);
    f.stamp(poly(grip), around(grip), { h: bevel(0.02), base: 0.3, rim: 0.7, rw: 0.008 });
    f.stamp(poly(q), around(q), {
      h: bevel(0.2, 0.8),
      base: 0.36,
      dif: 0.7,
      spec: 0.2,
      rim: 1,
      rw: 0.011,
      gap: 0.03,
    });
    if (!S) {
      f.stamp(
        (x, y) => Math.abs(Math.hypot(x - F(0, 1.1)[0], y - F(0, 1.1)[1]) - 0.034) - 0.011,
        [...F(0, 1.1), 0.08],
        { base: 0.85 },
      );
      f.line([F(-w * 0.62, r0 + 0.035), F(w * 0.62, r0 + 0.035)], 0.022, 1, { body: 1 });
    }
  }
  return f;
}
/** Footprints of soft boots, left and right in turn. The ones behind have nearly gone. */
function steps_(c: Cut) {
  const f = new Relief(c);
  const n = 17;
  for (let i = 0; i < n; i++) {
    const a = (i / n) ** 1.2;
    const F = frame(2.0, i * 19);
    const s = i % 2 ? 0.062 : -0.062;
    const k = 0.95;
    const sole = curve(
      [
        [0.0, -0.045],
        [0.06, -0.05],
        [0.115, -0.018],
        [0.1, 0.03],
        [0.04, 0.036],
        [-0.02, 0.022],
        [0, -0.045],
      ].map(([x, y]) => F(k * x, s + k * y * (i % 2 ? 1 : -1))),
      6,
    );
    const heel = steps(12, (u) =>
      F(
        k * (-0.072 + 0.035 * Math.cos(u * 2 * Math.PI)),
        s + k * 0.028 * Math.sin(u * 2 * Math.PI),
      ),
    );
    for (const q of [sole, heel])
      f.stamp(poly(q), around(q), {
        base: 0.75 * a,
        rim: 0.25 * a,
        tone: (_d, x, y) => 0.7 + 0.5 * noise(x * 40, y * 40),
      });
  }
  return f;
}
export function nightfall(): Drawn {
  const out: Parameters<typeof done>[0] = {};
  thing(out, "hood", hood, { glow: [0.3, 0.6], steps: 16 });
  thing(out, "knives", knives, { glow: [0.7, 0.9], steps: 16 });
  out.prints = { p: steps_({ size: 256, lvl: 0, b: 1 }).light.down(4), steps: 14 };
  out.smoke = {
    p: px(128, (x, y, r, a) => {
      const wx = fbm(x * 1.6 + 5, y * 1.6);
      const wy = fbm(x * 1.6, y * 1.6 + 7);
      const v = ss(0.36, 0.7, fbm(x * 2.2 + 2.6 * wx, y * 2.2 + 2.6 * wy, 4));
      return (
        v * ss(0.95, 1.2, r) * (1 - ss(1.6, 2.17, r)) * (0.65 + 0.35 * ss(90, 160, Math.abs(a)))
      );
    }),
    steps: 40,
  };
  out.wedge = { p: wedge(18, 44, 0.2) };
  out.veil = {
    p: px(128, (x, y, r) =>
      r < 2.19 ? 0.4 + 0.6 * ss(0.38, 0.62, fbm(x * 1.4 + 21, y * 1.4 + 6)) : 0,
    ),
    steps: 26,
  };
  out.spark = { p: flare(48, { v: 0.95, h: 0.3, tilt: 0, motes: 2 }) };
  return done(out);
}
