// Discipline priest: a light ring and a dark one, linked like a chain, with a quill in each gap between them.
import { curve, D, type Drawn, type P, pol, ss } from "./light.ts";
import { type Cut, flare, noise, px, wedge } from "./martial-kit.ts";
import { around, band, done, Relief, ribbon, round, steps, thing } from "./relief-kit.ts";

const OFF = 0.3;
const R = 1.56;
const W = 0.115;
function rings(c: Cut) {
  const f = new Relief(c);
  const S = c.lvl === 2;
  const w = S ? 0.13 : W;
  const ring = (x0: number, dark: boolean, clip?: (x: number, y: number) => number) => {
    const m: P = [x0, 0];
    f.stamp(band(R - w, R + w, m), null, {
      h: (d) => round(w, 0.75)(d, 0, 0, 0, 0),
      base: dark ? 0.03 : 0.52,
      dif: dark ? 0.16 : 0.5,
      spec: dark ? 0.1 : 0.35,
      rim: dark ? 0.85 : 0.7,
      rw: 0.011,
      gap: 0.06,
      clip,
      tone: (_d, x, y) => {
        if (S) return 1;
        const X = x - x0;
        const r = Math.hypot(X, y);
        const a = Math.atan2(X, y) / D;
        const t = (r - R) / w;
        // Light: a twisted cord. Dark: small lights in a row, like stars in a night.
        if (!dark) return 0.62 + 0.62 * ss(-0.2, 0.8, Math.sin(a * D * 42 + t * 2.4));
        return 0.7 + 0.6 * noise(X * 12, y * 12);
      },
    });
    if (dark && !S)
      for (let i = 0; i < 40; i++) {
        const p = pol(R, i * 9);
        const q: P = [p[0] + x0, p[1]];
        if (clip && clip(...q) > 0) continue;
        f.dot(q, i % 5 ? 0.013 : 0.026, i % 5 ? 0.75 : 1);
      }
  };
  ring(-OFF, false);
  ring(OFF, true);
  // Over at the top, under at the bottom: that links them.
  ring(-OFF, false, (_x, y) => -y);
  return f;
}
/** A feather bent along the gap, its nib running ahead. */
function quills(c: Cut) {
  const f = new Relief(c);
  const S = c.lvl === 2;
  const g = (n: number) => noise(n * 3.7, 2.2);
  for (const half of [0, 180]) {
    // The middle of the gap: between the inside of one ring and the outside of the other.
    const mid = (u: number): P => {
      const a = 132 - 96 * u;
      const s = Math.sin(a * D);
      const p = pol(1.31 + 0.255 * s ** 2, a);
      const o = half * D;
      return [p[0] * Math.cos(o), p[1] * Math.cos(o)];
    };
    const vane = steps(56, (u) => mid(0.2 + 0.8 * u));
    const wide = (u: number, side: number) =>
      (side > 0 ? 0.15 : 0.13) *
      (S ? 1.1 : 1) *
      ss(0, 0.14, u) *
      Math.sqrt(Math.max(0, 1 - Math.max(0, (u - 0.62) / 0.38) ** 2.2));
    f.stamp(
      ribbon(vane, (u) => Math.max(0.002, wide(u, 1))),
      [...mid(0.55), 1.4],
      {
        base: 0.5,
        rim: 0.55,
        rw: 0.01,
        gap: 0.04,
        tone: (_d, _x, _y, u, v) => {
          const t = Math.abs(v) / 0.15;
          // Barbs: thin lines that sweep toward the tip, some torn apart.
          const along = u * 1.9 - t * 0.19;
          if (S) return 1.35 - 0.5 * t;
          const barb = 0.5 + 0.5 * Math.sin(along * 105);
          const torn = g(Math.floor(along * 9)) > 0.72 && t > 0.45 ? 0.1 : 1;
          return (0.5 + 0.85 * barb) * torn * (1.25 - 0.35 * t);
        },
        body: 0.95,
      },
    );
    f.line(
      steps(60, (u) => mid(u * 0.97)),
      (u) => 0.036 * (1 - 0.75 * u),
      1,
      { body: 1 },
    );
    if (!S)
      f.line(
        steps(60, (u) => mid(0.03 + u * 0.8)),
        0.007,
        0.7,
        { erase: true },
      );
    // The nib: cut to a point, split.
    const q = curve([mid(0.045), mid(0), mid(-0.05), mid(-0.115)], 8);
    f.stamp(
      ribbon(q, (u) => (S ? 0.05 : 0.036) * (1 - u) ** 0.8 + 0.002),
      around(q),
      {
        base: 0.9,
        gap: 0.02,
      },
    );
  }
  return f;
}
export function concord(): Drawn {
  const out: Parameters<typeof done>[0] = {};
  thing(out, "rings", rings, { glow: [0.5, 0.7], steps: 18 });
  thing(out, "quills", quills, { glow: [0.4, 0.5], steps: 16 });
  // An orbit of small marks: a promise, counted.
  out.orbit = {
    p: px(256, (_x, _y, r, a) => {
      const i = Math.round(a / 7.5);
      const off = (a - i * 7.5) * D * r;
      const big = i % 8 === 0;
      const dot = Math.hypot(off, r - 2.09) - (big ? 0.036 : 0.013);
      const line = Math.exp(-(((r - 2.02) / 0.006) ** 2)) * 0.55;
      const inner = Math.exp(-(((r - 1.07) / 0.008) ** 2)) * 0.7;
      const hollow = big && Math.hypot(off, r - 2.09) < 0.018 ? 0 : 1;
      return Math.max(line, inner, hollow * Math.min(1, Math.max(0, 0.5 - dot * 58)));
    }),
    steps: 16,
  };
  out.halo = {
    p: px(
      64,
      (_x, _y, r) =>
        (0.55 * Math.exp(-(((r - 1.2) / 0.2) ** 2)) +
          0.35 * Math.exp(-(((r - 1.65) / 0.35) ** 2))) *
        (1 - ss(1.85, 2.17, r)),
    ),
  };
  out.wedge = { p: wedge(34, 34, 0.2) };
  out.spark = { p: flare(48, { v: 0.85, h: 0.85, tilt: 0 }) };
  return done(out);
}
