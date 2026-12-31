// Tidecaller: a ring of standing water. Low waves travel round it both ways, shells lie on its rim, drops rise.
import { D, type Drawn, type P, type Plane, pol, rnd, ss } from "./light.ts";
import { band, closed, field, fieldSize, pen, shipped } from "./tree-kit.ts";
import { type Cut, draw, fbm, flat, mix, type Pen, TAU, veil } from "./wild-kit.ts";

/** The light at the bottom of clear water: thin bright threads that join into a net. */
const net = (c: Cut) =>
  field(
    fieldSize(c),
    (r, _deg, x, y) => {
      if (r < 1.02 || r > 1.6) return 0;
      const k = c === 2 ? 2.6 : 4.2;
      const X = x * k + 1.1 * (fbm(x * 2, y * 2, 3, 2) - 0.5) * 2;
      const Y = y * k + 1.1 * (fbm(x * 2 + 5, y * 2, 4, 2) - 0.5) * 2;
      let a = 9;
      let b = 9;
      for (let i = -1; i <= 1; i++)
        for (let j = -1; j <= 1; j++) {
          const u = Math.floor(X) + i;
          const v = Math.floor(Y) + j;
          const h = Math.sin(u * 127.1 + v * 311.7) * 43758.5453;
          const g = Math.sin(u * 269.5 + v * 183.3) * 43758.5453;
          const d = Math.hypot(u + (h - Math.floor(h)) - X, v + (g - Math.floor(g)) - Y);
          if (d < a) {
            b = a;
            a = d;
          } else if (d < b) b = d;
        }
      const thread = ss(c === 2 ? 0.26 : 0.17, 0, b - a);
      return (0.95 * thread ** 1.6 + 0.12) * ss(1.02, 1.14, r) * ss(1.58, 1.4, r);
    },
    c ? 4 : 3,
  );

const SWELLS = 9;
/** How high the water stands along one swell, 0 to 1: a long trough, then a crest that leans ahead and falls over. */
const swellAt = (deg: number) => {
  const t = ((((deg * SWELLS) / 360) % 1) + 1) % 1;
  const v = t < 0.7 ? t / 0.7 : (1 - t) / 0.3;
  return t < 0.7 ? v ** 2.6 : v ** 1.7;
};
const tall = (deg: number) => 0.8 + 0.25 * Math.sin(deg * 2 * D + 1);
/** A point of the surface (flat01 = 0) or of a layer below it, where the swell dies away. */
const water = (deg: number, off: number, flat01: number): P => {
  const v = swellAt(deg);
  return pol(
    1.44 + 0.3 * v * tall(deg) * (1 - flat01) - off,
    deg + 12 * v ** 2 * (1 - flat01) ** 1.5,
  );
};
function waves(c: Cut) {
  const p = pen(c);
  const R = rnd(6);
  const ring = (
    off: number,
    flat01: number,
    w: (deg: number) => number,
    a: (deg: number) => number,
  ) => {
    const n = 1080;
    const q = Array.from({ length: n + 1 }, (_, i) => water((i * 360) / n, off, flat01));
    for (let i = 0; i < n; i += 4) {
      const deg = (i * 360) / n;
      p.path(q.slice(i, i + 5), w(deg), a(deg));
    }
  };
  if (c === 2) {
    ring(
      0,
      0,
      (d) => 1.5 + 1.8 * swellAt(d),
      () => 1,
    );
    ring(
      0.3,
      1,
      () => 1,
      () => 0.6,
    );
    return p.done();
  }
  // the water's body, brightest where a crest lets the light through
  for (let k = 0; k < 10; k++)
    for (let i = 0; i < 1080; i += 2) {
      const [a, b] = [i / 3, (i + 2) / 3];
      const [s, t] = [k / 10, (k + 1) / 10];
      p.fill(
        [
          water(a, 0.36 * s, s),
          water(b, 0.36 * s, s),
          water(b, 0.36 * t, t),
          water(a, 0.36 * t, t),
        ],
        (1 - s) ** 2 * (0.12 + 0.55 * swellAt(a)),
      );
    }
  ring(
    0,
    0,
    (d) => 1.7 + 3.4 * swellAt(d),
    () => 1,
  );
  ring(
    0.03,
    0.14,
    (d) => 0.9 + 0.8 * swellAt(d),
    (d) => 0.3 + 0.65 * swellAt(d),
  );
  ring(
    0.06,
    0.3,
    (d) => 1 + 0.8 * swellAt(d),
    (d) => 0.35 + 0.6 * swellAt(d),
  );
  ring(
    0.11,
    0.48,
    () => 1.1,
    (d) => 0.35 + 0.5 * swellAt(d - 4),
  );
  ring(
    0.18,
    0.68,
    () => 1.4,
    (d) => 0.45 + 0.4 * swellAt(d + 6),
  );
  ring(
    0.27,
    0.86,
    () => 1,
    () => 0.55,
  );
  ring(
    0.36,
    1,
    () => 1.3,
    () => 0.6,
  );
  for (let i = 0; i < SWELLS; i++) {
    const deg = ((i + 0.7) * 360) / SWELLS;
    // foam: claws that hang from the falling crest, and spray above it
    for (let k = 0; k < 6; k++) {
      const o = water(deg + 1.6 * k - 1.5, 0, 0);
      const F = flat(o, Math.atan2(o[0], o[1]) / D + 118 + 9 * k);
      const l = 0.11 - 0.011 * k;
      p.line([F(0, -0.01), F(0.02, l * 0.55), F(0.055, l)], (u) => 3.4 * (1 - u) + 0.4, 1, 6);
    }
    for (let k = 0; k < 9; k++) {
      const o = water(deg - 3 + 6 * R(), -0.02 - 0.17 * R() ** 1.6, 0);
      p.dot(o, 0.005 + 0.014 * R() ** 2, 0.95);
    }
  }
  return p.done();
}

