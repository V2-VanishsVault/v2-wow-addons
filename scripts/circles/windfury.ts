// Windfury: two maces that follow each other, wrapped in lightning, in a spiral of wind with carved knots.
import { D, type Drawn, len, type P, type Plane, pol, rnd, ss } from "./light.ts";
import { band, closed, jag, pen, shipped } from "./tree-kit.ts";
import { bloom, type Cut, draw, flat, mix, type Pen, TAU, veil } from "./wild-kit.ts";

/** A mace lies along x, its head to the right, its middle line this far from the center. */
const OFF = 1.45;
const FRAMES = [0, 180].map((deg) => {
  const F = flat([0, 0], deg);
  return (x: number, y: number) => F(x, y + OFF);
});
type Frame = (typeof FRAMES)[number];
const HEAD = 1.02;
/** A flange: a plate of steel with a point in its middle. top and foot = how far from the shaft. */
const flange = (F: Frame, top: number, foot: number) =>
  (
    [
      [-0.27, foot * 0.6],
      [-0.25, foot],
      [-0.17, mix(foot, top, 0.55)],
      [-0.1, mix(foot, top, 0.72)],
      [0, top],
      [0.1, mix(foot, top, 0.72)],
      [0.17, mix(foot, top, 0.55)],
      [0.25, foot],
      [0.27, foot * 0.6],
    ] as [number, number][]
  ).map(([x, y]) => F(HEAD + x, y));
const SPIKE: [number, number][] = [
  [0.27, 0.07],
  [0.34, 0.075],
  [0.36, 0.04],
  [0.53, 0],
  [0.36, -0.04],
  [0.34, -0.075],
  [0.27, -0.07],
];
const SHAFT = 0.042;
function mace(p: Pen, F: Frame, c: Cut) {
  const small = c === 2;
  const box = (x0: number, x1: number, y0: number, y1: number) => [
    F(x0, y0),
    F(x1, y0),
    F(x1, y1),
    F(x0, y1),
  ];
  const w = small ? 0.08 : SHAFT;
  // the shaft, a round rod
  p.fill(box(-1.32, 0.76, 0, w), small ? 1 : 0.85);
  p.fill(box(-1.32, 0.76, -w, 0), small ? 0.3 : 0.28);
  if (!small) {
    p.path([F(-1.32, w), F(0.76, w)], 1.5, 1);
    p.path([F(-1.32, -w), F(0.76, -w)], 1.3, 0.85);
    // the grip: a strap wound round it
    p.fill(box(-1.3, -0.62, -0.056, 0.056), 1, true);
    for (let i = 0; i < 15; i++) {
      const x = -1.29 + i * 0.045;
      p.fill(
        [F(x, -0.058), F(x + 0.036, -0.058), F(x + 0.062, 0.058), F(x + 0.026, 0.058)],
        (q) => {
          const y = Math.abs(len(q)) - 1.45;
          return 0.35 + 3 * Math.max(0, Math.min(0.12, y * 0.6 + 0.05));
        },
      );
      p.path([F(x, -0.058), F(x + 0.026, 0.058)], 1.4, 1);
    }
    // carved bands on the steel between grip and head
    for (const x of [-0.56, -0.5, 0.6, 0.66]) p.path([F(x, -0.062), F(x, 0.062)], 3.4, 1);
    for (let i = 0; i < 9; i++) {
      const x = -0.4 + i * 0.105;
      p.path([F(x, 0), F(x + 0.05, 0.028), F(x + 0.1, 0), F(x + 0.05, -0.028), F(x, 0)], 1.1, 0.95);
    }
  }
  // the pommel
  const o = F(-1.4, 0);
  p.dot(o, small ? 0.1 : 0.085, small ? 1 : 0.95);
  if (!small) {
    p.hole(o, 0.066);
    p.dot(o, 0.062, 0.4);
    p.dot(F(-1.42, 0.022), 0.02, 1);
  }
  // the head: the far plates first, the one that faces us last
  const spike = SPIKE.map(([x, y]) => F(HEAD + x, y));
  p.fill(spike, small ? 1 : 0.55);
  if (!small) p.path(spike, 1.6, 1);
  for (const s of [1, -1]) {
    const q = flange(F, s * 0.33, s * 0.12);
    p.fill([...q, F(HEAD, 0)], 1, true);
    p.fill([...q, F(HEAD, 0)], small ? (s > 0 ? 1 : 0.5) : s > 0 ? 0.62 : 0.3);
    if (!small) {
      p.path(q, 2.2, 1);
      p.path(
        q.map((z): P => [mix(z[0], F(HEAD, 0)[0], 0.14), mix(z[1], F(HEAD, 0)[1], 0.14)]),
        1,
        0.8,
      );
    }
  }
  if (small) {
    p.path([F(HEAD - 0.27, 0), F(HEAD + 0.27, 0)], 2, 1, true);
    return;
  }
  for (const s of [1, -1]) {
    const q = flange(F, s * 0.215, s * 0.07);
    p.fill([...q, F(HEAD, 0)], 1, true);
    p.fill([...q, F(HEAD, 0)], s > 0 ? 0.8 : 0.42);
    p.path(q, 1.8, 1);
  }
  const face = [...flange(F, 0.075, 0.035), ...flange(F, -0.075, -0.035).reverse()];
  p.fill(face, 1, true);
  p.fill(face, 0.95);
  p.path([F(HEAD - 0.25, 0), F(HEAD + 0.25, 0)], 1.3, 0.7, true);
  for (const x of [-0.29, 0.29]) {
    p.fill(box(HEAD + x - 0.03, HEAD + x + 0.03, -0.095, 0.095), 1, true);
    p.fill(box(HEAD + x - 0.03, HEAD + x + 0.03, -0.095, 0.095), (q) =>
      len(q) > 1.75 ? 0.9 : 0.5,
    );
    p.path(closed(box(HEAD + x - 0.03, HEAD + x + 0.03, -0.095, 0.095)), 1.3, 1);
  }
}
function maces(c: Cut) {
  const p = pen(c);
  for (const F of FRAMES) mace(p, F, c);
  return p.done(0.45);
}

