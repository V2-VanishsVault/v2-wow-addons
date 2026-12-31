// Snare: a steel trap, half open, as the rim; inside it a tied rope with a thorny vine.
import { curve, D, type Drawn, type P, type Plane, pol, rnd } from "./light.ts";
import { band, closed, pen, ringNoise, shipped } from "./tree-kit.ts";
import {
  bent,
  bloom,
  type Cut,
  draw,
  flat,
  mix,
  type Pen,
  side,
  swell,
  TAU,
  wedge,
} from "./wild-kit.ts";

// Two jaws, one above and one below, joined at 90 and 270 degrees. They stand half up, so each is a little less than
// half a circle and comes closer to the middle at its top.
const jawR = (deg: number) => 1.86 - 0.075 * Math.abs(Math.cos(deg * D)) ** 1.5;
const THICK = 0.1;
const TEETH = 10; // on each jaw
type Tooth = { deg: number; h: number; half: number };
const teethOf = (jaw: number): Tooth[] =>
  Array.from({ length: TEETH }, (_, i) => {
    const t = (i + (jaw ? 0.75 : 0.25)) / (TEETH - 0.5); // the teeth of one jaw close between those of the other
    const deg = jaw * 180 - 90 + 19 + 142 * t;
    const mid = Math.sin(Math.PI * t);
    return { deg, h: (i % 2 ? 0.31 : 0.41) * (0.72 + 0.28 * mid), half: 0.14 };
  });
const JAWS = [0, 1].map((jaw) => ({
  from: jaw * 180 - 90 + 7,
  to: jaw * 180 + 90 - 7,
  teeth: teethOf(jaw),
}));
const toothShape = (t: Tooth) => {
  const F = bent(jawR(t.deg) - THICK * 0.7, t.deg);
  return {
    left: curve([F(-t.half, 0), F(-t.half * 0.55, -t.h * 0.42), F(0, -t.h)], 8),
    right: curve([F(t.half, 0), F(t.half * 0.55, -t.h * 0.42), F(0, -t.h)], 8),
    foot: F(-0.012, 0),
    F,
  };
};
const arcOf = (from: number, to: number, off: number) => {
  const n = 150;
  return Array.from({ length: n + 1 }, (_, i) => {
    const deg = mix(from, to, i / n);
    return pol(jawR(deg) + off, deg);
  });
};
function trap(c: Cut) {
  const p = pen(c);
  const small = c === 2;
  const R = rnd(3);
  for (const jaw of JAWS) {
    for (const t of jaw.teeth) {
      const { left, right, foot, F } = toothShape(t);
      p.fill([...left, foot], small ? 1 : 0.95);
      p.fill([...right, foot], small ? 0.6 : 0.3);
      if (small) continue;
      p.path(left, 1.5, 1);
      p.path(right, 1.4, 0.85);
      p.path([foot, F(0, -t.h)], 1.2, 1);
      if (!c && R() < 0.6) p.path([F(0.03, -t.h * 0.3), F(0.055, -t.h * 0.22)], 1.2, 0.8); // a nick
    }
    // the bar: a bright bevel outside, a flat face with wear, a dark one inside
    const at = [THICK, THICK * 0.45, -THICK * 0.45, -THICK].map((o) => arcOf(jaw.from, jaw.to, o));
    p.fill([...at[0], ...at[3].slice().reverse()], 1, true);
    p.fill([...at[0], ...at[1].slice().reverse()], small ? 1 : 0.62);
    p.fill([...at[1], ...at[2].slice().reverse()], (q) => {
      if (small) return 0.42;
      const deg = Math.atan2(q[0], q[1]) / D;
      const r = Math.hypot(...q);
      return 0.2 + 0.32 * ringNoise(deg, 60, 5, r * 9) + 0.16 * ringNoise(deg, 260, 8, r * 30);
    });
    p.fill([...at[2], ...at[3].slice().reverse()], small ? 0.3 : 0.14);
    if (small) {
      p.path(at[0], 0.8, 1);
      continue;
    }
    p.path(at[0], 2, 1);
    p.path(at[1], 1.1, 1);
    p.path(at[2], 1, 0.7);
    p.path(at[3], 1.5, 0.95);
    for (const end of [0, at[0].length - 1]) p.path([at[0][end], at[3][end]], 2, 1);
    // a rivet under each tooth
    for (const t of jaw.teeth) {
      const o = pol(jawR(t.deg), t.deg);
      p.dot(o, 0.036, 0.9);
      p.hole([o[0] + 0.007, o[1] - 0.007], 0.024, 0.75);
      p.dot([o[0] - 0.009, o[1] + 0.009], 0.012, 1);
    }
  }
  for (const s of [1, -1]) hinge(p, c, s);
  return p.done(0.45);
}
/** The joint of the two jaws: a leaf spring bent round a pin, that reaches out past the rim. */
const springShape = (s: number) => {
  const F = flat([s * 1.86, 0], s * 90);
  const half = curve(
    [F(-0.3, -0.05), F(-0.24, 0.13), F(-0.1, 0.24), F(0.1, 0.24), F(0.24, 0.13), F(0.3, -0.05)],
    10,
  );
  return { F, half };
};
function hinge(p: Pen, c: Cut, s: number) {
  const { F, half } = springShape(s);
  const small = c === 2;
  const inner = side(half, () => -0.075);
  const leaf = [...half, ...inner.slice().reverse()];
  p.fill(leaf, 1, true);
  p.fill(leaf, small ? 0.8 : 0.4);
  if (!small) {
    p.path(half, 2.1, 1);
    p.path(inner, 1.4, 0.9);
    p.path(
      side(half, () => -0.032),
      1,
      0.7,
    );
  }
  const o = F(0, 0);
  p.hole(o, 0.17);
  p.dot(o, 0.145, small ? 1 : 0.95);
  if (small) {
    p.hole(o, 0.06);
    return;
  }
  p.hole(o, 0.122);
  p.fill(
    Array.from({ length: 40 }, (_, i): P => {
      const q = pol(0.118, i * 9);
      return [o[0] + q[0], o[1] + q[1]];
    }),
    (q) => 0.25 + 1.6 * Math.max(0, (q[1] - o[1]) * 0.8 - (q[0] - o[0])) * 1.5,
  );
  p.dot(o, 0.056, 1);
  p.hole(o, 0.042);
  p.path([F(-0.035, -0.02), F(0.035, 0.02)], 2, 1); // the slot of the screw
}

