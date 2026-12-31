// Deadeye: a target with marks for the distance, a lens of thin blades, and one long arrow that crosses it all.
import { curve, D, type Drawn, type P, type Plane, pol, ss } from "./light.ts";
import { band, closed, field, fieldSize, pen, shipped } from "./tree-kit.ts";
import { bent, bloom, type Cut, draw, flat, type Pen, swell, veil } from "./wild-kit.ts";

const AIM = 42; // where the arrow points when the circle starts

/** The lens: nine blades, each over the next, that leave an opening of nine sides. */
const lens = (c: Cut) =>
  field(
    fieldSize(c),
    (r, deg) => {
      const n = c === 2 ? 7 : 9;
      const step = 360 / n;
      const open = 1.06;
      const out = 1.4;
      const px = [1, 1.7, 3][c];
      if (r > out + 0.05 || r < 1) return 0;
      const ring = ss(0.013 * px, 0.004 * px, Math.abs(r - out));
      if (r > out) return ring;
      // An edge is a straight line that touches the opening: at distance r it has run on by acos(open / r).
      const run = r > open ? Math.acos(open / r) / D : 0;
      const w = ((((deg - run * 1.0) % step) + step) % step) / step;
      const wide = (0.0075 * px) / ((r * step * D) as number);
      const line =
        r > open ? Math.max(ss(wide, wide * 0.3, w), ss(1 - wide, 1 - wide * 0.3, w)) : 0;
      const sheen = 0.1 + 0.5 * (1 - w) ** 2.2;
      const inside = ss(open, open + 0.012, r);
      return Math.max(ring, line, inside * sheen * (c === 2 ? 0.7 : 1) * ss(out, out - 0.02, r));
    },
    4,
  );

/** Our own signs for the distance: strokes and dots in a small frame, one more at each step. */
function sign(p: Pen, deg: number, count: number) {
  const F = bent(1.775, deg);
  const bars = count % 4;
  const dots = Math.floor(count / 4);
  for (let i = 0; i < bars; i++) {
    const x = (i - (bars - 1) / 2) * 0.05;
    p.path([F(x - 0.012, -0.045), F(x + 0.012, 0.045)], 2.1, 1);
  }
  for (let i = 0; i < dots; i++) p.dot(F((i - (dots - 1) / 2) * 0.055, bars ? 0.085 : 0), 0.013);
  p.path([F(-0.1, -0.075), F(0.1, -0.075)], 1.2, 0.8);
}
function scale(c: Cut) {
  const p = pen(c);
  const small = c === 2;
  p.arc(2.0, 0, 360, small ? 2.1 : 3, 1);
  if (!small) p.arc(2.045, 0, 360, 0.9, 0.55);
  p.arc(1.6, 0, 360, small ? 1.1 : 1.7, 0.95);
  if (!small) p.arc(1.565, 0, 360, 0.8, 0.5);
  for (let i = 0; i < 120; i++) {
    const major = i % 15 === 0;
    const mid = i % 5 === 0;
    if (small && !(i % 10 === 0)) continue;
    p.path(
      [pol(2.0, i * 3), pol(major ? 1.85 : mid ? 1.9 : 1.945, i * 3)],
      small ? 1.3 : major ? 3 : mid ? 1.9 : 1.1,
      major || mid ? 1 : 0.75,
    );
  }
  // four posts of a reticle, each with its marks, and a wedge that points in
  for (let k = 0; k < 4; k++) {
    const F = flat([0, 0], k * 90);
    p.path([F(0, 2.2), F(0, 1.47)], (u) => (small ? 2.6 : 5) * (1 - 0.7 * u), 1);
    p.fill([F(-0.055, 2.2), F(0.055, 2.2), F(0, 2.02)], 1);
    if (small) continue;
    for (let i = 0; i < 4; i++)
      p.path([F(-0.05 + 0.007 * i, 1.8 - i * 0.075), F(0.05 - 0.007 * i, 1.8 - i * 0.075)], 1.5, 1);
    p.dot(F(0, 1.45), 0.02);
  }
  if (!small) for (let i = 0; i < 8; i++) sign(p, 22.5 + i * 45, i + 1);
  return p.done(0.5);
}

