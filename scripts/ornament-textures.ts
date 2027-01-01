/**
 * The portrait images: Drake, Phoenix, Serpent, Thorned rose and Crystal crown. Our own work (ADR-0051),
 * written as coordinates for scripts/ornament-engine.ts. scripts/textures.ts writes the files.
 *
 * Each comes for DaylightUI's round, square and angled portraits, for a ring on the RIGHT end of a bar
 * (the game mirrors it), in two layers: "ornament-<id>-<shape>", tinted in the player's colors, and
 * "ornament-<id>-<shape>-shine", the highlights over it.
 *
 * To add an image: an Ornament, and its place in ORNAMENTS.
 */
import { Canvas, EYE, P, type Pt, type ShapeName } from "./ornament-engine.ts";
import { mix, once, type Picture, smoothstep } from "./texture-kit.ts";

type Ornament = { id: string; draw: (c: Canvas) => void };
const deg = Math.PI / 180;
/** Points along a circle round the portrait. */
const arc = (from: number, to: number, r: (t: number) => number, n = 14): Pt[] =>
  Array.from({ length: n + 1 }, (_, i) => P(mix(from, to, i / n), r(i / n)));
/** A leaf, feather, thorn or horn: a bent blade from a root in a direction (degrees clockwise from up). */
function blade(root: Pt, dir: number, len: number, w: number, bend = 0, belly = 0.35): Pt[] {
  const at = (t: number, side: number): Pt => {
    const a = (dir + bend * t) * deg;
    const b = (dir + bend * t * 0.5) * deg;
    return [
      root[0] + Math.sin(b) * len * t + Math.cos(a) * side,
      root[1] + Math.cos(b) * len * t - Math.sin(a) * side,
    ];
  };
  const tip = at(1, 0);
  return [
    at(0, -w * 0.62),
    at(belly, -w),
    at(0.72, -w * 0.58),
    [tip[0], tip[1], 1],
    at(0.72, w * 0.58),
    at(belly, w),
    at(0, w * 0.62),
  ];
}
const scales =
  (n: number, depth = 0.25) =>
  (u: number, v: number) => {
    // Overlapping crescents across the body.
    const row = u * n + Math.abs(v) * 0.55;
    const f = row - Math.floor(row);
    return 1 - depth + depth * 1.5 * smoothstep(0, 0.55, f) * (1 - smoothstep(0.85, 1, f) * 0.9);
  };

/** The drake's wing, which lies behind its body. */
function drakeWing(c: Canvas): void {
  // Wing behind the body.
  const wing: Pt[] = [
    [0.75, 1.0, 1],
    [1.02, 1.5],
    [1.38, 1.98, 1],
    [1.7, 1.84],
    [2.08, 1.5, 1],
    [1.88, 1.22],
    [2.08, 0.72, 1],
    [1.78, 0.62],
    [1.86, 0.06, 1],
    [1.5, 0.2],
    [1.2, 0.35, 1],
  ];
  c.part(wing, {
    tone: 0.8,
    bevel: 0.3,
    shine: 0.25,
    grain: (x, y) => 0.8 + 0.25 * smoothstep(0.9, 2.2, x + y * 0.3),
  });
  const bone = (pts: Pt[], w: number) =>
    c.ribbon(pts, (u) => mix(w, 0.012, u), { tone: 0.95, ink: 0.014 });
  bone(
    [
      [1.36, 1.92],
      [1.5, 1.45],
      [1.5, 0.9],
      [1.84, 0.1],
    ].map((p) => p as Pt),
    0.05,
  );
  bone(
    [
      [1.36, 1.92],
      [1.66, 1.5],
      [1.86, 1.12],
      [2.06, 0.74],
    ],
    0.05,
  );
  bone(
    [
      [1.36, 1.92],
      [1.66, 1.84],
      [1.9, 1.7],
      [2.06, 1.51],
    ],
    0.05,
  );
  c.ribbon(
    [
      [0.85, 0.95],
      [1.04, 1.44],
      [1.38, 1.95],
    ],
    (u) => mix(0.11, 0.055, u),
    { tone: 0.95 },
  );
  c.part(blade([1.35, 1.88], 20, 0.24, 0.05, 25), { tone: 1, form: "chisel", ink: 0.014 });
}

