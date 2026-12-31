/**
 * The shapes of the Info Bar's icons (ADR-0139): signed distance functions on a grid of 24 by 24, x right, y down,
 * negative inside. Nothing is traced or taken from another AddOn or the game. info-bar-icons.ts turns them into
 * pixels. Some helpers and a few glyphs come from the owner's earlier icon generator, their own work.
 *
 * Rules: solid shapes, a margin of about 1.5, no line under 1.6 and no gap under 1.5 unless it may vanish, because
 * an icon is mostly seen at 14 to 20 pixels.
 */
import { clamp01, mix, mod, sdSegment, TAU } from "./texture-kit.ts";

export type Sdf = (x: number, y: number) => number;
type Point = readonly [number, number];

/** One piece of a color icon, drawn in order, each over the last. */
export type Part = {
  d: Sdf;
  /** Its color, 0xrrggbb. */
  c: number;
  /** How wide its rounded edge is, in grid units: small is a flat plate, large a ball. */
  round?: number;
  /** The highlight, 0 to 1. Metal has much, cloth little. */
  shine?: number;
  /** It lights itself: no shading, no outline. */
  glow?: boolean;
};
export type Glyph = { name: string; solid: Sdf; color?: readonly Part[] };

const rad = (deg: number): number => (deg * Math.PI) / 180;
const circle = (x: number, y: number, cx: number, cy: number, r: number): number =>
  Math.hypot(x - cx, y - cy) - r;
/** A line with round ends, w wide. */
const line = (x: number, y: number, ax: number, ay: number, bx: number, by: number, w: number) =>
  sdSegment(x, y, ax, ay, bx, by) - w / 2;
/** A box from its edges, with rounded corners. */
function rect(x: number, y: number, l: number, t: number, r: number, b: number, round = 0.6) {
  const qx = Math.abs(x - (l + r) / 2) - (r - l) / 2 + round;
  const qy = Math.abs(y - (t + b) / 2) - (b - t) / 2 + round;
  return Math.hypot(Math.max(qx, 0), Math.max(qy, 0)) + Math.min(Math.max(qx, qy), 0) - round;
}
const union = (...ds: number[]): number => Math.min(...ds);
const cut = (a: number, ...bs: number[]): number => Math.max(a, ...bs.map((b) => -b));
const both = (...ds: number[]): number => Math.max(...ds);

/** The distance to a closed polygon, its corners rounded by r. */
function poly(x: number, y: number, pts: readonly Point[], r = 0): number {
  let best = Number.POSITIVE_INFINITY;
  let inside = false;
  for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) {
    const [ax, ay] = pts[i] as Point;
    const [bx, by] = pts[j] as Point;
    best = Math.min(best, sdSegment(x, y, ax, ay, bx, by));
    if (ay > y !== by > y && x < ((bx - ax) * (y - ay)) / (by - ay) + ax) inside = !inside;
  }
  return (inside ? -best : best) - r;
}
function path(x: number, y: number, pts: readonly Point[], w: number): number {
  let best = Number.POSITIVE_INFINITY;
  for (let i = 1; i < pts.length; i++) {
    const [ax, ay] = pts[i - 1] as Point;
    const [bx, by] = pts[i] as Point;
    best = Math.min(best, sdSegment(x, y, ax, ay, bx, by));
  }
  return best - w / 2;
}
/** An arc with round ends, clockwise from one angle to another, in degrees; 0 is right, 90 down. */
function arc(
  x: number,
  y: number,
  cx: number,
  cy: number,
  r: number,
  w: number,
  from: number,
  to: number,
): number {
  const rel = mod(Math.atan2(y - cy, x - cx) - rad(from), TAU);
  if (rel <= rad(to - from)) return Math.abs(circle(x, y, cx, cy, r)) - w / 2;
  const end = (a: number) => circle(x, y, cx + r * Math.cos(rad(a)), cy + r * Math.sin(rad(a)), 0);
  return Math.min(end(from), end(to)) - w / 2;
}
/** An n-pointed star with a point up. inner is the radius between the points, as a share of r. */
function star(x: number, y: number, cx: number, cy: number, r: number, n: number, inner: number) {
  const step = TAU / n;
  const a = Math.abs(mod(Math.atan2(x - cx, cy - y) + step / 2, step) - step / 2);
  const d = Math.hypot(x - cx, y - cy);
  const [px, py] = [d * Math.cos(a), d * Math.sin(a)];
  // The edge runs from the point (r, 0) to the notch between two points.
  const [nx, ny] = [r * inner * Math.cos(step / 2), r * inner * Math.sin(step / 2)];
  const side = (nx - r) * py - ny * (px - r);
  return sdSegment(px, py, r, 0, nx, ny) * (side > 0 ? -1 : 1);
}
/** The same shape in a frame of its own: u runs from (ox, oy) in the direction deg, v to its right-hand side. */
const turned =
  (ox: number, oy: number, deg: number, f: Sdf): Sdf =>
  (x, y) => {
    const [c, s] = [Math.cos(rad(deg)), Math.sin(rad(deg))];
    return f((x - ox) * c + (y - oy) * s, -(x - ox) * s + (y - oy) * c);
  };
/** The parts of an icon as one: each cuts a gap into those under it, so that they stay apart in one color. */
const apart =
  (gap: number, ...ds: readonly Sdf[]): Sdf =>
  (x, y) => {
    let out = Number.POSITIVE_INFINITY;
    for (const d of ds) {
      const top = d(x, y);
      out = Math.min(Math.max(out, gap - top), top);
    }
    return out;
  };
