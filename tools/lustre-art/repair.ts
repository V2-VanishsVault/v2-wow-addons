/**
 * Repairs to the AI originals (2048 x 2048), before anything else. Coordinates are their pixels, y down.
 * Everything here reuses skin and petals already in our pictures: nothing is generated.
 */
import type { ShapeName } from "../../scripts/ornament-engine.ts";

type P = [number, number];
/** Premultiplied RGBA, 0 to 1. */
export type Pic = { n: number; d: Float32Array };
const clamp = (v: number, a = 0, b = 1) => Math.max(a, Math.min(b, v));
/** x of a line of points at height y (points run downward). */
const along = (l: P[], y: number) => {
  let i = 0;
  while (i < l.length - 2 && y > l[i + 1]![1]) i++;
  const [a, b] = [l[i]!, l[i + 1]!];
  return a[0] + ((b[0] - a[0]) * (y - a[1])) / (b[1] - a[1]);
};
/** Coverage of a polygon, 1 inside, 0 outside, soft over `f` pixels. */
function inside(poly: P[], x: number, y: number, f: number): number {
  let d = 1e18,
    on = false;
  for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    const [ax, ay] = poly[j]!,
      [bx, by] = poly[i]!,
      ux = bx - ax,
      uy = by - ay,
      t = clamp(((x - ax) * ux + (y - ay) * uy) / (ux * ux + uy * uy));
    d = Math.min(d, (x - ax - t * ux) ** 2 + (y - ay - t * uy) ** 2);
    if (ay > y !== by > y && x < ((bx - ax) * (y - ay)) / (by - ay) + ax) on = !on;
  }
  return clamp(0.5 + ((on ? 1 : -1) * Math.sqrt(d)) / f);
}
const box = (p: P[], m: number) =>
  [
    Math.min(...p.map((q) => q[0])) - m,
    Math.min(...p.map((q) => q[1])) - m,
    Math.max(...p.map((q) => q[0])) + m,
    Math.max(...p.map((q) => q[1])) + m,
  ] as const;
function pick(s: Pic, x: number, y: number): number[] {
  const x0 = Math.floor(x),
    y0 = Math.floor(y),
    fx = x - x0,
    fy = y - y0,
    o = [0, 0, 0, 0];
  for (let j = 0; j < 2; j++)
    for (let i = 0; i < 2; i++)
      for (let k = 0; k < 4; k++)
        o[k]! += s.d[((y0 + j) * s.n + x0 + i) * 4 + k]! * (i ? fx : 1 - fx) * (j ? fy : 1 - fy);
  return o;
}
/** The same, but never from the clear side of an outline: steps right until it is on solid skin. */
function solid(s: Pic, x: number, y: number): number[] {
  let c = pick(s, x, y);
  for (let i = 1; i < 16 && c[3]! < 0.97; i++) c = pick(s, x + i, y);
  return c;
}
/** Where `mask` is, the picture becomes what `paint` returns. */
function patch(im: Pic, mask: P[], soft: number, paint: (x: number, y: number) => number[]) {
  const [x0, y0, x1, y1] = box(mask, soft),
    out = im.d.slice();
  for (let y = Math.floor(y0); y <= y1; y++)
    for (let x = Math.floor(x0); x <= x1; x++) {
      const m = inside(mask, x, y, soft);
      if (m <= 0) continue;
      const c = paint(x, y),
        i = (y * im.n + x) * 4;
      for (let k = 0; k < 4; k++) out[i + k] = im.d[i + k]! * (1 - m) + c[k]! * m;
    }
  im.d = out;
}

/**
 * The serpents had a thin second tail knotted round the neck. The neck and the coil below it are one body, and
 * its diamonds are one period apart, so the neck's own skin, moved down one diamond, closes the gap.
 */
