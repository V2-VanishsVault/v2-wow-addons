// "Lumhel": our own invented script, a flame hand. Words hang on a hairline that runs through the MIDDLE of the letters, not
// along a base line; leaf-shaped blades, crescents and lenses sit on it and end in sharp cusps. No letter has a meaning.
import { curve, type P } from "./summoner-raster.ts";

/** Strokes: b blade (swells to full weight in the middle), t tail (full early, long taper), h hairline, d drop. */
type S = ["b" | "t" | "h" | "m" | "d", ...P[]];
export type Letter = { w: number; s: S[] };
const J = 0.5; // height of the joining line
export const LETTERS: Record<string, Letter> = {
  // a tall blade with a hair rising to its point
  flame: {
    w: 0.86,
    s: [
      ["h", [0, J], [0.3, 0.74], [0.56, 1.24], [0.8, 1.95]],
      ["b", [0.8, 1.95], [0.46, 1.42], [0.42, 0.8], [0.52, 0.36], [0.34, -0.12]],
      ["h", [0.34, -0.12], [0.62, 0.06], [0.86, J]],
    ],
  },
  // a lens standing on its point, with a vein
  leaf: {
    w: 0.86,
    s: [
      ["h", [0, J], [0.08, 0.3], [0.2, -0.12]],
      ["b", [0.2, -0.12], [0, 0.4], [0.18, 0.92], [0.7, 1.26]],
      ["m", [0.7, 1.26], [0.74, 0.74], [0.56, 0.24], [0.2, -0.12]],
      ["h", [0.24, 0.1], [0.36, 0.5], [0.54, 0.84]],
      ["h", [0.63, 0.42], [0.74, 0.42], [0.86, J]],
    ],
  },
  // a crescent open to the left, holding a drop
  moon: {
    w: 0.78,
    s: [
      ["b", [0.06, 1.16], [0.52, 0.98], [0.68, 0.5], [0.5, 0.04], [0.04, -0.14]],
      ["h", [0, J], [0.1, 0.52], [0.26, 0.5]],
      ["d", [0.3, 0.5]],
      ["h", [0.68, 0.5], [0.72, 0.5], [0.78, J]],
    ],
  },
  // a long tail thrown back under the word
  heron: {
    w: 0.8,
    s: [
      ["h", [0, J], [0.2, 0.62], [0.36, 1.12]],
      ["t", [0.36, 1.12], [0.66, 0.74], [0.62, 0.2], [0.24, -0.34], [-0.42, -0.62], [-1.1, -0.5]],
      ["h", [0.68, 0.54], [0.74, 0.5], [0.8, J]],
    ],
  },
  // a small loop leaning back
  bud: {
    w: 0.82,
    s: [
      [
        "m",
        [0, J],
        [0.36, 0.5],
        [0.58, 0.84],
        [0.42, 1.24],
        [0.16, 1.12],
        [0.2, 0.74],
        [0.48, 0.42],
        [0.82, J],
      ],
    ],
  },
  // a blade below the line and a hair coming back
  drop: {
    w: 0.9,
    s: [
      ["h", [0, J], [0.3, 0.56], [0.62, 0.4]],
      ["b", [0.62, 0.4], [0.7, -0.06], [0.42, -0.52], [-0.06, -0.7]],
      ["h", [-0.06, -0.7], [0.06, -0.24], [0.44, 0.2], [0.9, J]],
    ],
  },
  // a canopy over a small crescent
  canopy: {
    w: 1.16,
    s: [
      ["t", [-0.06, 0.92], [0.1, 1.36], [0.62, 1.62], [1.2, 1.46], [1.66, 1.02]],
      ["b", [0.4, 1.06], [0.72, 0.8], [0.7, 0.28], [0.36, -0.04]],
      ["h", [0, J], [0.3, 0.42], [0.68, 0.46], [0.94, 0.42], [1.16, J]],
      ["d", [1.0, 0.86]],
    ],
  },
  // horns turned upward, the right one longer
  horns: {
    w: 1.12,
    s: [
      ["b", [0.06, 0.98], [-0.02, 0.42], [0.44, 0.02], [0.98, 0.5], [1.36, 1.5]],
      ["b", [0.42, 1.3], [0.56, 0.96], [0.44, 0.5]],
      ["h", [0.98, 0.5], [1.05, 0.48], [1.12, J]],
    ],
  },
  // two blades from one point, falling apart
  fork: {
    w: 0.98,
    s: [
      ["h", [0, J], [0.2, 0.8], [0.6, 1.4]],
      ["b", [0.6, 1.4], [0.24, 0.96], [0.18, 0.4], [0.3, -0.06]],
      ["b", [0.6, 1.4], [0.56, 0.9], [0.74, 0.42], [0.7, -0.36], [0.4, -0.7]],
      ["h", [0.72, 0.4], [0.84, 0.38], [0.98, J]],
    ],
  },
  // a coil wound inward
  coil: {
    w: 1.0,
    s: [
      [
        "m",
        [0, J],
        [-0.02, 0.86],
        [0.3, 1.18],
        [0.72, 1.06],
        [0.88, 0.62],
        [0.62, 0.16],
        [0.26, 0.26],
        [0.2, 0.6],
        [0.44, 0.8],
        [0.6, 0.6],
      ],
      ["h", [0.84, 0.42], [0.92, 0.44], [1.0, J]],
    ],
  },
  // a low blade crossed by a wave
  reed: {
    w: 0.92,
    s: [
      ["b", [0.7, 1.12], [0.34, 0.82], [0.42, 0.36], [0.12, -0.16]],
      ["h", [0, J], [0.24, 0.66], [0.52, 0.38], [0.92, J]],
      ["h", [0.12, -0.16], [0.42, -0.26], [0.74, -0.06]],
    ],
  },
  // three feathers fanning from one point
  swan: {
    w: 1.0,
    s: [
      ["h", [0, J], [0.1, 0.2], [0.26, -0.06]],
      ["b", [0.26, -0.06], [0.1, 0.5], [0.2, 0.98], [0.06, 1.44]],
      ["b", [0.26, -0.06], [0.36, 0.5], [0.62, 0.9], [0.72, 1.46]],
      ["b", [0.26, -0.06], [0.62, 0.22], [0.98, 0.5], [1.3, 0.98]],
      ["h", [0.78, 0.33], [0.9, 0.4], [1.0, J]],
    ],
  },
};
/** Flourishes that begin or end a word; they cross the circles. x is counted from the word's edge. */
export const OPEN: Record<string, S[]> = {
  sweep: [["t", [0, J], [-0.34, 0.3], [-0.5, -0.24], [-0.2, -0.66], [0.6, -0.8], [1.5, -0.66]]],
  crest: [["t", [0, J], [-0.4, 0.7], [-0.42, 1.3], [0.04, 1.72], [0.86, 1.8], [1.7, 1.62]]],
  curl: [["m", [0, J], [-0.3, 0.42], [-0.5, 0.66], [-0.34, 0.9], [-0.18, 0.72]]],
};
export const CLOSE: Record<string, S[]> = {
  rise: [["t", [0, J], [0.36, 0.5], [0.6, 1.0], [0.4, 1.62], [-0.3, 1.84], [-1.2, 1.7]]],
  trail: [["t", [0, J], [0.44, 0.3], [0.42, -0.34], [-0.2, -0.72], [-1.1, -0.74], [-1.9, -0.56]]],
  flick: [["b", [0, J], [0.24, 0.5], [0.42, 0.84], [0.4, 1.3]]],
  fall: [["b", [0, J], [0.26, 0.46], [0.36, 0.06], [0.16, -0.44]]],
};
export const MARKS: Record<string, S[]> = {
  dot: [["d", [0, 0]]],
  arc: [["b", [-0.3, -0.06], [0, 0.12], [0.34, 0.02]]],
  cup: [["b", [-0.26, 0.12], [0, -0.08], [0.28, 0.16]]],
  slip: [["b", [-0.12, -0.18], [0.04, 0.02], [0.2, 0.22]]],
  seed: [
    ["d", [-0.1, -0.04]],
    ["b", [0.1, -0.12], [0.24, 0.06], [0.2, 0.26]],
  ],
};
// "opening<" and ">closing" around the letters; "letter^mark" above, "letter_mark" below.
export const LONG = [
  "crest< leaf reed moon flame coil >fall",
  "curl< fork bud^arc heron",
  "horns bud drop^slip leaf >rise",
  "sweep< flame canopy",
  "coil^cup reed heron bud moon_dot >flick",
  "crest< drop fork coil",
  "swan leaf_arc reed flame moon >trail",
  "curl< canopy bud heron",
  "sweep< moon swan^dot reed drop >rise",
  "fork^seed leaf horns_slip flame",
];
export const MID = LONG.map((w) => w.replace(/[\^_]\w+/g, ""));
export const SHORT = [
  "leaf moon flame coil",
  "fork bud heron",
  "horns reed leaf",
  "flame canopy",
  "coil heron moon",
  "drop fork horns",
  "swan leaf flame",
  "moon bud heron",
  "canopy reed",
  "fork coil flame",
  "horns moon",
  "swan drop leaf",
];
export const FINE = ["leaf flame moon bud heron", "swan coil fork^dot drop", "horns reed flame"];
export const FINE2 = ["fork moon canopy", "bud heron leaf swan >flick"];
export const FINE3 = ["coil flame^dot drop", "horns moon heron", "swan reed leaf"];
export type Dab = { x: number; y: number; w: number };
/** Rounds the corners the spline leaves; the ends stay put. */
const smooth = (c: P[]) => {
  for (let k = 0; k < 26; k++)
    c = c.map((p, i) =>
      i && i < c.length - 1
        ? [(c[i - 1][0] + 2 * p[0] + c[i + 1][0]) / 4, (c[i - 1][1] + 2 * p[1] + c[i + 1][1]) / 4]
        : p,
    );
  return c;
};
/** Lays words on a line; returns pen dabs in letter units. */
export function lay(
  words: string[],
  gap: number,
  thick: number,
  thin: number,
  slant = 0.1,
  marks = true,
) {
  let x = 0;
  const strokes: Dab[][] = [],
    seps: number[] = [],
    nib = (35 * Math.PI) / 180;
  const pen = (S: S, ox: number, oy: number, k = 1) => {
    const [kind, ...pts] = S as [string, ...P[]],
      X = (px: number, py: number) => ox + px + slant * (py + oy - 0.5);
    if (kind === "d") {
      const [px, py] = pts[0];
      strokes.push([
        { x: X(px, py - 0.035), y: oy + py - 0.035, w: thick * 0.82 * k },
        { x: X(px, py + 0.035), y: oy + py + 0.035, w: thick * 0.82 * k },
      ]);
      return;
    }
    const c = pts.length < 3 ? pts : smooth(curve(pts, 14)),
      n = c.length,
      L = [0];
    for (let i = 1; i < n; i++)
      L.push(L[i - 1] + Math.hypot(c[i][0] - c[i - 1][0], c[i][1] - c[i - 1][1]));
    strokes.push(
      c.map(([px, py], i) => {
        const a = c[Math.max(0, i - 1)],
          b = c[Math.min(n - 1, i + 1)],
          u = L[i] / L[n - 1],
          e = Math.abs(Math.sin(Math.atan2(b[1] - a[1], b[0] - a[0]) - nib));
        const body =
          kind === "b"
            ? Math.sin(Math.PI * u) ** 0.85 * (0.62 + 0.38 * e)
            : kind === "t"
              ? Math.min(1, u / 0.22) ** 0.8 * (1 - u) ** 0.7 * (0.7 + 0.3 * e) * 1.1
              : kind === "m"
                ? 0.72 * e ** 1.5 * Math.min(1, u / 0.12, (1 - u) / 0.12)
                : 0;
        return {
          x: X(px, py),
          y: oy + py,
          w: (thin + (thick - thin) * body) * (kind === "t" || kind === "b" ? k : k),
        };
      }),
    );
  };
  for (const word of words) {
    const T = word.split(" "),
      o = T.find((t) => t.endsWith("<")),
      z = T.find((t) => t[0] === ">");
    if (o) {
      x += o === "curl<" ? 0.35 : 0.3;
      for (const s of OPEN[o.slice(0, -1)]) pen(s, x, 0);
    }
    for (const t of T) {
      if (t === o || t === z) continue;
      const m = t.match(/^(\w+?)(?:([\^_])(\w+))?$/)!,
        L = LETTERS[m[1]];
      for (const s of L.s) pen(s, x, 0);
      if (m[3] && marks) {
        const top = Math.max(...L.s.flatMap((s) => (s.slice(1) as P[]).map((p) => p[1]))),
          low = Math.min(...L.s.flatMap((s) => (s.slice(1) as P[]).map((p) => p[1])));
        for (const s of MARKS[m[3]]) pen(s, x + L.w * 0.5, m[2] === "^" ? top + 0.3 : low - 0.28);
      }
      x += L.w;
    }
    if (z) {
      for (const s of CLOSE[z.slice(1)]) pen(s, x, 0);
      x += 0.35;
    }
    seps.push(x + gap / 2);
    x += gap;
  }
  return { length: x, strokes, seps };
}