/** Lightning with branches that leave outward. */
function strike(p: Pen, q: P[], w: number, R: () => number, depth: number) {
  p.path(
    q,
    (u) => w * (1 - 0.65 * u ** 1.4) * (0.8 + 0.35 * Math.sin(u * 37)),
    (u) => 1 - 0.2 * u,
  );
  if (!depth) return;
  const n = q.length - 1;
  for (let i = Math.round(n * 0.12); i < n * 0.92; i += Math.round(n * (0.13 + 0.14 * R()))) {
    const A = q[Math.max(0, i - 3)];
    const B = q[Math.min(n, i + 3)];
    const dir = Math.atan2(B[0] - A[0], B[1] - A[1]) / D;
    const out = Math.atan2(q[i][0], q[i][1]) / D;
    const s = Math.sin((out - dir) * D) > 0 ? 1 : -1;
    let e = flat(q[i], dir + s * (25 + 25 * R()))(0, 0.14 + 0.24 * R());
    const l = len(e);
    if (l > 2.18) e = [(e[0] * 2.18) / l, (e[1] * 2.18) / l];
    if (l < 1.08) continue;
    strike(p, jag(q[i], e, 0.17, R, 3), w * 0.5, R, depth - 1);
  }
}
/** Round each mace it winds: where it passes behind the shaft it is not drawn. */
function bolts(c: Cut) {
  const p = pen(c);
  FRAMES.forEach((F, k) => {
    for (const phase of [0]) {
      const R = rnd(40 + k * 7 + Math.round(phase));
      const turns = 3;
      for (let i = 0; i < turns; i++) {
        const q: P[] = [];
        for (let j = 0; j <= 8; j++) {
          const v = j / 8;
          const t = Math.PI * v + phase;
          const x = -0.62 + ((i + phase / TAU + v * 0.62) * 1.45) / turns;
          q.push(F(x, (0.15 + 0.05 * R()) * Math.cos(t)));
        }
        const j = q.slice(1).flatMap((b, m) => jag(q[m], b, 0.16, R, 2).slice(m ? 1 : 0));
        strike(p, j, 2.6 * (c === 2 ? 1.1 : 1), R, c === 2 ? 0 : 1);
      }
    }
    // from the spike it leaps on, toward the other mace
    const R = rnd(91 + k * 5);
    const a = F(1.5, 0.0);
    const from = Math.atan2(a[0], a[1]) / D;
    const m = pol(1.86, from + 30);
    const e = pol(1.5, from + 62);
    strike(
      p,
      [...jag(a, m, 0.13, R, 4), ...jag(m, e, 0.13, R, 4).slice(1)],
      c === 2 ? 2.6 : 3.4,
      R,
      c === 2 ? 0 : 2,
    );
  });
  return p.done(0.45);
}
/** Bursts of three: at three places three prongs strike from one point. */
function bursts(c: Cut) {
  const p = pen(c);
  for (let k = 0; k < 3; k++)
    for (let j = 0; j < 3; j++) {
      const R = rnd(7 + k * 13 + j * 3);
      const a = k * 120 + 60;
      strike(
        p,
        jag(pol(1.12, a), pol(2.08 - 0.12 * Math.abs(j - 1), a + (j - 1) * 21), 0.11, R, 5),
        2.9,
        R,
        c ? 0 : 1,
      );
      p.dot(pol(1.12, a), 0.03);
    }
  return p.done(0.45);
}