/** The drake's head, over the end of its body. */
function drakeHead(c: Canvas): void {
  // Horns and cheek spikes.
  c.part(blade([-0.16, 1.42], 62, 0.8, 0.1, -46, 0.25), { tone: 0.86, form: "chisel" });
  c.part(blade([-0.3, 1.46], 50, 0.8, 0.11, -44, 0.25), { tone: 1, form: "chisel" });
  c.part(blade([-0.1, 1.24], 84, 0.42, 0.09, -20, 0.25), { tone: 0.85, form: "chisel" });
  // Lower jaw, teeth, head.
  c.part(
    [
      [-0.4, 1.0],
      [-0.72, 0.99],
      [-0.98, 0.86],
      [-1.2, 0.76],
      [-1.36, 0.8, 1],
      [-1.3, 0.6],
      [-1.12, 0.52],
      [-0.85, 0.6],
      [-0.5, 0.86],
    ],
    { tone: 0.78, bevel: 0.1 },
  );
  for (const [x, y, l] of [
    [-1.31, 1.02, 0.24],
    [-1.13, 1.05, 0.16],
    [-0.98, 1.06, 0.15],
    [-0.84, 1.07, 0.12],
  ] as const)
    c.part(blade([x, y], 188, l, 0.05, 0, 0.1), { tone: 1.1, form: "chisel", ink: 0.012 });
  c.part(
    [
      [-1.44, 0.94, 1],
      [-1.52, 1.1],
      [-1.46, 1.28],
      [-1.3, 1.36],
      [-1.14, 1.31],
      [-0.94, 1.36],
      [-0.74, 1.5],
      [-0.5, 1.64],
      [-0.26, 1.64],
      [0.0, 1.52],
      [0.14, 1.3],
      [0.04, 1.08],
      [-0.2, 1.02],
      [-0.42, 0.98],
      [-0.62, 1.08],
      [-0.88, 1.09],
      [-1.12, 1.05],
      [-1.3, 1.04],
    ],
    { tone: 0.95, bevel: 0.24 },
  );
  // Cheek plate and the heavy brow over the eye.
  c.part(
    [
      [-0.2, 1.3, 1],
      [-0.42, 1.12],
      [-0.3, 1.04],
      [-0.06, 1.06],
      [0.3, 1.2, 1],
      [0.04, 1.36],
    ],
    { tone: 1, form: "chisel", bevel: 0.09 },
  );
  c.eye([EYE[0], EYE[1] - 0.005], 0.135, 0.34);
  c.part(
    [
      [-1.02, 1.3, 1],
      [-0.74, 1.3],
      [-0.5, 1.4],
      [-0.16, 1.44, 1],
      [-0.22, 1.62],
      [-0.5, 1.72],
      [-0.78, 1.52],
    ],
    { tone: 1.05, form: "chisel", bevel: 0.1 },
  );
  c.gem([-1.36, 1.2], 0.045, { tone: 0.1 });
}

const drake: Ornament = {
  id: "drake",
  draw(c) {
    drakeWing(c);
    // Tail spade, then the spine fins, then the body over both.
    c.part(
      [
        [-0.9, -1.28, 1],
        [-1.12, -1.2],
        [-1.3, -0.92, 1],
        [-1.36, -1.3],
        [-1.72, -1.4, 1],
        [-1.3, -1.56],
        [-1.06, -1.72, 1],
        [-1.04, -1.46],
      ],
      { tone: 0.95, form: "chisel", bevel: 0.2 },
    );
    for (let i = 0; i < 9; i++) {
      const t = i / 8;
      const a = mix(80, 178, t);
      c.part(
        blade(P(a, mix(1.32, 1.2, t)), a + 34, mix(0.44, 0.2, t), mix(0.13, 0.07, t), 26, 0.15),
        { tone: 0.9, form: "chisel", ink: 0.016 },
      );
    }
    const body = [
      ...arc(-6, 178, (t) => mix(1.24, 1.17, t), 16),
      [-0.42, -1.24] as Pt,
      [-0.78, -1.36] as Pt,
      [-1.06, -1.38] as Pt,
    ];
    c.ribbon(body, (u) => mix(0.25, 0.045, u ** 0.85), {
      tone: 0.92,
      grain: (u, v) => scales(30)(u, v) * (v < -0.42 ? 1.12 : 1),
    });
    drakeHead(c);
  },
};