const joined =
  (...ds: readonly Sdf[]): Sdf =>
  (x, y) =>
    Math.min(...ds.map((d) => d(x, y)));
const without =
  (a: Sdf, ...bs: readonly Sdf[]): Sdf =>
  (x, y) =>
    Math.max(a(x, y), ...bs.map((b) => -b(x, y)));

const STEEL = 0xb9c4d4;
const IRON = 0x7d8794;
const GOLD = 0xe8b23c;
const WOOD = 0x9a6234;
const LEATHER = 0x8a5230;
const DARK = 0x3a404c;

// Weapons lie along the diagonal, the handle at the bottom left.
const DIAG = -45;

function blade(length: number, half: number, tip: number): Sdf {
  return (u, v) =>
    poly(
      u,
      v,
      [
        [0, -half],
        [length - tip, -half],
        [length, 0],
        [length - tip, half],
        [0, half],
      ],
      0.3,
    );
}

const heart = (x: number, y: number, cx: number, cy: number, r: number): number => {
  const lobe = r * 0.56;
  const side = Math.abs(x - cx);
  return union(
    circle(side, y, r - lobe, cy - r * 0.32, lobe),
    poly(
      side,
      y,
      [
        [-1, cy - r * 0.45],
        [r * 0.3, cy - r * 0.45],
        [r - 0.25, cy - r * 0.02],
        [0, cy + r * 0.92],
        [-1, cy + r * 0.92],
      ],
      0,
    ),
  );
};

const gear =
  (teeth: number, r: number, hole: number): Sdf =>
  (x, y) => {
    const step = TAU / teeth;
    const a = mod(Math.atan2(y - 12, x - 12) + step / 2, step) - step / 2;
    const d = Math.hypot(x - 12, y - 12);
    const tooth = rect(d * Math.cos(a), d * Math.sin(a), r - 2, -1.75, r + 2.6, 1.75, 0.5);
    return cut(union(d - r, tooth), d - hole);
  };

// Pieces used by the one-color and the color version alike.
const anvilBody: Sdf = (x, y) =>
  poly(
    x,
    y,
    [
      [1.8, 6.4],
      [7.2, 6.4],
      [7.2, 5.2],
      [22, 5.2],
      [22, 9.6],
      [17, 10.6],
      [15, 13],
      [15, 15.6],
      [19, 18],
      [19, 20],
      [5, 20],
      [5, 18],
      [9, 15.6],
      [9, 13],
      [7.4, 11],
      [4, 9.6],
    ],
    0.5,
  );
const hammerHead = turned(14.75, 9.25, 45, (u, v) => rect(u, v, -7, -3.4, 7, 3.4, 0.9));
const hammerHandle: Sdf = (x, y) => line(x, y, 4, 20, 14, 10, 3.2);

const swordBlade = turned(8, 16, DIAG, blade(18.5, 1.5, 3));
const swordGuard = turned(8, 16, DIAG, (u, v) => rect(u, v, -1.4, -4.6, 1.2, 4.6, 0.9));
const swordGrip = turned(8, 16, DIAG, (u, v) =>
  union(line(u, v, -1, 0, -6, 0, 2.3), circle(u, v, -7, 0, 1.75)),
);
const greatBlade: Sdf = (x, y) =>
  poly(
    x,
    y,
    [
      [9.9, 15],
      [9.9, 4],
      [12, 1.3],
      [14.1, 4],
      [14.1, 15],
    ],
    0.3,
  );
const greatGroove: Sdf = (x, y) => line(x, y, 12, 5.5, 12, 13, 0.9);
const greatGuard: Sdf = (x, y) =>
  poly(
    x,
    y,
    [
      [4, 13.2],
      [5.4, 14.6],
      [18.6, 14.6],
      [20, 13.2],
      [20, 16],
      [18.6, 17.2],
      [5.4, 17.2],
      [4, 16],
    ],
    0.4,
  );
const greatGrip: Sdf = (x, y) =>
  union(rect(x, y, 10.8, 16.5, 13.2, 21, 0.4), circle(x, y, 12, 21.3, 1.7));

