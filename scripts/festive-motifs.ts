/**
 * What Lustre's festive decorations are made of: holly, roses, lanterns, pumpkins and the rest, painted with the brushes
 * of festive-paint.ts. festive-textures.ts puts them together. All our own drawings.
 */
import {
  blend,
  curve,
  dice,
  hex,
  inside,
  noise,
  type Paper,
  type Point,
  type Rgb,
  type Stuff,
  times,
} from "./festive-paint.ts";
import { clamp01, gauss, mix, smoothstep, TAU } from "./texture-kit.ts";

const WHITE: Rgb = [1, 1, 1];
const WAX: Stuff = { shine: 0.75, gloss: 26 };
const GOLD: Stuff = { shine: 0.95, gloss: 11, ambient: 0.05 };
const gold = hex("f0b83c");
const polar = (x: number, y: number, r: number, a: number): Point => [
  x + r * Math.cos(a),
  y + r * Math.sin(a),
];
/** A leaf's outline that swells and tapers. */
const oval =
  (wide: number, at = 0.42) =>
  (t: number): number =>
    wide *
    (t < at
      ? Math.sin((Math.PI / 2) * (t / at)) ** 0.75
      : Math.cos((Math.PI / 2) * ((t - at) / (1 - at))) ** 0.85);

// ----------------------------------------------------------------------------------------------- Winter Veil

/** A twig of fir along points: needles on both sides, dark ones below, light ones on top. */
export function fir(p: Paper, path: readonly Point[], long: number, seed: number, thick = 1): void {
  const roll = dice(seed);
  const count = Math.round(path.length * 9 * thick);
  for (const layer of [0, 1, 2]) {
    if (layer === 1) p.line(path, 1.1, hex("5b3a22"), { shadow: 0.2 });
    for (let k = 0; k < count; k++) {
      const at = ((k + roll()) / count) * (path.length - 1);
      const i = Math.min(path.length - 2, Math.floor(at));
      const [a, b] = [path[i] as Point, path[i + 1] as Point];
      const [x, y] = [mix(a[0], b[0], at - i), mix(a[1], b[1], at - i)];
      const way = Math.atan2(b[1] - a[1], b[0] - a[0]);
      const side = k % 2 ? 1 : -1;
      const open = layer === 2 ? 0.25 + 0.65 * roll() : 0.55 + 0.6 * roll();
      const far = long * (0.7 + 0.45 * roll()) * (layer === 2 ? 0.8 : 1);
      const [tx, ty] = polar(x, y, far, way + side * open);
      const base = layer === 0 ? hex("1d4a2c") : layer === 1 ? hex("2f7a40") : hex("4f9f52");
      const tint = 0.8 + 0.4 * roll();
      p.line(
        [
          [x, y],
          [tx, ty],
        ],
        (t) => 0.95 - 0.55 * t,
        (t) => blend(times(base, tint), hex("a6d79a"), 0.45 * t * (layer / 2)),
        { shadow: layer ? 0.22 : 0, shine: 0.18, ambient: 0.22 },
      );
    }
  }
}

export function holly(p: Paper, x: number, y: number, turn: number, long: number, bend = 0.06) {
  const half = (t: number) => {
    const body = 0.29 * long * Math.sin(Math.PI * clamp01(t) ** 0.85) ** 0.55;
    // Three thorns on each side, the edge hollow between them.
    const thorn = Math.abs(Math.cos(Math.PI * (3 * t + 0.02))) ** 2.6;
    return Math.max(0.35, body * (0.56 + 0.5 * thorn) * smoothstep(1.03, 0.9, t));
  };
  p.leaf(
    x,
    y,
    turn,
    long,
    half,
    (u, v) => blend(hex("1f7a3a"), hex("3aa04c"), 0.5 * Math.abs(v) + 0.3 * u),
    {
      shine: 0.6,
      gloss: 16,
      veins: 4,
      fold: 0.55,
      bend,
      rib: hex("a9d793"),
      ambient: 0.16,
    },
  );
}

export const berry = (p: Paper, x: number, y: number, r: number, c: Rgb = hex("d8172a")): void => {
  p.ball(x, y, r, r, c, { ...WAX, shadow: 0.55 });
  p.ball(x + r * 0.25, y + r * 0.35, r * 0.16, r * 0.16, [0.12, 0.03, 0.03], {
    shadow: 0,
    shine: 0,
  });
};

export function bauble(p: Paper, x: number, y: number, r: number, c: Rgb, band?: Rgb): void {
  p.ball(
    x,
    y,
    r,
    r,
    (u, v) => {
      const at = v - 0.18 * (1 - u * u);
      const ring = band && Math.abs(at) < 0.27 && Math.abs(Math.abs(at) - 0.21) < 0.06;
      const zig = band && Math.abs(at - 0.1 * Math.sin(u * 13)) < 0.05;
      // The room mirrors in the glass, low on the right.
      const back = 0.35 * smoothstep(0.55, 0.95, Math.hypot(u, v)) * smoothstep(0, 0.8, u + v);
      return blend(ring || zig ? (band as Rgb) : c, WHITE, back);
    },
    { shine: 1, gloss: 32, ambient: 0.13 },
  );
  p.line(
    [
      [x - r * 0.24, y - r * 1.02],
      [x + r * 0.24, y - r * 1.02],
    ],
    r * 0.17,
    gold,
    GOLD,
  );
}

export const cord = (p: Paper, path: readonly Point[], half: number, c: Rgb, c2 = times(c, 0.55)) =>
  p.line(path, half, (t, v) => (Math.sin(t * path.length * 9 + v * 1.9) > -0.1 ? c : c2), {
    shine: 0.25,
  });

/**
 * A lamp that is off: dark colored glass with the light of the day on it. The game lays the light over it, so that it
 * can really go out (festive-textures.ts, "lamps").
 */
const glass = (c: Rgb) => (u: number, v: number) =>
  blend(times(c, 0.34), times(c, 0.6), smoothstep(0.1, 1, Math.hypot(u, v)));
const GLASS: Stuff = { shine: 0.85, gloss: 26, own: 0.3, shadow: 0.55 };