// ---- shells: fans and coils by turns
const FANS = [0, 120, 240];
const COILS = [60, 180, 300];
const HINGE = 1.62;
const HALF_FAN = 68;
const RIBS = 11;
const fanR = (deg: number, r = 0.55) => {
  const u = (deg / HALF_FAN + 1) * 0.5 * RIBS;
  return (
    r *
    (1 - 0.16 * (deg / HALF_FAN) ** 2) *
    (0.955 + 0.045 * Math.abs(Math.sin(u * Math.PI)) ** 0.6)
  );
};
const fanShape = (at: number, r = 0.55) => {
  const F = flat(pol(HINGE, at), at);
  return Array.from({ length: 121 }, (_, i) => {
    const deg = mix(-HALF_FAN, HALF_FAN, i / 120);
    const q = pol(fanR(deg, r), deg);
    return F(q[0], q[1]);
  });
};
const local = (o: P, at: number, q: P): P => {
  const dx = q[0] - o[0];
  const dy = q[1] - o[1];
  const s = Math.sin(at * D);
  const c = Math.cos(at * D);
  return [dx * c - dy * s, dx * s + dy * c];
};
const EARS: [number, number][] = [
  [-0.17, 0.1],
  [-0.15, -0.045],
  [0.15, -0.045],
  [0.17, 0.1],
];
function fan(p: Pen, at: number, c: Cut) {
  const o = pol(HINGE, at);
  const F = flat(o, at);
  const shape = [F(0, -0.02), ...fanShape(at)];
  const ears = EARS.map(([x, y]) => F(x, y));
  p.fill(ears, 1, true);
  p.fill(ears, c === 2 ? 0.9 : 0.5);
  if (c < 2) {
    p.path(closed(ears), 1.6, 1);
    for (const x of [-0.11, -0.07, 0.07, 0.11]) p.path([F(x, -0.03), F(x * 1.15, 0.08)], 1, 0.8);
  }
  p.fill(shape, 1, true);
  p.fill(shape, (q) => {
    const [x, y] = local(o, at, q);
    const deg = Math.atan2(x, y) / D;
    const r = Math.hypot(x, y) / fanR(deg);
    const u = (deg / HALF_FAN + 1) * 0.5 * (c === 2 ? 5 : RIBS);
    const across = u - Math.floor(u);
    if (c === 2) return across < 0.26 && r > 0.2 ? 0.1 : 0.95;
    const rib = Math.sin(Math.PI * across) ** 0.8 * (0.75 + 0.35 * Math.cos(TAU * (across - 0.32)));
    const growth = 0.82 + 0.18 * Math.cos(r * r * 40);
    const v = 0.08 + 0.85 * rib * growth * (0.55 + 0.45 * ss(0.1, 0.9, r));
    return v * (1 - 0.45 * ss(0.76, 0.8, r) * ss(0.86, 0.82, r));
  });
  if (c < 2) {
    p.path(closed(shape), 2, 1);
    p.path(fanShape(at, 0.44), 1.1, 0.7);
  }
}
const COIL = 0.25;
const coilAt = (at: number) => pol(1.83, at);
/** A shell that winds up: the radius grows by the same part with every turn. */
const GROW = Math.log(2.35) / TAU;
const mouth = (o: P, at: number) =>
  Array.from({ length: 200 }, (_, i): P => {
    const t = (i / 199) * TAU;
    const r = COIL * 1.22 * Math.exp(-GROW * t);
    const q = flat(o, at)(r * Math.sin(t + 1.2), r * Math.cos(t + 1.2));
    return q;
  });