const axeHandle = turned(12, 12, DIAG, (u, v) => line(u, v, -12.4, 0, 10.4, 0, 2.4));
// A wide edge on one side, a short spike on the other.
const axeHead = turned(12, 12, DIAG, (u, v) =>
  union(
    both(
      circle(u, v, 4.2, -1.4, 7),
      -circle(u, v, -4.3, -4.2, 4.6),
      -circle(u, v, 12.5, -3, 4.2),
      v - 1.4,
    ),
    poly(
      u,
      v,
      [
        [3, 0],
        [7.4, 0],
        [5.2, 5],
      ],
      0.4,
    ),
  ),
);
const maceHandle = turned(12, 12, DIAG, (u, v) => line(u, v, -12.6, 0, 4, 0, 2.5));
const maceHead = turned(12, 12, DIAG, (u, v) => {
  const spikes = star(u - 5.6, v, 0, 0, 7.2, 8, 0.62);
  return union(circle(u, v, 5.6, 0, 4.6), spikes - 0.3);
});
const daggerBlade = turned(9.5, 14.5, DIAG, (u, v) =>
  poly(
    u,
    v,
    [
      [0, -2.2],
      [6, -2.8],
      [13.8, 0],
      [6, 2.8],
      [0, 2.2],
    ],
    0.3,
  ),
);
const daggerGuard = turned(9.5, 14.5, DIAG, (u, v) => rect(u, v, -1.2, -5, 1.2, 5, 1));
const daggerGrip = turned(9.5, 14.5, DIAG, (u, v) =>
  union(line(u, v, -1, 0, -7, 0, 2.8), circle(u, v, -8, 0, 2.1)),
);
const staffRod: Sdf = (x, y) => line(x, y, 3.4, 20.6, 14, 10, 2.2);
const staffClaw: Sdf = (x, y) => arc(x, y, 16.6, 7.4, 5, 2, 10, 260);
const staffOrb: Sdf = (x, y) => circle(x, y, 16.9, 7.1, 2.5);
const bowLimb = turned(12, 12, -DIAG, (u, v) =>
  // A crescent: thick at the grip, thin at the tips.
  both(circle(u, v, 0, 5.4, 11.6), -circle(u, v, 0, 8.2, 12), v - 1.8),
);
const bowString: Sdf = (x, y) => line(x, y, 3.2, 4.4, 19.6, 20.8, 1.1);
const bowArrow: Sdf = (x, y) =>
  union(
    line(x, y, 6.4, 17.6, 19, 5, 1.5),
    poly(
      x,
      y,
      [
        [22, 2],
        [20.8, 7.4],
        [16.6, 3.2],
      ],
      0.2,
    ),
  );
const gunBarrel = turned(9.6, 13.4, -35, (u, v) =>
  union(rect(u, v, -1, -1.7, 14, 1.1, 0.4), rect(u, v, 11.4, -2.3, 14.8, 1.7, 0.4)),
);
const gunStock = turned(9.6, 13.4, -35, (u, v) =>
  poly(
    u,
    v,
    [
      [-9, 0.6],
      [-3.6, -1.4],
      [6.6, -0.4],
      [6.6, 2.6],
      [0.6, 3],
      [-3, 3.2],
      [-7.4, 6.4],
      [-9.6, 5.4],
    ],
    0.5,
  ),
);
const gunTrigger = turned(9.6, 13.4, -35, (u, v) => arc(u, v, 1.4, 2.8, 2, 1.1, 0, 180));
const crossStock: Sdf = (x, y) => line(x, y, 3.6, 20.4, 18, 6, 3);
const crossBow: Sdf = (x, y) => arc(x, y, 9.4, 14.6, 10.4, 2.6, -98, 8);
const crossString: Sdf = (x, y) =>
  path(
    x,
    y,
    [
      [8, 4.4],
      [10.4, 13.6],
      [19.6, 16],
    ],
    1.1,
  );
const crossTip: Sdf = (x, y) =>
  poly(
    x,
    y,
    [
      [22, 2],
      [20.6, 7],
      [17, 3.4],
    ],
    0.3,
  );
const wandRod: Sdf = (x, y) => line(x, y, 3.8, 20.2, 12.4, 11.6, 3);
const wandStar: Sdf = (x, y) => star(x, y, 16, 8, 7.2, 4, 0.42) - 0.2;
const poleShaft = turned(12, 12, DIAG, (u, v) => line(u, v, -13, 0, 4, 0, 2.1));
const poleHead = turned(12, 12, DIAG, (u, v) =>
  union(
    poly(
      u,
      v,
      [
        [2.6, -1.4],
        [6.6, -2.7],
        [13.8, 0],
        [6.6, 2.7],
        [2.6, 1.4],
      ],
      0.3,
    ),
    poly(
      u,
      v,
      [
        [1.6, -1],
        [5.6, -6.4],
        [3.8, -6.6],
        [-0.6, -3],
        [-0.6, 3],
        [3.8, 6.6],
        [5.6, 6.4],
        [1.6, 1],
      ],
      0.3,
    ),
  ),
);
const fistFingers: Sdf = (x, y) =>
  union(
    ...[4.9, 9.1, 13.3, 17.5].map((cx, i) =>
      rect(x, y, cx - 1.65, 4.6 + (i === 0 || i === 3 ? 1 : 0), cx + 1.65, 12.6, 1.4),
    ),
  );
const fistPalm: Sdf = (x, y) =>
  union(rect(x, y, 3.4, 10, 19.1, 17.4, 2.4), rect(x, y, 6, 15, 17, 21.6, 1));
const fistThumb: Sdf = (x, y) => line(x, y, 6.6, 14.2, 13.4, 14.2, 3.6);
const pinwheel: Sdf = (x, y) => {
  const [dx, dy] = [x - 12, y - 12];
  const twist = 0.075 * Math.hypot(dx, dy);
  const [c, s] = [Math.cos(twist), Math.sin(twist)];
  return star(12 + dx * c - dy * s, 12 + dx * s + dy * c, 12, 12, 10.8, 4, 0.42) - 0.2;
};
const wheelHole: Sdf = (x, y) => circle(x, y, 12, 12, 2.1);
const shield: Sdf = (x, y) => {
  const side = Math.abs(x - 12);
  return poly(
    side,
    y,
    [
      [-1, 3],
      [8.2, 4.4],
      [8.2, 11],
      [6.2, 16],
      [0, 21],
      [-1, 21],
    ],
    0.7,
  );
};

const gaugeRing: Sdf = (x, y) => arc(x, y, 12, 13.4, 9, 3.2, 150, 390);
const gaugeNeedle: Sdf = (x, y) =>
  union(
    poly(
      x,
      y,
      [
        [10.8, 12.6],
        [17, 7.4],
        [13.2, 14.4],
      ],
      0.45,
    ),
    circle(x, y, 12, 13.6, 2.2),
  );