const ROPE = 1.235;
const ropeR = (deg: number) =>
  ROPE + 0.02 * Math.sin(deg * 3 * D) + 0.012 * Math.sin(deg * 7 * D + 1);
function strand(p: Pen, c: Cut, mid: P[], w: number, twists: number) {
  // A rope: slanted turns of three strands, each round and lit along its back.
  const l = side(mid, () => w);
  const r = side(mid, () => -w);
  p.fill([...l, ...r.slice().reverse()], 1, true);
  const n = mid.length - 1;
  const lay = 0.9;
  for (let k = -1; k <= twists; k++) {
    const turn = Array.from({ length: 11 }, (_, i): P => {
      const v = i / 10;
      const u = (k + lay * (v + 0.32 * Math.sin(TAU * v) * -0.35)) / twists;
      const j = Math.max(0, Math.min(n, u * n));
      const a = Math.floor(j);
      const b = Math.min(n, a + 1);
      const f = j - a;
      const L: P = [mix(l[a][0], l[b][0], f), mix(l[a][1], l[b][1], f)];
      const Q: P = [mix(r[a][0], r[b][0], f), mix(r[a][1], r[b][1], f)];
      return [mix(L[0], Q[0], v), mix(L[1], Q[1], v)];
    });
    if (k < 0) continue;
    p.path(turn, swell(c === 2 ? 2.2 : 4.6, 0.35), c === 2 ? 0.9 : 0.42);
    if (c < 2) p.path(turn, swell(2, 0.2), 1);
  }
  if (c < 2) {
    p.path(l, 1.3, 0.9);
    p.path(r, 1.1, 0.6);
  }
}
function rope(c: Cut) {
  const p = pen(c);
  const R = rnd(9);
  const small = c === 2;
  const ring = Array.from({ length: 361 }, (_, i) => pol(ropeR(i), i));
  if (small) strand(p, c, ring, 0.05, 34);
  else strand(p, c, ring, 0.052, 92);
  // the vine: it winds round the rope, over and under, and every thorn points another way
  const vineR = (deg: number) => ropeR(deg) + 0.115 * Math.sin(deg * 5 * D + 0.4);
  const over = (deg: number) => Math.cos(deg * 5 * D + 0.4) > 0;
  const w = small ? 2.6 : 4.4;
  for (let part = 0; part < 10; part++) {
    const from = (part * 36 - 18 - 0.4 / D / 5 + 360) % 360;
    const q = Array.from({ length: 37 }, (_, i) => pol(vineR(from + i), from + i));
    const top = over(from + 18);
    if (top) p.path(q.slice(5, 32), w + (small ? 1.6 : 4), 1, true);
    p.path(top ? q : q.filter((_, i) => i < 9 || i > 27), w, small ? 1 : 0.55);
    if (!small)
      p.path(
        side(top ? q : q.slice(0, 9), () => 0.007),
        1.6,
        1,
      );
    if (!small && !top)
      p.path(
        side(q.slice(28), () => 0.007),
        1.6,
        1,
      );
  }
  const n = small ? 14 : 44;
  for (let i = 0; i < n; i++) {
    const deg = (i * 360) / n + 3 * R();
    const s = i % 2 ? 1 : -1;
    if (!over(deg) && Math.abs(vineR(deg) - ropeR(deg)) < 0.07) continue;
    const F = bent(vineR(deg), deg);
    const l = (small ? 0.12 : 0.075 + 0.045 * R()) * (s < 0 ? 0.8 : 1);
    p.fill(
      curve([F(-0.03, 0), F(0.012, s * l * 0.4), F(0.055, s * l)], 5).concat(
        curve([F(0.055, s * l), F(0.03, s * l * 0.35), F(0.035, 0)], 5),
      ),
      1,
    );
  }
  if (!small)
    for (let i = 0; i < 9; i++) {
      // a leaf now and then
      const deg = 14 + i * 40 + 8 * R();
      const s = i % 2 ? 1 : -1;
      const o = bent(vineR(deg), deg)(0, s * 0.02);
      const F = flat(o, deg + (s > 0 ? 30 : 140));
      const l = 0.13 + 0.03 * R();
      const L = curve([F(0, 0), F(-0.045, l * 0.45), F(0, l)], 8);
      const O = curve([F(0, 0), F(0.045, l * 0.45), F(0, l)], 8);
      p.fill([...L, ...O.slice().reverse()], 1, true);
      p.fill([...L, F(0, 0)], 0.7);
      p.fill([...O, F(0, 0)], 0.25);
      p.path(closed([...L, ...O.slice().reverse()]), 1.2, 1);
    }
  // the knot, with two loose ends
  for (const at of [0, 180]) {
    const F = flat(pol(ROPE, at), at + 90);
    const s = small ? 0.045 : 0.042;
    const loop = curve(
      [
        F(-0.16, 0.0),
        F(-0.06, 0.1),
        F(0.07, 0.07),
        F(0.1, -0.04),
        F(0, -0.1),
        F(-0.1, -0.04),
        F(-0.04, 0.05),
        F(0.16, 0.0),
      ].map((q) => q),
      8,
    );
    strand(p, c, loop, s, small ? 9 : 22);
    for (const e of [1, -1]) {
      const G = flat(pol(ROPE, at), at);
      const tail = curve(
        [G(e * 0.06, 0.05), G(e * 0.13, 0.13), G(e * 0.12, 0.23), G(e * 0.19, 0.31)],
        8,
      );
      strand(p, c, tail, s * 0.8, small ? 5 : 11);
      if (!small)
        for (let k = -2; k <= 2; k++) {
          const z = tail[tail.length - 1];
          p.path(
            [
              z,
              [
                z[0] + e * (0.05 + 0.01 * k) * (at ? -1 : 1),
                z[1] + (at ? -1 : 1) * (0.06 - 0.022 * k * k * 0.3 + 0.02 * k),
              ],
            ],
            1.3,
            0.9,
          );
        }
    }
  }
  return p.done(0.5);
}
export function snare(): Drawn {
  const art: Record<string, Plane> = {
    trap: trap(0),
    "trap-mid": trap(1),
    "trap-small": trap(2),
    rope: rope(0),
    "rope-mid": rope(1),
    "rope-small": rope(2),
  };
  const b = pen(1);
  for (const jaw of JAWS) {
    b.fill([...arcOf(jaw.from, jaw.to, THICK), ...arcOf(jaw.from, jaw.to, -THICK).reverse()]);
    for (const t of jaw.teeth) {
      const { left, right } = toothShape(t);
      b.fill([...left, ...right.slice().reverse()]);
    }
  }
  for (const s of [1, -1]) {
    const { F, half } = springShape(s);
    b.fill([...half, ...side(half, () => -0.075).reverse()]);
    b.dot(F(0, 0), 0.15);
  }
  art.body = b.done(0.7);
  art["trap-bloom"] = bloom(art.trap, 64, [0.4, 0.4, 0.5]);
  art.halo = draw(64, (r) => 0.7 * band(r, 1.25, 0.2) + 0.35 * band(r, 1.86, 0.2));
  art.wedge = wedge(64, 17); // narrow: one glint that runs along the teeth
  return shipped(art);
}