/** One that hangs from a wire, in its socket. Its glass is 2 radii below x, y. */
export function bulb(p: Paper, x: number, y: number, r: number, c: Rgb): void {
  p.line(
    [
      [x, y],
      [x, y + r * 0.9],
    ],
    r * 0.5,
    hex("1f5a36"),
    { shine: 0.3 },
  );
  p.ball(x, y + r * 2, r * 0.86, r * 1.35, glass(c), GLASS);
}

/** A round one in a dark ring, for a garland that may be bent: it looks the same whichever way it is turned. */
export function globe(p: Paper, x: number, y: number, r: number, c: Rgb): void {
  p.ball(x, y, r * 1.22, r * 1.22, hex("14301e"), { shine: 0.1 });
  p.ball(x, y, r, r, glass(c), GLASS);
}

/** A bow of satin: two loops, two tails and a knot. */
export function bow(p: Paper, x: number, y: number, size: number, c: Rgb): void {
  const satin = (t: number, v: number) =>
    blend(
      times(c, 0.6),
      blend(times(c, 1.15), WHITE, 0.14),
      clamp01(0.5 + 0.45 * Math.sin(t * 7 + 0.6) + 0.12 * Math.cos(v * 9)),
    );
  const s: Stuff = { shine: 0.22, gloss: 9, ambient: 0.2, round: 0.35 };
  for (const side of [-1, 1]) {
    p.line(
      curve(
        [x, y],
        [x + side * size * 0.3, y + size * 0.4],
        [x + side * size * 0.28, y + size * 0.7],
        [x + side * size * 0.62, y + size * 1.05],
      ),
      (t) => size * (0.08 + 0.09 * t),
      satin,
      s,
    );
  }
  for (const side of [-1, 1]) {
    p.leaf(
      x,
      y,
      side > 0 ? -0.32 : Math.PI + 0.32,
      size * 0.98,
      (t) =>
        size * (0.1 + 0.3 * Math.sin(Math.PI * t ** 1.25) ** 0.8) * Math.sqrt(clamp01((1 - t) * 9)),
      (u, v) => {
        // The loop is open: its inside shows dark.
        const hole = smoothstep(0.6, 0.35, Math.hypot((u - 0.66) / 0.3, v / 0.62) * 0.62);
        return blend(satin(u * 1.2 + 0.1, v), times(c, 0.3), 0.85 * hole);
      },
      { ...s, veins: 0, fold: 0.7 },
    );
  }
  p.ball(x, y, size * 0.17, size * 0.2, (u) => satin(u, 0), s);
}

export function star(p: Paper, x: number, y: number, r: number): void {
  const corners = Array.from({ length: 10 }, (_, i) =>
    polar(x, y, i % 2 ? r * 0.44 : r, -Math.PI / 2 + (i * TAU) / 10),
  );
  p.flat(
    corners,
    gold,
    (px, py) => {
      const a = Math.atan2(py - y, px - x) + Math.PI / 2;
      const k = Math.floor(a / (TAU / 10));
      const way = (k + 0.5) * (TAU / 10) - Math.PI / 2 + (((k % 2) + 2) % 2 ? -0.9 : 0.9);
      return [Math.cos(way) * 0.9, Math.sin(way) * 0.9, 0.75];
    },
    GOLD,
  );
}

// ----------------------------------------------------------------------------------------------- Hallow's End

/** A pumpkin that stands with its foot at y. face: cut and lit from inside. */
export function pumpkin(
  p: Paper,
  x: number,
  foot: number,
  r: number,
  face: boolean,
  c = hex("f07a14"),
): void {
  const y = foot - r * 0.8;
  p.line(
    curve([x, y - r * 0.6], [x + r * 0.02, y - r], [x + r * 0.34, y - r * 1.22]),
    (t) => r * (0.17 - 0.05 * t),
    hex("6f7a34"),
    { shine: 0.1 },
  );
  for (const at of [-0.66, 0.66, -0.4, 0.4, 0]) {
    const wide = 0.4 - 0.05 * Math.abs(at);
    p.ball(
      x + at * r,
      y,
      r * wide,
      r * (0.82 - 0.16 * Math.abs(at)),
      (u, v) => {
        const skin = noise(u * 3 + at * 9, v * 5 + 7);
        return blend(
          times(c, 0.9 + 0.2 * skin),
          hex("c04a08"),
          0.6 * smoothstep(0.55, 1, Math.abs(u)),
        );
      },
      { shine: 0.4, gloss: 12, shadow: 0.28, ambient: 0.16 },
    );
  }
  if (!face) return;
  const eye = (side: number): Point[] => [
    [x + side * r * 0.52, y - r * 0.02],
    [x + side * r * 0.14, y - r * 0.02],
    [x + side * r * 0.42, y - r * 0.4],
  ];
  const mouth: Point[] = [
    [-0.66, 0.12],
    [-0.44, 0.24],
    [-0.36, 0.13],
    [-0.24, 0.29],
    [0, 0.31],
    [0.1, 0.18],
    [0.22, 0.29],
    [0.44, 0.24],
    [0.66, 0.12],
    [0.5, 0.42],
    [0.27, 0.55],
    [0.18, 0.44],
    [0.06, 0.58],
    [-0.16, 0.56],
    [-0.26, 0.46],
    [-0.36, 0.52],
    [-0.52, 0.4],
  ].map(([u = 0, v = 0]) => [x + u * r, y + v * r]);
  const nose: Point[] = [
    [x, y - r * 0.02],
    [x - r * 0.09, y + r * 0.12],
    [x + r * 0.09, y + r * 0.12],
  ];
  for (const hole of [eye(-1), eye(1), nose, mouth])
    p.wash([x - r, y - r, x + r, y + r], (px, py) => {
      const d = inside(hole, px, py);
      if (d < -0.3) return [WHITE, 0];
      // The thick rind shows at the upper left of each cut, dark, and the flame behind it.
      const rind = inside(hole, px - r * 0.05, py - r * 0.06);
      const fire = blend(
        hex("ffb62e"),
        hex("fff3b0"),
        gauss(Math.hypot(px - x, py - y - r * 0.2) / r, 0.34),
      );
      return [rind < 0 ? hex("8a3206") : fire, smoothstep(-0.2, 0.2, d)];
    });
}