/**
 * The same drake for the top right corner of a card (Lustre's tooltips): its body comes down the card's right edge and
 * its tail hangs outside, so nothing crosses the words and bars. The bend's middle is at 0.747 across and 0.25 down;
 * Tooltips/Portraits.lua (BEND_X, BEND_Y) puts that point on the card's corner.
 */
const drakeCorner: Ornament = {
  id: "drake",
  draw(c) {
    drakeWing(c);
    c.part(
      [
        [1.5, -1.5, 1],
        [1.42, -1.72],
        [1.5, -2.0, 1],
        [1.72, -1.86],
        [2.06, -1.84, 1],
        [1.86, -1.6],
        [1.86, -1.28, 1],
        [1.66, -1.4],
      ],
      { tone: 0.95, form: "chisel", bevel: 0.2 },
    );
    for (let i = 0; i < 7; i++) {
      const t = i / 6;
      c.part(
        blade(
          [1.22, mix(0.35, -0.85, t)],
          mix(112, 128, t),
          mix(0.42, 0.2, t),
          mix(0.13, 0.07, t),
          26,
          0.15,
        ),
        {
          tone: 0.9,
          form: "chisel",
          ink: 0.016,
        },
      );
    }
    const body = [
      ...arc(-6, 90, (t) => mix(1.24, 1.2, t), 10),
      [1.17, -0.35] as Pt,
      [1.13, -0.8] as Pt,
      [1.16, -1.16] as Pt,
      [1.32, -1.45] as Pt,
      [1.58, -1.6] as Pt,
    ];
    c.ribbon(body, (u) => mix(0.25, 0.045, u ** 1.1), {
      tone: 0.92,
      grain: (u, v) => scales(24)(u, v) * (v < -0.42 ? 1.12 : 1),
    });
    drakeHead(c);
  },
};

/** A broad feather with a round-pointed end and a shaft. */
function feather(
  c: Canvas,
  root: Pt,
  dir: number,
  len: number,
  w: number,
  bend: number,
  tone: number,
) {
  const at = (t: number, s: number): Pt => {
    const b = (dir + bend * t * 0.5) * deg;
    const a = (dir + bend * t) * deg;
    return [
      root[0] + Math.sin(b) * len * t + Math.cos(a) * s * w,
      root[1] + Math.cos(b) * len * t - Math.sin(a) * s * w,
    ];
  };
  const [tx, ty] = at(1, -0.1);
  // The vane: a narrow lit leading edge, a wide trailing one with fine barbs.
  c.part(
    [
      at(0, -0.7),
      at(0.35, -0.8),
      at(0.72, -0.72),
      [tx, ty, 1],
      at(0.8, 0.92),
      at(0.6, 1.1),
      at(0.3, 1.02),
      at(0, 0.7),
    ],
    {
      tone,
      bevel: w * 0.8,
      form: "chisel",
      ink: 0.018,
      shine: 0.9,
      grain: (x, y) => {
        const k = Math.hypot(x - root[0], y - root[1]) / len;
        return mix(0.72, 1.12, smoothstep(0.15, 0.95, k));
      },
    },
  );
  c.ribbon([at(0.1, 0), at(0.5, 0), at(0.88, 0.1)], (u) => mix(0.018, 0.006, u), {
    tone: 0.35,
    ink: 0,
    shine: 0,
  });
}

