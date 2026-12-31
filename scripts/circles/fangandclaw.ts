// Fang and Claw: three strikes of a paw make the ring, a cat's eye watches at the top, and a row of teeth goes round inside.
import { curve, type Drawn, type P, type Plane, pol, rnd, ss } from "./light.ts";
import { closed, pen, ringNoise, shipped } from "./tree-kit.ts";
import { bent, bloom, type Cut, draw, flat, mix, type Pen, side, swell, veil } from "./wild-kit.ts";

/**
 * Each mark: from and to in degrees, where it starts and ends, and how wide it is torn. Three strikes of a paw, each
 * four marks side by side that rake from the outer rim inwards. They cross the ring instead of following it: marks that
 * run along it look like plain rings.
 */
const STRIKES = [50, 141, 232];
const PAW: [number, number, number, number, number][] = [
  [0, 32, 2.07, 1.6, 0.05],
  [12, 53, 2.15, 1.5, 0.074],
  [27, 69, 2.13, 1.47, 0.078],
  [44, 78, 2.05, 1.52, 0.056],
];
const MARKS = STRIKES.flatMap((at) =>
  PAW.map(([a0, a1, r0, r1, w]): (typeof PAW)[number] => [at + a0, at + a1, r0, r1, w]),
);
const torn = (u: number, w: number) =>
  w * Math.min(1, (u * 5) ** 0.7) * (1 - ss(0.36, 1, u)) ** 0.75;
function mark(i: number) {
  const [a0, a1, r0, r1, w] = MARKS[i];
  const N = 180;
  const mid = Array.from({ length: N + 1 }, (_, k) => {
    const u = k / N;
    return pol(mix(r0, r1, u) + 0.05 * Math.sin(Math.PI * u), mix(a0, a1, u));
  });
  // Skin tears in flakes: long smooth runs with sudden notches.
  const rough = (u: number, s: number) => {
    const deg = mix(a0, a1, u);
    const saw = (ringNoise(deg, 150, s) * 3) % 1;
    return 0.76 + 0.3 * ringNoise(deg, 40, s + 3) + 0.24 * saw ** 4;
  };
  return {
    mid,
    outer: side(mid, (u) => torn(u, w) * rough(u, i * 7 + 1)),
    inner: side(mid, (u) => -torn(u, w) * rough(u, i * 7 + 2)),
    w,
  };
}
const GASHES = MARKS.map((_, i) => mark(i));

// ---- the eye, drawn flat: x to the right, y up, its middle on the ring
const E = flat([0, 1.775], 0);
const C = (q: [number, number][], n = 14) =>
  curve(
    q.map(([x, y]) => E(x, y)),
    n,
  );
