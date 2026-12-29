// Wild Hunt: three drawn bows make the circle; a wolf of light runs round it, a falcon stoops before it, claws rake past.
import { curve, D, type Drawn, type P, type Plane, pol, rnd, ss } from "./light.ts";
import {
  bloom,
  type Cut,
  draw,
  fbm,
  flat,
  mix,
  Pen,
  shipped,
  side,
  swell,
  TAU,
  taper,
  veil,
} from "./wild-kit.ts";

const SIZE: [number, number, number][] = [
  [512, 4, 1],
  [256, 6, 1.12],
  [256, 6, 1.8],
];
const pen = (c: Cut) => new Pen(...SIZE[c]);
/** A stroke like a brush leaves: full near its root, running out to a hair. */
const blade = (p: Pen, q: P[], w: number, a = 1, at = 0.3) => p.path(q, swell(w, 0.06, at), a);

// ---- the wolf: its head is drawn flat on a grid of 100, nose to the right, and set on the ring
const WA = 20,
  K = 0.0119,
  HEAD = flat(pol(1.55, WA), WA, K),
  H = (x: number, y: number): P => HEAD(x - 56, y - 50);
const NAPE = 12,
  END = 176; // degrees behind the head where the light runs out
function wolf(p: Pen, c: Cut) {
  const C = (q: [number, number][], n = 10) =>
    curve(
      q.map((z) => H(...z)),
      n,
    );
  // nine strands of very different strength stream from the mane; they cross over, part and run together again
  const S: [w: number, r0: number, r1: number, amp: number, ph: number, end: number][] = [
    [4.6, 2.02, 1.74, 0.07, 0.2, 0.92],
    [1.2, 1.94, 1.86, 0.1, 1.9, 0.7],
    [3.0, 1.83, 1.6, 0.1, 3.4, 1],
    [0.9, 1.75, 1.72, 0.12, 5.0, 0.8],
    [5.4, 1.62, 1.52, 0.09, 0.9, 0.84],
    [1.5, 1.5, 1.62, 0.11, 2.6, 0.95],
    [2.4, 1.38, 1.36, 0.08, 4.1, 0.66],
    [0.9, 1.28, 1.44, 0.09, 5.6, 0.88],
    [3.4, 1.2, 1.28, 0.05, 1.4, 0.55],
  ];
  for (const [w, r0, r1, amp, ph, end] of S) {
    if (c === 2 && w < 3) continue;
    const q: P[] = [];
    for (let k = 0; k <= 110; k++) {
      const u = k / 110,
        a = WA - NAPE - u * end * END;
      q.push(pol(mix(r0, r1, ss(0, 1, u)) + amp * Math.sin(u * 7.5 + ph) * ss(0, 0.25, u), a));
    }
    p.path(
      q,
      (u) =>
        (c === 2 ? 0.62 : 1) *
        w *
        (0.12 +
          0.88 *
            Math.sin(Math.PI * Math.min(1, u ** 0.55 * 0.96 + 0.04)) *
            (0.72 + 0.28 * Math.sin(u * 11 + ph * 2))),
      (u) => (w > 2 ? 1 : 0.8) * ss(0, 0.06, u) * (1 - 0.45 * u),
    );
  }
  // everything behind the head is cleared, softly toward the nape
  const crown: [number, number][] = [
      [100, 45],
      [99, 49],
      [94, 51],
      [85, 51.5],
      [76, 53.5],
      [69, 57.5],
      [63, 62.5],
      [56, 67],
      [51, 70],
    ],
    ear: [number, number][] = [
      [51, 70],
      [50.5, 80],
      [46, 91],
      [38, 100],
    ],
    earB: [number, number][] = [
      [38, 100],
      [30, 91],
      [25, 81],
      [21, 71],
    ];
  const lip: [number, number][] = [
      [100, 45],
      [98.5, 41.5],
      [95, 40.5],
      [87, 39.5],
      [79, 37.5],
      [70, 36.5],
      [62, 34],
      [57, 31],
    ],
    low: [number, number][] = [
      [57, 31],
      [66, 29.5],
      [76, 26.5],
      [85, 24.5],
      [89, 25.5],
    ],
    chin: [number, number][] = [
      [89, 25.5],
      [90, 22],
      [86, 19],
      [77, 18.5],
      [67, 19.5],
      [57, 20],
      [49, 17],
    ];
  const face = [
    ...C(crown),
    ...C(ear),
    ...C(earB),
    ...C([
      [23, 73],
      [8, 68],
      [4, 50],
      [10, 28],
      [24, 12],
      [49, 17],
    ]),
    ...C(chin).reverse(),
    ...C(low).reverse(),
    ...C(lip).reverse(),
  ];
  const back = (q: P) => {
    const d = WA * D,
      o = pol(1.55, WA);
    return ((q[0] - o[0]) * Math.cos(d) - (q[1] - o[1]) * Math.sin(d)) / K + 56;
  };
  p.fill(face, (q) => ss(2, 34, back(q)), true);
  if (c < 2)
    p.fill(face, (q) => (0.05 + 0.1 * fbm(q[0] * 4, q[1] * 4, 3, 2)) * ss(20, 50, back(q)));
  // far ear, then the near one with its dark hollow
  const far: P[] = C([
    [60, 65],
    [62, 76],
    [59.5, 90],
    [51, 80],
  ]);
  if (c < 2) p.path(far, swell(2, 0.4), 0.9);
  const L = (q: [number, number][], w: number, a = 1, lo = 0.3, at = 0.5) =>
      p.path(C(q), swell(w, lo, at), a),
    k = c === 2 ? 1.15 : 1;
  L(crown, 3.2 * k, 1, 0.55);
  L(ear, 3.4 * k, 1, 0.3, 0.35);
  L(earB, 2.6 * k, 1, 0.3);
  L(lip, 2.5 * k, 1, 0.5);
  L(low, 1.8 * k, 1, 0.45);
  L(chin, 2.9 * k, 1, 0.4, 0.4);
  // the fur is laid on in locks, each a stroke that starts full and runs to nothing
  const LOCKS: [[number, number], number, number, number][] =
    c === 2
      ? [
          [[50, 48], 150, 34, 3],
          [[46, 30], 172, 34, 3],
          [[48, 18], 206, 32, 3],
          [[28, 74], 160, 30, 3],
        ]
      : [
          [[27, 76], 158, 30, 3.4],
          [[33, 70], 163, 38, 1.4],
          [[44, 64], 160, 40, 2.8],
          [[38, 58], 168, 42, 1.3],
          [[51, 55], 163, 44, 3.6],
          [[42, 49], 172, 40, 1.5],
          [[53, 46], 170, 42, 2.4],
          [[44, 40], 178, 42, 3.8],
          [[52, 36], 178, 36, 1.3],
          [[48, 30], 184, 40, 2.6],
          [[52, 25], 188, 34, 1.4],
          [[51, 19], 206, 36, 3.8],
          [[45, 16], 212, 28, 1.6],
          [[41, 10], 200, 30, 3],
          [[36, 22], 192, 34, 1.5],
          [[30, 30], 184, 30, 2.6],
          [[24, 44], 176, 26, 1.4],
        ];
  for (const [[x, y], g, l, w] of LOCKS) {
    const d = g * D,
      n = [Math.cos(d), Math.sin(d)],
      b = 4.5;
    blade(
      p,
      C([
        [x, y],
        [x + n[0] * l * 0.35 - n[1] * b, y + n[1] * l * 0.35 + n[0] * b],
        [x + n[0] * l * 0.7 - n[1] * 1, y + n[1] * l * 0.7 + n[0] * 1],
        [x + n[0] * l, y + n[1] * l - 3],
      ]),
      w,
      1,
      0.28,
    );
  }
  // the eye: a hard slanted almond of light in a dark socket, under a heavy brow
  const eye = C(
    [
      [74, 49.8],
      [70, 53],
      [65, 55.6],
      [60.5, 56.8],
      [63.5, 52.2],
      [68.5, 49.6],
      [74, 49.8],
    ],
    6,
  );
  p.fill(
    C(
      [
        [78, 48],
        [70, 56],
        [58, 60],
        [58, 50],
        [68, 46.5],
        [78, 48],
      ],
      6,
    ),
    0.9,
    true,
  );
  p.fill(eye, 1);
  if (c === 2) p.dot(H(67, 53), 0.045);
  L(
    [
      [77.5, 51],
      [70, 56.6],
      [62, 60.2],
      [56, 60.4],
    ],
    2.2 * k,
    1,
    0.2,
    0.4,
  );
  if (c < 2) p.hole(H(68, 52.6), 0.009, 0.8);
  // nose and teeth
  p.fill(
    C(
      [
        [100, 45],
        [99, 49],
        [94.5, 50.4],
        [94, 47],
        [97, 44],
        [100, 45],
      ],
      6,
    ),
    1,
  );
  const tooth = (x: number, y: number, h: number, w: number) =>
    p.fill(
      [
        [x - w, y],
        [x + w * 0.2, y + h],
        [x + w, y],
      ].map((z) => H(z[0], z[1])),
    );
  tooth(92, 40, -10, 1.9);
  tooth(85.5, 24.5, 9, 1.8);
  if (c < 2) {
    for (const [x, y, h] of [
      [86, 39.2, -3.6],
      [82, 38.4, -3.8],
      [78, 37.4, -4.2],
      [73.5, 36.8, -4.6],
    ])
      tooth(x, y, h, 1.5);
    for (const [x, y, h] of [
      [80, 25.8, 3.2],
      [76, 26.8, 3.4],
      [71.5, 28, 3.8],
    ])
      tooth(x, y, h, 1.4);
    L(
      [
        [93, 45.5],
        [86, 44.6],
        [79, 45.6],
      ],
      1.1,
      0.8,
    );
    L(
      [
        [89, 42.4],
        [82, 41.2],
        [74, 41.6],
      ],
      1,
      0.7,
    );
    L(
      [
        [82, 22],
        [73, 23],
        [63, 25.5],
      ],
      1.1,
      0.7,
    );
    L(
      [
        [72, 47],
        [66, 46],
        [60, 42],
        [57, 36],
      ],
      1.5,
      0.9,
    ); // cheekbone, muzzle folds
    L(
      [
        [46, 75],
        [44, 84],
        [38, 96],
      ],
      1.4,
      0.8,
    );
    L(
      [
        [40, 75],
        [38, 84],
        [35, 93],
      ],
      1.2,
      0.7,
    );
    L(
      [
        [34, 74],
        [32.5, 82],
        [31.5, 88],
      ],
      1,
      0.6,
    );
  }
}
// ---- the falcon, seen from above as it stoops: x to its side, y forward, one unit half its span
const FA = 141,
  FK = 0.54,
  FB = (x: number, y: number): P => pol(1.58 + x * FK, FA + ((y + 0.25) * FK) / 1.6 / D);