const phoenix: Ornament = {
  id: "phoenix",
  draw(c) {
    // Long tail plumes streaming away under the ring.
    (
      [
        [166, 226, 1.0, 0.13],
        [160, 238, 1.3, 0.14],
        [168, 250, 1.36, 0.14],
        [176, 262, 1.3, 0.13],
        [186, 274, 1.05, 0.12],
      ] as const
    ).forEach(([a, d, l, w], i) => {
      feather(c, P(a, 1.2), d, l, w, 22, 0.86 + i * 0.05);
    });
    // The wing: three rows of feathers, the longest behind.
    const row = (
      n: number,
      a0: number,
      a1: number,
      r: number,
      len: (t: number) => number,
      w: (t: number) => number,
      tone: number,
      lean: number,
    ) => {
      for (let i = n - 1; i >= 0; i--) {
        const t = i / (n - 1);
        const a = mix(a0, a1, t);
        feather(c, P(a, r), a + mix(lean, lean + 22, t), len(t), w(t), 20, tone);
      }
    };
    row(
      11,
      30,
      146,
      1.0,
      (t) => 0.62 + 0.62 * Math.sin(Math.PI * Math.min(1, 0.32 + t * 0.62)),
      (t) => mix(0.22, 0.17, t),
      0.92,
      4,
    );
    row(
      12,
      24,
      154,
      0.98,
      (t) => 0.4 + 0.36 * Math.sin(Math.PI * Math.min(1, 0.32 + t * 0.62)),
      (t) => mix(0.17, 0.14, t),
      1.05,
      10,
    );
    row(
      13,
      14,
      162,
      0.94,
      () => 0.36,
      () => 0.125,
      1.2,
      18,
    );
    // Crest plumes, a ruff of short feathers down the neck, then the beak and head.
    for (const [d, l, w] of [
      [74, 0.8, 0.075],
      [55, 0.92, 0.085],
      [36, 0.82, 0.08],
    ] as const)
      feather(c, [-0.34 + (74 - d) * -0.003, 1.42], d, l, w, 34, 1);
    for (let i = 7; i >= 0; i--) {
      const a = -8 + i * 7.5;
      for (const [r, l] of [
        [1.36, 0.44],
        [1.2, 0.42],
        [1.05, 0.4],
      ] as const)
        feather(
          c,
          P(a + (r === 1.2 ? 3 : 0), mix(r, r * 0.93, i / 7)),
          a + 84 - (r - 1.05) * 60,
          l,
          0.11,
          8,
          mix(1.05, 0.95, i / 7),
        );
    }
    c.part(
      [
        [-0.68, 1.46],
        [-0.96, 1.42],
        [-1.2, 1.27],
        [-1.34, 1.06],
        [-1.32, 0.78, 1],
        [-1.18, 0.99],
        [-0.98, 1.08],
        [-0.7, 1.12],
      ],
      { tone: 1.05, bevel: 0.15 },
    );
    c.part(
      [
        [-0.68, 1.1],
        [-0.92, 1.05],
        [-1.12, 0.93, 1],
        [-0.92, 0.86],
        [-0.62, 0.95],
      ],
      { tone: 0.75, bevel: 0.06 },
    );
    c.part(
      [
        [-0.88, 1.24],
        [-0.8, 1.45],
        [-0.56, 1.58],
        [-0.26, 1.54],
        [0.12, 1.36, 1],
        [-0.06, 1.24],
        [0.1, 1.08, 1],
        [-0.14, 1.06],
        [-0.2, 0.92, 1],
        [-0.42, 0.98],
        [-0.76, 1.04],
      ],
      { tone: 1, bevel: 0.26 },
    );
    c.gem(EYE, 0.11);
    c.part(
      [
        [-0.96, 1.22, 1],
        [-0.7, 1.31],
        [-0.44, 1.36],
        [0.0, 1.52, 1],
        [-0.32, 1.58],
        [-0.66, 1.5],
      ],
      { tone: 1.12, form: "chisel", bevel: 0.09 },
    );
    c.ribbon(
      [
        [-1.12, 1.24],
        [-1.04, 1.2],
      ],
      () => 0.022,
      { tone: 0.12, ink: 0, shine: 0 },
    );
  },
};