const A = flat([0, 0], AIM);
const pts = (q: [number, number][]) => q.map(([x, y]) => A(x, y));
const HEAD: [number, number][] = [
  [0, 2.21],
  [0.07, 2.05],
  [0.155, 1.84],
  [0.2, 1.68],
  [0.115, 1.735],
  [0.05, 1.77],
  [0.043, 1.62],
];
const VANE: [number, number][] = [
  [0.02, -1.34],
  [0.1, -1.44],
  [0.185, -1.6],
  [0.2, -1.78],
  [0.2, -2.02],
  [0.02, -1.92],
];
const other = (q: [number, number][]) => q.map(([x, y]): [number, number] => [-x, y]);
function arrow(c: Cut) {
  const p = pen(c);
  const small = c === 2;
  const w = small ? 0.055 : 0.03;
  // the shaft, a round rod: light on one side
  for (const [a, b] of [
    [1.03, 1.66],
    [-1.03, -2.12],
  ]) {
    p.fill(
      pts([
        [-w, a],
        [-w, b],
        [w, b],
        [w, a],
      ]),
      1,
      true,
    );
    p.fill(
      pts([
        [-w, a],
        [-w, b],
        [w * 0.1, b],
        [w * 0.1, a],
      ]),
      1,
    );
    p.fill(
      pts([
        [w * 0.1, a],
        [w * 0.1, b],
        [w, b],
        [w, a],
      ]),
      small ? 0.2 : 0.42,
    );
    if (!small)
      p.path(
        pts([
          [w, a],
          [w, b],
        ]),
        1.1,
        0.9,
      );
  }
  // the head: two ground faces, a ridge, and barbs
  const stout = (q: [number, number][]) =>
    q.map(([x, y]): [number, number] => [x * (small ? 1.4 : 1), y]);
  const left = [...pts(stout(other(HEAD))), A(0, 1.62)];
  const right = [...pts(stout(HEAD)), A(0, 1.62)];
  p.fill(left, 1, true);
  p.fill(right, 1, true);
  p.fill(left, small ? 1 : 0.9);
  p.fill(right, small ? 0.3 : 0.36);
  if (!small) {
    p.path(pts(HEAD), 1.7, 1);
    p.path(pts(other(HEAD)), 1.7, 1);
    p.path(
      pts([
        [0, 2.18],
        [0, 1.64],
      ]),
      1.4,
      1,
    );
    p.path(
      pts([
        [0.05, 2.02],
        [0.13, 1.79],
      ]),
      1.1,
      0.85,
    );
    for (let i = 0; i < 5; i++)
      p.path(
        pts([
          [-0.043, 1.6 - i * 0.027],
          [0.043, 1.61 - i * 0.027],
        ]),
        1.7,
        1,
      ); // the binding
  }
  // the feathers
  for (const s of [1, -1]) {
    const vane = pts(s > 0 ? VANE : other(VANE));
    p.fill(vane, 1, true);
    p.fill(vane, small ? (s > 0 ? 0.3 : 1) : s > 0 ? 0.2 : 0.42);
    if (small) continue;
    p.path(closed(vane), 1.5, 1);
    for (let i = 0; i < 20; i++) {
      // each barb leaves the quill and runs back
      const y = -1.36 - i * 0.029;
      const reach = Math.min(0.185, 0.03 + i * 0.026);
      if (i === 7 || i === 13) continue; // where the vane has split
      p.path(
        curve([A(s * 0.03, y), A(s * reach * 0.6, y - 0.045), A(s * reach, y - 0.1)], 6),
        swell(1.6, 0.4),
        s > 0 ? 0.75 : 1,
      );
    }
  }
  if (!small) {
    for (let i = 0; i < 4; i++)
      p.path(
        pts([
          [-0.036, -1.28 - i * 0.022],
          [0.036, -1.27 - i * 0.022],
        ]),
        1.5,
        1,
      );
    p.path(
      pts([
        [-0.036, -2.1],
        [-0.03, -2.2],
      ]),
      3,
      1,
    ); // the nock
    p.path(
      pts([
        [0.036, -2.1],
        [0.03, -2.2],
      ]),
      3,
      1,
    );
  }
  return p.done(0.45);
}
export function deadeye(): Drawn {
  const art: Record<string, Plane> = {
    lens: lens(1),
    "lens-small": lens(2),
    scale: scale(0),
    "scale-mid": scale(1),
    "scale-small": scale(2),
    arrow: arrow(0),
    "arrow-mid": arrow(1),
    "arrow-small": arrow(2),
  };
  const b = pen(1);
  const grow = (q: P[], by: number) => {
    b.fill(q);
    b.path(closed(q), by);
  };
  grow([...pts(HEAD), ...pts(other(HEAD)).reverse()], 7);
  grow([...pts(VANE), ...pts(other(VANE)).reverse()], 4);
  b.path(
    pts([
      [0, 1.03],
      [0, 1.7],
    ]),
    14,
  );
  b.path(
    pts([
      [0, -1.03],
      [0, -2.18],
    ]),
    14,
  );
  art.body = b.done(0.6);
  art["arrow-bloom"] = bloom(art.arrow, 64, [0.6, 0.6, 0.6]);
  art.halo = draw(64, (r) => 0.7 * band(r, 1.2, 0.24) + 0.5 * band(r, 1.95, 0.16));
  art.veil = veil(64, 1.2, 4, 0.1);
  return shipped(art);
}