/** A candle with its foot at y; the flame is a piece of its own in the game. */
export function candle(
  p: Paper,
  x: number,
  foot: number,
  r: number,
  tall: number,
  c = hex("efe3c4"),
): void {
  p.line(
    [
      [x, foot - r * 0.4],
      [x, foot - tall],
    ],
    r,
    (t, v) => blend(c, hex("ffc45a"), 0.75 * smoothstep(0.55, 1, t) * (1 - 0.4 * Math.abs(v))),
    { shine: 0.25, ambient: 0.3 },
  );
  // Wax that ran down.
  for (const [dx, far] of [
    [-0.75, 0.42],
    [0.2, 0.62],
    [0.8, 0.3],
  ] as const)
    p.line(
      [
        [x + dx * r, foot - tall + r * 0.3],
        [x + dx * r, foot - tall + far * tall],
      ],
      (t) => r * (0.24 + 0.12 * t),
      blend(c, WHITE, 0.3),
      { shine: 0.4, shadow: 0.25 },
    );
  p.ball(x, foot - tall - r * 0.1, r, r * 0.42, hex("ffd98a"), { own: 0.5, shadow: 0 });
  p.line(
    [
      [x, foot - tall],
      [x + 0.3, foot - tall - r * 0.75],
    ],
    0.55,
    [0.1, 0.07, 0.05],
    { shadow: 0, shine: 0 },
  );
}

const [thread, dusk] = [hex("e6e9f0"), hex("2b2440")];
/** Silk: a light thread on a wider dark one, so that it shows on snow as well as at night. */
export const silk = (p: Paper, paths: readonly (readonly Point[])[], half: number): void => {
  const s: Stuff = { shine: 0, ambient: 0.8, shadow: 0 };
  for (const path of paths) p.line(path, half + 0.5, dusk, s);
  for (const path of paths) p.line(path, half, thread, s);
};
/** A web hung into a corner: rays from x, y, and threads that sag between them. */
export function web(
  p: Paper,
  x: number,
  y: number,
  from: number,
  to: number,
  long: number,
  rays = 5,
): void {
  const angle = (i: number) => mix(from, to, i / (rays - 1));
  const far = (i: number) => long * (i % 2 ? 0.86 : 1);
  const paths: Point[][] = [];
  for (let k = 1; k <= 5; k++)
    for (let i = 0; i < rays - 1; i++) {
      const a = polar(x, y, (far(i) * k) / 5.4, angle(i));
      const b = polar(x, y, (far(i + 1) * k) / 5.4, angle(i + 1));
      const mid = polar(
        x,
        y,
        ((far(i) + far(i + 1)) / 2) * (k / 5.4) * 0.84,
        (angle(i) + angle(i + 1)) / 2,
      );
      paths.push([...curve(a, mid, b, undefined, 6)]);
    }
  for (let i = 0; i < rays; i++) paths.push([[x, y], polar(x, y, far(i), angle(i))]);
  silk(p, paths, 0.52);
}

export function spider(p: Paper, x: number, y: number, r: number): void {
  const c = hex("54476a");
  for (const side of [-1, 1])
    for (let i = 0; i < 4; i++) {
      const a = -0.75 + i * 0.5;
      const knee = polar(x, y, r * 1.75, side > 0 ? a - 0.25 : Math.PI - a + 0.25);
      const foot = polar(x, y, r * 2.5, side > 0 ? a + 0.18 : Math.PI - a - 0.18);
      p.line([[x, y], knee, foot], (t) => r * (0.19 - 0.09 * t), c, { shine: 0.5, shadow: 0.2 });
    }
  p.ball(
    x,
    y - r * 0.35,
    r,
    r * 1.12,
    (u, v) =>
      Math.hypot(u * 1.5, v) < 0.42 && Math.abs(u) > 0.1 * Math.abs(v) ? hex("c06af0") : c,
    { shine: 0.9, gloss: 14 },
  );
  p.ball(x, y + r * 0.9, r * 0.56, r * 0.5, c, { shine: 0.6 });
  for (const side of [-1, 1])
    p.ball(x + side * r * 0.22, y + r * 1.05, r * 0.15, r * 0.15, hex("ff5a2a"), {
      own: 1,
      shadow: 0,
    });
}

export function bat(p: Paper, x: number, y: number, r: number): void {
  const c = hex("5d4a78");
  for (const side of [-1, 1]) {
    const wing: Point[] = [
      [0.1, -0.2],
      [0.7, -0.95],
      [1.35, -0.72],
      [2.15, -0.05],
      [1.72, 0.02],
      [1.5, 0.5],
      [1.15, 0.2],
      [0.82, 0.68],
      [0.5, 0.3],
      [0.1, 0.55],
    ].map(([u = 0, v = 0]) => [x + side * u * r, y + v * r]);
    p.flat(
      wing,
      (px) => blend(c, hex("a184c8"), 0.5 + 0.5 * Math.sin((Math.abs(px - x) / r) * 8)),
      (px) => [side * 0.5 * Math.cos((Math.abs(px - x) / r) * 8), -0.3, 0.9],
      { shine: 0.2, ambient: 0.25 },
    );
    p.flat(
      [
        [x + side * r * 0.08, y - r * 0.6],
        [x + side * r * 0.44, y - r * 1.12],
        [x + side * r * 0.48, y - r * 0.4],
      ],
      c,
      () => [side * 0.4, -0.3, 0.8],
    );
  }
  p.ball(x, y + r * 0.1, r * 0.42, r * 0.72, c, { shine: 0.3 });
  p.ball(x, y - r * 0.38, r * 0.46, r * 0.42, times(c, 1.15), { shine: 0.35 });
  for (const side of [-1, 1])
    p.ball(x + side * r * 0.18, y - r * 0.4, r * 0.11, r * 0.11, hex("ffd23c"), {
      own: 1,
      shadow: 0,
    });
}

/** A bare twig with thorns. */
export function thorn(p: Paper, path: readonly Point[], half: number, seed: number): void {
  const roll = dice(seed);
  const bark = (t: number, v: number) =>
    blend(hex("4a3524"), hex("8a6a48"), noise(t * 60, v * 2 + 3));
  for (let i = 1; i < path.length - 1; i++) {
    const [a, b] = [path[i] as Point, path[i + 1] as Point];
    const way = Math.atan2(b[1] - a[1], b[0] - a[0]) + (i % 2 ? 1 : -1) * (0.7 + 0.5 * roll());
    p.line(
      [a, polar(a[0], a[1], half * (2.4 + 2.6 * roll()), way)],
      (t) => half * 0.55 * (1 - 0.85 * t),
      bark,
      { shadow: 0.2, shine: 0.05 },
    );
  }
  p.line(path, (t) => half * (0.86 + 0.2 * Math.sin(t * 40)), bark, { shine: 0.08 });
}