const UPPER = C([
  [-0.66, 0.05],
  [-0.5, 0.12],
  [-0.27, 0.27],
  [0.0, 0.325],
  [0.27, 0.27],
  [0.5, 0.12],
  [0.66, 0.05],
]);
const LOWER = C([
  [-0.66, 0.05],
  [-0.46, -0.05],
  [-0.24, -0.2],
  [0, -0.25],
  [0.24, -0.2],
  [0.46, -0.05],
  [0.66, 0.05],
]);
const ALMOND = [...UPPER, ...LOWER.slice().reverse()];
const MIDDLE = E(0, 0.03);
function eye(p: Pen, c: Cut) {
  p.fill(ALMOND, 1, true);
  p.fill(ALMOND, (q) => {
    const dx = q[0] - MIDDLE[0];
    const dy = q[1] - MIDDLE[1];
    const r = Math.hypot(dx, dy);
    const deg = (Math.atan2(dx, dy) * 180) / Math.PI;
    const slit = Math.abs(dx) / (0.052 * Math.max(0.001, 1 - (dy / 0.255) ** 2) ** 0.8);
    if (Math.abs(dy) < 0.25 && slit < 1) return 0;
    if (r > 0.3) return (c === 2 ? 0.05 : 0.13) * ss(0.7, 0.3, Math.abs(dx)); // the white of the eye, in shadow
    const threads = c === 2 ? 0.5 : ringNoise(deg, 190, 3);
    const lid = ss(0.31, 0.16, dy);
    const v =
      (0.62 + 0.38 * ss(0.17, 0.05, r)) * (0.62 + 0.6 * threads) * (0.45 + 0.55 * lid) +
      0.25 * ss(-0.02, -0.2, dy);
    return ss(0.3, 0.275, r) * v;
  });
  const k = c === 2 ? 1.05 : 1;
  p.path(UPPER, swell(6.2 * k, 0.3), 1);
  p.path(LOWER, swell(3.4 * k, 0.35), 1);
  if (c === 2) return;
  p.dot(E(-0.1, 0.15), 0.03, 1);
  p.dot(E(-0.045, 0.2), 0.013, 1);
  // a heavy brow: strokes of fur that part above the middle and run down to the corners
  for (const s of [1, -1])
    for (let i = 0; i < 4; i++) {
      const y = 0.365 + 0.018 * i;
      const from = 0.05 + 0.13 * i;
      p.path(
        C([
          [s * from, y - 0.1 * from],
          [s * (from + 0.17), y - 0.03 - 0.3 * from],
          [s * (from + 0.36), y - 0.15 - 0.34 * from],
        ]),
        swell(3 - 0.3 * i, 0.12, 0.35),
        0.95,
      );
    }
  for (const s of [1, -1])
    p.path(
      C([
        [s * 0.62, 0.05],
        [s * 0.72, 0.035],
        [s * 0.82, -0.05],
      ]),
      (u) => 5.5 * (1 - u) + 0.5,
      1,
    );
}
/** For the smallest portraits: four marks would run together, so two broad ones for each strike, and a plain eye. */
function tiny() {
  const p = pen(2);
  for (const at of STRIKES)
    for (const from of [4, 36]) {
      const line = Array.from({ length: 41 }, (_, k) =>
        pol(mix(2.13, 1.5, k / 40) + 0.05 * Math.sin((Math.PI * k) / 40), at + from + k),
      );
      p.path(line, (u) => torn(u, 0.1) * 90 + 0.6, 1);
    }
  p.fill(ALMOND, 1, true);
  p.fill(ALMOND, (q) => (Math.hypot(q[0] - MIDDLE[0], q[1] - MIDDLE[1]) < 0.29 ? 1 : 0.4));
  p.path([E(0, 0.3), E(0, -0.24)], 5.5, 1, true);
  p.path(UPPER, 2, 1);
  return p.done(0.5);
}
function claws(c: Cut) {
  const p = pen(c);
  const R = rnd(14);
  for (const g of GASHES) {
    const shape = [...g.outer, ...g.inner.slice().reverse()];
    const n = g.mid.length - 1;
    if (c === 2) {
      p.path(g.mid, (u) => torn(u, g.w) * 120 + 0.5, 1);
      continue;
    }
    // the far wall catches the light, the near one lies in the dark
    for (let i = 0; i < n; i += 3) {
      const j = Math.min(n, i + 3);
      const at = (k: number, t: number): P => [
        mix(g.outer[k][0], g.inner[k][0], t),
        mix(g.outer[k][1], g.inner[k][1], t),
      ];
      const deg = i * 0.9;
      const flesh = 0.1 + 0.42 * ringNoise(deg, 170, 8);
      p.fill([at(i, 0), at(j, 0), at(j, 0.36), at(i, 0.36)], flesh);
      p.fill([at(i, 0.36), at(j, 0.36), at(j, 0.7), at(i, 0.7)], flesh * 0.4);
    }
    p.path(closed(shape), 1.5, 0.75);
    p.path(g.outer, (u) => 1 + 3 * Math.sin(Math.PI * u ** 0.55), 1);
    p.path(g.inner, (u) => 0.8 + 1.2 * Math.sin(Math.PI * u ** 0.6), 0.95);
    // threads along the bottom
    for (let k = 0; k < 2; k++) {
      const from = Math.round(n * (0.08 + 0.17 * k));
      const to = Math.round(from + n * (0.3 + 0.15 * R()));
      const t = 0.38 + 0.15 * k;
      p.path(
        Array.from({ length: to - from + 1 }, (_, i): P => {
          const a = g.outer[from + i];
          const b = g.inner[from + i];
          return [mix(a[0], b[0], t), mix(a[1], b[1], t)];
        }),
        swell(1.3, 0.1),
        0.8,
      );
    }
    // splinters at the start, where the claw struck
    for (let k = 0; k < 4; k++) {
      const at = Math.round(n * (0.006 + 0.03 * k));
      const o = g.mid[at];
      const next = g.mid[at + 4];
      const long = Math.hypot(next[0] - o[0], next[1] - o[1]);
      const [dx, dy] = [(next[0] - o[0]) / long, (next[1] - o[1]) / long];
      const F = (x: number, y: number): P => [o[0] + dx * x - dy * y, o[1] + dy * x + dx * y];
      const s = k % 2 ? 1 : -1;
      p.line(
        [F(0, s * g.w * 0.4), F(-0.05, s * g.w * 0.9), F(-0.13 - 0.03 * k, s * g.w * 1.2)],
        (u) => 3 * (1 - u) + 0.4,
        0.95,
        6,
      );
    }
    for (let k = 0; k < 9; k++) {
      // flakes that fly off
      const z = R();
      const o = g.outer[Math.round(n * (0.05 + 0.75 * z))];
      const l = 1 + (0.02 + 0.03 * R()) / Math.hypot(...o);
      p.dot([o[0] * l, o[1] * l], 0.006 + 0.01 * R() ** 2, 0.9);
    }
  }
  eye(p, c);
  return p.done(0.5);
}
/** The jaw: teeth of different lengths on a gum line, their points toward the face. */
function teeth(c: Cut) {
  const p = pen(c);
  const n = c === 2 ? 16 : 28;
  const gum = 1.375;
  for (let i = 0; i < n; i++) {
    const long = c === 2 ? i % 4 === 0 : i % 7 === 0;
    const next = !long && c < 2 && (i % 7 === 1 || i % 7 === 6);
    const F = bent(gum, (i * 360) / n);
    const w = (Math.PI * gum) / n;
    const half = w * (long ? 1.12 : next ? 0.72 : 0.84);
    const h = long ? 0.31 : next ? 0.13 : 0.19;
    const lean = 0.03;
    const L = curve([F(-half, 0), F(-half * 0.72, -h * 0.45), F(lean, -h)], 10);
    const O = curve([F(half, 0), F(half * 0.62 + lean * 0.5, -h * 0.5), F(lean, -h)], 10);
    const ridge = curve([F(-half * 0.1, 0), F(0, -h * 0.5), F(lean, -h)], 10);
    p.fill([...L, ...ridge.slice().reverse()], c === 2 ? 1 : 0.92);
    p.fill([...O, ...ridge.slice().reverse()], c === 2 ? 0.7 : 0.34);
    if (c === 2) continue;
    p.path(L, 1.3, 1);
    p.path(O, 1.3, 0.9);
    if (long)
      for (const x of [-0.45, 0.3])
        p.path([F(half * x, -0.02), F(half * x * 0.6, -h * 0.4)], swell(1.2, 0.2), 0.8);
    // the gum swells over each root
    p.path(
      curve(
        [F(-w * 0.98, 0.0), F(-half * 0.5, 0.03), F(0, 0.042), F(half * 0.5, 0.03), F(w * 0.98, 0)],
        6,
      ),
      2.1,
      1,
    );
  }
  if (c === 2) p.arc(gum, 0, 360, 1.1, 0.8);
  return p.done(0.5);
}
export function fangandclaw(): Drawn {
  const art: Record<string, Plane> = {
    claws: claws(0),
    "claws-mid": claws(1),
    "claws-small": claws(2),
    "claws-tiny": tiny(),
    teeth: teeth(0),
    "teeth-mid": teeth(1),
    "teeth-small": teeth(2),
  };
  const b = pen(1);
  for (const g of GASHES) b.fill([...g.outer, ...g.inner.slice().reverse()]);
  b.fill(ALMOND);
  art.body = b.done();
  art["claws-bloom"] = bloom(art.claws, 64, [0.5, 0.5, 0.45]);
  // The eye glows; the rest only a little.
  art.halo = draw(64, (r, _d, x, y) => {
    const e = Math.exp(-(((x / 0.55) ** 2 + ((y - 1.79) / 0.36) ** 2) * 0.9));
    return e + 0.22 * Math.exp(-(((r - 1.6) / 0.4) ** 2));
  });
  art.veil = veil(64, 1.6, 3, 0.35);
  return shipped(art);
}