const signalBar =
  (i: number): Sdf =>
  (x, y) =>
    rect(x, y, 2.4 + i * 5.1, 16 - i * 4.2, 6.2 + i * 5.1, 21, 0.7);
const chipPins: Sdf = (x, y) => {
  const pin = (a: number, b: number) =>
    union(...[8, 12, 16].map((at) => rect(a, b, at - 0.95, 1.8, at + 0.95, 22.2, 0.4)));
  return union(pin(x, y), pin(y, x));
};
const chipBody: Sdf = (x, y) => rect(x, y, 5, 5, 19, 19, 1.4);
const chipCore: Sdf = (x, y) => rect(x, y, 8.8, 8.8, 15.2, 15.2, 0.6);

// The dumbbell lies along u, turned so that it rises to the right. The bar, the large plates and the small ones.
const lifted = (f: Sdf): Sdf => turned(12, 12, -45, f);
const dumbbellBar = lifted((u, v) => rect(u, v, -13.6, -1.2, 13.6, 1.2, 0.8));
const dumbbellPlates = lifted((u, v) => rect(Math.abs(u), v, 4.4, -6.6, 8.4, 6.6, 1.2));
const dumbbellCaps = lifted((u, v) => rect(Math.abs(u), v, 9.6, -4, 12, 4, 1));
const bolt: Sdf = (x, y) =>
  poly(
    x,
    y,
    [
      [13.6, 2],
      [5, 13.4],
      [10.8, 13.4],
      [9, 22],
      [19, 9.8],
      [12.8, 9.8],
      [16.4, 2],
    ],
    0.5,
  );
const pulse: Sdf = (x, y) =>
  path(
    x,
    y,
    [
      [1.4, 12],
      [7.6, 12],
      [9.8, 8],
      [13.2, 16],
      [15.2, 12],
      [22.6, 12],
    ],
    1.7,
  );
const page =
  (side: 1 | -1): Sdf =>
  (x, y) => {
    const s = side * (x - 12);
    // The top and the bottom of a page bow up toward the outer edge.
    const bow = 1.6 * Math.sin(clamp01(s / 10) * Math.PI * 0.9);
    return rect(s, y + bow, 0.9, 5.4, 10.4, 19.4, 0.7);
  };
const bookCover: Sdf = (x, y) => rect(x, y, 0.9, 6.6, 23.1, 21, 1.2);
const flame =
  (k: number, oy: number): Sdf =>
  (x, y) => {
    const [px, py] = [(x - 12) / k + 12, (y - oy) / k + oy];
    return (
      k *
      poly(
        px,
        py,
        [
          [13.4, 1.8],
          [14.4, 6],
          [18, 10],
          [19, 14.4],
          [17.4, 18.8],
          [14, 21.2],
          [10, 21.2],
          [6.6, 18.8],
          [5, 14.8],
          [5.8, 10.8],
          [8, 8.2],
          [8.8, 11],
          [11, 8.4],
          [12, 5],
        ],
        0.6,
      )
    );
  };
const cuirass: Sdf = (x, y) => {
  const side = Math.abs(x - 12);
  const body = poly(
    side,
    y,
    [
      [-1, 5.6],
      [2.6, 5.4],
      [4, 2.8],
      [8, 3.4],
      [9.4, 7],
      [6.8, 10.4],
      [7.4, 14],
      [6.8, 20.4],
      [-1, 21.4],
    ],
    0.7,
  );
  return body;
};
const cuirassLines: Sdf = (x, y) =>
  union(line(x, y, 12, 8, 12, 14, 1.4), line(x, y, 3, 15.6, 21, 15.6, 1.5));

const bootShape: Sdf = (x, y) =>
  poly(
    x,
    y,
    [
      [8.6, 3],
      [15.4, 3],
      [15, 10.6],
      [18.6, 13.2],
      [21.2, 15],
      [21.6, 17.4],
      [8.2, 17.4],
      [9.2, 11],
    ],
    0.7,
  );
const bootCuff: Sdf = (x, y) => rect(x, y, 7.4, 2, 16.4, 5.6, 0.9);
const bootSole: Sdf = (x, y) => rect(x, y, 7.4, 18.4, 22.4, 21.4, 0.9);
const bootWind: Sdf = (x, y) =>
  union(
    line(x, y, 2, 8.4, 5.4, 8.4, 1.7),
    line(x, y, 1.6, 12.8, 5.8, 12.8, 1.7),
    line(x, y, 2.4, 17.2, 5, 17.2, 1.7),
  );