// ----------------------------------------------------------------------------------------------- Lunar Festival

/** A lantern of red paper that hangs from x, y. */
export function lantern(p: Paper, x: number, y: number, r: number, tassel = true): void {
  const mid = y + r * 1.15;
  if (tassel) {
    const low = mid + r * 1.02;
    for (let i = -3; i <= 3; i++)
      p.line(
        [
          [x + i * r * 0.05, low + r * 0.25],
          [x + i * r * 0.105, low + r * 1.15],
        ],
        r * 0.055,
        i % 2 ? hex("d8202a") : hex("ff5b3c"),
        { shadow: 0.15 },
      );
    p.ball(x, low + r * 0.2, r * 0.16, r * 0.16, gold, GOLD);
  }
  p.ball(
    x,
    mid,
    r * 1.12,
    r * 0.92,
    (u, v) => {
      const at = u / Math.max(0.2, Math.sqrt(1 - v * v));
      const rib = Math.abs(
        Math.sin((Math.PI * 3.5 * Math.asin(Math.max(-1, Math.min(1, at)))) / 1.57),
      );
      const lamp = gauss(Math.hypot(u, v - 0.12), 0.46);
      return blend(
        times(hex("e01c22"), 0.62 + 0.42 * rib),
        hex("ffc257"),
        0.34 * lamp * (0.55 + 0.45 * rib),
      );
    },
    { shine: 0.35, gloss: 14, own: 0.3 },
  );
  for (const v of [-0.88, 0.88])
    p.line(
      [
        [x - r * 0.5, mid + v * r],
        [x + r * 0.5, mid + v * r],
      ],
      r * 0.13,
      gold,
      GOLD,
    );
  p.line(
    [
      [x, y - r * 0.15],
      [x, y + r * 0.2],
    ],
    r * 0.07,
    gold,
    GOLD,
  );
}

export function blossom(
  p: Paper,
  x: number,
  y: number,
  r: number,
  turn: number,
  c = hex("ff9dbb"),
): void {
  for (let i = 0; i < 5; i++) {
    const a = turn + (i * TAU) / 5;
    const [px, py] = polar(x, y, r * 0.56, a);
    p.ball(
      px,
      py,
      r * 0.52,
      r * 0.46,
      (u) => blend(times(c, 0.86), blend(c, WHITE, 0.62), smoothstep(-0.7, 0.8, u)),
      { shine: 0.12, ambient: 0.42, shadow: 0.3 },
      a,
    );
  }
  for (let i = 0; i < 7; i++) {
    const [px, py] = polar(x, y, r * 0.36, turn + (i * TAU) / 7);
    p.line(
      [
        [x, y],
        [px, py],
      ],
      r * 0.035,
      hex("c22a55"),
      { shadow: 0 },
    );
    p.ball(px, py, r * 0.075, r * 0.075, hex("ffd84a"), { shadow: 0.2, own: 0.3 });
  }
}

export function coin(p: Paper, x: number, y: number, r: number): void {
  p.ball(x, y, r, r, gold, { ...GOLD, shine: 0.5 });
  p.ball(
    x,
    y,
    r * 0.8,
    r * 0.8,
    (u, v) =>
      Math.abs(Math.hypot(u, v) - 0.74) < 0.07 ||
      (Math.abs(Math.abs(u) - Math.abs(v)) < 0.09 && Math.hypot(u, v) > 0.45)
        ? hex("8d5a12")
        : hex("e2a530"),
    { shine: 0.35, gloss: 6, shadow: 0.2, ambient: 0.35 },
  );
  const h = r * 0.24;
  p.flat(
    [
      [x - h, y - h],
      [x + h, y - h],
      [x + h, y + h],
      [x - h, y + h],
    ],
    hex("4a2a0a"),
    () => [0, 0, 1],
    { shine: 0, shadow: 0 },
  );
}

// ----------------------------------------------------------------------------------------------- Love is in the Air

export function rose(p: Paper, x: number, y: number, r: number, turn: number, c: Rgb): void {
  const rim = blend(c, WHITE, 0.42);
  const ring = (count: number, far: number, size: number, off: number, deep: number) => {
    for (let i = 0; i < count; i++) {
      const a = turn + off + (i * TAU) / count;
      const [px, py] = polar(x, y, r * far, a);
      p.ball(
        px,
        py,
        r * size * 0.82,
        r * size,
        (u, v) =>
          blend(
            times(c, deep),
            rim,
            0.85 * smoothstep(0.62, 0.98, Math.hypot(u, v)) * smoothstep(-0.3, 0.6, u),
          ),
        { shine: 0.14, ambient: 0.14, shadow: 0.55 },
        a,
      );
    }
  };
  ring(5, 0.5, 0.56, 0, 0.95);
  ring(5, 0.36, 0.46, 0.62, 0.88);
  ring(4, 0.22, 0.36, 0.2, 0.8);
  ring(3, 0.11, 0.25, 0.9, 0.7);
  const curl = Array.from(
    { length: 22 },
    (_, i): Point => polar(x, y, r * 0.012 * i * 0.8, turn + i * 0.55),
  );
  p.line(curl, r * 0.05, rim, { shadow: 0.6 });
}

export const plain = (
  p: Paper,
  x: number,
  y: number,
  turn: number,
  long: number,
  c = hex("3c8f43"),
  wide = 0.3,
  bend = 0.05,
) =>
  p.leaf(
    x,
    y,
    turn,
    long,
    oval(long * wide),
    (u, v) => blend(c, times(c, 1.35), 0.3 * u + 0.25 * Math.abs(v)),
    {
      veins: 5,
      fold: 0.5,
      bend,
      shine: 0.25,
      rib: blend(c, WHITE, 0.5),
    },
  );