function falcon(p: Pen, c: Cut) {
  if (c === 2) return;
  const C = (q: [number, number][], n = 10) =>
    curve(
      q.map((z) => FB(...z)),
      n,
    );
  for (const s of [1, -1]) {
    // primaries fan from the wrist and sweep back, the longest outermost; secondaries close the wing to the body
    const F: [[number, number], [number, number], number][] = [
      [[0.24, 0.3], [0.2, -0.4], 2.6],
      [[0.31, 0.36], [0.3, -0.46], 2.8],
      [[0.38, 0.42], [0.4, -0.56], 3],
      [[0.45, 0.47], [0.51, -0.7], 3.2],
      [[0.51, 0.5], [0.62, -0.86], 3.4],
      [[0.56, 0.51], [0.73, -1.04], 3.4],
      [[0.61, 0.5], [0.84, -1.2], 3.4],
      [[0.65, 0.46], [0.95, -1.32], 3.2],
    ];
    for (const [a, b, w] of F) {
      const m: [number, number] = [mix(a[0], b[0], 0.45) + 0.045, mix(a[1], b[1], 0.45)];
      const q = C(
        [
          [s * a[0], a[1]],
          [s * m[0], m[1]],
          [s * b[0], b[1]],
        ],
        14,
      );
      p.path(
        q,
        (u) => w * 1.25 * (0.25 + 0.75 * ss(0, 0.5, u)) * (1 - u ** 3) ** 0.7 + 0.3,
        (u) => 0.42 + 0.58 * u,
      );
      if (!c) p.path(q.slice(6, 24), 1, 1, true);
    }
    // coverts: two rows of short strokes, shorter toward the wrist
    for (let i = 0; i < 7; i++) {
      const x = 0.2 + i * 0.066,
        y = 0.37 + 0.13 * Math.sin((i / 6) * 1.7);
      blade(
        p,
        C(
          [
            [s * x, y],
            [s * (x + 0.02), y - 0.13],
            [s * (x + 0.012), y - 0.27 + 0.012 * i],
          ],
          6,
        ),
        2.2,
        1,
        0.4,
      );
    }
    // the wing's leading edge
    p.path(
      C(
        [
          [s * 0.12, 0.44],
          [s * 0.3, 0.52],
          [s * 0.48, 0.62],
          [s * 0.63, 0.6],
          [s * 0.72, 0.42],
          [s * 0.81, 0.02],
          [s * 0.9, -0.55],
          [s * 0.97, -1.34],
        ],
        12,
      ),
      (u) => 3.6 * (1 - 0.82 * u ** 0.8) + 0.3,
      1,
    );
  }
  for (const [x, l, w] of [
    [-0.16, -1.1, 2.2],
    [0.16, -1.1, 2.2],
    [-0.085, -1.2, 2.6],
    [0.085, -1.2, 2.6],
    [0, -1.24, 2.8],
  ])
    blade(
      p,
      C([
        [x * 0.3, -0.42],
        [x * 0.7, -0.8],
        [x, l],
      ]),
      w * 1.2,
      1,
      0.7,
    ); // tail
  const half: [number, number][] = [
      [0, 0.99],
      [0.03, 0.93],
      [0.075, 0.86],
      [0.085, 0.76],
      [0.07, 0.69],
      [0.13, 0.56],
      [0.155, 0.38],
      [0.13, 0.1],
      [0.07, -0.22],
      [0.0, -0.52],
    ],
    body = [...C(half), ...C(half.map(([x, y]) => [-x, y] as [number, number])).reverse()];
  p.fill(body, 1, true);
  p.fill(body, 0.2);
  p.path(C(half), swell(2.2, 0.5));
  p.path(C(half.map(([x, y]) => [-x, y] as [number, number])), swell(2.2, 0.5));
  p.fill(
    C(
      [
        [-0.028, 0.92],
        [0, 1.02],
        [0.012, 1.06],
        [0.028, 0.92],
      ],
      5,
    ),
    1,
  ); // beak, in line with the body
  p.path(
    C(
      [
        [-0.078, 0.8],
        [0, 0.84],
        [0.078, 0.8],
      ],
      6,
    ),
    1.3,
    0.9,
  );
  for (const s of [1, -1]) p.dot(FB(s * 0.045, 0.87), 0.011);
  if (!c)
    for (const [y, w] of [
      [0.6, 0.09],
      [0.48, 0.11],
      [0.36, 0.11],
      [0.24, 0.1],
      [0.12, 0.08],
      [0, 0.06],
    ])
      for (const s of [-1, 1])
        p.path(
          C(
            [
              [0, y - 0.06],
              [s * w * 0.5, y - 0.02],
              [s * w, y + 0.05],
            ],
            5,
          ),
          taper(1.3, 0.5),
          0.8,
        ); // mantle
}
type Star = [P, number];
const at = (r: number, a: number): P => pol(r, a);
// the constellation both beasts belong to: it runs on through the empty sky between them
const SKY: Star[] = [
  [H(38, 100), 1],
  [H(56, 67), 0.4],
  [H(100, 47), 0.5],
  [at(1.8, 62), 0.55],
  [at(1.42, 76), 0.5],
  [at(1.98, 88), 0.9],
  [at(1.62, 101), 0.45],
  [FB(0, 1.06), 0.7],
  [FB(0.98, -1.36), 0.8],
  [FB(-0.98, -1.36), 0.55],
  [at(1.78, 196), 0.5],
  [at(1.36, 212), 0.4],
  [at(1.6, 221), 0.85],
  [at(1.9, 236), 0.45],
  [at(1.52, 250), 0.5],
];
const LINES = [
  [1, 0],
  [1, 2],
  [2, 3],
  [3, 4],
  [3, 5],
  [5, 6],
  [6, 7],
  [8, 10],
  [9, 11],
  [10, 12],
  [11, 12],
  [12, 13],
  [13, 14],
];
function sky(p: Pen, c: Cut) {
  const R = rnd(8);
  if (c < 2)
    for (const [i, j] of LINES) {
      const A = SKY[i][0],
        B = SKY[j][0],
        g = Math.min(0.3, 0.05 / Math.hypot(A[0] - B[0], A[1] - B[1])),
        q: P[] = [];
      for (let s = 0; s <= 12; s++) {
        const u = mix(g, 1 - g, s / 12);
        q.push([mix(A[0], B[0], u), mix(A[1], B[1], u)]);
      }
      p.path(q, (u) => 0.9 + 0.9 * Math.abs(2 * u - 1), 0.8);
    }
  for (const [q, z] of SKY) {
    if (c === 2) {
      if (z >= 0.8) p.star(q, Math.min(0.13, 2.2 - Math.hypot(...q)), 0.08);
      continue;
    }
    p.dot(q, 0.012 + 0.014 * z);
    p.star(
      q,
      Math.min(0.05 + 0.11 * z ** 1.4, 2.2 - Math.hypot(...q)),
      0.035 + 0.055 * z ** 1.4,
      (R() - 0.5) * 24,
    );
  }
}
const beasts = (c: Cut) => {
  const p = pen(c);
  wolf(p, c);
  falcon(p, c);
  sky(p, c);
  return p.done();
};