const serpent: Ornament = {
  id: "serpent",
  draw(c) {
    // One long body, almost all the way round, looping once at the outer side.
    const skin = (n: number) => (u: number, v: number) => {
      const f = u * n - Math.floor(u * n);
      const diamond = smoothstep(0.1, -0.06, Math.abs(f - 0.5) * 1.7 + Math.abs(v) * 0.75 - 0.62);
      return (1.08 - 0.5 * diamond) * (v < -0.6 ? 1.15 : 1);
    };
    c.ribbon(
      [
        ...arc(128, 252, (t) => mix(1.2, 1.12, t), 10),
        [-1.38, -0.16] as Pt,
        [-1.62, 0.02] as Pt,
        [-1.86, -0.1] as Pt,
      ],
      (u) => mix(0.2, 0.012, u ** 1.3),
      { tone: 0.9, grain: skin(11) },
    );
    c.ribbon(
      [
        P(100, 1.16),
        P(120, 1.3),
        P(126, 1.62),
        P(112, 1.86),
        P(96, 1.78),
        P(88, 1.5),
        P(100, 1.24),
        P(124, 1.16),
        P(142, 1.18),
      ],
      () => 0.2,
      { tone: 0.92, grain: skin(9) },
    );
    // Neck and hood are one body: a flat flare that swells behind the head and runs into the neck.
    const flare = (u: number) => smoothstep(0, 0.2, u) * (1 - smoothstep(0.24, 0.62, u));
    c.ribbon(
      arc(-20, 104, (t) => 1.24 + 0.1 * flare(t), 16),
      (u) => mix(0.19, 0.21, u) + 0.17 * flare(u),
      {
        tone: 0.94,
        grain: (u, v) => {
          // Belly plates fan across the flare; the body's diamonds take over where it narrows.
          const f = flare(u);
          const row = u * 26 - Math.abs(v) * 0.5;
          const plate = 0.86 + 0.24 * smoothstep(0, 0.6, row - Math.floor(row));
          return mix(skin(9)(u, v), plate, smoothstep(0.05, 0.5, f));
        },
      },
    );
    // Tongue, head.
    c.ribbon(
      [
        [-1.16, 1.04],
        [-1.4, 0.98],
        [-1.58, 0.84],
      ],
      () => 0.026,
      { tone: 1, ink: 0.008 },
    );
    c.ribbon(
      [
        [-1.5, 0.9],
        [-1.64, 0.9],
        [-1.76, 0.94],
      ],
      (u) => mix(0.024, 0.006, u),
      { tone: 1, ink: 0.006 },
    );
    c.ribbon(
      [
        [-1.5, 0.9],
        [-1.58, 0.8],
        [-1.62, 0.68],
      ],
      (u) => mix(0.024, 0.006, u),
      { tone: 1, ink: 0.006 },
    );
    c.part(
      [
        [-0.4, 1.0],
        [-0.75, 1.0],
        [-1.1, 0.92],
        [-1.2, 0.98],
        [-1.0, 1.08],
        [-0.6, 1.12],
      ],
      { tone: 0.62, bevel: 0.06 },
    );
    c.part(
      [
        [-1.27, 1.08],
        [-1.2, 1.24],
        [-0.9, 1.36],
        [-0.6, 1.55],
        [-0.26, 1.58],
        [-0.02, 1.4],
        [-0.06, 1.14],
        [-0.3, 1.0],
        [-0.62, 1.06],
        [-0.95, 1.04],
        [-1.18, 1.0],
      ],
      { tone: 0.97, bevel: 0.24 },
    );
    c.gem([-1.13, 1.16], 0.03, { tone: 0.1 });
    c.eye(EYE, 0.13, 0.34);
    c.part(
      [
        [-0.82, 1.38, 1],
        [-0.58, 1.36],
        [-0.28, 1.42, 1],
        [-0.42, 1.54],
        [-0.62, 1.52],
      ],
      { tone: 1.1, form: "chisel", bevel: 0.07 },
    );
  },
};

