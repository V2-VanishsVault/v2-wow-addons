// Moonwheel: eight phases of the moon on one track, over the rays of the sun; stars joined by thin lines.
import { curve, D, type Drawn, type P, type Plane, pol, rnd, ss } from "./light.ts";
import { band, closed, pen, ringNoise, shipped } from "./tree-kit.ts";
import { bent, bloom, type Cut, draw, fbm, mix, type Pen, TAU } from "./wild-kit.ts";

const TRACK = 1.77;
/** Each phase: where, how large, and where its light comes from (0 = from us, full; 180 = from behind, new). */
const PHASES = [0, 1, 2, 3, 4, 5, 6, 7].map((i) => {
  const far = Math.min(i, 8 - i);
  return {
    deg: i * 45,
    r: [0.4, 0.335, 0.285, 0.245, 0.2][far],
    sun: [0, 48, 90, 122, 180][far] * (i > 4 ? -1 : 1),
  };
});
type Moon = (typeof PHASES)[number];

const CRATERS = (() => {
  const R = rnd(77);
  return Array.from({ length: 26 }, () => {
    const a = R() * TAU;
    const d = Math.sqrt(R()) * 0.92;
    return [Math.cos(a) * d, Math.sin(a) * d, 0.05 + 0.13 * R() ** 2.4] as const;
  });
})();
/** The ground of the moon at a point of its disk: dark seas, bright rays, and craters lit from one side. */
function ground(x: number, y: number, lx: number, detail: boolean): number {
  const sea = ss(0.44, 0.62, fbm(x * 1.7 + 3.1, y * 1.7 + 8.4, 6, 3));
  let v = 1 - 0.5 * sea;
  if (!detail) return v;
  v -= 0.16 * (fbm(x * 7 + 2, y * 7, 9, 3) - 0.3);
  for (const [cx, cy, cr] of CRATERS) {
    const d = Math.hypot(x - cx, y - cy) / cr;
    if (d > 1.5) continue;
    const slope = ((x - cx) / cr) * lx;
    v += 0.32 * Math.exp(-(((d - 1) / 0.24) ** 2)) * (0.45 - slope);
    v -= 0.22 * ss(1, 0.6, d) * (0.6 - slope);
  }
  return v;
}
function moon(p: Pen, m: Moon, c: Cut) {
  const o = pol(TRACK, m.deg);
  const s = Math.sin(m.deg * D);
  const k = Math.cos(m.deg * D);
  const lx = Math.sin(m.sun * D);
  const lz = Math.cos(m.sun * D);
  const disk = (r: number) => Array.from({ length: 90 }, (_, i) => circleAt(o, r, i * 4));
  p.fill(disk(m.r + 0.045), 1, true);
  p.fill(disk(m.r), (q) => {
    const X = q[0] - o[0];
    const Y = q[1] - o[1];
    const x = (X * k - Y * s) / m.r; // along the track
    const y = (X * s + Y * k) / m.r;
    const z = Math.sqrt(Math.max(0, 1 - x * x - y * y));
    const day = x * lx + z * lz;
    const lit = ss(-0.03, c === 2 ? 0.12 : 0.34, day) * (0.72 + 0.28 * Math.max(0, day));
    const g = ground(x, y, lx, c === 0 || (c === 1 && m.r > 0.26));
    return Math.max(lit * g, (c === 2 ? 0 : 0.12) * g);
  });
  p.path(closed(disk(m.r - 0.004)), c === 2 ? 0.9 : 1.5, c === 2 ? 0.8 : 0.62);
}
const circleAt = (o: P, r: number, deg: number): P => {
  const q = pol(r, deg);
  return [o[0] + q[0], o[1] + q[1]];
};
function moons(c: Cut) {
  const p = pen(c);
  p.arc(TRACK, 0, 360, c === 2 ? 0.9 : 1.6, 0.8);
  if (c < 2) {
    p.arc(TRACK + 0.055, 0, 360, 0.8, 0.45);
    for (let i = 0; i < 120; i++)
      if (i % 15 !== 0)
        p.path([pol(TRACK, i * 3), pol(TRACK + (i % 5 ? 0.055 : 0.1), i * 3)], 1, 0.7);
  }
  for (const m of PHASES) moon(p, m, c);
  return p.done(0.45);
}
/** The sun behind: straight rays with two sides, wavy ones between, on an engraved rim. */
function sun(c: Cut) {
  const p = pen(c);
  for (let i = 0; i < 16; i++) {
    const a = 11.25 + i * 22.5;
    const F = bent(1.3, a);
    if (i % 2 === 0) {
      // straight, between the moons
      const tip = 0.89;
      const w = c === 2 ? 0.13 : 0.115;
      p.fill([F(-w, 0), F(0, tip), F(0, 0)], 0.95);
      p.fill([F(w, 0), F(0, tip), F(0, 0)], 0.36);
      p.path([F(-w, 0), F(0, tip), F(w, 0)], c === 2 ? 0.8 : 1.4, 0.95);
      continue;
    }
    if (c === 2) continue;
    const wave = (side: number) =>
      curve(
        [
          [side * 0.1, 0],
          [side * 0.062 + 0.035, 0.17],
          [side * 0.045 - 0.03, 0.34],
          [side * 0.022 + 0.022, 0.5],
          [0, 0.64],
        ].map(([x, y]) => F(x, y)),
        10,
      );
    const l = wave(-1);
    const r = wave(1);
    p.fill([...l, ...r.slice().reverse()], 1, true);
    p.fill([...l, ...r.slice().reverse()], (q) => 0.5 - 0.5 * (Math.hypot(...q) - 1.3));
    p.path(l, 1.6, 1);
    p.path(r, 1.2, 0.8);
  }
  p.arc(1.29, 0, 360, c === 2 ? 1.7 : 3, 1);
  if (c < 2) {
    p.arc(1.19, 0, 360, 1.5, 0.85);
    p.arc(1.12, 0, 360, 0.9, 0.5);
    // a small flame for each two degrees and a half, leaning one way
    for (let i = 0; i < 72; i++) {
      const F = bent(1.19, i * 5);
      p.line([F(0, 0.012), F(0.02, 0.045), F(0.055, 0.085)], (u) => 2.4 * (1 - u) + 0.4, 0.85, 5);
    }
  }
  return p.done();
}
/** Four small constellations of our own, between the moons and the face. */
const SKY: [number, number, number][][] = [
  [
    [8, 1.42, 0.5],
    [21, 1.62, 1],
    [36, 1.47, 0.4],
    [47, 1.72, 0.6],
    [62, 2.02, 0.9],
    [36, 2.03, 0.5],
  ],
  [
    [96, 2.06, 0.5],
    [108, 1.8, 0.9],
    [121, 1.55, 0.5],
    [140, 1.62, 1],
    [153, 1.4, 0.4],
  ],
  [
    [184, 1.55, 0.6],
    [197, 1.86, 1],
    [213, 2.08, 0.5],
    [226, 1.78, 0.7],
    [241, 1.5, 0.45],
  ],
  [
    [276, 1.45, 0.5],
    [290, 1.7, 0.7],
    [306, 1.52, 1],
    [322, 1.8, 0.5],
    [335, 2.08, 0.8],
  ],
];
function stars(c: Cut) {
  const p = pen(c);
  const R = rnd(5);
  for (const group of SKY) {
    const at = group.map(([a, r]) => pol(r, a));
    const joins = at.slice(1).map((_, i) => [i, i + 1]);
    if (group.length === 6) joins.push([1, 5]);
    for (const [i, j] of joins) {
      const [A, B] = [at[i], at[j]];
      const gap = 0.055 / Math.hypot(A[0] - B[0], A[1] - B[1]);
      p.path(
        [gap, 0.5, 1 - gap].map((t): P => [mix(A[0], B[0], t), mix(A[1], B[1], t)]),
        1.15,
        0.8,
      );
    }
    group.forEach(([, , z], i) => {
      p.dot(at[i], 0.013 + 0.013 * z);
      p.star(at[i], 0.045 + 0.085 * z, 0.035 + 0.06 * z, 20 * (R() - 0.5));
    });
  }
  for (let i = 0; i < 90; i++)
    p.dot(pol(1.12 + 1.02 * R(), R() * 360), 0.004 + 0.009 * R() ** 4, 0.3 + 0.6 * R());
  return p.done();
}
export function moonwheel(): Drawn {
  const art: Record<string, Plane> = {
    moons: moons(0),
    "moons-mid": moons(1),
    "moons-small": moons(2),
    sun: sun(0),
    "sun-mid": sun(1),
    "sun-small": sun(2),
    stars: stars(1),
  };
  art["moons-bloom"] = bloom(art.moons, 64, [0.5, 0.5, 0.5]);
  const b = pen(1);
  for (const m of PHASES)
    b.fill(Array.from({ length: 60 }, (_, i) => circleAt(pol(TRACK, m.deg), m.r + 0.03, i * 6)));
  art.body = b.done(0.5);
  art.halo = draw(64, (r, deg) => band(r, 1.32, 0.3) * (0.6 + 0.4 * ringNoise(deg, 12, 3)));
  return shipped(art);
}
