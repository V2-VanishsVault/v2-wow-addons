// "Astral hand": an invented script. Letters are pen paths through points (x right, y up), written with a slanted broad pen.
// Letters do not stand on a baseline: they grow above and below a middle line (y = 0), so nothing sits like Latin or Tengwar.
// They are built from crescents, reversed long curves and nested strokes. Words open and close with long swashes.
import type { P, Plane } from "./astral-raster.ts";

type L = { w: number; s: P[][]; d?: P[] };
export const LETTERS: Record<string, L> = {
  // nested moons: a large one holding a small one
  a: {
    w: 1.1,
    s: [
      [
        [1.0, 0.92],
        [0.42, 0.72],
        [0.08, 0.12],
        [0.34, -0.5],
        [1.1, -0.42],
      ],
      [
        [0.92, 0.42],
        [0.55, 0.2],
        [0.62, -0.12],
        [0.98, -0.1],
      ],
    ],
  },
  // long blade, curved the reverse way, with a moon at its side
  b: {
    w: 1.05,
    s: [
      [
        [-0.15, 0.95],
        [0.28, 1.28],
        [0.6, 0.8],
        [0.4, 0.02],
        [0.3, -0.78],
        [0.62, -1.3],
        [1.2, -1.08],
      ],
      [
        [1.02, 0.5],
        [0.76, 0.2],
        [0.78, -0.2],
        [1.06, -0.46],
      ],
    ],
  },
  // nested arches, the outer one hanging
  c: {
    w: 1.3,
    s: [
      [
        [-0.12, -0.36],
        [0.12, 0.42],
        [0.66, 0.78],
        [1.14, 0.34],
        [1.12, -0.5],
        [0.74, -1.2],
      ],
      [
        [0.28, -0.3],
        [0.44, 0.2],
        [0.72, 0.22],
        [0.78, -0.3],
        [0.62, -0.7],
      ],
    ],
  },
  // three falling strokes under a brow
  d: {
    w: 1.15,
    s: [
      [
        [0.2, 0.42],
        [0.06, 0.05],
        [0.16, -0.38],
      ],
      [
        [0.58, 0.54],
        [0.42, -0.08],
        [0.5, -0.66],
      ],
      [
        [0.98, 0.7],
        [0.84, 0.0],
        [0.78, -0.72],
        [0.3, -1.22],
        [-0.35, -1.14],
      ],
      [
        [-0.12, 0.6],
        [0.4, 0.92],
        [1.25, 0.84],
      ],
    ],
  },
  // slanted leaf with its stem running back
  e: {
    w: 1.0,
    s: [
      [
        [-0.6, -1.3],
        [-0.05, -0.9],
        [0.16, -0.2],
        [0.24, 0.56],
        [0.74, 1.0],
        [0.98, 0.4],
        [0.66, -0.16],
        [0.2, -0.3],
      ],
    ],
  },
  // two commas turning about each other
  f: {
    w: 0.95,
    s: [
      [
        [0.86, 0.96],
        [0.34, 0.86],
        [0.14, 0.4],
        [0.5, 0.08],
        [0.82, 0.3],
      ],
      [
        [0.06, -0.92],
        [0.6, -0.84],
        [0.8, -0.4],
        [0.44, -0.1],
        [0.12, -0.32],
      ],
    ],
  },
  // running wave with its echo below
  g: {
    w: 1.4,
    s: [
      [
        [0.0, 0.16],
        [0.32, 0.56],
        [0.68, 0.34],
        [0.98, 0.08],
        [1.4, 0.42],
      ],
      [
        [0.06, -0.4],
        [0.38, -0.02],
        [0.72, -0.26],
        [1.0, -0.5],
        [1.4, -0.16],
      ],
    ],
  },
  // rising flame, tip blown over the next letter
  h: {
    w: 0.95,
    s: [
      [
        [0.0, 0.1],
        [0.12, -0.5],
        [0.62, -0.5],
        [0.72, 0.3],
        [0.72, 1.0],
        [1.2, 1.5],
        [2.1, 1.34],
      ],
      [
        [0.3, 0.34],
        [0.38, 0.06],
        [0.34, -0.16],
      ],
    ],
  },
  // bell with a drop
  i: {
    w: 1.1,
    s: [
      [
        [-0.1, -0.62],
        [0.12, -0.1],
        [0.2, 0.48],
        [0.62, 0.72],
        [0.96, 0.32],
        [0.86, -0.3],
        [1.16, -0.72],
      ],
    ],
    d: [[0.54, -0.22]],
  },
  // cup with a flame standing in it
  j: {
    w: 1.1,
    s: [
      [
        [-0.06, 0.62],
        [0.12, 0.02],
        [0.46, -0.52],
        [0.94, -0.2],
        [0.9, 0.4],
        [1.2, 0.84],
      ],
      [
        [0.62, 0.74],
        [0.44, 0.34],
        [0.54, -0.06],
      ],
    ],
  },
  // sickle hanging deep
  k: {
    w: 0.95,
    s: [
      [
        [0.0, 0.3],
        [0.42, 0.56],
        [0.78, 0.2],
        [0.74, -0.5],
        [0.34, -1.12],
        [-0.4, -1.3],
      ],
      [
        [0.02, -0.2],
        [0.24, -0.02],
        [0.46, -0.2],
      ],
    ],
  },
  // fern, its tip rolled in, with a young leaf at the foot
  l: {
    w: 1.2,
    s: [
      [
        [-0.3, -1.1],
        [0.16, -0.72],
        [0.2, 0.1],
        [0.5, 0.86],
        [1.02, 0.84],
        [1.08, 0.3],
        [0.72, 0.24],
      ],
      [
        [0.52, -0.24],
        [0.7, -0.66],
        [1.16, -0.74],
      ],
    ],
  },
};
// Opening strokes end at the word's start; closing strokes begin at its end. Long ones cross the circles.
const OPEN: Record<string, { pad: number; s: P[] }> = {
  1: {
    pad: 0.75,
    s: [
      [2.5, 1.3],
      [1.4, 1.66],
      [0.2, 1.5],
      [-0.62, 0.86],
      [-0.72, 0.06],
      [-0.3, -0.32],
      [0, -0.1],
    ],
  },
  2: {
    pad: 0.7,
    s: [
      [2.1, -1.42],
      [1.0, -1.72],
      [-0.1, -1.46],
      [-0.66, -0.76],
      [-0.56, 0.0],
      [-0.1, 0.14],
    ],
  },
  3: {
    pad: 1.1,
    s: [
      [-0.62, 0.14],
      [-0.82, 0.42],
      [-1.14, 0.18],
      [-1.0, -0.36],
      [-0.48, -0.42],
      [0, 0.0],
    ],
  },
  4: {
    pad: 0.7,
    s: [
      [-1.1, 1.62],
      [-0.78, 0.92],
      [-0.52, 0.36],
      [0, 0.12],
    ],
  },
};
const CLOSE: Record<string, { pad: number; s: P[] }> = {
  5: {
    pad: 0.45,
    s: [
      [0, 0.1],
      [0.42, -0.2],
      [0.36, -1.0],
      [-0.5, -1.6],
      [-1.8, -1.68],
      [-3.0, -1.3],
    ],
  },
  6: {
    pad: 0.55,
    s: [
      [0, -0.1],
      [0.46, 0.14],
      [0.46, 0.96],
      [-0.3, 1.56],
      [-1.5, 1.66],
      [-2.5, 1.34],
    ],
  },
  7: {
    pad: 1.2,
    s: [
      [0, -0.3],
      [0.42, -0.62],
      [0.9, -0.3],
      [1.08, 0.5],
      [1.4, 1.3],
      [2.1, 1.84],
    ],
  },
  8: {
    pad: 1.1,
    s: [
      [0, 0.3],
      [0.44, 0.54],
      [0.84, 0.14],
      [0.86, -0.7],
      [1.2, -1.5],
      [1.95, -1.86],
    ],
  },
};
const MARKS: Record<string, { s?: P[][]; d?: P[] }> = {
  "'": {
    s: [
      [
        [-0.3, 1.02],
        [0.0, 1.3],
        [0.4, 1.36],
      ],
    ],
  },
  "~": {
    s: [
      [
        [-0.4, 1.1],
        [-0.14, 1.32],
        [0.14, 1.12],
        [0.42, 1.34],
      ],
    ],
  },
  "^": { d: [[0, 1.14]] },
  ".": { d: [[0, -0.98]] },
  _: {
    s: [
      [
        [-0.44, -0.86],
        [-0.06, -1.1],
        [0.42, -0.94],
      ],
    ],
  },
};
export function spline(p: P[], per = 14): P[] {
  const o: P[] = [];
  for (let i = 0; i < p.length - 1; i++) {
    const a = p[i - 1] ?? p[i],
      b = p[i],
      c = p[i + 1],
      d = p[i + 2] ?? c;
    for (let j = 0; j < per; j++) {
      const t = j / per,
        h = (k: 0 | 1) =>
          0.5 *
          (2 * b[k] +
            (c[k] - a[k]) * t +
            (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k]) * t * t +
            (3 * b[k] - a[k] - 3 * c[k] + d[k]) * t ** 3);
      o.push([h(0), h(1)]);
    }
  }
  o.push(p[p.length - 1]);
  return o;
}
const NIB = (142 * Math.PI) / 180;
// Pen stroke: map places a letter point on the page
export function pen(pl: Plane, pts: P[], map: (p: P) => P, w: number, thin: number, al = 1) {
  const s = spline(pts).map(([x, y]): P => [x + 0.16 * y, y]),
    n = s.length - 1; // a light lean
  for (let r = 0; r < 14; r++) {
    const q = s.slice();
    for (let i = 1; i < n; i++) {
      const m = Math.min(i, n - i, 3);
      s[i] = [(q[i - m][0] + q[i][0] + q[i + m][0]) / 3, (q[i - m][1] + q[i][1] + q[i + m][1]) / 3];
    }
  }
  const width = s.map((_, i) => {
    const a = s[Math.max(0, i - 1)],
      b = s[Math.min(n, i + 1)],
      th = Math.atan2(b[1] - a[1], b[0] - a[0]);
    const nib = Math.hypot(Math.sin(th - NIB), (thin / w) * Math.cos(th - NIB)),
      t = i / n;
    return w * nib * Math.min(1, 0.15 + t * 5, 0.05 + (1 - t) * 3.2);
  });
  for (let r = 0; r < 8; r++) {
    const q = width.slice();
    for (let i = 2; i < n - 1; i++)
      width[i] = (q[i - 2] + q[i - 1] + q[i] + q[i + 1] + q[i + 2]) / 5;
  }
  pl.path(
    s.map(map),
    (_t, i) => Math.max(thin * (Math.min(i, n - i) < 5 ? 0.35 : 0.7), width[i]),
    al,
  );
}
const diamond = (pl: Plane, map: (p: P) => P, c: P, r: number, al: number) => {
  // a drop left by the pen: a short slanted leaf, pointed at both ends
  const u = Math.hypot(map([1, 0])[0] - map([0, 0])[0], map([1, 0])[1] - map([0, 0])[1]),
    q: P[] = [];
  for (let i = 0; i <= 16; i++) {
    const t = i / 8 - 1;
    q.push(map([c[0] - r * 1.1 * t, c[1] + r * 1.5 * t]));
  }
  pl.path(q, (t) => r * 1.5 * u * Math.sin(Math.PI * t) ** 0.8 + 0.002, al);
};
// text: letters with optional marks. 1-4 open a word, 5-8 close it. Space ends a word, | puts a sign between phrases.
type O = {
  r: number;
  h: number;
  w: number;
  thin: number;
  al?: number;
  gap?: number;
  space?: number;
  start?: number;
  span?: number;
  signs?: boolean;
};
export function ringText(pl: Plane, text: string, o: O) {
  const gap = o.gap ?? 0.12,
    sp = o.space ?? 0.6,
    al = o.al ?? 1;
  type T = { x: number; l?: L; s?: P[]; m: string[]; sign?: number };
  const items: T[] = [];
  let x = 0,
    signs = 0,
    from = 0,
    open = false;
  const threads: [number, number][] = [];
  for (const c of text) {
    if (LETTERS[c]) {
      items.push({ l: LETTERS[c], m: [], x });
      x += LETTERS[c].w + gap;
    } else if (OPEN[c]) {
      x += OPEN[c].pad;
      items.push({ s: OPEN[c].s, m: [], x });
      from = x;
      open = true;
      x += 0.04;
    } else if (CLOSE[c]) {
      threads.push([from, x - gap]);
      open = false;
      items.push({ s: CLOSE[c].s, m: [], x: x - gap });
      x += CLOSE[c].pad;
    } else if (c === " ") {
      if (open) threads.push([from, x - gap]);
      open = false;
      x += sp;
    } else if (c === "|") {
      x += 0.6;
      items.push({ m: [], x, sign: signs++ });
      x += 0.75;
    } else items[items.length - 1].m.push(c);
  }
  const span = ((o.span ?? 360) * Math.PI) / 180,
    k = (span * o.r) / o.h / x,
    a0 = ((o.start ?? 90) * Math.PI) / 180;
  const at =
    (X: number) =>
    (p: P): P => {
      const a = a0 - ((X + p[0]) * k * o.h) / o.r,
        r = o.r + p[1] * o.h;
      return [r * Math.cos(a), r * Math.sin(a)];
    };
  for (const [a, b] of threads) {
    // a hair-thin thread runs through the middle of each word and ties its letters together
    const f = at(a),
      n = Math.ceil((b - a) * 14),
      p: P[] = [];
    for (let i = 0; i <= n; i++) {
      const X = ((b - a) * i) / n;
      p.push(f([X, 0.3 * Math.sin(X * 2.35) * Math.min(1, X * 2, (b - a - X) * 2)]));
    }
    pl.path(p, (t) => o.thin * (0.35 + 0.75 * Math.sin(Math.PI * t) ** 0.4), al * 0.9);
  }
  for (const it of items) {
    const f = at(it.x);
    if (it.sign !== undefined) {
      // three signs in turn, so that no separator repeats side by side
      const c = f([0, 0]),
        dg = (Math.atan2(c[1], c[0]) * 180) / Math.PI,
        u = o.h;
      if (it.sign % 3 === 0) pl.star(c, u * 0.85, dg, al, 0.42);
      else if (it.sign % 3 === 1) {
        pl.moon(c, u * 0.42, dg - 90, al);
      } else {
        pl.star(f([0, 0.55]), u * 0.5, dg, al, 0.4);
        diamond(pl, f, [0, -0.5], 0.17, al);
      }
      continue;
    }
    if (it.s) {
      pen(pl, it.s, f, o.w * 1.05, o.thin, al);
      continue;
    }
    const L = it.l!;
    for (const s of L.s) pen(pl, s, f, o.w, o.thin, al);
    for (const d of L.d ?? []) diamond(pl, f, d, 0.14, al);
    for (const m of it.m) {
      const M = MARKS[m],
        g = (p: P) => f([p[0] + L.w * 0.5, p[1]]);
      for (const s of M.s ?? []) pen(pl, s, g, o.w * 0.75, o.thin, al);
      for (const d of M.d ?? []) diamond(pl, g, d, 0.14, al);
    }
  }
  return k;
}
