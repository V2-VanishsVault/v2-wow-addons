// "Moonscript": an invented alphabet of crescents, spirals and long swashes. Every letter is a set of
// pen strokes in a frame where 0 is the foot and 1 the height of a small letter; a broad nib held at a
// fixed angle gives the thick and thin, and a hair-fine link carries the hand from one letter to the next.
// It has no stem-and-bow letters and copies no existing script.
import type { Field, P, W } from "./moonscript-raster.ts";
/** `i`, `o`: where the link enters and leaves. */
export interface Glyph {
  adv: number;
  i: P;
  o: P;
  s: P[][];
}
export const G: Record<string, Glyph> = {
  // shell: a small spiral that opens into a long horn over the letter before it
  o: {
    adv: 1.12,
    i: [0.27, 0.5],
    o: [0.96, 0.3],
    s: [
      [
        [0.56, 0.36],
        [0.72, 0.56],
        [0.5, 0.74],
        [0.27, 0.45],
        [0.52, 0.06],
        [0.98, 0.3],
        [0.98, 0.98],
        [0.5, 1.5],
        [-0.3, 1.78],
      ],
    ],
  },
  // swan
  s: {
    adv: 0.9,
    i: [0.48, 1.3],
    o: [0.6, 0.5],
    s: [
      [
        [1.5, 1.92],
        [1.02, 2.32],
        [0.56, 2.05],
        [0.46, 1.45],
        [0.64, 0.75],
        [0.52, 0.12],
        [0.16, -0.06],
        [-0.12, 0.2],
      ],
    ],
  },
  // running water
  w: {
    adv: 1.75,
    i: [0.02, -0.04],
    o: [1.45, 0.3],
    s: [
      [
        [-0.2, 0.75],
        [0.1, 1.18],
        [0.66, 1.4],
        [1.36, 1.26],
        [2.1, 1.42],
      ],
      [
        [0.52, 1.0],
        [0.8, 0.52],
        [0.56, 0.04],
        [0.02, -0.04],
      ],
      [
        [1.2, 0.98],
        [1.5, 0.5],
        [1.3, -0.1],
        [0.8, -0.5],
      ],
    ],
  },
  // hanging loop
  y: {
    adv: 1.05,
    i: [-0.05, 0.62],
    o: [0.95, 0.28],
    s: [
      [
        [-0.05, 0.62],
        [0.26, 1.04],
        [0.6, 0.78],
        [0.56, -0.1],
        [0.2, -1.0],
        [-0.16, -1.05],
        [0.0, -0.45],
        [0.95, 0.28],
      ],
    ],
  },
  // twin moons
  c: {
    adv: 1.05,
    i: [0.1, 0.5],
    o: [0.9, 0.12],
    s: [
      [
        [0.72, 1.62],
        [0.2, 1.08],
        [0.1, 0.4],
        [0.56, -0.16],
      ],
      [
        [1.0, 1.12],
        [0.6, 0.8],
        [0.56, 0.42],
        [0.9, 0.12],
      ],
    ],
  },
  // cradle moon with a thin moon rocking in it
  u: {
    adv: 1.3,
    i: [-0.06, 1.02],
    o: [1.22, 1.0],
    s: [
      [
        [-0.1, 1.2],
        [0.1, 0.3],
        [0.56, -0.04],
        [1.02, 0.28],
        [1.24, 1.12],
      ],
      [
        [0.36, 0.98],
        [0.62, 0.6],
        [1.0, 0.72],
      ],
    ],
  },
  // ribbon
  l: {
    adv: 1.05,
    i: [0.14, 0.9],
    o: [0.92, -0.08],
    s: [
      [
        [0.95, 2.5],
        [0.36, 1.85],
        [0.14, 0.9],
        [0.32, 0.1],
        [0.92, -0.08],
      ],
      [
        [0.18, 1.3],
        [0.62, 1.12],
        [1.1, 1.5],
      ],
    ],
  },
  // leaf
  f: {
    adv: 1.05,
    i: [0.05, 0.7],
    o: [0.84, 0.7],
    s: [
      [
        [0.28, -0.1],
        [0.02, 0.5],
        [0.24, 1.15],
        [0.78, 1.8],
      ],
      [
        [0.28, -0.1],
        [0.78, 0.36],
        [0.88, 1.05],
        [0.78, 1.8],
      ],
      [
        [0.28, -0.1],
        [0.08, -0.55],
        [-0.4, -0.85],
      ],
    ],
  },
  // sickle
  j: {
    adv: 0.85,
    i: [-0.05, 0.72],
    o: [0.57, 0.5],
    s: [
      [
        [-0.05, 0.72],
        [0.28, 1.06],
        [0.56, 0.7],
        [0.52, -0.2],
        [0.05, -1.0],
        [-0.7, -1.18],
      ],
    ],
  },
  // branch
  b: {
    adv: 1.2,
    i: [0.4, 0.4],
    o: [1.2, 0.42],
    s: [
      [
        [0.0, -0.95],
        [0.36, -0.2],
        [0.42, 0.9],
        [0.04, 2.1],
      ],
      [
        [0.41, 0.1],
        [0.72, 0.5],
        [1.2, 0.42],
      ],
      [
        [0.4, 0.86],
        [0.66, 1.26],
        [1.12, 1.2],
      ],
    ],
  },
  // word openers, each with its own long swash
  // three horns fanned from one root
  A: {
    adv: 1.6,
    i: [0, 0],
    o: [1.4, 0.36],
    s: [
      [
        [0.02, -0.75],
        [-0.14, 0.45],
        [0.16, 1.62],
        [1.0, 2.42],
        [2.1, 2.5],
      ],
      [
        [0.12, 0.0],
        [0.3, 0.86],
        [0.8, 1.5],
        [1.62, 1.66],
      ],
      [
        [0.02, -0.75],
        [0.46, 0.0],
        [0.96, 0.4],
        [1.4, 0.36],
      ],
    ],
  },
  B: {
    adv: 1.35,
    i: [0, 0],
    o: [0.86, -0.22],
    s: [
      [
        [2.9, 2.0],
        [1.9, 2.52],
        [0.7, 2.14],
        [0.0, 1.15],
        [0.16, 0.22],
        [0.86, -0.22],
      ],
      [
        [1.3, 1.34],
        [0.8, 1.1],
        [0.6, 0.62],
        [0.96, 0.24],
      ],
    ],
  },
  D: {
    adv: 1.6,
    i: [0, 0],
    o: [1.3, 0.62],
    s: [
      [
        [3.1, -0.85],
        [2.0, -1.2],
        [0.7, -0.92],
        [0.06, -0.1],
        [0.24, 0.84],
        [0.9, 1.22],
        [1.36, 0.82],
        [1.1, 0.36],
        [0.72, 0.56],
      ],
      [
        [0.5, 1.9],
        [0.98, 1.68],
        [1.56, 1.94],
      ],
    ],
  },
  E: {
    adv: 1.4,
    i: [0, 0],
    o: [1.15, 0.1],
    s: [
      [
        [1.5, 2.7],
        [0.42, 2.0],
        [0.0, 1.0],
        [0.36, 0.06],
        [1.15, 0.1],
      ],
      [
        [1.5, 2.1],
        [0.76, 1.62],
        [0.46, 0.96],
        [0.78, 0.5],
      ],
      [
        [0.0, 1.0],
        [-0.42, 1.4],
        [-0.8, 1.3],
      ],
    ],
  },
  // word closers
  Y: {
    adv: 1.5,
    i: [-0.05, 0.6],
    o: [0, 0],
    s: [
      [
        [-0.05, 0.6],
        [0.26, 1.06],
        [0.56, 0.72],
        [0.62, -0.2],
        [1.05, -0.92],
        [1.8, -1.0],
        [2.5, -0.62],
        [2.7, -0.2],
      ],
      [
        [1.0, 0.9],
        [1.24, 0.5],
        [1.06, 0.1],
      ],
    ],
  },
  T: {
    adv: 1.6,
    i: [-0.05, 0.3],
    o: [0, 0],
    s: [
      [
        [-0.05, 0.3],
        [0.3, -0.04],
        [0.66, 0.3],
        [0.58, 1.1],
        [0.84, 1.95],
        [1.45, 2.3],
        [2.15, 2.1],
        [2.5, 1.7],
      ],
      [
        [0.98, 1.1],
        [1.28, 0.8],
        [1.18, 0.4],
      ],
    ],
  },
  Q: {
    adv: 2.0,
    i: [0.3, 0.7],
    o: [0, 0],
    s: [
      [
        [-0.3, 2.2],
        [0.24, 1.9],
        [0.44, 1.2],
        [0.4, 0.5],
        [0.78, -0.02],
        [1.5, 0.12],
        [2.0, 0.7],
        [2.7, 1.2],
      ],
      [
        [0.92, 1.3],
        [1.3, 1.02],
        [1.2, 0.56],
      ],
    ],
  },
};
export function spline(p: P[], step = 14): P[] {
  const o: P[] = [],
    q = [
      [2 * p[0][0] - p[1][0], 2 * p[0][1] - p[1][1]] as P,
      ...p,
      [2 * p.at(-1)![0] - p.at(-2)![0], 2 * p.at(-1)![1] - p.at(-2)![1]] as P,
    ];
  for (let i = 1; i < q.length - 2; i++) {
    const [a, b, c, d] = [q[i - 1], q[i], q[i + 1], q[i + 2]];
    // centripetal Catmull-Rom
    const T = (u: P, v: P) => Math.max(1e-4, Math.hypot(u[0] - v[0], u[1] - v[1]) ** 0.5);
    const t1 = T(a, b),
      t2 = t1 + T(b, c),
      t3 = t2 + T(c, d);
    for (let s = 0; s < step; s++) {
      const t = t1 + ((t2 - t1) * s) / step;
      o.push(
        [0, 1].map((k) => {
          const A1 = (a[k] * (t1 - t) + b[k] * t) / t1,
            A2 = (b[k] * (t2 - t) + c[k] * (t - t1)) / (t2 - t1),
            A3 = (c[k] * (t3 - t) + d[k] * (t - t2)) / (t3 - t2);
          const B1 = (A1 * (t2 - t) + A2 * t) / t2,
            B2 = (A2 * (t3 - t) + A3 * (t - t1)) / (t3 - t1);
          return (B1 * (t2 - t) + B2 * (t - t1)) / (t2 - t1);
        }) as P,
      );
    }
  }
  o.push(p.at(-1)!);
  return o;
}
const NIB = (40 * Math.PI) / 180;
/** Turns a pen path into widths: thick across the nib, hairline along it, drawn to a point at the ends. */
export function pen(p: P[], thin: number, thick: number): W[] {
  const len = [0];
  for (let i = 1; i < p.length; i++)
    len.push(len[i - 1] + Math.hypot(p[i][0] - p[i - 1][0], p[i][1] - p[i - 1][1]));
  const L = len.at(-1)!;
  let ws = p.map((_, i) => {
    const a = p[Math.max(0, i - 2)],
      b = p[Math.min(p.length - 1, i + 2)],
      dir = Math.atan2(b[1] - a[1], b[0] - a[0]);
    return Math.abs(Math.sin(dir - NIB)) ** 1.35;
  });
  // the hand eases between thick and thin, so smooth the pressure along the stroke
  for (let k = 0; k < 3; k++)
    ws = ws.map((_, i) => {
      let v = 0,
        c = 0;
      for (let j = Math.max(0, i - 5); j <= Math.min(ws.length - 1, i + 5); j++) {
        v += ws[j];
        c++;
      }
      return v / c;
    });
  return p.map((q, i) => {
    const e = Math.min(1, len[i] / 0.55, (L - len[i]) / 0.75);
    return [
      q[0],
      q[1],
      thin * (0.6 + 0.4 * e) + (thick - thin) * ws[i] * Math.sin((e * Math.PI) / 2),
    ];
  });
}
export interface Style {
  base: number;
  x: number;
  thin: number;
  thick: number;
  words: string;
  gap: number;
  track: number;
}
/** Writes the words round a circle, tops outward, stretched a little so that they close the ring. */
export function writeRing(f: Field, st: Style) {
  const words = st.words.split(" "),
    sum = (w: string) => [...w].reduce((a, c) => a + G[c].adv + st.track, 0);
  const total = words.reduce((a, w) => a + sum(w) + st.gap, 0),
    rad = (2 * Math.PI) / total; // radians per unit
  const at = (x: number, y: number): P => {
    x += y * 0.18;
    const r = st.base + y * st.x,
      t = x * rad;
    return [r * Math.sin(t), r * Math.cos(t)];
  };
  const put = (w: W[], v = 1) =>
    f.path(
      w.map(([x, y, q]) => [...at(x, y), q * st.x] as W),
      v,
    );
  let x = st.gap / 2;
  words.forEach((w, n) => {
    let last: P | undefined;
    for (const c of w) {
      const g = G[c];
      for (const s of g.s) put(pen(spline(s.map(([a, b]) => [x + a, b] as P)), st.thin, st.thick));
      const to: P = [x + g.i[0], g.i[1]];
      if (last) {
        // the link: a sagging hairline, a little fuller in the middle
        const a = last,
          m: P = [
            (a[0] + to[0]) / 2 + 0.05,
            Math.min(a[1], to[1]) - 0.12 + Math.abs(a[1] - to[1]) * 0.25,
          ],
          l = spline([a, m, to]);
        put(
          l.map(
            ([p, q], k) =>
              [p, q, st.thin * (0.95 + 0.7 * Math.sin((Math.PI * k) / (l.length - 1)))] as W,
          ),
        );
      }
      last = [x + g.o[0], g.o[1]];
      x += g.adv + st.track;
    }
    x += st.gap;
    const m = x - st.gap / 2 - st.track / 2 + 0.1,
      [a, b] = at(m, 0.55);
    if (n % 2) f.star(a, b, st.x * 0.34, -m * rad, 1, 1.7);
    else f.disc(a, b, st.x * 0.13 * (0.7 + st.thick));
  });
  return (rad * (st.base + st.x * 0.5)) / st.x;
}
