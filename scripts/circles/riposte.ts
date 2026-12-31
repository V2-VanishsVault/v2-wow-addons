// Combat rogue: two curved swords that turn against each other over the edge of a coin.
import { curve, type Drawn, type P, pol, ss } from "./light.ts";
import { type Cut, flare, noise, px, wedge } from "./martial-kit.ts";
import {
  around,
  band,
  bevel,
  done,
  outline,
  poly,
  Relief,
  ribbon,
  round,
  steps,
  thing,
} from "./relief-kit.ts";

/** The sword's back, from the guard (u = 0) to the point, clockwise over the top of the ring. */
const spine = (u: number): P =>
  pol(
    1.74 - 0.27 * Math.sin(Math.PI * Math.min(1, u * 0.92)) ** 1.2 + 0.42 * u ** 3.2,
    -98 + 142 * u,
  );
function sabre(c: Cut) {
  const f = new Relief(c);
  const S = c.lvl === 2;
  const k = S ? 1.3 : 1;
  // Steel left in the air behind it: arcs that thin out.
  for (const [r, a0, a1, w, a] of [
    [1.95, -150, -20, 0.02, 0.5],
    [2.08, -110, 8, 0.012, 0.42],
    [2.14, -60, 30, 0.01, 0.4],
    [1.82, -138, -62, 0.01, 0.45],
  ] as const)
    if (!S || w > 0.015)
      f.arc(
        r,
        a0,
        a1,
        (u) => w * u ** 0.8 * (1 - u ** 8) + 0.002,
        (u) => a * u,
      );
  const back = steps(60, spine);
  const wide = (u: number) =>
    k * (0.12 + 0.1 * ss(0.3, 0.8, u)) * (u > 0.8 ? Math.max(0, 1 - ((u - 0.8) / 0.2) ** 1.8) : 1);
  const shape = outline(
    back,
    wide,
    (u) => 0.075 * k * (u > 0.8 ? 1 - ((u - 0.8) / 0.2) ** 2.4 : 1),
  );
  const mid = ribbon(back, () => 0);
  f.stamp(poly(shape), [0, 0, 2.18], {
    // Flat along the back, then ground down to the edge on the outside.
    h: (d) => 0.6 * Math.min(0.09, Math.max(0, -d)),
    base: 0.3,
    dif: 0.75,
    spec: 0.25,
    rim: 1,
    rw: 0.011,
    gap: 0.05,
    tone: (_d, x, y) => {
      const e = mid(x, y);
      const r = Math.hypot(x, y);
      const streak = 0.65 + 0.7 * noise(r * 60, Math.atan2(x, y) * 4);
      return (e < 0.03 ? 0.4 : 1) * (S ? 1.3 : streak);
    },
  });
  if (!S) {
    // The groove, and three rings set in the back near the point.
    f.arc(1, 0, 0.1, 0.001, 0);
    f.line(
      steps(40, (u) => spine(0.05 + 0.62 * u)),
      (u) => 0.013 * (1 - u) + 0.004,
      0.95,
    );
  }
  const at = spine(0);
  const deg = -98;
  const r0 = Math.hypot(...at);
  const G = (a: number, o: number): P => pol(r0 + o, deg + a);
  // Grip, bent outward at its end, bound with wire.
  const grip = curve([G(0, 0), G(-5, 0.0), G(-10, 0.03), G(-14.5, 0.12)], 10);
  f.stamp(
    ribbon(grip, (u) => (0.045 + 0.012 * Math.sin(u * 6)) * k),
    around(grip, 0.14),
    {
      h: (d) => Math.sqrt(Math.max(0, -d)) * 0.16,
      base: 0.2,
      dif: 0.7,
      rim: 0.7,
      rw: 0.009,
      gap: 0.03,
      tone: (_d, _x, _y, u, v) => (S ? 1.3 : 0.5 + 1.3 * ss(0, 0.7, Math.sin(u * 62 + v * 30))),
    },
  );
  // A guard with one arm that curls round the hand.
  const bow = curve(
    [G(1, -0.15), G(1.5, 0), G(1, 0.17), G(-5, 0.27), G(-12.5, 0.25), G(-15, 0.14)],
    10,
  );
  f.stamp(
    ribbon(bow, (u) => k * (0.032 - 0.012 * u)),
    around(bow, 0.1),
    {
      h: (d) => Math.sqrt(Math.max(0, -d)) * 0.15,
      base: 0.35,
      rim: 0.8,
      rw: 0.009,
      gap: 0.025,
    },
  );
  f.dome(G(1, -0.16), 0.042 * k);
  f.dome(G(-15, 0.13), 0.055 * k);
  return f;
}
/** The edge of a coin: a rolled rim, reeding, and a string of beads. */
function coin(c: Cut) {
  const f = new Relief(c);
  const S = c.lvl === 2;
  f.stamp(band(1.08, 1.4), null, {
    h: bevel(0.02),
    base: 0.2,
    dif: 0.7,
    tone: (_d, x, y) => 0.6 + 0.7 * noise(x * 9, y * 9),
    body: 0.9,
  });
  const n = S ? 36 : 96;
  f.stamp(band(1.28, 1.46), null, {
    h: (d, x, y) =>
      Math.min(0.02, Math.max(0, -d)) +
      (S ? 0.03 : 0.022) * Math.abs(Math.sin((Math.atan2(x, y) * n) / 2)),
    base: 0.2,
    dif: 0.95,
    gap: 0.03,
    rim: 0.55,
    rw: 0.008,
  });
  f.stamp(band(1.06, 1.125), null, { h: round(0.032), base: 0.28, spec: 0.3, gap: 0.02 });
  if (!S) for (let i = 0; i < 72; i++) f.dome(pol(1.2, i * 5), 0.024, { gap: 0.008 });
  return f;
}
export function riposte(): Drawn {
  const out: Parameters<typeof done>[0] = {};
  thing(out, "sabre", sabre, { glow: null, steps: 18 });
  thing(out, "parry", (c) => sabre(c).mirrored(), { glow: null, steps: 18 });
  thing(out, "coin", coin, { glow: null, steps: 14, large: 256 });
  out.halo = {
    p: px(
      64,
      (_x, _y, r) =>
        (0.7 * Math.exp(-(((r - 1.25) / 0.25) ** 2)) + 0.6 * Math.exp(-(((r - 1.65) / 0.3) ** 2))) *
        (1 - ss(2.02, 2.18, r)),
    ),
  };
  out.wedge = { p: wedge(12, 46, 0.3) };
  out.spark = { p: flare(56, { v: 0.98, h: 0.7, tilt: 38, motes: 6 }) };
  return done(out);
}