export function heart(p: Paper, x: number, y: number, r: number, c: Rgb): void {
  // The curve (x2 + y2 - 1)3 = x2 y3, below 0 inside.
  const f = (px: number, py: number): number => {
    const [u, v] = [((px - x) / r) * 1.2, -((py - y) / r) * 1.12 + 0.16];
    return (u * u + v * v - 1) ** 3 - u * u * v ** 3;
  };
  const deep = (px: number, py: number): number => {
    const e = 0.05;
    const slope =
      Math.hypot(f(px + e, py) - f(px - e, py), f(px, py + e) - f(px, py - e)) / (2 * e);
    return Math.min(r, -f(px, py) / Math.max(slope, 0.6 / r));
  };
  p.body(
    [x - r, y - r, x + r, y + r],
    deep,
    (px, py) => {
      const e = 0.7;
      const h = (a: number, b: number) => r * 0.95 * clamp01(-f(a, b)) ** 0.42;
      return {
        color: blend(c, WHITE, 0.22 * smoothstep(0.3, 1, (px - x + py - y) / r)),
        n: [h(px - e, py) - h(px + e, py), h(px, py - e) - h(px, py + e), 2.6 * e],
      };
    },
    { shine: 0.95, gloss: 24, ambient: 0.16 },
  );
}

/** A band of satin along points that turns over now and then. */
export function ribbon(
  p: Paper,
  path: readonly Point[],
  half: number | ((t: number) => number),
  c: Rgb,
  waves = 3,
): void {
  p.line(
    path,
    half,
    (t, v) => {
      const fold = 0.5 + 0.5 * Math.sin(t * TAU * waves + 0.7 * v);
      const edge = smoothstep(0.7, 0.92, Math.abs(v));
      return blend(
        blend(times(c, 0.62), blend(times(c, 1.05), WHITE, 0.22), fold),
        blend(c, WHITE, 0.7),
        0.6 * edge,
      );
    },
    { shine: 0.2, gloss: 8, round: 0.3, ambient: 0.25 },
  );
}

export const petal = (p: Paper, x: number, y: number, turn: number, long: number, c: Rgb): void =>
  p.leaf(
    x,
    y,
    turn,
    long,
    oval(long * 0.4, 0.62),
    (u) => blend(times(c, 0.8), blend(c, WHITE, 0.4), u),
    { veins: 0, fold: 0.5, bend: 0.12, shine: 0.25 },
  );

// ----------------------------------------------------------------------------------------------- Noblegarden

export type Dye = { base: Rgb; band: Rgb; dots: Rgb; kind: 0 | 1 | 2 };
export function egg(p: Paper, x: number, y: number, r: number, dye: Dye, turn = 0): void {
  p.ball(
    x,
    y,
    r * 0.78,
    r,
    (u, v) => {
      const across = Math.asin(Math.max(-1, Math.min(1, u / Math.max(0.15, Math.sqrt(1 - v * v)))));
      const zig = Math.abs(((across * 2.4 + 20) % 1) - 0.5) * 0.3;
      if (dye.kind === 0) {
        if (Math.abs(v + zig - 0.08) < 0.1) return dye.band;
        if (Math.abs(Math.abs(v) - 0.5) < 0.06) return dye.dots;
      } else if (dye.kind === 1) {
        if (Math.abs(v) < 0.24)
          return Math.hypot(((across * 1.9 + 20) % 1) - 0.5, v * 1.9) < 0.26 ? dye.dots : dye.band;
        if (Math.abs(Math.abs(v) - 0.36) < 0.045) return dye.dots;
      } else {
        const row = Math.floor(v * 2.6 + 20);
        if (
          Math.hypot(((across * 1.7 + 20 + (row % 2) / 2) % 1) - 0.5, ((v * 2.6 + 20) % 1) - 0.5) <
          0.27
        )
          return row % 2 ? dye.dots : dye.band;
      }
      return dye.base;
    },
    { shine: 0.55, gloss: 20, ambient: 0.24 },
    turn,
  );
}

export function daisy(
  p: Paper,
  x: number,
  y: number,
  r: number,
  c: Rgb = [0.98, 0.98, 1],
  heartOf = hex("ffc21f"),
): void {
  for (let i = 0; i < 11; i++) {
    const a = (i * TAU) / 11 + x;
    p.leaf(
      x,
      y,
      a,
      r,
      oval(r * 0.2, 0.65),
      (u) => blend(times(c, 0.78), c, smoothstep(0.2, 0.7, u)),
      { veins: 0, fold: 0.25, shine: 0.05, ambient: 0.42, shadow: 0.22 },
    );
  }
  p.ball(
    x,
    y,
    r * 0.32,
    r * 0.32,
    (u, v) => times(heartOf, 0.8 + 0.35 * noise(u * 5 + 9, v * 5 + 3)),
    { shine: 0.15, ambient: 0.3 },
  );
}

export function tulip(p: Paper, x: number, foot: number, tall: number, c: Rgb, lean: number): void {
  const top: Point = [x + lean, foot - tall];
  p.line(curve([x, foot], [x, foot - tall * 0.5], top), 0.8, hex("4b9a3a"), { shine: 0.15 });
  const r = tall * 0.24;
  for (const [a, s] of [
    [-0.42, 0.95],
    [0.42, 0.95],
    [0, 1],
  ] as const)
    p.leaf(
      top[0],
      top[1] + r * 0.5,
      -Math.PI / 2 + a,
      r * 2 * s,
      oval(r * 0.56, 0.45),
      (u) => blend(times(c, 0.85), blend(c, WHITE, 0.4), u),
      { veins: 0, fold: 0.7, shine: 0.25, shadow: 0.35 },
    );
}

export function grass(
  p: Paper,
  from: number,
  to: number,
  foot: number,
  tall: number,
  seed: number,
  dense = 1,
): void {
  const roll = dice(seed);
  const count = Math.round((to - from) * 0.85 * dense);
  for (const layer of [0, 1]) {
    for (let k = 0; k < count; k++) {
      const x = from + ((k + roll()) / count) * (to - from);
      const up = tall * (0.45 + 0.6 * roll()) * (layer ? 0.75 : 1);
      const lean = (roll() - 0.5) * up * 0.9;
      const c = blend(hex("2f7d2c"), hex("86c545"), layer * 0.45 + 0.5 * roll());
      const low = foot + 2 * roll();
      p.line(
        curve([x, low], [x, foot - up * 0.6], [x + lean, foot - up], undefined, 5),
        (t) => 1.05 * (1 - 0.85 * t),
        (t) => blend(times(c, 0.6), times(c, 1.15), t),
        { shine: 0.12, ambient: 0.3, shadow: 0.16 },
      );
    }
  }
}