type Knot = {
  zone: P[]; // the knot and its shadow
  neck: [P[], P[]]; // left and right edge of the neck, where the skin comes from
  tube: [P[], P[]]; // left and right edge the repaired body should have
  step: [number, number, number, number]; // at height a move by b, at height c by d
  rear?: { left: P[]; from: P; dim: number }; // the body behind, where the knot hid it
};
const KNOT: Record<ShapeName, Knot> = {
  round: {
    zone: [
      [1430, 1025],
      [1503, 1025],
      [1507, 1125],
      [1522, 1140],
      [1565, 1168],
      [1610, 1178],
      [1645, 1168],
      [1668, 1142],
      [1684, 1134],
      [1720, 1146],
      [1720, 1262],
      [1652, 1262],
      [1636, 1296],
      [1580, 1304],
      [1530, 1285],
      [1500, 1262],
      [1476, 1240],
      [1474, 1212],
      [1452, 1172],
      [1436, 1150],
    ],
    neck: [
      [
        [1501, 980],
        [1503, 1050],
        [1503, 1130],
        [1500, 1170],
      ],
      [
        [1689, 980],
        [1689, 1050],
        [1682, 1110],
        [1674, 1170],
      ],
    ],
    tube: [
      [
        [1503, 1025],
        [1503, 1110],
        [1494, 1165],
        [1481, 1205],
        [1467, 1250],
        [1460, 1300],
      ],
      [
        [1689, 1050],
        [1681, 1130],
        [1668, 1180],
        [1650, 1250],
        [1637, 1300],
      ],
    ],
    step: [1165, 135, 1310, 145],
    rear: {
      left: [
        [1503, 1066],
        [1484, 1110],
        [1462, 1157],
        [1440, 1200],
      ],
      from: [-45, 85],
      dim: 0.6,
    },
  },
  square: {
    zone: [
      [1390, 1025],
      [1452, 1025],
      [1457, 1125],
      [1475, 1142],
      [1518, 1168],
      [1562, 1176],
      [1602, 1164],
      [1622, 1140],
      [1637, 1132],
      [1680, 1140],
      [1680, 1258],
      [1621, 1258],
      [1605, 1290],
      [1550, 1298],
      [1500, 1278],
      [1465, 1250],
      [1444, 1225],
      [1430, 1205],
      [1390, 1180],
    ],
    neck: [
      [
        [1453, 980],
        [1453, 1050],
        [1452, 1130],
        [1450, 1170],
      ],
      [
        [1642, 980],
        [1641, 1050],
        [1636, 1110],
        [1628, 1170],
      ],
    ],
    tube: [
      [
        [1453, 1025],
        [1452, 1120],
        [1446, 1170],
        [1440, 1220],
        [1436, 1260],
        [1434, 1300],
      ],
      [
        [1641, 1050],
        [1636, 1125],
        [1627, 1180],
        [1618, 1245],
        [1616, 1300],
      ],
    ],
    step: [1165, 135, 1305, 140],
  },
  angled: {
    zone: [
      [1300, 1000],
      [1366, 1000],
      [1364, 1085],
      [1378, 1105],
      [1420, 1132],
      [1465, 1142],
      [1505, 1132],
      [1525, 1115],
      [1540, 1108],
      [1580, 1112],
      [1580, 1222],
      [1519, 1222],
      [1505, 1250],
      [1460, 1262],
      [1410, 1240],
      [1378, 1212],
      [1357, 1190],
      [1330, 1160],
      [1300, 1130],
    ],
    neck: [
      [
        [1372, 950],
        [1366, 1010],
        [1363, 1080],
        [1360, 1140],
      ],
      [
        [1556, 950],
        [1550, 1050],
        [1541, 1100],
        [1530, 1140],
      ],
    ],
    tube: [
      [
        [1366, 1000],
        [1363, 1080],
        [1360, 1140],
        [1358, 1200],
        [1360, 1250],
        [1363, 1290],
      ],
      [
        [1550, 1050],
        [1541, 1104],
        [1527, 1160],
        [1516, 1215],
        [1522, 1255],
        [1530, 1290],
      ],
    ],
    step: [1120, 130, 1255, 135],
    rear: {
      left: [
        [1364, 1040],
        [1343, 1078],
        [1325, 1120],
        [1310, 1165],
      ],
      from: [0, 0],
      dim: 0.6,
    },
  },
};
function unknot(im: Pic, shape: ShapeName) {
  const k = KNOT[shape],
    src: Pic = { n: im.n, d: im.d };
  patch(im, k.zone, 7, (x, y) => {
    let under = [0, 0, 0, 0];
    if (k.rear && x < (along(k.tube[0], y) + along(k.tube[1], y)) / 2) {
      const e = clamp(x - along(k.rear.left, y) + 0.5);
      if (e > 0 && y > k.rear.left[0]![1]) {
        const c =
          shape === "angled"
            ? rearSkin(src, x, y)
            : solid(src, x + k.rear.from[0], y + k.rear.from[1]);
        const a = Math.max(0.01, c[3]!),
          near = k.rear.dim + (1 - k.rear.dim) * clamp((along(k.tube[0], y) - x) / 45); // shadow of the neck
        under = [(c[0]! / a) * near * e, (c[1]! / a) * near * e, (c[2]! / a) * near * e, e];
      }
    }
    const [a, b, c, d] = k.step,
      sy = y - (b + ((d - b) * (y - a)) / (c - a));
    const L = along(k.tube[0], y),
      R = along(k.tube[1], y),
      l = along(k.neck[0], sy) + 2,
      r = along(k.neck[1], sy) - 2;
    const e = clamp(x - L + 0.5) * clamp(R - x + 0.5);
    if (e <= 0) return under;
    const s = pick(src, l + clamp((x - L) / (R - L)) * (r - l), sy),
      al = Math.max(0.01, s[3]!);
    return [0, 1, 2, 3].map((q) => (q < 3 ? s[q]! / al : 1) * e + under[q]! * (1 - e));
  });
}
/** The angled serpent showed its pale belly behind the coil. It gets the neck's diamonds, taken 410 px higher up. */
const REAR: P[] = [
  [1364, 1040],
  [1343, 1078],
  [1325, 1120],
  [1310, 1165],
  [1300, 1200],
  [1285, 1300],
  [1270, 1370],
  [1250, 1432],
  [1225, 1500],
];
const NECKL: P[] = [
  [1411, 650],
  [1408, 700],
  [1402, 745],
  [1394, 800],
  [1382, 900],
  [1374, 950],
  [1366, 1010],
  [1363, 1080],
];
const LOOP: P[] = [
  [1366, 1000],
  [1360, 1140],
  [1358, 1200],
  [1357, 1230],
  [1362, 1290],
  [1372, 1340],
  [1388, 1385],
  [1410, 1425],
  [1470, 1475],
]; // left edge of the coil in front
const rearSkin = (s: Pic, x: number, y: number) =>
  solid(s, along(NECKL, y - 410) + 3 + (x - along(REAR, y)), y - 410);