const briar: Ornament = {
  id: "briar",
  draw(c) {
    const FROM = -58,
      TO = 250,
      WAVES = 5,
      AMP = 0.13;
    const rad = (a: number, side: number) =>
      1.24 +
      side *
        AMP *
        Math.sin(((a - FROM) / (TO - FROM)) * WAVES * 2 * Math.PI) *
        (1 - 0.35 * ((a - FROM) / (TO - FROM)));
    const vine = (side: number, a0: number, a1: number): Pt[] =>
      Array.from({ length: 13 }, (_, i) => {
        const a = mix(a0, a1, i / 12);
        return P(a, rad(a, side));
      });
    const thick = (a: number) => mix(0.1, 0.045, (a - FROM) / (TO - FROM));
    const strand = (side: number, a0: number, a1: number, tone: number) =>
      c.ribbon(vine(side, a0, a1), (u) => thick(mix(a0, a1, u)), {
        tone,
        grain: (u, v) => 0.92 + 0.14 * Math.sin(u * 14 + v * 2.4),
      });
    const leaf = (a: number, side: number, d: number, l: number) => {
      const root = P(a, rad(a, side));
      const pts = blade(root, a + d, l, l * 0.3, 24, 0.42);
      c.part(pts, { tone: 0.85, form: "chisel", bevel: l * 0.3 });
      const tip = pts[3]!;
      const mid = (k: number): Pt => [mix(root[0], tip[0], k), mix(root[1], tip[1], k)];
      c.ribbon([mid(0.15), mid(0.5), mid(0.88)], (u) => mix(0.016, 0.005, u), {
        tone: 0.3,
        ink: 0,
        shine: 0,
      });
    };
    const thorn = (a: number, side: number, d: number, l: number) =>
      c.part(blade(P(a, rad(a, side)), a + d, l, 0.085, 30, 0.1), {
        tone: 1.1,
        form: "chisel",
        ink: 0.016,
      });
    const step = (TO - FROM) / (WAVES * 2);
    // Leaves and thorns root on whichever vine is outermost there.
    for (let i = 1; i < WAVES * 2; i++) {
      const a = FROM + step * (i + 0.5);
      const side = i % 2 ? -1 : 1;
      const small = mix(1, 0.66, i / 10);
      if (i > 1) leaf(a + 6, side, i % 2 ? 48 : 14, 0.66 * small);
      thorn(a - 7, side, 18, 0.42 * small);
      if (i > 2) thorn(a + 13, side, 40, 0.34 * small);
    }
    leaf(-50, 1, -44, 0.6);
    leaf(-30, 1, -64, 0.62);
    // The two vines cross over and under each other.
    strand(-1, FROM, TO, 0.76);
    strand(1, FROM, TO, 0.98);
    for (let i = 1; i < WAVES * 2; i += 2) {
      const a = FROM + step * i;
      strand(-1, a - 11, a + 11, 0.76);
    }
    // The rose: rings of cupped petals closing on the heart.
    const [ex, ey] = [EYE[0], EYE[1]];
    const ring = (n: number, r: number, size: number, turn: number, tone: number) => {
      for (let i = 0; i < n; i++) {
        const a = turn + (i * 360) / n;
        const [dx, dy] = P(a, r);
        const cx = ex + dx,
          cy = ey + dy;
        const at = (da: number, k: number): Pt => {
          const [x, y] = P(a + da, k * size);
          return [cx + x, cy + y];
        };
        c.part(
          [
            at(-100, 1),
            at(-60, 1.06),
            at(-25, 1.05),
            at(3, 0.97),
            at(32, 1.08),
            at(66, 1.04),
            at(104, 0.95),
            at(180, 0.7),
          ],
          {
            tone,
            ink: 0.022,
            shine: 0.5,
            dome: [ex + dx * 0.55, ey + dy * 0.55, size * 1.9],
            grain: (x, y) =>
              mix(0.5, 1.22, smoothstep(r * 0.55, r + size, Math.hypot(x - ex, y - ey))),
          },
        );
      }
    };
    ring(5, 0.27, 0.3, 14, 0.9);
    ring(5, 0.17, 0.235, 50, 1);
    ring(3, 0.1, 0.175, 10, 1.1);
    c.gem(EYE, 0.1);
  },
};