// ----------------------------------------------------------------------------------------------- Midsummer

export function marigold(p: Paper, x: number, y: number, r: number, c: Rgb, seed: number): void {
  const roll = dice(seed);
  for (const [far, count, by] of [
    [0.98, 13, 0.82],
    [0.76, 11, 0.95],
    [0.53, 8, 1.05],
    [0.3, 6, 1.15],
  ] as const)
    for (let i = 0; i < count; i++) {
      const a = (i * TAU) / count + roll();
      p.leaf(
        x,
        y,
        a,
        r * far,
        oval(r * 0.23, 0.72),
        (u) =>
          blend(
            times(c, 0.72),
            blend(times(c, by * 1.1), hex("fff09a"), 0.34),
            smoothstep(0.3, 1, u),
          ),
        { veins: 0, fold: 0.35, shine: 0.08, shadow: 0.24, ambient: 0.45, own: 0.18 },
      );
    }
}

/** A torch that leans; the flame is a piece of its own. Answers where the flame stands. */
export function torch(p: Paper, x: number, y: number, long: number, turn: number): Point {
  const top = polar(x, y, long, turn);
  const [w, up] = [long * 0.075, polar(0, 0, 1, turn)];
  p.line(
    [[x, y], polar(x, y, long * 0.9, turn)],
    (t) => w * (0.8 + 0.35 * t),
    (t, v) => blend(hex("5a3718"), hex("a26c36"), noise(t * 26, v * 3 + 4)),
    { shine: 0.12 },
  );
  for (const t of [0.3, 0.42, 0.54]) {
    const [bx, by] = polar(x, y, long * t, turn);
    p.line(
      [
        [bx - up[1] * w * 1.25, by + up[0] * w * 1.25],
        [bx + up[1] * w * 1.25, by - up[0] * w * 1.25],
      ],
      w * 0.42,
      hex("c23a1e"),
      { shine: 0.2 },
    );
  }
  // An iron cup.
  const at = (t: number, v: number): Point => {
    const [a, b] = polar(x, y, long * t, turn);
    return [a - up[1] * w * v, b + up[0] * w * v];
  };
  const bars = (px: number, py: number): number => {
    const [dx, dy] = [px - x, py - y];
    const t = (dx * up[0] + dy * up[1]) / long;
    return (dx * -up[1] + dy * up[0]) / (w * mix(1.3, 2.5, clamp01((t - 0.74) / 0.26)));
  };
  p.flat(
    [at(0.74, -1.3), at(0.86, -2.1), at(1, -2.5), at(1, 2.5), at(0.86, 2.1), at(0.74, 1.3)],
    (px, py) => blend(hex("454954"), hex("9a9fae"), Math.abs(Math.cos(bars(px, py) * 4.7))),
    (px, py) => [bars(px, py) * 0.9, -0.1, 0.6],
    { shine: 0.6, gloss: 9 },
  );
  p.line(
    [
      [top[0] - up[1] * w * 2.6, top[1] + up[0] * w * 2.6],
      [top[0] + up[1] * w * 2.6, top[1] - up[0] * w * 2.6],
    ],
    w * 0.42,
    gold,
    GOLD,
  );
  return top;
}

export function lamp(p: Paper, x: number, y: number, r: number): void {
  for (const side of [-1, 1])
    p.line(
      [
        [x, y],
        [x + side * r * 0.8, y + r * 1.25],
      ],
      r * 0.07,
      gold,
      GOLD,
    );
  p.wash([x - r * 1.4, y, x + r * 1.4, y + r * 1.6], (px, py) => {
    const [u, v] = [(px - x) / (r * 0.34), (py - y - r * 0.82) / (r * 0.6)];
    const d = Math.hypot(u * (1 + 0.6 * smoothstep(0.2, -1, v)), v);
    return [blend(hex("fffbdc"), hex("ffa21e"), smoothstep(0.3, 1, d)), smoothstep(1, 0.75, d)];
  });
  p.leaf(
    x - r,
    y + r * 1.32,
    0,
    r * 2,
    (t) => (t > 0 ? r * 0.55 * Math.sqrt(Math.sin(Math.PI * clamp01(t))) : 0),
    hex("d9702a"),
    { veins: 0, fold: 0.8, shine: 0.5 },
  );
  p.line(
    [
      [x - r, y + r * 1.27],
      [x + r, y + r * 1.27],
    ],
    r * 0.13,
    gold,
    GOLD,
  );
}

export function sun(p: Paper, x: number, y: number, r: number): void {
  for (let i = 0; i < 12; i++) {
    const a = (i * TAU) / 12;
    p.leaf(
      ...polar(x, y, r * 0.5, a),
      a,
      r * (i % 2 ? 0.42 : 0.55),
      oval(r * 0.13, 0.25),
      i % 2 ? hex("ff8a24") : gold,
      { veins: 0, fold: 0.8, shine: 0.6 },
    );
  }
  p.ball(
    x,
    y,
    r * 0.55,
    r * 0.55,
    (u, v) => (Math.abs(Math.hypot(u, v) - 0.72) < 0.06 ? hex("a05a10") : hex("ffc63a")),
    GOLD,
  );
}

// ----------------------------------------------------------------------------------------------- Brewfest

export function hop(p: Paper, x: number, y: number, r: number, turn = Math.PI / 2): void {
  const c = hex("bfdc58");
  const [ux, uy] = [Math.cos(turn), Math.sin(turn)];
  for (let row = 5; row >= 0; row--) {
    const t = row / 5;
    const wide = r * (0.3 + 0.62 * Math.sin(Math.PI * (0.22 + 0.62 * (1 - t))));
    for (const side of [-0.62, 0.62, 0]) {
      const [sx, sy] = [
        x + ux * r * 2 * t - uy * side * wide,
        y + uy * r * 2 * t + ux * side * wide,
      ];
      p.leaf(
        sx,
        sy,
        turn + side * -0.45,
        r * 0.8,
        oval(r * 0.36, 0.4),
        (u) => blend(times(c, 0.8), hex("f0f8b0"), 0.75 * u),
        { veins: 3, fold: 0.45, shine: 0.12, shadow: 0.3, ambient: 0.4 },
      );
    }
  }
}

