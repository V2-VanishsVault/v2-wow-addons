// Protection warrior: a round shield seen from the front, with a studded iron band, eight bosses and a dented edge.
// The whole shield turns, so its light comes from outside all round and not from the top.
import { D, type Drawn, type P, pol, rnd, ss } from "./light.ts";
import { type Cut, fbm, flare, noise, px, wedge } from "./martial-kit.ts";
import { around, band, bevel, done, frame, poly, Relief, round, thing } from "./relief-kit.ts";

/** Blows the edge has taken: where, how deep, how wide in degrees. */
const DENTS = [
  [24, 0.1, 5],
  [101, 0.055, 8],
  [148, 0.115, 4],
  [213, 0.06, 7],
  [262, 0.09, 4.5],
  [327, 0.05, 9],
];
const away = (a: number, b: number) => Math.abs(((((a - b) % 360) + 540) % 360) - 180);
const edge = (deg: number) =>
  2.07 - DENTS.reduce((s, [a, d, w]) => s + d * Math.exp(-((away(deg, a) / w) ** 2)), 0);
const angle = (x: number, y: number) => Math.atan2(x, y) / D;

function shield(c: Cut) {
  const f = new Relief(c);
  const S = c.lvl === 2;
  const g = rnd(12);
  // The face: planks of dark wood under a steel frame.
  f.stamp(band(0.96, 1.7), null, {
    h: (_d, x, y) => 0.03 * fbm(x * 3, y * 22, 3),
    base: 0.09,
    dif: 0.5,
    tone: (_d, x, y) => {
      const p = Math.abs((((y + 3) / 0.27) % 1) - 0.5);
      return (0.5 + 0.9 * noise(x * 3.2, y * 46)) * (0.25 + 0.75 * (1 - ss(0.44, 0.49, p)));
    },
    body: 0.95,
  });
  // Straps from the hub to the band.
  for (let i = 0; i < 8; i++) {
    const F = frame(0, i * 45);
    const w = S ? 0.11 : 0.085;
    const q = [F(-w, 1), F(-w * 1.25, 1.72), F(w * 1.25, 1.72), F(w, 1)];
    f.stamp(poly(q), around(q), {
      h: bevel(0.022),
      base: 0.24,
      dif: 0.8,
      rim: 0.35,
      rw: 0.008,
      gap: 0.045,
      tone: (_d, x, y) => 0.7 + 0.55 * fbm(x * 14, y * 14, 3),
    });
    if (!S) for (const r of [1.13, 1.6]) for (const s of [-1, 1]) f.dome(F(s * 0.052, r), 0.017);
  }
  // The hub's ring, close to the portrait.
  f.stamp(band(1.0, 1.09), [0, 0, 1.2], {
    h: round(0.045),
    base: 0.3,
    dif: 0.7,
    spec: 0.3,
    gap: 0.03,
  });
  // The iron band, hammered.
  f.stamp(band(1.64, 1.97), null, {
    h: (d, x, y) => Math.min(0.022, Math.max(0, -d)) + (S ? 0 : 0.028 * noise(x * 13, y * 13)),
    base: 0.3,
    dif: 0.85,
    spec: 0.2,
    rim: 0.4,
    rw: 0.009,
    gap: 0.05,
    tone: (_d, x, y) => 0.72 + 0.5 * fbm(x * 6, y * 6, 4),
  });
  // The rolled edge, dented.
  f.stamp(
    (x, y) => {
      const r = Math.hypot(x, y);
      if (r < 1.7) return 1;
      const e = edge(angle(x, y));
      return Math.abs(r - e + 0.065) - 0.065;
    },
    null,
    {
      h: round(0.065, 0.9),
      base: 0.3,
      dif: 0.85,
      spec: 0.45,
      gap: 0.035,
      tone: (_d, x, y) => 0.8 + 0.35 * fbm(x * 9 + 5, y * 9, 3),
    },
  );
  if (!S) {
    f.arc(1.665, 0, 360, 0.007, 0.5);
    // Rivets on the band between the bosses, and cuts across it.
    for (let i = 0; i < 40; i++) if (i % 5 !== 0) f.dome(pol(1.8, i * 9), c.lvl ? 0.036 : 0.032);
    for (const [a, r, l, t] of [
      [31, 1.62, 0.42, 50],
      [111, 1.35, 0.33, -35],
      [154, 1.7, 0.36, 20],
      [220, 1.28, 0.4, 65],
      [267, 1.72, 0.3, -20],
      [335, 1.4, 0.3, 80],
    ]) {
      const p = pol(r, a);
      const v = pol(l, a + t);
      const q: P[] = [
        [p[0] - v[0] / 2, p[1] - v[1] / 2],
        [p[0] + v[0] / 2, p[1] + v[1] / 2],
      ];
      f.line(q, 0.016, 0.8, { erase: true });
      f.line(
        q.map(([x, y]): P => [x + 0.008, y - 0.01]),
        0.006 + 0.004 * g(),
        0.75,
      );
    }
  }
  // Eight bosses, each on a collar.
  for (let i = 0; i < 8; i++) {
    const p = pol(1.8, i * 45);
    const r = S ? 0.185 : 0.15;
    f.dome(p, r, { h: bevel(0.03), base: 0.2, gap: 0.045, rim: 0.4, spec: 0 });
    f.dome(p, r * 0.76, { h: round(r * 0.76, 0.85), base: 0.3, dif: 0.75, spec: 0.55, gap: 0.02 });
    if (!S) f.dome(p, 0.03, { base: 0.35, gap: 0.012 });
  }
  return f;
}
export function bulwark(): Drawn {
  const out: Parameters<typeof done>[0] = {};
  thing(out, "shield", shield, { glow: [0.35, 0.6], steps: 22 });
  // A thin aura round it, and one of force that travels.
  out.halo = {
    p: px(
      64,
      (_x, _y, r) =>
        Math.exp(-(((r - 2.0) / 0.13) ** 2)) * (1 - ss(2.08, 2.19, r)) +
        0.3 * Math.exp(-(((r - 1.1) / 0.15) ** 2)),
    ),
  };
  out.ward = {
    p: px(256, (_x, _y, r, a) => {
      const u = (((a % 90) + 90) % 90) / 90;
      const w = 0.016 * Math.sin(Math.PI * u);
      return (
        Math.exp(-(((r - 2.135) / (w + 0.003)) ** 2)) * Math.sin(Math.PI * u) ** 0.6 +
        0.7 * Math.exp(-(((r - 1.44) / (w * 0.6 + 0.002)) ** 2)) * Math.sin(Math.PI * u) ** 2
      );
    }),
    steps: 16,
  };
  out.wedge = { p: wedge(24, 34, 0.15) };
  out.spark = { p: flare(48, { v: 0.85, h: 0.6, tilt: 0, x: 0.35, motes: 3 }) };
  return done(out);
}