const stone: Sdf = (x, y) => {
  const [u, v] = [(x - 12) * 0.94 + (y - 12) * 0.14, (y - 12) * 1.04 - (x - 12) * 0.1];
  const a = Math.atan2(v, u);
  return Math.hypot(u, v) - (9.7 + 0.35 * Math.cos(3 * a + 1) + 0.25 * Math.cos(5 * a));
};
/** The spiral on the hearthstone: two turns and a little, from the middle out. */
const swirl: Sdf = (x, y) => {
  const PITCH = 3.5;
  const d = Math.hypot(x - 12, y - 12);
  const a = mod(Math.atan2(y - 12, x - 12), TAU) / TAU;
  let best = Number.POSITIVE_INFINITY;
  for (let k = 0; k <= 2; k++) {
    const turn = Math.max(0.12, Math.min(1.95, a + k));
    const r = turn * PITCH;
    best = Math.min(
      best,
      turn === a + k
        ? Math.abs(d - r)
        : circle(x, y, 12 + r * Math.cos(turn * TAU), 12 + r * Math.sin(turn * TAU), 0),
    );
  }
  return best - 0.85;
};
const sunDisc: Sdf = (x, y) => circle(x, y, 12, 12, 5);
const sunRays: Sdf = (x, y) => {
  const step = TAU / 8;
  const a = mod(Math.atan2(y - 12, x - 12) + step / 2, step) - step / 2;
  const d = Math.hypot(x - 12, y - 12);
  return line(d * Math.cos(a), d * Math.sin(a), 8, 0, 9.8, 0, 2.2);
};
const moon: Sdf = (x, y) => cut(circle(x, y, 11.4, 12.4, 9.4), circle(x, y, 15.8, 8.6, 7.8));
const flyWing =
  (side: 1 | -1): Sdf =>
  (x, y) => {
    const s = side * (x - 12);
    return turned(1.6, 7.4, -18, (u, v) =>
      both(circle(u, v, 4.6, 4.4, 6.4), circle(u, v, 4.6, -4.4, 6.4)),
    )(s, y);
  };
const flyHead: Sdf = (x, y) =>
  union(
    circle(x, y, 12, 5.4, 2.4),
    line(x, y, 11, 4, 8.8, 1.9, 1.2),
    line(x, y, 13, 4, 15.2, 1.9, 1.2),
  );
const flyBody: Sdf = (x, y) =>
  Math.hypot((x - 12) / 0.62, y - 10.4 > 0 ? (y - 10.4) * 0.72 : (y - 10.4) * 1.5) * 0.72 - 4.2;
const flyRays: Sdf = (x, y) => {
  const s = Math.abs(x - 12);
  return union(line(s, y, 5.8, 15.6, 8.6, 16.6, 1.6), line(s, y, 4.6, 19, 6.8, 21, 1.6));
};

const leaf = turned(12, 12, DIAG, (u, v) =>
  both(circle(u, v, 1.4, 6.6, 12), circle(u, v, 1.4, -6.6, 12)),
);
const leafVeins = turned(12, 12, DIAG, (u, v) =>
  union(
    line(u, v, -12, 0, 6.6, 0, 1.5),
    line(u, v, -1.6, 0, 1.4, 3, 1.2),
    line(u, v, -1.6, 0, 1.4, -3, 1.2),
  ),
);
const bust = (
  x: number,
  y: number,
  cx: number,
  head: number,
  r: number,
  top: number,
  half: number,
) =>
  union(
    circle(x, y, cx, head, r),
    both(
      rect(x, y, cx - half, top, cx + half, top + 6.8, 0.9),
      circle(x, y, cx, top + half * 1.2, half * 1.2),
    ),
  );

const metal = (d: Sdf, c = STEEL): Part => ({ d, c, round: 1.1, shine: 0.55 });
const plain = (d: Sdf, c: number, round = 1): Part => ({ d, c, round, shine: 0.12 });
const glow = (d: Sdf, c: number): Part => ({ d, c, glow: true });