// ---- three recurve bows at full draw, an arrow on each string
const LIMB: P[] = [
    [0, 1.79],
    [0.13, 1.79],
    [0.27, 1.86],
    [0.5, 1.885],
    [0.78, 1.77],
    [1.03, 1.55],
    [1.21, 1.35],
    [1.33, 1.275],
    [1.44, 1.3],
    [1.48, 1.385],
  ],
  NOCK: P = [0, 1.115],
  TIP: P = [1.335, 1.278];
function bows(c: Cut) {
  const p = pen(c);
  for (let k = 0; k < 3; k++) {
    const F = flat([0, 0], k * 120);
    for (const h of [1, -1]) {
      const T = F(h * TIP[0], TIP[1]),
        N = F(...NOCK);
      p.path([T, N], (u) => (c === 2 ? 1.7 : 1.5) + 0.6 * u, 0.95); // the string
      const limb = curve(
          LIMB.map(([x, y]) => F(h * x, y)),
          14,
        ),
        n = limb.length - 1;
      const w = (u: number) =>
          0.022 + 0.082 * ss(0.03, 0.2, u) * (1 - ss(0.24, 0.86, u)) + 0.012 * ss(0.9, 1, u),
        l = side(limb, (u) => (h * w(u)) / 2),
        r = side(limb, (u) => (-h * w(u)) / 2);
      if (c === 2) {
        p.path(limb, (u) => 2.0 + w(u) * 42, 1);
        continue;
      }
      for (let i = 0; i < n; i++) {
        const m: P[] = [0, 1].map(
          (z) => [mix(l[i + z][0], r[i + z][0], 0.5), mix(l[i + z][1], r[i + z][1], 0.5)] as P,
        );
        p.fill([l[i], l[i + 1], m[1], m[0]], 0.42);
        p.fill([m[0], m[1], r[i + 1], r[i]], 0.14);
      }
      p.path(l, (u) => 3 - 1.1 * u, 1);
      p.path(r, (u) => 1.8 - 0.5 * u, 0.95);
      if (!c)
        for (const z of [1, -1])
          p.path(
            side(limb.slice(22, 80), (u) => z * 0.022 * Math.sin(u * TAU * 3) * (1 - u)),
            1,
            0.95,
          ); // carved twist
      for (let i = 0; i < 3; i++) {
        const j = 80 + i * 5;
        p.path([l[j], r[j]], 1.4, 0.95);
      } // sinew that binds the tip
      p.dot(T, 0.026);
    }
    // the grip: wrapped, a little deeper than the limbs, with a shelf the arrow lies on
    const g = curve(
      [
        [-0.17, 1.8],
        [-0.09, 1.835],
        [0.09, 1.835],
        [0.17, 1.8],
        [0.1, 1.735],
        [-0.1, 1.735],
        [-0.17, 1.8],
      ].map(([x, y]) => F(x, y)),
      8,
    );
    p.fill(g, 1, true);
    p.fill(g, c === 2 ? 1 : 0.5);
    if (c < 2) {
      p.path(g, 2, 1);
      for (let i = -3; i <= 3; i++)
        p.path([F(i * 0.036 - 0.012, 1.742), F(i * 0.036 + 0.012, 1.83)], 1.3, 1);
    }
    // the arrow, clear of everything under it
    p.path([F(0, 1.1), F(0, 1.98)], c === 2 ? 7 : 6.5, 1, true);
    p.path([F(...NOCK), F(0, 1.99)], c === 2 ? 2.4 : 2.5, 1);
    const hw = c === 2 ? 0.105 : 0.082,
      L = [
        [0, 2.19],
        [hw * 0.55, 2.08],
        [hw, 1.955],
        [hw * 0.35, 1.985],
        [0, 1.975],
      ] as P[],
      hd = [
        ...L,
        ...L.slice(1, 4)
          .reverse()
          .map(([x, y]) => [-x, y] as P),
      ].map(([x, y]) => F(x, y));
    p.fill(hd, 1, true);
    if (c === 2) p.fill(hd, 1);
    else {
      p.fill(
        L.map(([x, y]) => F(x, y)),
        0.95,
      );
      p.fill(
        L.map(([x, y]) => F(-x, y)),
        0.4,
      );
      p.path([...hd, hd[0]], 1.5, 1);
    }
    for (const s of [1, -1])
      if (c === 2)
        p.fill(
          [
            [0, 1.12],
            [s * 0.075, 1.12],
            [s * 0.075, 1.24],
            [0, 1.36],
          ].map(([x, y]) => F(x, y)),
        );
      else
        for (let i = 0; i < 11; i++) {
          const y = 1.15 + i * 0.021,
            x = 0.078 * (1 - (i / 11) ** 2 * 0.65);
          p.line(
            [F(0, y + 0.045), F(s * x * 0.55, y + 0.012), F(s * x, y - 0.03)],
            taper(1.6, 0.8),
            1,
            4,
          );
        }
  }
  return p.done();
}
/** The "arrows" layer. Claw marks rake through the gaps; behind them the paths the stars take, a feather or two, and dust. */
function claws(c: Cut) {
  const p = pen(c),
    R = rnd(21);
  if (c < 2)
    for (let i = 0; i < 90; i++) {
      const a = R() * 360,
        r = 1.1 + 1.0 * R(),
        z = R() ** 4;
      p.dot(pol(r, a), 0.0055 + 0.011 * z, 0.35 + 0.6 * R());
      if (z > 0.55) p.star(pol(r, a), 0.075, 0.035, 0, 0.95);
    }
  if (c < 2)
    for (const [d, off, r, w] of [
      [30, 0.16, 1.78, 1.2],
      [205, 0.17, 1.9, 1],
    ]) {
      const o = pol(off, d),
        n = 260,
        z: P[] = [];
      for (let i = 0; i <= n; i++) {
        const q = pol(r, (i * 360) / n);
        z.push([q[0] + o[0], q[1] + o[1]]);
      }
      p.path(
        z,
        (u) => w * (0.75 + 0.5 * Math.cos((u * 360 - d) * D)),
        (u) => 0.38 + 0.34 * Math.cos((u * 360 - d - 50) * D),
      );
    }
  for (let k = 0; k < 3; k++)
    for (let i = 0; i < 4; i++) {
      // four marks, the middle two longest, each torn a little at its start
      const a = k * 120 + [4, 0, 1, 7][i],
        L = [44, 58, 54, 36][i],
        r = 1.905 + i * 0.078;
      if (c === 2 && i === 3) continue;
      p.arc(
        r,
        a,
        a + L,
        (u) =>
          (c === 2 ? [3, 4.2, 3.4][i] * 0.8 : [3.4, 5.4, 4.6, 2.8][i]) *
            Math.sin(Math.PI * u ** 0.5) ** 1.2 +
          0.3,
        (u) => 0.55 + 0.45 * Math.sin(Math.PI * u),
        (u) => 0.035 - 0.11 * u * u,
      );
    }
  if (c < 2)
    for (let k = 0; k < 3; k++) {
      // a feather drifts behind each rake
      const F = flat(pol(1.7 + 0.1 * (k % 2), k * 120 + 86), k * 120 + 86 + 70 + 20 * k, 0.36),
        q = curve(
          [
            [0, -0.5],
            [0.05, -0.1],
            [-0.02, 0.5],
          ].map(([x, y]) => F(x, y)),
          14,
        );
      p.path(q, taper(1.6, 0.5));
      for (const s of [1, -1])
        for (let i = 2; i < 15; i++) {
          const u = i / 15,
            m = q[Math.round((0.1 + 0.85 * u) * 28)],
            n = q[Math.min(28, Math.round((0.1 + 0.85 * u) * 28) + 1)],
            d = Math.atan2(n[0] - m[0], n[1] - m[1]) / D + s * 38,
            G = flat(m, d),
            l = 0.085 * Math.sin(Math.PI * u ** 0.8) ** 0.7;
          if (i === 6 + 3 * k && s > 0) continue;
          p.line([m, G(s * 0.012, l * 0.6), G(-s * 0.012, l)], taper(1.2, 0.5), 0.85, 4);
        }
    }
  return p.done();
}
export function wildhunt(): Drawn {
  const art: Record<string, Plane> = {};
  for (const [n, f] of [
    ["beasts", beasts],
    ["bows", bows],
    ["arrows", claws],
  ] as const) {
    art[n] = f(0);
    art[`${n}-mid`] = f(1);
    art[`${n}-small`] = f(2);
  }
  art["beasts-bloom"] = bloom(art.beasts);
  art["bows-bloom"] = bloom(art.bows);
  art.glow = draw(64, (r, _d, x, y) => {
    const g = (c: number, w: number) => Math.exp(-(((r - c) / w) ** 2));
    return (
      (0.8 * g(1.5, 0.42) + 0.4 * g(1.05, 0.25)) * (0.35 + 0.9 * fbm(x * 1.6 + 4, y * 1.6 + 8, 9))
    );
  });
  art.veil = veil(64, 1.3, 8, 0.2);
  return shipped(art);
}