function coil(p: Pen, at: number, c: Cut) {
  const o = coilAt(at);
  const shape = mouth(o, at);
  p.fill(shape, 1, true);
  p.fill(shape, (q) => {
    const [x, y] = local(o, at, q);
    const r = Math.hypot(x, y);
    const a = Math.atan2(x, y) - 1.2;
    // which whorl, and where across it: 0 at its outer edge
    const w = (((Math.log((COIL * 1.22) / Math.max(1e-4, r)) / GROW - a) / TAU) % 1) + 1;
    const across = w % 1;
    if (r < 0.018) return 1;
    if (c === 2) return across < 0.3 ? 0.12 : 1;
    const round = Math.sin(Math.PI * across) ** 0.7;
    const chamber = 0.7 + 0.3 * Math.cos(a * 17 + across * 2.4);
    const v = 0.1 + 0.88 * round * chamber * (0.7 + 0.3 * Math.cos(TAU * (across - 0.35)));
    return across < 0.06 || across > 0.95 ? 0.05 : v;
  });
  if (c < 2) p.path(closed(shape), 2, 1);
}
function shells(c: Cut) {
  const p = pen(c);
  for (const at of FANS) fan(p, at, c);
  for (const at of COILS) coil(p, at, c);
  return p.done(0.42);
}
/** A drop: round below, a point above, a light on its side. x and y from -1 to 1. */
const dropAt = (x: number, y: number) => {
  const t = (y + 0.75) / 1.55; // 0 at the bottom, 1 at the point
  if (t < 0 || t > 1) return 0;
  const half = 0.42 * Math.sin(Math.PI * t ** 0.62) ** 0.95 * (1 - 0.35 * t);
  const d = Math.abs(x) / Math.max(0.001, half);
  const shape = ss(1.05, 0.85, d);
  const rim = shape * (0.42 + 0.58 * ss(0.45, 0.95, d));
  return Math.max(rim, Math.exp(-(((x + 0.13) / 0.08) ** 2 + ((y + 0.28) / 0.16) ** 2)));
};
function drops(c: Cut) {
  const p = pen(c);
  const R = rnd(17);
  for (let i = 0; i < 30; i++) {
    const deg = i * 12 + 7 * R();
    const z = R() ** 1.6;
    const s = 0.045 + 0.075 * z;
    const o = pol(1.74 + (0.4 - s) * R(), deg);
    const F = flat(o, deg, s);
    p.fill([F(-1, -1), F(1, -1), F(1, 1), F(-1, 1)], (q) => {
      const [x, y] = local(o, deg, q);
      return dropAt(x / s, y / s);
    });
  }
  return p.done(0.4);
}
export function tidecaller(): Drawn {
  const art: Record<string, Plane> = {
    net: net(1),
    "net-small": net(2),
    waves: waves(0),
    "waves-mid": waves(1),
    "waves-small": waves(2),
    shells: shells(0),
    "shells-mid": shells(1),
    "shells-small": shells(2),
    drops: drops(1),
  };
  const b = pen(1);
  for (const at of FANS) {
    b.fill([flat(pol(HINGE, at), at)(0, -0.02), ...fanShape(at)]);
    b.fill(EARS.map(([x, y]) => flat(pol(HINGE, at), at)(x, y)));
  }
  for (const at of COILS) b.fill(mouth(coilAt(at), at));
  art.body = b.done(0.7);
  art["water-body"] = field(128, (r) => ss(1.0, 1.12, r) * ss(1.54, 1.42, r));
  art.halo = draw(64, (r) => 0.8 * band(r, 1.3, 0.26) + 0.35 * band(r, 1.7, 0.2));
  art.veil = veil(64, 1.4, 9, 0.15);
  art.drop = draw(64, (_r, _d, x, y) => {
    const X = x / 1.3;
    const Y = y / 1.3;
    return dropAt(X, Y) + 0.28 * Math.exp(-((X * X + Y * Y) / 0.32));
  });
  return shipped(art);
}