const POINT = (t: number, at: number, wide: number) => clamp01(1 - Math.abs(t - at) / wide);
/** A leaf with lobes, from its stem: hop, maple or oak. */
export function lobed(
  p: Paper,
  x: number,
  y: number,
  turn: number,
  r: number,
  kind: "hop" | "maple" | "oak",
  c: Rgb,
  c2: Rgb,
): void {
  const stem = polar(x, y, -r * 0.5, turn);
  p.line([stem, [x, y]], r * 0.045, times(c, 0.62), { shine: 0.1 });
  if (kind === "oak") {
    p.leaf(
      x,
      y,
      turn,
      r * 1.75,
      (t) =>
        r *
        0.52 *
        Math.sin(Math.PI * clamp01(t) ** 0.85) ** 0.6 *
        (0.8 + 0.2 * Math.cos(TAU * (3 * t + 0.12))),
      (u, v) => blend(c, c2, clamp01(0.7 * Math.abs(v) + 0.5 * noise(u * 6, v * 3 + 5) - 0.1)),
      { veins: 4, fold: 0.5, shine: 0.22, rib: blend(c2, WHITE, 0.35), bend: 0.05 },
    );
    return;
  }
  // The outline by its angle from the tip: five tips, with teeth.
  const tips: readonly (readonly [number, number, number])[] =
    kind === "maple"
      ? [
          [0, 1.2, 0.56],
          [0.86, 1.08, 0.5],
          [1.7, 0.78, 0.55],
        ]
      : [
          [0, 1.12, 0.62],
          [1.05, 0.98, 0.66],
          [2.0, 0.66, 0.6],
        ];
  const reach = (a: number): number => {
    const b = Math.abs(a);
    let far = kind === "maple" ? 0.5 : 0.46;
    for (const [at, long, wide] of tips)
      far = Math.max(
        far,
        0.3 + (long - 0.3) * POINT(b, at, wide) ** (kind === "maple" ? 0.85 : 0.6),
      );
    const teeth =
      kind === "maple" ? 0.1 * Math.abs(Math.sin(b * 10.5)) : 0.045 * Math.abs(Math.sin(b * 14));
    return (far - teeth) * smoothstep(3.14, 2.5, b);
  };
  const place = (px: number, py: number): [number, number] => {
    const [dx, dy] = [px - x, py - y];
    let a = Math.atan2(dy, dx) - turn;
    a = Math.atan2(Math.sin(a), Math.cos(a));
    return [Math.hypot(dx, dy) / r, a];
  };
  p.body(
    [x - r * 1.3, y - r * 1.3, x + r * 1.3, y + r * 1.3],
    (px, py) => {
      const [d, a] = place(px, py);
      return (reach(a) - d) * r * 0.62;
    },
    (px, py) => {
      const [d, a] = place(px, py);
      let [vein, tilt] = [9, 0];
      for (const [at] of tips)
        for (const side of at ? [-1, 1] : [1]) {
          const off = a - at * side;
          if (Math.cos(off) > 0 && Math.abs(d * Math.sin(off)) < Math.abs(vein)) {
            vein = d * Math.sin(off);
            tilt = at * side + turn;
          }
        }
      const s = Math.sign(vein) * Math.min(1, Math.abs(vein) * 6) * 0.62;
      const blot = noise(px / (r * 0.28) + x, py / (r * 0.28) + y);
      let color = blend(c, c2, clamp01(0.95 * d - 0.35 + 0.6 * (blot - 0.4)));
      color = blend(
        color,
        blend(c2, WHITE, 0.4),
        0.7 * smoothstep(0.045, 0.015, Math.abs(vein)) * smoothstep(1.1, 0.3, d),
      );
      return { color, n: [-Math.sin(tilt) * s + 0.2 * (d - 0.5), Math.cos(tilt) * s, 0.8] };
    },
    { shine: 0.24, gloss: 10, ambient: 0.16 },
  );
}

/** A pennant that hangs from two points and stirs a little. */
export function pennant(
  p: Paper,
  x: number,
  y: number,
  wide: number,
  tall: number,
  c: Rgb,
  mark: Rgb,
): void {
  p.flat(
    [
      [x - wide / 2, y],
      [x + wide / 2, y],
      [x + wide * 0.06, y + tall],
      [x - wide * 0.06, y + tall],
    ],
    (px, py) => {
      const d = Math.hypot((px - x) / (wide * 0.17), (py - y - tall * 0.3) / (wide * 0.17));
      const hemmed =
        py - y < tall * 0.1 ||
        Math.abs(px - x) > (wide / 2) * (1 - (py - y) / tall) * 0.99 - wide * 0.045;
      return hemmed || d < 1 ? mark : c;
    },
    (px, py) => [0.75 * Math.sin(((px - x) / wide) * 7.5 + ((py - y) / tall) * 1.6), 0.1, 0.8],
    { shine: 0.14, ambient: 0.2 },
  );
}