const BELLY: P[] = [
  [1290, 1150],
  [1364, 1150],
  [1359, 1200],
  [1358, 1230],
  [1363, 1290],
  [1373, 1340],
  [1389, 1385],
  [1411, 1425],
  [1430, 1445],
  [1400, 1475],
  [1372, 1500],
  [1335, 1510],
  [1296, 1492],
  [1262, 1452],
  [1240, 1425],
  [1255, 1300],
];
function hideBelly(im: Pic) {
  const src: Pic = { n: im.n, d: im.d };
  patch(im, BELLY, 12, (x, y) => {
    const c = rearSkin(src, x, y),
      a = Math.max(0.01, c[3]!),
      e = src.d[(y * im.n + x) * 4 + 3]!;
    const near = 0.6 + 0.4 * clamp((along(LOOP, y) - x) / 55),
      low = 1 - 0.18 * clamp((y - 1400) / 100); // the coil's shadow, and the bend
    return [0, 1, 2, 3].map((q) => (q < 3 ? (c[q]! / a) * near * low : 1) * e);
  });
}

/** The threat light is red, and nobody sees red on red: ivory petals. Only the flower's own reds change, by their brightness. */
const IVORY = [
  [0.07, 0.05, 0.04],
  [0.46, 0.4, 0.33],
  [0.77, 0.72, 0.64],
  [0.95, 0.92, 0.86],
  [1, 0.99, 0.96],
];
function petals(im: Pic) {
  for (let y = 100; y < 720; y++)
    for (let x = 540; x < 1095; x++) {
      const i = (y * im.n + x) * 4,
        a = im.d[i + 3]!;
      if (a <= 0.004) continue;
      const r = im.d[i]! / a,
        g = im.d[i + 1]! / a,
        b = im.d[i + 2]! / a;
      const w =
        clamp((r - 1.45 * g) / (0.35 * r + 0.01)) *
        clamp((g * 1.05 - b < 0.03 ? 1 : 0) + clamp((r - 2.6 * g) / (0.3 * r + 0.01))) *
        clamp((1095 - x) / 12);
      const l = clamp((r * 0.72 + g * 0.6 + b * 0.35) * 1.12) ** 0.85 * 4,
        j = Math.min(3, Math.floor(l)),
        f = l - j;
      for (let k = 0; k < 3; k++)
        im.d[i + k] =
          ((im.d[i + k]! / a) * (1 - w) + (IVORY[j]![k]! * (1 - f) + IVORY[j + 1]![k]! * f) * w) *
          a;
    }
}

export function repair(im: Pic, id: string, shape: ShapeName) {
  if (id === "briar") petals(im);
  if (id === "serpent") {
    if (shape === "angled") hideBelly(im);
    unknot(im, shape);
  }
}
