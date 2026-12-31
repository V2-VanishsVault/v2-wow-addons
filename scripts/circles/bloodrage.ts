// Fury warrior: two bearded axes that chase each other round a ring of torn slashes.
import { curve, type Drawn, type P, pol, rnd, ss } from "./light.ts";
import { type Cut, fbm, flare, noise, px, wedge } from "./martial-kit.ts";
import { around, bevel, done, hit, poly, Relief, ribbon, steps, thing } from "./relief-kit.ts";

function axes(c: Cut) {
  const f = new Relief(c);
  const S = c.lvl === 2;
  const k = S ? 1.3 : 1;
  for (let i = 0; i < 2; i++) {
    const t = Math.PI * i;
    const turn = (x: number, y: number): P => [
      x * Math.cos(t) + y * Math.sin(t),
      -x * Math.sin(t) + y * Math.cos(t),
    ];
    // The haft bends a little with the ring. s runs along it to the head, o outward.
    const R = 2.1;
    const F = (s: number, o: number): P =>
      turn((R + o) * Math.sin(s / R), 1.31 - R + (R + o) * Math.cos(s / R));
    const haft = steps(40, (u) => F(-1.42 + 2.62 * u, 0));
    f.stamp(
      ribbon(haft, (u) => 0.043 * k * (1 + 0.18 * Math.sin(u * 5))),
      [0, 0, 2.15],
      {
        h: (d) => 0.05 * Math.sqrt(Math.max(0, 1 - (1 + Math.max(d, -0.043) / 0.043) ** 2)),
        base: 0.16,
        dif: 0.75,
        rim: 0.65,
        rw: 0.009,
        gap: 0.05,
        tone: (_d, _x, _y, u, v) => {
          if (S) return 1.2;
          // Leather round the grip, grain in the wood above it.
          if (u < 0.36) return 0.55 + 1.2 * ss(0.1, 0.8, Math.sin(u * 150 + v * 40));
          return 0.6 + 0.8 * noise(u * 9, v * 130);
        },
      },
    );
    const knob = [F(-1.42, 0.075), F(-1.36, 0), F(-1.42, -0.075), F(-1.58, 0)];
    f.stamp(poly(knob), around(knob), { h: bevel(0.05), base: 0.3, rim: 0.8, gap: 0.03 });
    const h = 0.93;
    // The spike behind the head.
    const spike = [
      ...curve([F(h - 0.12, 0), F(h - 0.06, -0.1), F(h + 0.03, -0.27)], 8),
      ...curve([F(h + 0.03, -0.27), F(h + 0.07, -0.1), F(h + 0.12, 0)], 8),
    ];
    f.stamp(poly(spike), around(spike), { h: bevel(0.06), base: 0.25, rim: 0.85, rw: 0.01 });
    // The blade: a narrow neck, a long beard toward the grip, one great curved edge.
    const edge = curve(
      [F(h - 0.62, 0.43), F(h - 0.4, 0.66), F(h - 0.08, 0.8), F(h + 0.25, 0.77), F(h + 0.47, 0.6)],
      14,
    );
    const blade = [
      ...curve([F(h - 0.13, 0.03), F(h - 0.17, 0.2), F(h - 0.33, 0.35), F(h - 0.62, 0.43)], 10),
      ...edge,
      ...curve([F(h + 0.47, 0.6), F(h + 0.27, 0.4), F(h + 0.15, 0.2), F(h + 0.13, 0.03)], 10),
    ];
    const cut = ribbon(edge, () => 0);
    f.stamp(poly(blade), around(blade), {
      h: (d, x, y) => {
        const e = cut(x, y);
        // Ground to an edge along the outside, a small bevel elsewhere.
        return 0.55 * Math.min(e, 0.16) + 0.5 * Math.min(0.025, Math.max(0, -d));
      },
      base: 0.24,
      dif: 0.75,
      spec: 0.18,
      rim: 0.95,
      rw: 0.012,
      gap: 0.05,
      tone: (_d, x, y) => {
        const e = cut(x, y);
        if (S) return e < 0.14 ? 2.1 : 0.7;
        const brushed = 0.6 + 0.8 * noise(e * 70, (x + y) * 5);
        return e < 0.16 ? 1.9 * brushed + 0.25 : 0.8 * brushed;
      },
    });
    if (!S) {
      // Three cuts of an old fight carved in the blade, and the seam of the ground edge.
      f.line(
        steps(30, (u) =>
          F(h - 0.5 + 0.87 * u, 0.36 + 0.29 * Math.sin(Math.PI * (0.12 + 0.76 * u))),
        ),
        0.008,
        0.75,
      );
      for (const s of [-0.09, 0, 0.09])
        f.line(
          [F(h + s - 0.05, 0.19), F(h + s * 1.5 + 0.02, 0.33), F(h + s * 2.1 + 0.02, 0.45)],
          (u) => 0.022 * Math.sin(Math.PI * u) + 0.002,
          1,
        );
      // Notches in the edge.
      for (const u of [0.22, 0.47, 0.74]) {
        const p = edge[Math.floor(u * edge.length)];
        f.line([p, [p[0] * 0.975, p[1] * 0.975]], (t2) => 0.035 * (1 - t2), 1, { erase: true });
      }
    }
    const sock = [F(h - 0.14, -0.07), F(h + 0.14, -0.07), F(h + 0.15, 0.09), F(h - 0.15, 0.09)];
    f.stamp(poly(sock), around(sock), {
      h: bevel(0.04),
      base: 0.3,
      rim: 0.85,
      rw: 0.01,
      gap: 0.03,
    });
    if (!S) for (const s of [-0.07, 0.07]) f.dome(F(h + s, 0.01), 0.027);
  }
  return f;
}
/** Torn slashes: strokes along the ring that fray toward their ends. */
function slashes(c: Cut) {
  const f = new Relief(c);
  const S = c.lvl === 2;
  const g = rnd(33);
  for (let i = 0; i < 3; i++)
    for (const [n, off] of (S ? [-0.18, 0.14] : [-0.24, -0.07, 0.1, 0.27]).entries()) {
      const a0 = i * 120 + n * 9 + 8 * g();
      const span = 104 - 13 * Math.abs(n - 1.3) + 10 * g();
      const w = (S ? 0.085 : 0.058) * (0.75 + 0.5 * g());
      const q = steps(46, (u) => pol(1.52 + off + 0.2 * (u - 0.5), a0 + span * u));
      const body = ribbon(q, (u) => w * ss(0, 0.3, u) * (1 - u ** 5) ** 0.7);
      f.stamp(
        (x, y) => {
          const d = body(x, y);
          if (d > 0.02) return d;
          // Fibres along the stroke, torn apart toward both ends.
          const { u, v } = hit;
          const torn = 0.25 + 1.5 * Math.abs(u - 0.45) ** 1.3;
          return d + 0.16 * Math.max(0, noise(v * 46 + 90, u * 7 + n * 9 + i * 5) - 0.42) * torn;
        },
        null,
        {
          base: 0.2,
          rim: 0.75,
          rw: 0.012,
          gap: 0.008,
          tone: (_d, _x, _y, u, v) => 0.5 + 1.4 * noise(v * 60 + 70, u * 8 + i * 3),
          body: 0.92,
        },
      );
      if (!S)
        for (let j = 0; j < 5; j++) {
          const end = pol(1.62 + off + 0.05 * (g() - 0.5), a0 + span + 2 + 9 * g());
          f.dot(end, 0.008 + 0.012 * g(), 0.9, 1);
        }
    }
  return f;
}
export function bloodrage(): Drawn {
  const out: Parameters<typeof done>[0] = {};
  thing(out, "axes", axes, { glow: [0.6, 0.8], steps: 20 });
  thing(out, "slashes", slashes, { glow: [0.6, 0.6], steps: 12 });
  // The first layer beats: a ring of light close to the portrait.
  out.pulse = {
    p: px(
      64,
      (x, y, r) =>
        (Math.exp(-(((r - 1.12) / 0.2) ** 2)) + 0.45 * Math.exp(-(((r - 1.55) / 0.35) ** 2))) *
        (0.7 + 0.4 * fbm(x * 2, y * 2)) *
        (1 - ss(1.85, 2.17, r)),
    ),
  };
  out.wedge = { p: wedge(16, 60, 0.35) };
  out.spark = { p: flare(56, { v: 0.98, h: 0.5, tilt: 28, x: 0.4, motes: 8 }) };
  return done(out);
}