/** A mug of wood with iron hoops, foam running over. Its foot at y. */
export function mug(p: Paper, x: number, foot: number, r: number): void {
  const top = foot - r * 2.1;
  p.line(
    curve(
      [x + r * 0.85, top + r * 0.45],
      [x + r * 2, top + r * 0.35],
      [x + r * 1.95, foot - r * 0.35],
      [x + r * 0.85, foot - r * 0.45],
    ),
    r * 0.17,
    (t, v) => blend(hex("7a4a1e"), hex("b97a38"), noise(t * 12, v * 2)),
    { shine: 0.25 },
  );
  const stave = (v: number) =>
    Math.abs(((Math.asin(Math.max(-1, Math.min(1, v))) / Math.PI + 0.5) * 7) % 1);
  const round = (v: number) => 0.13 * r * Math.sqrt(Math.max(0, 1 - v * v));
  const rim = Array.from(
    { length: 13 },
    (_, i): Point => [x + r * (1 - i / 6), foot - r * 0.08 + round(1 - i / 6)],
  );
  const across = (px: number) => Math.max(-1, Math.min(1, (px - x) / (r * 1.02)));
  p.flat(
    [[x - r * 0.98, top], [x + r * 0.98, top], ...rim],
    (px, py) => {
      const v = across(px);
      const s = stave(v);
      const wood = blend(hex("9c5f22"), hex("e2a659"), noise(v * 9 + 4, py / 5) * 0.85);
      return blend(
        wood,
        hex("3d210a"),
        0.85 * (smoothstep(0.1, 0.02, s) + smoothstep(0.9, 0.98, s)),
      );
    },
    (px) => [across(px), 0, Math.sqrt(1.02 - across(px) ** 2)],
    { shine: 0.3, gloss: 9 },
  );
  for (const t of [0.22, 0.8]) {
    const y = mix(top, foot, t);
    p.line(
      curve([x - r * 1.03, y - r * 0.06], [x, y + r * 0.16], [x + r * 1.03, y - r * 0.06]),
      r * 0.13,
      (a) => blend(hex("6b707c"), hex("c9ced8"), Math.abs(Math.sin(a * 6))),
      { shine: 0.7, gloss: 9 },
    );
  }
  const foam = hex("fff8e6");
  for (const [dx, far] of [
    [-0.62, 0.75],
    [0.42, 1.05],
  ] as const)
    p.line(
      [
        [x + dx * r, top],
        [x + dx * r, top + far * r],
      ],
      (t) => r * (0.2 + 0.05 * t),
      foam,
      { shine: 0.2, ambient: 0.5 },
    );
  for (const [dx, dy, s] of [
    [-0.78, 0, 0.4],
    [0.78, 0, 0.4],
    [-0.35, -0.18, 0.5],
    [0.4, -0.2, 0.48],
    [0, -0.38, 0.46],
    [-0.1, 0.05, 0.5],
  ] as const)
    p.ball(
      x + dx * r,
      top + dy * r,
      r * s,
      r * s * 0.86,
      (u, v) => times(foam, 0.93 + 0.1 * noise(u * 5 + dx * 9, v * 5)),
      { shine: 0.2, ambient: 0.48, shadow: 0.16 },
    );
}

export function pretzel(p: Paper, x: number, y: number, r: number): void {
  const crust = (t: number, v: number) =>
    blend(hex("a3561a"), hex("e09a45"), clamp01(0.5 + 0.5 * noise(t * 16, v * 2 + 6)));
  const s: Stuff = { shine: 0.55, gloss: 12 };
  const path = curve(
    [x - r * 0.62, y + r * 0.72],
    [x + r * 0.7, y - r * 0.1],
    [x + r * 1.75, y - r * 0.55],
    [x + r * 0.55, y - r * 0.78],
    16,
  );
  const back = curve(
    [x + r * 0.55, y - r * 0.78],
    [x + r * 0.12, y - r * 0.8],
    [x, y - r * 0.2],
    undefined,
    6,
  );
  const right = [...path, ...back.slice(1)];
  const left = right.map(([a, b]): Point => [2 * x - a, b]);
  const half = (t: number) => r * (0.15 + 0.09 * Math.sin(Math.PI * t));
  p.line(left, half, crust, s);
  p.line(right, half, crust, s);
  const roll = dice(5);
  for (let i = 0; i < 16; i++) {
    const at = (i % 2 ? left : right)[4 + Math.floor(roll() * 14)] ?? [x, y];
    p.ball(
      at[0] + (roll() - 0.5) * r * 0.16,
      at[1] + (roll() - 0.5) * r * 0.16,
      r * 0.055,
      r * 0.05,
      [1, 1, 0.97],
      { shadow: 0.3, ambient: 0.5 },
    );
  }
}

// ----------------------------------------------------------------------------------------------- Harvest

export function wheat(
  p: Paper,
  x: number,
  y: number,
  turn: number,
  long: number,
  seed: number,
): void {
  const roll = dice(seed);
  const c = hex("e6b040");
  const lean = (roll() - 0.5) * 0.3;
  const top = polar(x, y, long, turn + lean);
  const path = curve([x, y], polar(x, y, long * 0.55, turn), top);
  p.line(path, long * 0.013, hex("c79a3e"), { shine: 0.2 });
  const way = turn + lean * 1.8;
  const size = long * 0.075;
  for (let i = 0; i < 6; i++)
    for (const side of [-1, 1]) {
      const [a, b] = polar(top[0], top[1], (i - 2.2) * size * 1.15, way);
      const beard = polar(a, b, size * 4.2, way + side * 0.3);
      p.line([[a, b], beard], 0.32, hex("f1d27a"), { shadow: 0.1 });
    }
  for (let i = 0; i < 6; i++)
    for (const side of [-1, 1, 0]) {
      const [a, b] = polar(top[0], top[1], (i - 2.4 + (side ? 0 : 0.5)) * size * 1.15, way);
      const [gx, gy] = [
        a - Math.sin(way) * side * size * 0.62,
        b + Math.cos(way) * side * size * 0.62,
      ];
      p.ball(
        gx,
        gy,
        size * 0.95,
        size * 0.5,
        (u) => blend(times(c, 0.8), hex("ffdf86"), 0.5 + 0.5 * u),
        { shine: 0.4, gloss: 10, shadow: 0.34 },
        way + side * 0.4,
      );
    }
}

export function acorn(p: Paper, x: number, y: number, r: number, turn = 0): void {
  const [dx, dy] = [Math.sin(turn), Math.cos(turn)];
  p.ball(
    x + dx * r * 0.45,
    y + dy * r * 0.45,
    r * 0.68,
    r,
    (u) => blend(hex("8f4e18"), hex("d58a3a"), 0.5 - 0.4 * u),
    { shine: 0.75, gloss: 20 },
    -turn,
  );
  p.ball(
    x - dx * r * 0.32,
    y - dy * r * 0.32,
    r * 0.86,
    r * 0.52,
    (u, v) =>
      (Math.floor(u * 6 + v * 5 + 30) + Math.floor(u * 6 - v * 5 + 30)) % 2
        ? hex("7a5630")
        : hex("4e331a"),
    { shine: 0.15 },
    -turn,
  );
  p.line(
    [
      [x - dx * r * 0.7, y - dy * r * 0.7],
      [x - dx * r * 1.25, y - dy * r * 1.25],
    ],
    r * 0.12,
    hex("5a3d20"),
  );
}