/** A knot of one strap that passes over and under itself, worked out point by point. */
function knot(p: Pen, o: P, size: number, turn: number, w: number, line: number) {
  const n = 240;
  const curveAt = (t: number) => {
    const r = size * (0.62 + 0.38 * Math.cos(1.5 * t));
    return {
      x: o[0] + r * Math.sin(t + turn),
      y: o[1] + r * Math.cos(t + turn),
      z: Math.sin(1.5 * t + 0),
    };
  };
  const q = Array.from({ length: n }, (_, i) => curveAt((i / n) * TAU * 2));
  const rim = Array.from({ length: 60 }, (_, i): P => {
    const z = pol(size + w * 1.5, i * 6);
    return [o[0] + z[0], o[1] + z[1]];
  });
  p.fill(rim, 1, true);
  p.fill(rim, ([x, y]) => {
    let top = -2;
    let v = 0;
    const far = q.map((s) => (s.x - x) ** 2 + (s.y - y) ** 2);
    for (let i = 0; i < n; i++) {
      const d2 = far[i];
      if (d2 > (w * 1.5) ** 2 || d2 > far[(i + 1) % n] || d2 > far[(i + n - 1) % n]) continue;
      const s = q[i];
      // over and under in turn along the strap
      const z =
        Math.sin(3 * ((i / n) * TAU * 2) * 0.5 + Math.PI / 2) * (i < n / 2 ? 1 : 1) + s.z * 0.5;
      if (z <= top) continue;
      top = z;
      const d = Math.sqrt(d2);
      v = d > w ? 0 : d > w - line ? 1 : 0.18 + 0.5 * ss(w, 0, d) ** 2;
    }
    return v;
  });
}
/** The wind: three arms that open outward and curl over at their ends. Each holds a carved knot. */
const KNOTS = [20, 140, 260];
function wind(c: Cut) {
  const p = pen(c);
  const R = rnd(12);
  for (let k = 0; k < 3; k++) {
    const n = c === 2 ? 3 : c ? 5 : 8;
    for (let j = 0; j < n; j++) {
      const s = j / (n - 1);
      const curl = c === 2 ? j === 0 : j === 0 || j === 3;
      const sweep = (j === 0 ? 205 : j === 3 ? 168 : 150 + 45 * R()) - 10 * s;
      const wave = R() * 2;
      const q: P[] = [];
      for (let i = 0; i <= 110; i++) {
        const u = i / 110;
        const r = mix(1.1, 2.02, u ** 0.85) - (0.05 + 0.24 * Math.sin(Math.PI * u) ** 0.8) * s;
        q.push(pol(r + 0.018 * Math.sin(u * 13 + wave), k * 120 - 60 + sweep * u + 14 * s));
      }
      if (curl) {
        const e = q[110];
        const b = q[108];
        const F = flat(e, Math.atan2(e[0] - b[0], e[1] - b[1]) / D);
        const r0 = j ? 0.09 : 0.15;
        for (let i = 1; i <= 50; i++) {
          const t = (i / 50) * 600 * D;
          const r = r0 * (1 - 0.85 * (i / 50));
          q.push(F(r0 - r * Math.cos(t), r * Math.sin(t)));
        }
      }
      const w = c === 2 ? [2.6, 1.6, 1.2][j] : curl ? 3.4 : [1, 2, 0.9, 1.5][j % 4];
      p.path(
        q,
        (u) => w * (0.2 + 0.8 * Math.sin(Math.PI * Math.min(1, u ** 0.8 * 0.92 + 0.03))),
        (u) => ss(0, 0.15, u) * (curl ? 1 : 0.85 * (1 - 0.7 * ss(0.7, 1, u))),
      );
    }
  }
  if (c < 2)
    for (const a of KNOTS) {
      knot(p, pol(1.72, a), 0.25, a * D, 0.05, 0.014);
      const o = pol(1.72, a);
      for (const r of [0.335, 0.37])
        p.path(
          Array.from({ length: 73 }, (_, i): P => {
            const z = pol(r, i * 5);
            return [o[0] + z[0], o[1] + z[1]];
          }),
          r < 0.35 ? 2.4 : 1.1,
          1,
        );
    }
  else for (const a of KNOTS) p.dot(pol(1.72, a), 0.09);
  return p.done(0.5);
}
export function windfury(): Drawn {
  const art: Record<string, Plane> = {
    maces: maces(0),
    "maces-mid": maces(1),
    "maces-small": maces(2),
    bolts: bolts(1),
    "bolts-small": bolts(2),
    bursts: bursts(1),
    wind: wind(0),
    "wind-mid": wind(1),
    "wind-small": wind(2),
  };
  const b = pen(1);
  for (const F of FRAMES) {
    b.fill([...flange(F, 0.33, 0.12), ...flange(F, -0.33, -0.12).reverse()]);
    b.fill(SPIKE.map(([x, y]) => F(HEAD + x, y)));
    b.path([F(-1.32, 0), F(0.8, 0)], 19);
    b.dot(F(-1.4, 0), 0.085);
  }
  art.body = b.done(0.7);
  art["maces-bloom"] = bloom(art.maces, 64, [0.4, 0.4, 0.5]);
  art["bolts-bloom"] = bloom(art.bolts, 64, [0.8, 0.8, 0.8]);
  art.halo = draw(64, (r) => 0.7 * band(r, 1.4, 0.34) + 0.35 * band(r, 1.95, 0.2));
  art.veil = veil(64, 2, 5, 0);
  return shipped(art);
}
