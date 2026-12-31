// Protection paladin: four shield plates that lie over each other and close to a ring, with light in their seams.
import { curve, D, type Drawn, type P, pol, ss } from "./light.ts";
import { type Cut, fbm, flare, px, wedge } from "./martial-kit.ts";
import { around, bevel, done, frame, poly, Relief, thing } from "./relief-kit.ts";

const angle = (x: number, y: number) => Math.atan2(x, y) / D;
const from = (a: number, b: number) => ((((a - b) % 360) + 540) % 360) - 180;
/** One plate about its middle: a crown at the top, a swept edge that lies over the next plate. */
const PLATE = [
  ...curve([pol(1.05, -50), pol(1.35, -53), pol(1.66, -50), pol(1.84, -42)], 10),
  ...curve([pol(1.84, -42), pol(1.87, -26), pol(1.95, -9), pol(2.15, 0)], 10),
  ...curve([pol(2.15, 0), pol(1.95, 9), pol(1.88, 26), pol(1.9, 40)], 10),
  ...curve([pol(1.9, 40), pol(1.76, 49), pol(1.5, 55), pol(1.25, 56), pol(1.05, 51)], 10),
  ...Array.from({ length: 30 }, (_, i) => pol(1.05, 51 - (101 * i) / 29)),
];
const turned = (q: P[], deg: number): P[] => {
  const s = Math.sin(deg * D);
  const o = Math.cos(deg * D);
  return q.map(([x, y]) => [x * o + y * s, -x * s + y * o]);
};
function plates(c: Cut) {
  const f = new Relief(c);
  const S = c.lvl === 2;
  const one = (i: number, clip?: (x: number, y: number) => number) => {
    const mid = i * 90;
    const q = turned(PLATE, mid);
    const F = frame(0, mid);
    f.stamp(poly(q), around(q), {
      h: (d, x, y) => {
        const a = from(angle(x, y), mid);
        const r = Math.hypot(x, y);
        // A raised border, a sunk field, and a keel down the middle.
        const in_ = Math.max(0, -d);
        const border = Math.min(0.03, in_) - 0.028 * ss(0.085, 0.11, in_);
        const keel = 0.055 * Math.max(0, 1 - Math.abs(a) * D * r * 6) * ss(1.1, 1.3, r);
        // Rays beaten into the field, like those of a sun.
        const ray = S ? 0 : 0.03 * Math.abs(Math.sin((a * Math.PI) / 9)) * ss(1.2, 1.45, r);
        return border * 1.1 + ((S ? 1.4 * keel : keel) + ray) * ss(0.1, 0.13, in_);
      },
      base: 0.27,
      dif: 0.95,
      spec: 0.25,
      rim: 0.7,
      rw: 0.011,
      gap: 0.06,
      clip,
      tone: (d, x, y) => {
        const a = from(angle(x, y), mid);
        const r = Math.hypot(x, y);
        const brushed = 0.72 + 0.5 * fbm(r * 26, a * 0.12, 3);
        const sunk = d < -0.1 ? 0.55 + 0.4 * ss(1.1, 1.9, r) : 1.1;
        return (S ? 1 : brushed) * sunk;
      },
    });
    if (S || clip) return;
    // A cut stone in the crown.
    const gem = [F(0, 1.98), F(0.052, 1.875), F(0, 1.74), F(-0.052, 1.875)];
    f.stamp(poly(gem), around(gem), {
      h: bevel(0.06),
      base: 0.55,
      dif: 0.6,
      rim: 0.9,
      rw: 0.009,
      gap: 0.025,
    });
    for (const [r, a] of [
      [1.13, -40],
      [1.13, -20],
      [1.13, 0],
      [1.13, 20],
      [1.13, 40],
      [1.815, -18],
      [1.815, 18],
      [1.8, 33],
    ])
      f.dome(pol(r, mid + a), 0.026);
  };
  for (const i of [3, 2, 1, 0]) one(i);
  // The last one drawn lies over the first and must also lie under it: draw its far half again.
  one(3, (x, y) => (from(angle(x, y), 270) > 0 ? -1 : 1));
  if (!S)
    for (const r of [1.3, 1.47, 1.64])
      for (let i = 0; i < 4; i++) f.dome(pol(r, i * 90 + 50.5 - (r > 1.6 ? 2.5 : 0)), 0.024);
  return f;
}
/** The light that comes out between the plates. */
function seams(c: Cut) {
  const f = new Relief(c);
  const q = curve(
    [pol(1.93, 38), pol(1.79, 50.5), pol(1.51, 56.6), pol(1.25, 57.7), pol(1.02, 52.5)],
    14,
  );
  for (let i = 0; i < 4; i++)
    f.line(turned(q, i * 90), (u) => 0.024 * Math.sin(Math.PI * (0.1 + 0.8 * u)) + 0.002);
  return f;
}
export function aegis(): Drawn {
  const out: Parameters<typeof done>[0] = {};
  thing(out, "plates", plates, { glow: [0.35, 0.6], steps: 20 });
  thing(out, "seams", seams, { glow: [1.6, 1.8], steps: 16, body: false, large: 256 });
  out.halo = {
    p: px(
      64,
      (_x, _y, r, a) =>
        Math.exp(-(((r - 1.9 - 0.1 * Math.cos(4 * a * D)) / 0.16) ** 2)) * (1 - ss(2.0, 2.18, r)) +
        0.4 * Math.exp(-(((r - 1.05) / 0.12) ** 2)),
    ),
  };
  // Thin rays that stand in the notches between the crowns.
  out.rays = {
    p: px(256, (_x, _y, r, a) => {
      const t = Math.abs(from(a * 1, Math.round((a - 45) / 90) * 90 + 45));
      const n = Math.round(t / 6.5);
      if (n > 3) return 0;
      const top = 2.14 - 0.055 * n;
      const off = Math.abs(t - n * 6.5) * D * r;
      const w = 0.026 * Math.max(0, 1 - (r - 1.8) / (top - 1.8));
      return r > 1.8 && w > 0 ? Math.exp(-((off / (w + 0.002)) ** 2)) * ss(1.88, 1.95, r) : 0;
    }),
    steps: 14,
  };
  out.wedge = { p: wedge(28, 36, 0.2) };
  out.spark = { p: flare(48, { v: 0.95, h: 0.7, tilt: 0, x: 0.3 }) };
  return done(out);
}