const crystal: Ornament = {
  id: "crystal",
  draw(c) {
    const shard = (a: number, len: number, w: number, lean = 0, tone = 1, r = 0.96) => {
      const [x, y] = P(a, r);
      const d = (a + lean) * deg;
      const at = (t: number, s: number): Pt => [
        x + Math.sin(d) * len * t + Math.cos(d) * s * w,
        y + Math.cos(d) * len * t - Math.sin(d) * s * w,
        1,
      ];
      // A dark setting first, then the four faces, each flat.
      const o = 0.025 / w;
      c.part(
        [
          at(0, -0.8 - o),
          at(0.74, -1 - o),
          at(1 + 0.045 / len, 0.1),
          at(0.66, 1 + o),
          at(0, 0.8 + o),
        ],
        { tone: 0.02, ink: 0, shine: 0 },
        false,
      );
      const face = (pts: Pt[], k: number, s: number) =>
        c.part(
          pts,
          { tone: tone * k * 1.28, ink: 0, bevel: 0.02, shine: s, form: "chisel" },
          false,
        );
      const ridge = 0.22;
      face([at(0, -0.8), at(0.74, -1), at(0.6, -ridge), at(0, -ridge)], 0.98, 0.7);
      face([at(0.74, -1), at(1, 0.1), at(0.6, -ridge)], 1.15, 1.3);
      face([at(0, -ridge), at(0.6, -ridge), at(0.66, 1), at(0, 0.8)], 0.5, 0.15);
      face([at(0.6, -ridge), at(1, 0.1), at(0.66, 1)], 0.74, 0.35);
    };
    // The spot that lights up is at -19 degrees: the tallest shard rises from behind it.
    const AT = (Math.atan2(EYE[0], EYE[1]) * 180) / Math.PI;
    const back: number[][] = [
      [-52, 0.55, 0.13, -6],
      [-2, 1.02, 0.15, 6],
      [32, 0.95, 0.14, 4],
      [64, 0.78, 0.14, 4],
      [96, 0.72, 0.13, 6],
      [128, 0.62, 0.12, 6],
      [156, 0.55, 0.11, 6],
      [184, 0.42, 0.1, 6],
    ];
    for (const [a, l, w, k] of back) shard(a!, l!, w!, k!, 0.72);
    const front: number[][] = [
      [200, 0.28, 0.09, 4],
      [170, 0.38, 0.11, 0],
      [142, 0.44, 0.12, 0],
      [113, 0.52, 0.13, 0],
      [83, 0.6, 0.14, 0],
      [50, 0.7, 0.15, 0],
      [16, 0.84, 0.17, 0],
      [-66, 0.34, 0.1, -4],
      [-43, 0.62, 0.14, -4],
    ];
    for (const [a, l, w, k] of front) shard(a!, l!, w!, k!, 1);
    shard(AT, 1.21, 0.29, 4, 0.9);
    // A cut stone set at its foot, pointed the same way.
    const d = (AT + 4) * deg;
    const at = (along: number, across: number): Pt => [
      EYE[0] + Math.sin(d) * along + Math.cos(d) * across,
      EYE[1] + Math.cos(d) * along - Math.sin(d) * across,
      1,
    ];
    const cut = (k: number): Pt[] => [
      at(0.36 * k, 0),
      at(0.1 * k, 0.17 * k),
      at(-0.1 * k, 0.17 * k),
      at(-0.34 * k, 0),
      at(-0.1 * k, -0.17 * k),
      at(0.1 * k, -0.17 * k),
    ];
    c.part(cut(1.22), { tone: 0.012, ink: 0, shine: 0 }, false);
    const rim = cut(1),
      table = cut(0.5);
    const lit = [0.75, 0.4, 0.5, 0.85, 1.3, 1.7];
    rim.forEach((p, i) => {
      const j = (i + 1) % 6;
      c.part(
        [p, rim[j]!, table[j]!, table[i]!],
        { tone: lit[i]!, ink: 0, bevel: 0.02, form: "chisel", shine: i > 3 ? 1.2 : 0.2 },
        false,
      );
    });
    // The table glows from below, with one hard glint: it reads as a stone, not as one more shard.
    c.part(
      table,
      {
        tone: 1,
        ink: 0,
        bevel: 0.02,
        form: "chisel",
        shine: 0.6,
        grain: (x, y) =>
          mix(
            1.8,
            0.9,
            smoothstep(-0.13, 0.13, (x - EYE[0]) * Math.sin(d) + (y - EYE[1]) * Math.cos(d)),
          ),
      },
      false,
    );
    c.glint([EYE[0] - 0.05, EYE[1] + 0.09], 0.05);
  },
};

export const ORNAMENTS: readonly Ornament[] = [drake, phoenix, serpent, briar, crystal];

const SHAPES: readonly ShapeName[] = ["round", "square", "angled"];
const SIZE = 256;

/** Both layers of one drawing. */
function pictures(ornament: Ornament, shape: ShapeName, name: string): Picture[] {
  const layers = once(() => {
    const canvas = new Canvas(shape, SIZE);
    ornament.draw(canvas);
    return canvas.finish();
  });
  const size = { width: SIZE, height: SIZE };
  return [
    { name, ...size, kind: "tinted", pixels: () => layers().base },
    { name: `${name}-shine`, ...size, kind: "highlight", pixels: () => layers().shine },
  ];
}

export const ORNAMENT_PICTURES: readonly Picture[] = [
  ...ORNAMENTS.flatMap((ornament) =>
    SHAPES.flatMap((shape) => pictures(ornament, shape, `ornament-${ornament.id}-${shape}`)),
  ),
  ...pictures(drakeCorner, "square", "ornament-drake-corner"),
];