export const GLYPHS: readonly Glyph[] = [
  {
    name: "coin",
    solid: (x, y) =>
      cut(
        circle(x, y, 12, 12, 10.4),
        cut(circle(x, y, 12, 12, 8), circle(x, y, 12, 12, 6.4)),
        star(x, y, 12, 12, 3.9, 4, 0.6),
      ),
  },
  { name: "anvil", solid: anvilBody, color: [metal(anvilBody, 0x8b98ac)] },
  {
    name: "hammer",
    solid: apart(1.5, hammerHandle, hammerHead),
    color: [plain(hammerHandle, WOOD), metal(hammerHead, 0x98a4b6)],
  },
  // The professions.
  {
    name: "alchemy",
    solid: (x, y) => {
      const glass = union(
        rect(x, y, 9, 3.4, 15, 11, 0.4),
        rect(x, y, 7.4, 1.8, 16.6, 4.8, 0.9),
        circle(x, y, 12, 14.8, 7.4),
      );
      return cut(glass, both(circle(x, y, 12, 14.8, 5.2), y - 13.8));
    },
  },
  {
    name: "blacksmithing",
    solid: (x, y) => {
      const small = anvilBody((x - 12) / 0.8 + 12, (y - 22) / 0.72 + 20.8) * 0.72;
      const head = turned(12.4, 5, 24, (u, v) => rect(u, v, -4.6, -2.5, 3, 2.5, 0.7))(x, y);
      const handle = turned(12.4, 5, 24, (u, v) => line(u, v, 2, 0, 9.4, 0, 2.2))(x, y);
      return union(small, head, handle);
    },
  },
  {
    name: "cooking",
    solid: (x, y) => {
      const pot = both(circle(x, y, 12, 11.4, 8.8), 11.6 - y);
      const steam = (cx: number) =>
        path(
          x,
          y,
          [
            [cx, 6.4],
            [cx - 1, 5],
            [cx + 0.6, 3.4],
            [cx - 0.2, 1.8],
          ],
          1.7,
        );
      return union(
        pot,
        line(x, y, 3, 9.8, 21, 9.8, 2.2),
        line(x, y, 7, 18, 5.6, 21.2, 2.1),
        line(x, y, 17, 18, 18.4, 21.2, 2.1),
        steam(8.6),
        steam(15.4),
      );
    },
  },
  {
    name: "enchanting",
    solid: (x, y) =>
      union(
        star(x, y, 9.8, 13.6, 9.2, 4, 0.36) - 0.2,
        star(x, y, 18.6, 5.8, 4.8, 4, 0.4) - 0.2,
        star(x, y, 19.4, 19, 3, 4, 0.45) - 0.2,
      ),
  },
  { name: "engineering", solid: gear(8, 7.6, 3.2) },
  {
    name: "firstaid",
    solid: (x, y) =>
      union(rect(x, y, 8.4, 2.4, 15.6, 21.6, 1.2), rect(x, y, 2.4, 8.4, 21.6, 15.6, 1.2)),
  },
  {
    name: "fishing",
    solid: (x, y) =>
      cut(
        union(
          both(circle(x, y, 9.4, 18.6, 11.4), circle(x, y, 9.4, 5.4, 11.4)),
          poly(
            x,
            y,
            [
              [15, 12],
              [21.8, 6],
              [20, 12],
              [21.8, 18],
            ],
            0.5,
          ),
        ),
        circle(x, y, 5.4, 10.8, 1.2),
        arc(x, y, 5.6, 12, 4.2, 1.4, -42, 42),
      ),
  },
  {
    name: "herbalism",
    solid: (x, y) => union(cut(leaf(x, y), leafVeins(x, y)), both(leafVeins(x, y), x - 6)),
  },
  {
    name: "leatherworking",
    solid: (x, y) => {
      const side = Math.abs(x - 12);
      return poly(
        side,
        y,
        [
          [-1, 4.4],
          [1.8, 2.6],
          [3.6, 5.4],
          [8.6, 3.4],
          [9.2, 6.4],
          [6, 10],
          [6.2, 14],
          [9.6, 17.6],
          [8.4, 20.4],
          [3.8, 18.6],
          [0, 21.6],
          [-1, 21.6],
        ],
        0.5,
      );
    },
  },
  {
    name: "mining",
    solid: apart(
      1.4,
      (x, y) => line(x, y, 4, 20, 17, 7, 2.6),
      turned(12, 12, DIAG, (u, v) =>
        both(circle(u, v, -4.6, 0, 11.8), -circle(u, v, -9.2, 0, 13), 3 - u),
      ),
    ),
  },
  {
    name: "skinning",
    solid: turned(12, 12, DIAG, (u, v) =>
      union(
        line(u, v, -10.6, 0.6, -5, 0, 3.6),
        rect(u, v, -3.8, -3, -1.8, 3, 0.5),
        poly(
          u,
          v,
          [
            [-0.4, -2],
            [6, -2.2],
            [9.7, -4.3],
            [9.9, 0],
            [7.4, 3.6],
            [-0.4, 3],
          ],
          0.4,
        ),
      ),
    ),
  },
  {
    name: "tailoring",
    solid: (x, y) =>
      union(
        rect(x, y, 2.6, 2.6, 15.4, 6.2, 0.9),
        rect(x, y, 2.6, 17.8, 15.4, 21.4, 0.9),
        cut(
          rect(x, y, 4.2, 7.4, 13.8, 16.6, 0.5),
          line(x, y, 3, 11.6, 15, 9.2, 1.1),
          line(x, y, 3, 15.4, 15, 13, 1.1),
        ),
        cut(line(x, y, 19.4, 4, 19.4, 20.8, 2.6), line(x, y, 19.4, 5, 19.4, 7.2, 1)),
      ),
  },
  // The weapons.
  {
    name: "sword",
    solid: joined(swordBlade, swordGuard, swordGrip),
    color: [plain(swordGrip, LEATHER), metal(swordBlade), metal(swordGuard, GOLD)],
  },
  {
    name: "sword2h",
    solid: joined(greatBlade, greatGuard, greatGrip),
    color: [
      plain(greatGrip, LEATHER),
      metal(greatBlade),
      plain(greatGroove, 0x8792a6),
      metal(greatGuard, GOLD),
    ],
  },
  {
    name: "axe",
    solid: apart(1.2, axeHandle, axeHead),
    color: [plain(axeHandle, WOOD), metal(axeHead)],
  },
  {
    name: "mace",
    solid: joined(maceHandle, maceHead),
    color: [plain(maceHandle, WOOD), metal(maceHead, 0x9aa5b6)],
  },
  {
    name: "dagger",
    solid: joined(daggerBlade, daggerGuard, daggerGrip),
    color: [plain(daggerGrip, 0x5a3a6a), metal(daggerBlade), metal(daggerGuard, GOLD)],
  },
  {
    name: "staff",
    solid: joined(staffRod, staffClaw, staffOrb),
    color: [
      plain(staffRod, WOOD),
      metal(staffClaw, GOLD),
      { d: staffOrb, c: 0x4fc3ff, round: 2.4, shine: 0.7 },
    ],
  },
  {
    name: "bow",
    solid: joined(bowLimb, bowString, bowArrow),
    color: [plain(bowString, 0xd8d2c0, 0.4), plain(bowLimb, 0xa86a34), metal(bowArrow, 0xc9d2de)],
  },
  {
    name: "gun",
    solid: joined(gunStock, gunBarrel, gunTrigger),
    color: [metal(gunTrigger, GOLD), metal(gunBarrel, IRON), plain(gunStock, WOOD)],
  },
  {
    name: "crossbow",
    solid: joined(crossStock, crossBow, crossString, crossTip),
    color: [
      plain(crossString, 0xd8d2c0, 0.4),
      plain(crossStock, WOOD),
      metal(crossBow, 0x98a4b6),
      metal(crossTip),
    ],
  },
  {
    name: "wand",
    solid: apart(1.3, wandRod, wandStar),
    color: [plain(wandRod, 0x6c4a9a), glow(wandStar, 0xffd95a)],
  },
  {
    name: "polearm",
    solid: joined(poleShaft, poleHead),
    color: [plain(poleShaft, WOOD), metal(poleHead)],
  },
  {
    name: "fist",
    solid: (x, y) => {
      const thumb = fistThumb(x, y);
      return union(cut(union(fistFingers(x, y), fistPalm(x, y)), thumb - 1.2), thumb);
    },
    color: [
      plain(fistPalm, 0xc98a5e, 1.6),
      plain(fistFingers, 0xdb9d70, 1.5),
      plain(fistThumb, 0xe2a77b, 1.5),
    ],
  },
  {
    name: "thrown",
    solid: without(pinwheel, wheelHole),
    color: [metal(without(pinwheel, wheelHole))],
  },
  {
    name: "defense",
    solid: without(
      shield,
      (x, y) => cut(shield(x, y) + 2, shield(x, y) + 3.5),
      (x, y) => star(x, y, 12, 11.2, 0.1, 4, 0.5),
    ),
    color: [
      metal(shield, 0xaeb9ca),
      plain((x, y) => shield(x, y) + 2.2, 0x2f6fc4, 1.4),
      metal(
        (x, y) => both(shield(x, y) + 2.2, union(Math.abs(x - 12) - 1.1, Math.abs(y - 10.4) - 1.1)),
        GOLD,
      ),
    ],
  },
  // The computer.
  {
    name: "gauge",
    solid: joined(gaugeRing, gaugeNeedle),
    color: [
      ...(
        [
          [150, 230, 0xe0523c],
          [230, 310, 0xf0b93a],
          [310, 390, 0x5cc26a],
        ] as const
      ).map(([from, to, c]) => plain((x, y) => arc(x, y, 12, 13.4, 9, 3.2, from, to), c, 0.9)),
      metal(gaugeNeedle, 0xe6ebf2),
    ],
  },
  {
    name: "signal",
    solid: joined(signalBar(0), signalBar(1), signalBar(2), signalBar(3)),
    color: [0x3f9fe0, 0x3fb4e0, 0x44cbdc, 0x56dfd0].map((c, i) => plain(signalBar(i), c, 1.1)),
  },
  {
    name: "chip",
    solid: (x, y) =>
      union(
        both(chipPins(x, y), -chipBody(x, y) + 0),
        cut(chipBody(x, y), cut(chipCore(x, y) - 1.5, chipCore(x, y))),
      ),
    color: [metal(chipPins, GOLD), plain(chipBody, 0x2f8f63, 1), metal(chipCore, 0x4a5362)],
  },
  // The character.
  {
    name: "strength",
    solid: joined(dumbbellBar, dumbbellPlates, dumbbellCaps),
    color: [
      metal(dumbbellBar, STEEL),
      metal(dumbbellPlates, 0x8b9bb4),
      metal(dumbbellCaps, 0xa3b1c6),
    ],
  },
  {
    name: "agility",
    solid: bolt,
    color: [{ d: bolt, c: 0x7fd943, round: 1.8, shine: 0.45 }],
  },
  {
    name: "stamina",
    solid: (x, y) => cut(heart(x, y, 12, 12.2, 10.2), pulse(x, y)),
    color: [
      { d: (x, y) => heart(x, y, 12, 12.2, 10.2), c: 0xe08a2e, round: 2.6, shine: 0.45 },
      glow((x, y) => both(pulse(x, y), heart(x, y, 12, 12.2, 10.2) + 0.8), 0xfff3d8),
    ],
  },
  {
    name: "intellect",
    solid: joined(page(1), page(-1)),
    color: [
      plain(bookCover, 0x3f62c8),
      plain(page(1), 0xf1ead6, 1.6),
      plain(page(-1), 0xe4dbc2, 1.6),
    ],
  },
  {
    name: "spirit",
    solid: without(flame(1, 21), flame(0.42, 20.4)),
    color: [
      { d: flame(1, 21), c: 0x3f86e8, round: 3, shine: 0.3 },
      glow(flame(0.72, 20.6), 0x7cc8ff),
      glow(flame(0.42, 20.2), 0xeaf8ff),
    ],
  },
  {
    name: "armor",
    solid: without(cuirass, cuirassLines),
    color: [
      metal(cuirass, 0x9fadc4),
      plain((x, y) => both(cuirassLines(x, y), cuirass(x, y) + 0.6), 0x4c586c, 0.4),
    ],
  },
  {
    name: "heart",
    solid: (x, y) => heart(x, y, 12, 12.2, 10.2),
    color: [{ d: (x, y) => heart(x, y, 12, 12.2, 10.2), c: 0xdb2f3e, round: 2.8, shine: 0.6 }],
  },
  {
    name: "xp",
    solid: (x, y) => star(x, y, 12, 12.8, 10.4, 5, 0.5) - 0.5,
  },
  // Talents: a small tree with a talent at the end of each branch.
  {
    name: "spec",
    solid: (x, y) =>
      union(
        line(x, y, 12, 5, 12, 19, 2),
        path(
          x,
          y,
          [
            [4.8, 9],
            [12, 15.4],
            [19.2, 9],
          ],
          2,
        ),
        circle(x, y, 12, 4.8, 3.1),
        circle(x, y, 4.8, 8.8, 3.1),
        circle(x, y, 19.2, 8.8, 3.1),
        circle(x, y, 12, 19, 3.3),
      ),
  },
  // What others did: a bell.
  {
    name: "activity",
    solid: (x, y) =>
      union(
        circle(x, y, 12, 3.4, 1.9),
        both(circle(x, y, 12, 10.4, 6.6), y - 11),
        poly(
          x,
          y,
          [
            [6, 10.4],
            [18, 10.4],
            [18.8, 15],
            [21, 17.6],
            [3, 17.6],
            [5.2, 15],
          ],
          0.6,
        ),
        both(circle(x, y, 12, 19.6, 2.7), 19.4 - y),
      ),
  },
  // Other people.
  {
    name: "friends",
    solid: (x, y) => {
      const front = bust(x, y, 15, 9, 3.8, 14.6, 6.8);
      const block = union(front, line(x, y, 15, 9, 15, 16, 7));
      return union(front, cut(bust(x, y, 7.4, 6.4, 3.4, 11.6, 5.6), block - 1.6));
    },
  },
  {
    name: "guild",
    solid: (x, y) =>
      union(
        line(x, y, 3.4, 3.2, 20.6, 3.2, 2.5),
        cut(
          poly(
            x,
            y,
            [
              [6, 6.8],
              [18, 6.8],
              [18, 21.4],
              [12, 17.4],
              [6, 21.4],
            ],
            0.7,
          ),
          circle(x, y, 12, 11.6, 2.6),
        ),
      ),
  },
  {
    name: "die",
    solid: (x, y) =>
      cut(
        rect(x, y, 2.6, 2.6, 21.4, 21.4, 3.4),
        ...(
          [
            [7.4, 7.4],
            [16.6, 7.4],
            [12, 12],
            [7.4, 16.6],
            [16.6, 16.6],
          ] as const
        ).map(([cx, cy]) => circle(x, y, cx, cy, 1.95)),
      ),
  },
  // The world.
  {
    name: "pin",
    solid: (x, y) => {
      const side = Math.abs(x - 12);
      const tip = poly(
        side,
        y,
        [
          [-1, 9],
          [7, 11.6],
          [0.5, 21.6],
          [-1, 21.6],
        ],
        0.6,
      );
      return cut(union(circle(x, y, 12, 9.4, 7.8), tip), circle(x, y, 12, 9.4, 3));
    },
  },
  {
    name: "bag",
    solid: (x, y) => {
      const sack = union(
        circle(x, y, 12, 15.4, 7.4),
        poly(
          x,
          y,
          [
            [10.6, 9.6],
            [13.4, 9.6],
            [17.4, 13.6],
            [6.6, 13.6],
          ],
          1,
        ),
      );
      const top = poly(
        x,
        y,
        [
          [7, 2.6],
          [12, 3.8],
          [17, 2.6],
          [14, 6.8],
          [10, 6.8],
        ],
        0.7,
      );
      return union(both(sack, y - 21.6), top);
    },
  },
  {
    name: "boot",
    solid: (x, y) =>
      union(
        cut(bootShape(x, y), bootCuff(x, y) - 1.3),
        bootCuff(x, y),
        bootSole(x, y),
        bootWind(x, y),
      ),
    color: [
      plain(bootSole, DARK, 0.8),
      plain(bootShape, 0xa8683a, 2),
      plain(bootCuff, 0xd9a465, 1),
      glow(bootWind, 0xa9dcff),
    ],
  },
  {
    name: "hearthstone",
    solid: without(stone, swirl),
    color: [{ d: stone, c: 0x8f98ab, round: 2.6, shine: 0.2 }, glow(swirl, 0x62d0ff)],
  },
  {
    name: "envelope",
    solid: (x, y) =>
      cut(
        rect(x, y, 1.8, 4.6, 22.2, 19.6, 1.5),
        path(
          x,
          y,
          [
            [2, 6.2],
            [12, 13.6],
            [22, 6.2],
          ],
          1.7,
        ),
      ),
  },
  {
    name: "clock",
    solid: (x, y) =>
      union(
        Math.abs(circle(x, y, 12, 12, 9)) - 1.35,
        path(
          x,
          y,
          [
            [12, 6.6],
            [12, 12.4],
            [16, 14.6],
          ],
          2.1,
        ),
      ),
  },
  {
    name: "sun",
    solid: joined(sunDisc, sunRays),
    color: [plain(sunRays, 0xf7a531, 0.8), { d: sunDisc, c: 0xffcf3f, round: 3.4, shine: 0.5 }],
  },
  {
    name: "moon",
    solid: moon,
    color: [{ d: moon, c: 0xb9cbf2, round: 2.6, shine: 0.35 }],
  },
  {
    name: "firefly",
    solid: (x, y) => {
      const middle = union(flyHead(x, y), flyBody(x, y));
      const band = Math.abs(y - 13.2) - 0.75;
      return union(
        cut(middle, both(band, flyBody(x, y) - 1)),
        cut(union(flyWing(1)(x, y), flyWing(-1)(x, y)), middle - 1.1),
        flyRays(x, y),
      );
    },
  },
];

/** The mix of two colors, for whoever draws them. */
export const lerp3 = (a: readonly number[], b: readonly number[], t: number): number[] =>
  a.map((v, i) => mix(v, b[i] ?? 0, t));
