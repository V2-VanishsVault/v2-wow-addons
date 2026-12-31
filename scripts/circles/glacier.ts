// Frost mage: a snow crystal of six broken arms on a six-sided frame of ice, with splinters that point outward.
import { type Drawn, type P, pol, rnd, ss } from "./light.ts";
import { type Cut, fbm, flare, px, wedge } from "./martial-kit.ts";
import { around, bevel, done, frame, poly, Relief, steps, thing } from "./relief-kit.ts";

/** A long prism from a to b with a point at its end, cut like glass: one side of its ridge bright, one dark. */
function prism(
  f: Relief,
  F: (x: number, y: number) => P,
  a: P,
  b: P,
  w: number,
  o: { broken?: number; base?: number; gap?: number; sharp?: number } = {},
) {
  const l = Math.hypot(b[0] - a[0], b[1] - a[1]);
  const ux = (b[0] - a[0]) / l;
  const uy = (b[1] - a[1]) / l;
  const Q = (s: number, t: number) => F(a[0] + ux * s - uy * t, a[1] + uy * s + ux * t);
  const tip = o.sharp ?? 2.2;
  const q = o.broken
    ? [
        Q(0, -w),
        Q(l * 0.94, -w),
        Q(l * 0.86, -w * 0.4),
        Q(l, w * 0.05),
        Q(l * 0.9, w * 0.45),
        Q(l * 1.03, w),
        Q(0, w),
      ]
    : [Q(0, -w * 0.8), Q(l - w * tip, -w), Q(l, 0), Q(l - w * tip * 1.25, w), Q(0, w * 0.8)];
  f.stamp(poly(q), around(q), {
    h: bevel(w * 2, 0.9),
    base: o.base ?? 0.26,
    dif: 0.62,
    spec: 0.25,
    rim: 0.85,
    rw: 0.0095,
    gap: o.gap ?? 0.02,
    tone: (_d, x, y) => 0.75 + 0.5 * fbm(x * 9, y * 9, 3),
    body: 0.8,
  });
}
function crystal(c: Cut) {
  const f = new Relief(c);
  const S = c.lvl === 2;
  const k = S ? 1.35 : 1;
  const g = rnd(23);
  // The frame: a hexagon of ice, its corners under the arms.
  for (let i = 0; i < 6; i++) {
    const a = pol(1.36, i * 60);
    const b = pol(1.36, i * 60 + 60);
    prism(f, (x, y) => [x, y], a, b, 0.05 * k, { sharp: 0.1, base: 0.18 });
  }
  for (let i = 0; i < 6; i++) {
    const F = frame(0, i * 60);
    // Side arms, longest in the middle. Some have snapped off.
    for (const [y, l, w] of S
      ? [[1.55, 0.42, 0.062]]
      : [
          [1.36, 0.2, 0.034],
          [1.55, 0.4, 0.04],
          [1.76, 0.27, 0.034],
          [1.92, 0.13, 0.024],
        ])
      for (const s of [1, -1]) {
        const snapped = !S && g() < 0.24;
        const L = l * (snapped ? 0.55 : 0.94 + 0.12 * g());
        const t = 58 * (Math.PI / 180);
        prism(f, F, [0, y], [s * L * Math.sin(t), y + L * Math.cos(t)], w * k, {
          broken: snapped ? 1 : 0,
        });
        if (!S && l > 0.35 && !snapped) {
          const m: P = [s * L * 0.55 * Math.sin(t), y + L * 0.55 * Math.cos(t)];
          prism(f, F, m, [m[0], m[1] + 0.15], 0.02);
          prism(f, F, m, [m[0] + s * 0.13, m[1] - 0.07], 0.018);
        }
      }
    const broken = i === 2 || i === 5;
    prism(f, F, [0, 1.03], [0, broken ? 1.98 : 2.15], 0.066 * k, { gap: 0.026, broken: +broken });
    if (broken && !S) prism(f, F, [0.035, 2.05], [0.075, 2.16], 0.028, { sharp: 1.6 });
    // A cut stone where frame and arm meet.
    const q = steps(6, (u) =>
      F(0.115 * k * Math.sin(u * 2 * Math.PI), 1.36 + 0.13 * k * Math.cos(u * 2 * Math.PI)),
    ).slice(0, 6);
    f.stamp(poly(q), around(q), {
      h: bevel(0.05, 1),
      base: 0.42,
      dif: 0.6,
      rim: 0.9,
      rw: 0.01,
      gap: 0.03,
    });
  }
  return f;
}
/** Splinters that grow outward from the frame, between the arms. */
function splinters(c: Cut) {
  const f = new Relief(c);
  const S = c.lvl === 2;
  const g = rnd(5);
  const fan = S ? [-13, 0, 13] : [-19, -13.5, -8, -3, 2.5, 8, 13.5, 19];
  for (let i = 0; i < 6; i++)
    for (const [n, a] of [...fan.entries()].sort((p, q) => Math.abs(q[1]) - Math.abs(p[1]))) {
      const F = frame(0, i * 60 + 30 + a + (S ? 0 : 2 * (g() - 0.5)));
      const mid = 1 - Math.abs(a) / 26;
      const top = 1.36 + (0.2 + 0.38 * mid) * (S ? 1 : 0.72 + 0.5 * g());
      prism(
        f,
        F,
        [0, 1.14],
        [(n % 2 ? 0.02 : -0.02) + a * 0.002, top],
        (S ? 0.075 : 0.038) * (0.8 + 0.4 * g()),
        {
          sharp: 3.4,
          base: 0.12,
        },
      );
    }
  return f;
}
/** Small flakes of our own, far out. */
function flakes(c: Cut) {
  const f = new Relief(c);
  const g = rnd(61);
  for (let i = 0; i < 17; i++) {
    const p = pol(1.62 + 0.46 * g(), i * 21.2 + 9 * g());
    const r = 0.03 + 0.045 * g();
    const t = g() * 60;
    const a = 0.55 + 0.45 * g();
    for (let j = 0; j < 6; j++) {
      const [x, y] = pol(r, t + j * 60);
      f.line([p, [p[0] + x, p[1] + y]], 0.009, a);
      const m: P = [p[0] + x * 0.6, p[1] + y * 0.6];
      for (const s of [38, -38]) {
        const [u, v] = pol(r * 0.42, t + j * 60 + s);
        f.line([m, [m[0] + u, m[1] + v]], 0.006, a);
      }
    }
  }
  for (let i = 0; i < 40; i++) f.dot(pol(1.45 + 0.68 * g(), g() * 360), 0.006 + 0.008 * g(), 0.8);
  return f;
}
export function glacier(): Drawn {
  const out: Parameters<typeof done>[0] = {};
  thing(out, "crystal", crystal, { glow: [0.6, 0.8], steps: 18 });
  thing(out, "splinters", splinters, { glow: null, steps: 14 });
  out.flakes = { p: flakes({ size: 256, lvl: 0, b: 1.2 }).light.down(4), steps: 12 };
  out.halo = {
    p: px(
      64,
      (_x, _y, r) =>
        (0.8 * Math.exp(-(((r - 1.3) / 0.3) ** 2)) + 0.3 * Math.exp(-(((r - 1.75) / 0.3) ** 2))) *
        (1 - ss(1.85, 2.17, r)),
    ),
  };
  out.wedge = { p: wedge(26, 40, 0.25) };
  out.spark = { p: flare(48, { v: 0.95, h: 0.95, tilt: 0, x: 0.55 }) };
  return done(out);
}
